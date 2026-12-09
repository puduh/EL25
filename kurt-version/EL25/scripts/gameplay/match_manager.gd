class_name MatchManager
extends Node
## Director de la partida del 25.
##   Saque -> Juego -> Evento (gol / afuera / atrapada / doble toque / quemada)
##   -> Resolución (el RuleEngine decide) -> Saque ... hasta llegar a 25.
## No dibuja nada: avisa con señales y la interfaz (HUD) escucha.

signal score_changed(score: int, target: int, points: int, label: String)
signal keeper_changed(keeper_name: String, is_human: bool)
signal announce(text: String, kind: StringName)
signal match_finished(loser_name: String, loser_is_human: bool)
signal burn_state_changed(active: bool)
## Solo aviso para los efectos (red, partículas): dónde y a qué velocidad entró la pelota. No cambia reglas.
signal goal_scored(at: Vector3, ball_velocity: Vector3, kick_type: int)
## Terminó el paredón (Fase 4): cuántos pelotazos le dieron al que perdió.
signal penitence_finished(loser_name: String, loser_is_human: bool, hits: int, shots: int)

## true mientras corre el paredón (el HUD espera para mostrar la pantalla final).
var penitence_running := false

enum State { KICKOFF, PLAY, STOPPED, FINISHED }

@export var config: MatchConfig
@export var ball: Ball
@export var goal: Goal
@export var participants: ParticipantManager
@export var stop_time := 1.8  ## pausa (s) después de cada evento

var rules: RuleSet
var rules_engine: RuleEngine
var ai_settings: AIDifficulty
var state := State.KICKOFF
var chaser: Player = null  ## quién va a buscar la pelota (lo usa la IA)
var chain_last: Player = null  ## último jugador de campo que la tocó (doble toque)
var _last_touch: Player = null
var _last_touch_time := -10.0
var _time := 0.0
var _stop_t := 0.0
var _spots := {}
var _spot_t := 0.0
var _burn_was := false
var _base_time_scale := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_base_time_scale = Engine.time_scale
	config = GameManager.apply_choices(config)  # tu jugador y "quemar" elegidos en el menú
	rules = config.rules
	ai_settings = AIDifficulty.preset(GameManager.difficulty_level)
	var problems := config.validate(1 + InputManager.connected_pads().size())
	for msg in problems:
		push_warning("Configuración: " + msg)
	participants.spawn(config, self, ball, GameManager.is_autoplay())
	var first := config.first_keeper
	if GameManager.options.has("keeper"):  # prueba: --keeper=0 te pone al arco
		first = int(GameManager.options["keeper"])
	if first < 0:
		var ais: Array[int] = []
		for i in config.participants.size():
			if config.participants[i].control != ParticipantSlot.ControlType.HUMAN or GameManager.is_autoplay():
				ais.append(i)
		first = ais[_rng.randi() % ais.size()]
	rules_engine = RuleEngine.new(rules, first)
	participants.set_keeper(participants.by_id(first))
	if GameManager.options.has("log"):
		announce.connect(func(t, _k): print("[%6.1f s] %s  (puntaje %d)" % [_time, t, rules_engine.score]))
	ball.touched.connect(_on_ball_touched)
	ball.kicked.connect(_on_ball_kicked)
	_reset_positions.call_deferred()
	await get_tree().process_frame
	score_changed.emit(0, rules.target_score, 0, "")
	keeper_changed.emit(keeper().display_name, keeper().is_human)
	announce.emit("¡A LOS 25!  %s parte al arco" % keeper().display_name, &"info")


# ---------------------------------------------------------------- consultas (IA, jugadores, cámara)
func ball_in_play() -> bool:
	return state == State.KICKOFF or state == State.PLAY


func keeper() -> Player:
	return participants.keeper


func field_players() -> Array[Player]:
	return participants.field_players()


func all_players() -> Array[Player]:
	return participants.players


func can_burn() -> bool:
	return rules_engine.can_burn()


func spot_for(p: Player) -> Vector3:
	return _spots.get(p, p.global_position)


## Punto donde el jugador p puede alcanzar la pelota antes.
func intercept_point(p: Player) -> Vector3:
	var r := _intercept(p)
	return r[1]


