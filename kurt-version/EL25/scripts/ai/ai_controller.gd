class_name AIController
extends Node
## Cerebro de un jugador manejado por la computadora. Produce el mismo PlayerCommand
## que produciría un humano. El 25 es COOPERATIVO: todos los de campo quieren
## meterle goles al arquero, y nadie quiere quedarse al arco.
##
## Jugador de campo:
##   - si es el que mejor llega a la pelota (y NO fue el último en tocarla), va a buscarla
##     y decide de primera: tirar, pasar o tirar un centro para un cabezazo/volea.
##   - si no, se ubica en un "puesto" alrededor del arco para recibir.
## Arquero: se para entre la pelota y el arco, se lanza a los remates y, con la pelota
##   en las manos, la saca o (desde 15 puntos) intenta QUEMAR a alguien.

@export_range(0.0, 1.0) var skill := 0.7  ## 0 = torpe, 1 = muy bueno
@export_range(0.0, 1.0) var boldness := 0.5  ## ganas de intentar jugadas de lujo

var _cmd := PlayerCommand.new()
var _decided_kick_id := -1
var _hold_wait := 1.2
var _rng := RandomNumberGenerator.new()
var _wander := Vector3.ZERO  ## desvío para "buscar espacio" (no quedarse quieto)
var _wander_t := 0.0
var _dodge_kick := -1
var _dodge_wait := -1.0
var _dodge_t := 0.0
var _dodge_dir := Vector3.ZERO


func _ready() -> void:
	_rng.randomize()


func get_command(p: Player) -> PlayerCommand:
	_cmd.reset()
	var m: Node = p.match_ref
	if m == null:
		return _cmd
	if p.role == Player.Role.KEEPER:
		_keeper(p, m)
	else:
		_field(p, m)
	# cancha "Calle": si viene un auto, salirse de la calle (scripts/gameplay/traffic.gd)
	if Traffic.current:
		var r: Array = Traffic.current.steer(p, _cmd.move)
		_cmd.move = r[0]
		if r[1]:
			_cmd.sprint = true
	return _cmd


# ---------------------------------------------------------------- campo
func _field(p: Player, m: Node) -> void:
	var ball: Ball = m.ball
	var delta := p.get_physics_process_delta_time()
	if _dodge(p, m, delta):
		return
	_update_wander(p, m, delta)
	if not m.ball_in_play() or ball.state == Ball.State.HELD:
		var spot: Vector3 = m.spot_for(p) + _wander
		var k: Player = m.keeper()
		if k and k.holding_ball and m.can_burn():
			# ¡cuidado, puede quemar! lejos del arquero y sin quedarse quieto
			var away := p.global_position - k.global_position
			away.y = 0
			if away.length() < 7.5:
				spot = p.global_position + away.normalized() * 2.5 + _wander
			_go_to(p, spot, 1.0, away.length() < 5.0)
		else:
			_go_to(p, spot, 0.8)
		return
	if m.chaser == p:
		var target: Vector3 = m.intercept_point(p)
		var dist := Vector2(target.x - p.global_position.x, target.z - p.global_position.z).length()
		_go_to(p, target, 1.0, dist > 4.0)
		var to_ball := ball.global_position - p.global_position
		var flat := Vector2(to_ball.x, to_ball.z).length()
		var approaching := ball.linear_velocity.dot(-to_ball) > 0.0 or ball.linear_velocity.length() < 2.0
		if flat < 1.7 and approaching and _decided_kick_id != ball.kick_id:
			_decided_kick_id = ball.kick_id
			_decide(p, m)
	else:
		var spot2: Vector3 = m.spot_for(p) + _wander
		_go_to(p, spot2, 0.85)