func _intercept(p: Player) -> Array:
	var speed := 6.4
	for i in 36:
		var t := i * 0.06
		var bp := ball.predict(t)
		if bp.y > 2.2:
			continue
		var d := Vector2(bp.x - p.global_position.x, bp.z - p.global_position.z).length()
		if d - Player.REACH * 0.7 <= speed * t:
			return [t, Vector3(bp.x, 0, bp.z)]
	var far := ball.predict(2.2)
	return [2.2 + far.distance_to(p.global_position) / speed, Vector3(far.x, 0, far.z)]


# ---------------------------------------------------------------- bucle
func _physics_process(delta: float) -> void:
	_time += delta
	_update_chaser()
	_spot_t -= delta
	if _spot_t <= 0.0:
		_spot_t = 0.5
		_update_spots()
	var burn_now := can_burn()
	if burn_now != _burn_was:
		_burn_was = burn_now
		burn_state_changed.emit(burn_now)
		if burn_now:
			announce.emit("¡AHORA SE PUEDE QUEMAR!", &"burn")
	match state:
		State.KICKOFF, State.PLAY:
			if state == State.KICKOFF and ball.state == Ball.State.FREE:
				state = State.PLAY
			_check_ball()
		State.STOPPED:
			_stop_t -= delta
			if _stop_t <= 0.0:
				_reset_positions()


func _check_ball() -> void:
	if ball.state != Ball.State.FREE:
		return
	var p := ball.global_position
	if p.y < -2.0 or absf(p.x) > 14.0 or absf(p.z) > 10.0:
		_stop("Pelota perdida: saca el arquero", &"info")
		return
	if goal.is_goal(p):
		_on_goal()
	elif goal.is_out(p):
		_on_out()
	elif ball.burn_active:
		for f in field_players():
			if f == ball.burn_thrower:
				continue
			var o := p - f.global_position
			if Vector2(o.x, o.z).length() < Player.BODY_RADIUS + Ball.RADIUS + 0.08 and o.y > 0.0 and o.y < 1.9:
				_on_burn_hit(f)
				return


func _update_chaser() -> void:
	if ball.state != Ball.State.FREE:
		chaser = null
		return
	var best: Player = null
	var best_t := INF
	for f in field_players():
		if rules.double_touch_enabled and f == chain_last and ball.last_toucher == f:
			continue  # no puede tocarla otra vez: que vaya otro
		var t: float = _intercept(f)[0]
		if f.is_human:
			t -= ai_settings.human_priority  # la IA te deja la pelota si llegas parecido
			if f.calling_time < 1.5:
				t -= 0.6
		if t < best_t:
			best_t = t
			best = f
	chaser = best


## Puestos alrededor del arco para los que esperan el pase.
func _update_spots() -> void:
	var list := field_players()
	list.sort_custom(func(a, b): return a.global_position.z < b.global_position.z)
	var n := list.size()
	var c := goal.center()
	for i in n:
		var t := 0.5 if n == 1 else float(i) / (n - 1)
		var ang := deg_to_rad(lerpf(-58.0, 58.0, t))
		var radius := 6.0 + (i % 2) * 2.6
		var spot := c + Vector3(-cos(ang), 0, sin(ang)) * radius
		# se cargan un poco hacia el lado de la pelota
		spot.z = lerpf(spot.z, ball.global_position.z, 0.15)
		spot.x = clampf(spot.x, -9.0, c.x - 2.0)
		spot.z = clampf(spot.z, -6.0, 6.0)
		_spots[list[i]] = spot


# ---------------------------------------------------------------- toques
func _on_ball_touched(who: Node3D, kind: StringName) -> void:
	var p := who as Player
	if p == null or not ball_in_play():
		return
	var prev := _last_touch
	var same_contact := prev == p and _time - _last_touch_time < 0.3
	_last_touch = p
	_last_touch_time = _time
	if p.role == Player.Role.KEEPER:
		if kind == &"catch" and prev != null and prev != p and prev.role == Player.Role.FIELD:
			var r := rules_engine.keeper_caught(prev.participant_id, ball.bounced)
			if r.swap:
				_apply_swap(r, "¡LA ATRAPÓ SIN BOTE!  %s al arco" % prev.display_name)
				return
		chain_last = null
		return
	if same_contact:
		return
	if rules.double_touch_enabled and chain_last == p:
		var r2 := rules_engine.double_touch(p.participant_id)
		if r2.swap:
			_apply_swap(r2, "¡DOBLE TOQUE!  %s al arco" % p.display_name)
			return
	chain_last = p


func _on_ball_kicked(who: Node3D, kt: Ball.KickType) -> void:
	if not ball_in_play():
		return
	match kt:
		Ball.KickType.BICYCLE:
			announce.emit("¡CHILENA!", &"skill")
			_slow_motion(0.35, 0.45)
		Ball.KickType.BURN_THROW:
			announce.emit("¡QUEMAAA!", &"burn")


func _slow_motion(scale: float, real_seconds: float) -> void:
	Engine.time_scale = _base_time_scale * scale
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	Engine.time_scale = _base_time_scale


# ---------------------------------------------------------------- eventos
func _on_goal() -> void:
	goal_scored.emit(ball.global_position, ball.linear_velocity, ball.last_kick_type)
	var gt := RuleEngine.GoalType.NORMAL
	match ball.last_kick_type:
		Ball.KickType.BICYCLE:
			gt = RuleEngine.GoalType.BICYCLE
		Ball.KickType.HEADER:
			gt = RuleEngine.GoalType.HEADER
		Ball.KickType.VOLLEY:
			gt = RuleEngine.GoalType.VOLLEY
	if ball.nutmeg_flag and gt == RuleEngine.GoalType.NORMAL:
		gt = RuleEngine.GoalType.NUTMEG
	var scorer := ball.last_kicker as Player
	var r := rules_engine.goal(gt)
	var label: String = RuleEngine.GOAL_NAMES[gt]
	ball.linear_velocity *= 0.3  # la red frena la pelota
	score_changed.emit(r.score, rules.target_score, r.points, label)
	var who := (" de " + scorer.display_name) if scorer else ""
	if r.won:
		_finish(participants.by_id(r.loser_id), "¡%s%s!  +%d" % [label.to_upper(), who, r.points])
	else:
		_stop("¡%s%s!  +%d" % [label.to_upper(), who, r.points], &"goal")


func _on_out() -> void:
	var off := _last_touch
	if off and off.role == Player.Role.FIELD:
		var r := rules_engine.shot_out(off.participant_id)
		if r.swap:
			_apply_swap(r, "¡AFUERA!  %s al arco" % off.display_name)
			return
	_stop("Afuera. Saca el arquero", &"info")


func _on_burn_hit(victim: Player) -> void:
	var r := rules_engine.burn_hit(victim.participant_id)
	victim.stagger(0.9)
	ball.linear_velocity = -ball.linear_velocity * 0.25 + Vector3.UP * 2.0
	if r.swap:
		_apply_swap(r, "¡QUEMADO!  %s al arco" % victim.display_name)


func _apply_swap(r: Dictionary, text: String) -> void:
	var newk := participants.by_id(r.new_keeper)
	participants.set_keeper(newk)
	chain_last = null
	keeper_changed.emit(newk.display_name, newk.is_human)
	_stop(text, &"swap")


func _stop(text: String, kind: StringName) -> void:
	state = State.STOPPED
	_stop_t = stop_time
	announce.emit(text, kind)


func _finish(loser: Player, text: String) -> void:
	state = State.FINISHED
	announce.emit(text, &"goal")
	for p in all_players():
		p.celebrate(p != loser)
	penitence_running = rules.penitence_enabled and not GameManager.options.has("sin_paredon")
	match_finished.emit(loser.display_name, loser.is_human)
	if penitence_running:
		_start_paredon(loser)


## Fase 4: después de celebrar, el que perdió va al paredón (scripts/gameplay/paredon.gd).
func _start_paredon(loser: Player) -> void:
	await get_tree().create_timer(2.8, false).timeout
	var pd := Paredon.new()
	pd.name = "Paredon"
	add_child(pd)
	pd.finished.connect(func(h: int, s: int) -> void:
		penitence_running = false
		penitence_finished.emit(loser.display_name, loser.is_human, h, s))
	pd.start(self, loser)


func _reset_positions() -> void:
	var k := keeper()
	var c := goal.center()
	k.global_position = c + Vector3(-0.8, 0, 0)
	k.velocity = Vector3.ZERO
	k.facing = Vector3(-1, 0, 0)
	_update_spots()
	for f in field_players():
		f.global_position = _spots[f]
		f.velocity = Vector3.ZERO
		f.facing = (c - f.global_position).normalized()
	chain_last = null
	_last_touch = null
	ball.place(k.get_hold_point())
	k.holding_ball = true
	k.hold_time = 0.0
	ball.hold(k)
	state = State.KICKOFF