## Cada cierto tiempo elige un pequeño desvío de su puesto: se ve vivo y busca espacio.
func _update_wander(p: Player, m: Node, delta: float) -> void:
	_wander_t -= delta
	if _wander_t > 0.0:
		return
	var burn_danger: bool = m.can_burn() and m.keeper() and m.keeper().holding_ball
	_wander_t = _rng.randf_range(0.5, 1.1) if burn_danger else _rng.randf_range(1.4, 3.0)
	var r := 2.2 if burn_danger else 1.6
	_wander = Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))


## Si viene una pelota quemada directo a él: reacciona (con demora) y se tira hacia un costado.
func _dodge(p: Player, m: Node, delta: float) -> bool:
	var ball: Ball = m.ball
	if _dodge_t > 0.0:
		_dodge_t -= delta
		_cmd.move = _dodge_dir
		_cmd.sprint = true
		return true
	if not ball.burn_active or ball.burn_thrower == p:
		_dodge_wait = -1.0
		return false
	if _dodge_kick != ball.kick_id:
		_dodge_kick = ball.kick_id
		var s: AIDifficulty = m.ai_settings
		var rel := p.global_position - ball.global_position
		rel.y = 0
		var v := ball.linear_velocity
		v.y = 0
		if v.length() < 1.0:
			return false
		var t := rel.dot(v) / v.length_squared()
		var closest := rel - v * t
		if t > 0.0 and t < 1.2 and closest.length() < 1.0 and _rng.randf() < s.dodge_chance:
			_dodge_wait = s.dodge_reaction * _rng.randf_range(0.8, 1.3)
			var side := closest.normalized() if closest.length() > 0.05 else v.normalized().cross(Vector3.UP)
			_dodge_dir = side
	if _dodge_wait >= 0.0:
		_dodge_wait -= delta
		if _dodge_wait < 0.0:
			_dodge_t = 0.45
			_cmd.move = _dodge_dir
			_cmd.sprint = true
			return true
	return false


## Decide de primera qué hacer con la pelota que llega.
func _decide(p: Player, m: Node) -> void:
	var ball: Ball = m.ball
	var g: Node = m.goal
	var h := ball.predict(0.2).y
	var to_goal: Vector3 = g.center() - p.global_position
	to_goal.y = 0
	var dist_goal := to_goal.length()
	var facing_goal := p.facing.dot(to_goal.normalized())
	var specials_pay: bool = m.rules_engine.score < m.rules.special_threshold
	var keeper: Player = m.keeper()
	_cmd.aim_target = _pick_corner(g, keeper)
	if h >= 1.15:
		# alto: cabezazo, o chilena si está de espaldas al arco
		if dist_goal < 9.0 and (facing_goal > -0.25 or _rng.randf() < 0.35 * boldness + 0.1):
			_cmd.shoot_pressed = true
		else:
			_cmd.pass_pressed = true
			_cmd.target_player = _best_receiver(p, m)
		return
	if h >= 0.42 and not ball.is_on_ground():
		if dist_goal < 10.0 and _rng.randf() < m.ai_settings.shoot_eagerness + boldness * 0.3:
			_cmd.shoot_pressed = true  # ¡volea!
		else:
			_cmd.pass_pressed = true
			_cmd.target_player = _best_receiver(p, m)
		return
	# pelota baja
	var receiver := _best_receiver(p, m)
	var want_cross := specials_pay and receiver != null and _rng.randf() < 0.25 + boldness * 0.2
	if want_cross and receiver.global_position.distance_to(g.center()) < 9.0:
		_cmd.lob_pressed = true
		_cmd.target_player = receiver
	elif dist_goal < 10.5 and _rng.randf() < m.ai_settings.shoot_eagerness + skill * 0.15:
		_cmd.shoot_pressed = true
	else:
		_cmd.pass_pressed = true
		_cmd.target_player = receiver


func _best_receiver(p: Player, m: Node) -> Player:
	var best: Player = null
	var best_s := -INF
	for o in m.field_players():
		if o == p:
			continue
		var d_goal: float = o.global_position.distance_to(m.goal.center())
		var d_me: float = o.global_position.distance_to(p.global_position)
		if d_me < 2.0:
			continue
		var s := -d_goal * 0.6 - absf(d_me - 7.0) * 0.25 + _rng.randf() * 1.5
		if o.is_human:
			s += m.ai_settings.pass_to_human  # a la IA le gusta jugar contigo
		if o.calling_time < 2.0:
			s += 3.0
		if s > best_s:
			best_s = s
			best = o
	return best


func _pick_corner(g: Node, keeper: Player) -> Vector3:
	var side := -signf(keeper.global_position.z) if keeper and absf(keeper.global_position.z) > 0.2 else (1.0 if _rng.randf() < 0.5 else -1.0)
	var t: Vector3 = g.center()
	t.z = side * (g.half_width - _rng.randf_range(0.25, 0.6))
	t.y = _rng.randf_range(0.25, 1.5)
	return t


func _go_to(p: Player, target: Vector3, speed := 1.0, sprint := false) -> void:
	var d := target - p.global_position
	d.y = 0
	if d.length() < 0.35:
		return
	_cmd.move = d.normalized() * clampf(d.length() / 1.5, 0.25, 1.0) * speed
	_cmd.sprint = sprint


# ---------------------------------------------------------------- arquero
func _keeper(p: Player, m: Node) -> void:
	var ball: Ball = m.ball
	var g: Node = m.goal
	if p.holding_ball:
		_go_to(p, g.center() + Vector3(-1.2, 0, 0), 0.5)
		if p.hold_time > _hold_wait and m.ball_in_play():
			_hold_wait = _rng.randf_range(0.8, 1.8)
			var victim := _burn_victim(p, m)
			if victim and _rng.randf() < 0.6:
				_cmd.shoot_pressed = true  # ¡a quemar!
				_cmd.target_player = victim
			else:
				_cmd.pass_pressed = true
				var list: Array = m.field_players()
				if list.size() > 0:
					_cmd.target_player = list[_rng.randi() % list.size()]
		return
	var line_x: float = g.line_x
	var bpos := ball.global_position
	var bvel := ball.linear_velocity
	# ¿viene un remate?
	if bvel.x > 4.0 and bpos.x < line_x and ball.state == Ball.State.FREE:
		var t := (line_x - 0.4 - bpos.x) / bvel.x
		if t < 0.75:
			var z := clampf(bpos.z + bvel.z * t, -g.half_width - 0.4, g.half_width + 0.4)
			var dz := z - p.global_position.z
			if absf(dz) > 0.75 and absf(z) < g.half_width + 0.3 and _rng.randf() < m.ai_settings.keeper_dive_chance * (0.6 + skill * 0.4):
				_cmd.skill_pressed = true
				_cmd.move = Vector3(0, 0, signf(dz))
				return
			_cmd.move = Vector3(0, 0, clampf(dz * 3.0, -1, 1))
			return
	# pelota lenta cerca del arco: ir a buscarla
	if ball.state == Ball.State.FREE and bvel.length() < 4.0 and bpos.distance_to(g.center()) < 3.8:
		_go_to(p, bpos, 1.0)
		return
	# posición: sobre la línea pelota-arco, cerca de la línea de gol
	var c: Vector3 = g.center()
	var dir := (bpos - c)
	dir.y = 0
	var adv := clampf(dir.length() * 0.08, 0.4, 1.2)
	var spot := c + dir.normalized() * adv
	spot.z = clampf(spot.z, -g.half_width + 0.3, g.half_width - 0.3)
	spot.x = minf(spot.x, line_x - 0.35)
	_go_to(p, spot, 0.9)


func _burn_victim(p: Player, m: Node) -> Player:
	if not m.can_burn():
		return null
	var best: Player = null
	var best_d := 8.5
	for o in m.field_players():
		var d: float = o.global_position.distance_to(p.global_position)
		if d < best_d and d > 2.0:
			best_d = d
			best = o
	return best
