class_name Player
extends CharacterBody3D
## Un futbolista. Lee un PlayerCommand en cada tick (no sabe si es humano o IA)
## y decide: moverse, tocar la pelota de primera, rematar, o atajar si es arquero.
##
## EL 25 SE JUEGA A UN TOQUE: el jugador no conduce la pelota. Cuando la pelota
## llega a su alcance, si apretó un botón (o lo apretó hace muy poco), la toca.
## Si no apretó nada y la pelota le pega en el cuerpo, eso TAMBIÉN es un toque.

enum Role { FIELD, KEEPER }

const REACH := 1.05  ## distancia (m) a la que alcanza la pelota con el pie/cabeza
const BODY_RADIUS := 0.3
const BUFFER_TIME := 0.45  ## cuánto "recuerda" un botón apretado antes de que llegue la pelota
const GRAVITY := 9.8

@export var data: CharacterData

var participant_id := -1
var display_name := "Jugador"
var role := Role.FIELD
var is_human := false
var human_slot := -1  ## J1 = 0, J2 = 1... (solo humanos)
var controller: Node  ## debe tener get_command(player) -> PlayerCommand
var match_ref: Node  ## MatchManager
var ball: Ball
var facing := Vector3(-1, 0, 0)
var holding_ball := false
var hold_time := 0.0
var calling_time := 0.0  ## tiempo desde que pidió la pelota (para la IA)
var last_command := PlayerCommand.new()

var _buffer := ""
var _buffer_t := 0.0
var _buffer_move := Vector3.ZERO
var _action_cd := 0.0
var _stun := 0.0
var _dive_t := 0.0
var _dive_dir := Vector3.ZERO
var _rolled_kick_id := -1  ## el arquero decide una sola vez por remate
var _body_cd := 0.0
var _rng := RandomNumberGenerator.new()
## Apuntado del arquero humano (quemar / sacar)
var _charge := -1.0  ## -1 = no está cargando; 0..1 = fuerza
var _aim_dir := Vector3.ZERO
const KEY_AIM_TURN := 2.3  ## con teclado, la puntería del arquero gira 130° por segundo
## Flecha en el piso al apuntar con el arquero. Apagada (Fase 5): delataba a todos dónde iba a lanzar.
## El arquero igual se gira hacia donde apunta; eso es lo único que se ve.
const SHOW_KEEPER_AIM := false
## Fase 5 — atajar como persona. Humano: J/✕ abre esta ventana (s) con las manos arriba.
const CATCH_WINDOW := 0.35
## IA: cuánto le cuesta agarrar una pelota en el aire (sin bote), por dificultad Fácil / Normal / Difícil.
const AI_AIR_CATCH := [0.6, 0.78, 0.95]
var _catch_t := 0.0
## Cancha "Calle": cuando te pasa a llevar un auto sales deslizándote unos metros (ver run_over).
var _fling_t := 0.0

var _aim_lock: Player = null
var _aim_arrow: MeshInstance3D
var _aim_ring: MeshInstance3D
var _aim_mat: StandardMaterial3D

@onready var visual: PlayerVisual = $Visual
@onready var ring: MeshInstance3D = $Ring
@onready var tag: Label3D = $Tag


func _ready() -> void:
	_rng.seed = hash(participant_id) + 77
	if data:
		visual.setup(data)
	refresh_markers()
	_build_aim_visuals()


## Flecha en el suelo (dirección y fuerza) + anillo sobre el jugador apuntado.
func _build_aim_visuals() -> void:
	_aim_mat = StandardMaterial3D.new()
	_aim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aim_mat.albedo_color = Color(1, 0.85, 0.1, 0.85)
	_aim_arrow = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.02, 1.0)
	_aim_arrow.mesh = bm
	_aim_arrow.material_override = _aim_mat
	_aim_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim_arrow.top_level = true
	_aim_arrow.visible = false
	add_child(_aim_arrow)
	_aim_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.68
	_aim_ring.mesh = tm
	_aim_ring.material_override = _aim_mat
	_aim_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim_ring.top_level = true
	_aim_ring.visible = false
	add_child(_aim_ring)


func setup_rng(seed_value: int) -> void:
	_rng.seed = seed_value


## Colores de los marcadores: amarillo = tú, rojo = arquero.
func refresh_markers() -> void:
	if not is_node_ready():
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var my_color := GameManager.slot_color(human_slot)  # cada humano tiene su color (J1 amarillo, J2 celeste...)
	mat.albedo_color = my_color if is_human else Color(1, 1, 1, 0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if role == Role.KEEPER:
		mat.albedo_color = Color(1, 0.25, 0.2) if not is_human else my_color.lerp(Color(1, 0.3, 0.2), 0.35)
	ring.material_override = mat
	var label := GameManager.human_label(human_slot) if is_human else display_name
	if is_human and GameManager.human_count() > 1:
		label = "%s %s" % [label, data.display_name if data else ""]
	tag.text = label + ("  [ARCO]" if role == Role.KEEPER else "")
	tag.modulate = my_color if is_human else Color(1, 1, 1, 0.85)
	_charge = -1.0
	_hide_aim()


func get_hold_point() -> Vector3:
	return global_position + Vector3.UP * 1.05 + facing * 0.32


func is_busy() -> bool:
	return _stun > 0.0 or _dive_t > 0.0


# ---------------------------------------------------------------- bucle principal
func _physics_process(delta: float) -> void:
	_action_cd = maxf(_action_cd - delta, 0.0)
	_stun = maxf(_stun - delta, 0.0)
	_body_cd = maxf(_body_cd - delta, 0.0)
	_buffer_t = maxf(_buffer_t - delta, 0.0)
	calling_time += delta
	var cmd: PlayerCommand = controller.get_command(self) if controller else PlayerCommand.new()
	last_command = cmd
	if cmd.call_ball:
		calling_time = 0.0
	_read_buttons(cmd)
	_move(cmd, delta)
	if ball == null or match_ref == null or not match_ref.ball_in_play():
		_animate()
		return
	if role == Role.KEEPER:
		_keeper_logic(cmd, delta)
	else:
		_field_logic()
	_animate()


func _read_buttons(cmd: PlayerCommand) -> void:
	var b := ""
	if cmd.shoot_pressed:
		b = "shoot"
	elif cmd.lob_pressed:
		b = "lob"
	elif cmd.pass_pressed:
		b = "pass"
	elif cmd.skill_pressed:
		b = "skill"
	if b != "":
		_buffer = b
		_buffer_t = BUFFER_TIME
		_buffer_move = cmd.move
		_pending_cmd = cmd


var _pending_cmd: PlayerCommand = null


func _move(cmd: PlayerCommand, delta: float) -> void:
	var speed := 5.4 * (data.speed if data else 1.0)
	if cmd.sprint:
		speed *= 1.38
	if role == Role.KEEPER:
		speed = 5.6
	if holding_ball:
		speed *= 0.55
		if _charge >= 0.0:
			speed = 0.0  # planta los pies para lanzar
	if visual.is_locked() and _dive_t <= 0.0:
		speed *= 0.3
	var desired := cmd.move.limit_length(1.0) * speed
	if _stun > 0.0:
		desired = Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z)
	if _fling_t > 0.0:
		_fling_t -= delta
		hv = hv.move_toward(Vector3.ZERO, 9.0 * delta)  # se va arrastrando por el suelo
	elif _dive_t > 0.0:
		_dive_t -= delta
		hv = _dive_dir * 6.5 * clampf(_dive_t / 0.5, 0.2, 1.0)
		if _dive_t <= 0.0:
			_stun = 0.55
	else:
		var accel := 30.0 if desired.length() > hv.length() else 42.0
		hv = hv.move_toward(desired, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	# hacia dónde mira: hacia donde se mueve; si espera la pelota, hacia la pelota
	var look := Vector3.ZERO
	if _dive_t > 0.0:
		look = facing
	elif ball and (_buffer_t > 0.0 or role == Role.KEEPER or holding_ball) and ball.state == Ball.State.FREE:
		look = ball.global_position - global_position
	elif hv.length() > 0.6:
		look = hv
	elif holding_ball and cmd.move.length() > 0.2:
		look = cmd.move
	look.y = 0
	if look.length() > 0.05:
		facing = facing.slerp(look.normalized(), clampf(12.0 * delta, 0, 1)).normalized()
	rotation.y = atan2(-facing.x, -facing.z)


func _animate() -> void:
	var sp := Vector2(velocity.x, velocity.z).length()
	if role == Role.KEEPER:
		if holding_ball:
			# caminando con la pelota: piernas que se mueven (solo cambia la animación, no la velocidad)
			if sp > 0.6:
				visual.play_loop("keeper_carry", clampf(sp / 3.0, 0.6, 1.4))  # 3 m/s = paso natural del trote (igual que "jog")
			else:
				visual.play_loop("keeper_hold")
		elif sp > 2.2:
			visual.play_loop("run", sp / 5.5)
		elif sp > 0.5:
			_keeper_shuffle()
		else:
			visual.play_loop("keeper_idle")
		return
	if sp < 0.4:
		visual.play_loop("idle")
	elif sp < 3.4:
		visual.play_loop("jog", maxf(sp / 3.0, 0.6))
	elif sp < 6.4:
		visual.play_loop("run", sp / 5.4)
	else:
		visual.play_loop("sprint", sp / 7.4)


# ---------------------------------------------------------------- jugador de campo
func _ball_offset() -> Vector3:
	return ball.global_position - global_position


func can_reach_ball() -> bool:
	if ball.state != Ball.State.FREE or _action_cd > 0.0 or _stun > 0.0:
		return false
	if ball.burn_active:
		return false  # una pelota quemada no se juega: se esquiva
	var o := _ball_offset()
	var h := o.y
	return Vector2(o.x, o.z).length() <= REACH and h <= 2.35


func _field_logic() -> void:
	if _buffer_t > 0.0 and can_reach_ball():
		_kick(_buffer, _pending_cmd if _pending_cmd else last_command)
		_buffer_t = 0.0
		return
	_body_contact()


## La pelota le pega en el cuerpo sin que haya apretado nada.
func _body_contact() -> void:
	if ball.state != Ball.State.FREE or ball.burn_active or _body_cd > 0.0:
		return
	if ball.last_toucher == self and ball.since_kick < 0.35:
		return  # la pelota recién sale de su pie
	var o := _ball_offset()
	var flat := Vector3(o.x, 0, o.z)
	if o.y > 1.85 or flat.length() > BODY_RADIUS + Ball.RADIUS:
		return
	var rel := ball.linear_velocity - Vector3(velocity.x, 0, velocity.z)
	var n := flat.normalized() if flat.length() > 0.01 else -facing
	if rel.dot(n) >= -0.5 and rel.length() > 0.5:
		return  # se está alejando
	var out := rel - n * rel.dot(n) * 1.35  # rebota con poca fuerza (el cuerpo amortigua)
	out = out * 0.45 + Vector3(velocity.x, 0, velocity.z) * 0.6
	_body_cd = 0.4
	ball.deflect(self, out, true)


# ---------------------------------------------------------------- patadas
func _goal_center() -> Vector3:
	return match_ref.goal.center()


func _kick(button: String, cmd: PlayerCommand) -> void:
	var bp := ball.global_position
	var h := bp.y
	var airborne := not ball.is_on_ground() and h > 0.3
	var to_goal := (_goal_center() - global_position)
	to_goal.y = 0
	var facing_goal := facing.dot(to_goal.normalized())
	var kt := Ball.KickType.NONE
	if h >= 1.15:
		if button == "shoot" and facing_goal < -0.25 and h <= 2.25:
			kt = Ball.KickType.BICYCLE
		elif button == "shoot":
			kt = Ball.KickType.HEADER
		else:
			kt = Ball.KickType.HEADER_PASS
	elif h >= 0.42 and airborne:
		kt = Ball.KickType.VOLLEY if button == "shoot" else Ball.KickType.VOLLEY_PASS
	else:
		match button:
			"shoot":
				kt = Ball.KickType.GROUND_SHOT
			"lob":
				kt = Ball.KickType.LOB
			"skill":
				kt = Ball.KickType.BACKHEEL
			_:
				kt = Ball.KickType.GROUND_PASS
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	match kt:
		Ball.KickType.GROUND_SHOT, Ball.KickType.VOLLEY, Ball.KickType.HEADER, Ball.KickType.BICYCLE:
			var r := _shot_velocity(kt, cmd)
			vel = r[0]
			spin = r[1]
		Ball.KickType.LOB:
			var mate := _pick_teammate(cmd, true)
			if mate == null and to_goal.length() < 12.0:
				vel = _lob_to(_goal_center() + Vector3(0, 0.6, _rng.randf_range(-0.8, 0.8)), 1.0, 0.0)
				kt = Ball.KickType.GROUND_SHOT  # vaselina al arco: cuenta como gol normal
			else:
				vel = _cross_to(mate, cmd)
		Ball.KickType.VOLLEY_PASS, Ball.KickType.HEADER_PASS:
			var m2 := _pick_teammate(cmd, true)
			vel = _cross_to(m2, cmd, 0.85, 1.25)
		Ball.KickType.BACKHEEL:
			var m3 := _pick_teammate(cmd, false, true)
			vel = _ground_pass_to(m3, -facing, 9.0)
		_:
			var m4 := _pick_teammate(cmd, false)
			vel = _ground_pass_to(m4, cmd.move if cmd.move.length() > 0.2 else facing, 0.0)
	ball.kick(self, vel, spin, kt)
	_action_cd = 0.3
	match kt:
		Ball.KickType.GROUND_SHOT:
			visual.play_action("shoot", 8)
		Ball.KickType.VOLLEY:
			visual.play_action("volley", 7)
		Ball.KickType.HEADER, Ball.KickType.HEADER_PASS:
			visual.play_action("header", 7)
		Ball.KickType.BICYCLE:
			visual.play_action("bicycle", 12)
			_stun = 1.1
			_action_cd = 1.2
		Ball.KickType.BACKHEEL:
			visual.play_action("skill", 4)
		Ball.KickType.VOLLEY_PASS, Ball.KickType.LOB:
			visual.play_action("volley", 7, 0.35)
		_:
			visual.play_action("pass", 5)


## Devuelve [velocidad, giro] de un remate al arco.
func _shot_velocity(kt: Ball.KickType, cmd: PlayerCommand) -> Array:
	var g: Node = match_ref.goal
	var acc := data.accuracy if data else 0.7
	var power := data.shot_power if data else 1.0
	var target: Vector3
	if cmd.aim_target != Vector3.INF:
		target = cmd.aim_target
	else:
		# el humano apunta con el stick: arriba/abajo de la pantalla = palo izquierdo/derecho
		var lateral := clampf(cmd.move.z, -1.0, 1.0)
		if absf(lateral) < 0.2:
			lateral = _rng.randf_range(-0.7, 0.7)
		target = g.center() + Vector3(0, 0, lateral * (g.half_width - 0.3))
		target.y = _rng.randf_range(0.25, 1.4)
	var spread := (1.0 - acc) * 0.9
	if not is_human and match_ref.ai_settings:
		spread += match_ref.ai_settings.extra_spread
	var speed := 21.0
	match kt:
		Ball.KickType.VOLLEY:
			spread += 0.85  # la volea es potente pero difícil de colocar
			speed = 23.0
		Ball.KickType.HEADER:
			spread += 0.25
			speed = 13.5
		Ball.KickType.BICYCLE:
			spread += 0.5
			speed = 20.0
	target.z += _rng.randf_range(-spread, spread)
	target.y = clampf(target.y + _rng.randf_range(-spread, spread) * 0.6, 0.15, 2.6)
	var from := ball.global_position
	var d := target - from
	var flat := Vector3(d.x, 0, d.z)
	var t := flat.length() / (speed * power)
	var v := flat.normalized() * speed * power
	v.y = (d.y + 0.5 * GRAVITY * t * t) / maxf(t, 0.05)
	var curve := Vector3(0, -signf(d.z) * _rng.randf_range(2.0, 7.0), 0)
	return [v, curve]


## Elige a quién pasarle: el compañero que mejor calza con la dirección del stick.
func _pick_teammate(cmd: PlayerCommand, prefer_forward: bool, behind := false) -> Player:
	if cmd.target_player is Player and cmd.target_player != self:
		return cmd.target_player
	var dir := cmd.move if cmd.move.length() > 0.2 else facing
	if behind:
		dir = -facing
	dir.y = 0
	dir = dir.normalized()
	var best: Player = null
	var best_score := -INF
	for m in match_ref.field_players():
		if m == self:
			continue
		var to: Vector3 = m.global_position - global_position
		to.y = 0
		var dist := to.length()
		if dist < 1.5:
			continue
		var align := dir.dot(to / dist)
		if align < 0.2:
			continue
		var s := align * 2.0 - dist / 14.0
		if prefer_forward:
			s += 0.6 / maxf(m.global_position.distance_to(_goal_center()), 2.0) * 4.0
		if m.calling_time < 1.5:
			s += 0.8  # pidió la pelota
		if s > best_score:
			best_score = s
			best = m
	return best


func _ground_pass_to(mate: Player, fallback_dir: Vector3, fixed_speed: float) -> Vector3:
	var target: Vector3
	if mate:
		target = mate.global_position + mate.velocity * 0.45
	else:
		var d := fallback_dir
		d.y = 0
		target = global_position + d.normalized() * 8.0
	var d2 := target - ball.global_position
	d2.y = 0
	var speed := fixed_speed if fixed_speed > 0.0 else clampf(d2.length() * 1.25 + 5.0, 8.0, 16.0)
	var v := d2.normalized() * speed
	v.y = 0.8
	return v


## Centro elevado: llega a la altura de la cabeza (o de la volea) del compañero.
func _cross_to(mate: Player, cmd: PlayerCommand, t_scale := 1.0, arrive_h := -1.0) -> Vector3:
	var target: Vector3
	if mate:
		target = mate.global_position + mate.velocity * 0.6
	else:
		var d := cmd.move if cmd.move.length() > 0.2 else facing
		d.y = 0
		target = global_position + d.normalized() * 9.0
	if arrive_h < 0.0:
		arrive_h = 1.8 if _rng.randf() < 0.55 else 0.85  # cabezazo o volea
	target.y = arrive_h
	var dist := Vector2(target.x - ball.global_position.x, target.z - ball.global_position.z).length()
	var t := clampf(dist / 10.0, 0.7, 1.35) * t_scale
	return _lob_to(target, t, 0.0)


func _lob_to(target: Vector3, t: float, _unused: float) -> Vector3:
	var d := target - ball.global_position
	var v := Vector3(d.x / t, 0, d.z / t)
	v.y = (d.y + 0.5 * GRAVITY * t * t) / t
	return v


# ---------------------------------------------------------------- arquero
func _keeper_logic(cmd: PlayerCommand, delta: float) -> void:
	if holding_ball:
		hold_time += delta
		if is_human:
			_human_keeper_aim(cmd, delta)
		elif cmd.pass_pressed or cmd.shoot_pressed or cmd.lob_pressed:
			_keeper_release(cmd)
		return
	_hide_aim()
	_catch_t = maxf(_catch_t - delta, 0.0)
	if cmd.skill_pressed and _dive_t <= 0.0 and _stun <= 0.0:
		var side := cmd.move
		side.x = 0
		if side.length() > 0.2:
			_start_dive(side.normalized())
	# arquero humano: J / ✕ = "atajar" (manos arriba un momento). Hay que apretarlo a tiempo.
	if is_human and cmd.pass_pressed and _catch_t <= 0.0 and _dive_t <= 0.0 and _stun <= 0.0:
		_catch_t = CATCH_WINDOW
		visual.play_action("keeper_catch", 0, 0.45)
	if ball.state != Ball.State.FREE or _stun > 0.0 and _dive_t <= 0.0:
		return
	if ball.last_toucher == self and ball.since_kick < 0.5:
		return
	var o := _ball_offset()
	var flat := Vector2(o.x, o.z).length()
	var reach := 1.7 if _dive_t > 0.0 else 0.85
	var max_h := 2.0 if _dive_t > 0.0 else 2.3
	var speed := ball.linear_velocity.length()
	# caño: pelota baja y rápida que pasa justo entre los pies del arquero parado
	if _dive_t <= 0.0 and o.y < 0.3 and flat < 0.16 and speed > 8.0 and _rolled_kick_id != ball.kick_id:
		_rolled_kick_id = ball.kick_id
		if _rng.randf() < 0.4:
			ball.nutmeg_flag = true
			return
	if flat > reach or o.y > max_h:
		return
	if speed < 4.5:
		_catch()  # pelota lenta: la recoge (como en FIFA, sola)
		return
	if _rolled_kick_id == ball.kick_id and not ball.nutmeg_flag:
		return  # ya decidió con esta pelota (y no la atajó)
	if ball.nutmeg_flag:
		return
	_rolled_kick_id = ball.kick_id
	var skill := data.keeping if data else 0.6
	var p := 0.55 + skill * 0.45
	if not is_human and match_ref.ai_settings:
		p += match_ref.ai_settings.keeper_bonus
	p -= clampf((speed - 14.0) * 0.02, 0.0, 0.35)
	p -= clampf(flat / reach, 0.0, 1.0) * 0.3
	if o.y > 1.9:
		p -= 0.15
	if is_human:
		# Fase 5: el humano no ataja solo. Cuenta qué tan a tiempo apretó (atajar) o se tiró (estirada).
		# Distancia justa: no lo lejos que está la pelota al entrar al alcance (siempre ~0,8 m), sino a qué
		# distancia de él pasa su recorrido (al cuerpo = fácil; al borde de lo que alcanza = difícil).
		p = 0.55 + skill * 0.45
		p -= clampf((speed - 14.0) * 0.02, 0.0, 0.35)
		var vflat := Vector2(ball.linear_velocity.x, ball.linear_velocity.z)
		var off := Vector2(o.x, o.z)
		var miss := absf(off.cross(vflat.normalized())) if vflat.length() > 0.1 else off.length()
		p -= clampf(miss / reach, 0.0, 1.0) * 0.3
		if o.y > 1.9:
			p -= 0.15
		var q := _timing_quality(speed, o.y)
		if q <= 0.0:
			_body_block()  # no hizo nada (o muy a destiempo): le rebota en el cuerpo
			return
		p *= q
		var roll_h := _rng.randf()
		if roll_h < p:
			_catch()
		else:
			_parry()  # llegó, pero no la pudo agarrar
		return
	if not ball.bounced:
		# IA: la pelota en el aire (sin bote) es la que manda al que tiró al arco: cuesta más según la dificultad
		p *= AI_AIR_CATCH[clampi(GameManager.difficulty_level, 0, 2)]
	var roll := _rng.randf()
	if roll < p:
		_catch()
	elif roll < p + (1.0 - p) * 0.55:
		_parry()
	# si no: se le pasó


## 0 = no hizo nada a tiempo; 1 = perfecto. Atajar (J/✕): lo mejor es apretar ~0,1 s antes de que llegue.
## Estirada (I + dirección): lo mejor es que la pelota llegue en la mitad del vuelo.
## Pelotas rápidas o altas exigen más precisión (la ventana buena se achica).
func _timing_quality(speed: float, height: float) -> float:
	# se mide en tiempo de juego (con cámara lenta o a velocidad rápida sigue siendo justo)
	var strict := 1.0 + clampf((speed - 12.0) * 0.04, 0.0, 0.6) + (0.3 if height > 1.7 else 0.0)
	var best := 0.0
	if _catch_t > 0.0:
		var dt := CATCH_WINDOW - _catch_t  # cuánto hace que apretó
		best = maxf(best, 1.0 - absf(dt - 0.08) / 0.2 * strict)
	if _dive_t > 0.0:
		var dd := 0.5 - _dive_t  # cuánto lleva volando
		best = maxf(best, 1.0 - absf(dd - 0.22) / 0.3 * strict)
	return clampf(best, 0.0, 1.0)


## La pelota le pega en el cuerpo al arquero (no la agarra): rebota hacia adelante, más suave.
func _body_block() -> void:
	var v := ball.linear_velocity
	var out := Vector3(-v.x * 0.35, absf(v.y) * 0.25 + 1.2, -v.z * 0.35 + _rng.randf_range(-2, 2))
	ball.deflect(self, out, false)


func _start_dive(dir: Vector3) -> void:
	_dive_dir = dir
	_dive_t = 0.5
	var right := facing.cross(Vector3.UP)
	visual.play_action("keeper_dive_r" if dir.dot(right) > 0 else "keeper_dive_l", 2, 0.9)


func _catch() -> void:
	holding_ball = true
	hold_time = 0.0
	ball.hold(self)
	if _dive_t <= 0.0:
		visual.play_action("keeper_catch", 2, 0.25)


func _parry() -> void:
	var v := ball.linear_velocity
	var out := Vector3(-absf(v.x) * 0.35 - 2.0, absf(v.y) * 0.3 + 2.5, v.z * 0.4 + _rng.randf_range(-4, 4))
	ball.deflect(self, out, false)


func _keeper_release(cmd: PlayerCommand) -> void:
	var mate: Player = cmd.target_player as Player
	if mate == null:
		mate = _pick_teammate(cmd, false)
	if mate == null:
		var list: Array = match_ref.field_players()
		if list.size() > 0:
			mate = list[_rng.randi() % list.size()]
	holding_ball = false
	var burn: bool = cmd.shoot_pressed and match_ref.can_burn() and mate != null
	var vel: Vector3
	var kt := Ball.KickType.THROW
	if burn:
		# QUEMAR: lanzamiento fuerte con la mano, directo al cuerpo
		var err: float = match_ref.ai_settings.burn_error if match_ref.ai_settings else 0.6
		var lead := _rng.randf_range(0.0, 0.45)  # no siempre adivina hacia dónde corre
		var target := mate.global_position + mate.velocity * lead + Vector3.UP * 1.1
		target += Vector3(_rng.randf_range(-err, err), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-err, err))
		var d := target - get_hold_point()
		var t := d.length() / 19.0
		vel = d / t
		vel.y += 0.5 * GRAVITY * t
		kt = Ball.KickType.BURN_THROW
	elif mate:
		var target2 := mate.global_position + mate.velocity * 0.5
		target2.y = 0.4
		var d2 := target2 - get_hold_point()
		var t2 := clampf(Vector2(d2.x, d2.z).length() / 11.0, 0.45, 1.2)
		vel = Vector3(d2.x / t2, 0, d2.z / t2)
		vel.y = (d2.y + 0.5 * GRAVITY * t2 * t2) / t2
	else:
		vel = Vector3(-8, 3, 0)
	ball.kick(self, vel, Vector3.ZERO, kt, false)
	visual.play_action("throw", 6)
	_action_cd = 0.5


## Arquero moviéndose despacio sin la pelota (acomodándose en el arco). Solo elige la animación:
##  - de lado  → "keeper_side" (paso lateral). El clip va hacia SU izquierda; hacia la derecha se reproduce al revés.
##  - adelante / atrás → trote (hacia atrás, al revés).
## Antes se deslizaba con la pose de "listo" y los pies quietos.
func _keeper_shuffle() -> void:
	var v := Vector3(velocity.x, 0, velocity.z)
	var fwd := Vector3(facing.x, 0, facing.z).normalized()
	var right := fwd.cross(Vector3.UP)
	var side := v.dot(right)
	var ahead := v.dot(fwd)
	if absf(side) >= absf(ahead) and visual.has_anim("keeper_side"):
		var k := clampf(absf(side) / 2.6, 0.5, 1.3)  # 2,6 m/s = paso natural del clip
		visual.play_loop("keeper_side", -k if side > 0.0 else k)
	else:
		visual.play_loop("jog", signf(ahead) * maxf(absf(ahead) / 3.0, 0.6))


## ARQUERO HUMANO con la pelota en las manos:
##  - se apunta en cualquier dirección (flecha en el suelo): stick directo; teclado = la flecha gira hacia la
##    tecla y se detiene al soltarla; mouse = hacia donde está el puntero (o hacia donde mira la cámara cercana),
##  - si la flecha pasa cerca de un jugador, lo marca con un anillo (ayuda suave, SIN adelantarse),
##  - J = saque al compañero apuntado,
##  - K MANTENIDO carga la fuerza y al SOLTAR lanza (más fuerza = más rápido pero menos preciso).
##    Desde 15 puntos ese lanzamiento QUEMA.
func _human_keeper_aim(cmd: PlayerCommand, delta: float) -> void:
	var d := cmd.move
	d.y = 0
	if _aim_dir == Vector3.ZERO:
		_aim_dir = Vector3(-1, 0, 0)
	if cmd.aim != Vector3.ZERO:
		# mouse (o hacia donde mira la cámara cercana): dirección exacta
		_aim_dir = Vector3(cmd.aim.x, 0, cmd.aim.z).normalized()
	elif d.length() > 0.25:
		if cmd.move_digital:
			# teclado: la flecha GIRA hacia la tecla (no salta). Suelta la tecla en el ángulo que quieras.
			var ang := _aim_dir.signed_angle_to(d.normalized(), Vector3.UP)
			_aim_dir = _aim_dir.rotated(Vector3.UP, clampf(ang, -KEY_AIM_TURN * delta, KEY_AIM_TURN * delta)).normalized()
		else:
			_aim_dir = d.normalized()  # stick: apunta directo, en cualquier ángulo
	facing = _aim_dir
	_aim_lock = _soft_lock(_aim_dir)
	if cmd.pass_pressed and _charge < 0.0:
		var c := PlayerCommand.new()
		c.pass_pressed = true
		c.move = _aim_dir
		c.target_player = _aim_lock
		_hide_aim()
		_keeper_release(c)
		return
	if cmd.shoot_held:
		_charge = 0.0 if _charge < 0.0 else minf(_charge + delta / 0.9, 1.0)
	elif _charge >= 0.0:
		_human_throw(_charge)
		_charge = -1.0
		_hide_aim()
		return
	_show_aim()


func _soft_lock(dir: Vector3) -> Player:
	var best: Player = null
	var best_ang := deg_to_rad(13.0)
	for m in match_ref.field_players():
		var to: Vector3 = m.global_position - global_position
		to.y = 0
		if to.length() > 14.0 or to.length() < 1.0:
			continue
		var ang := dir.angle_to(to.normalized())
		if ang < best_ang:
			best_ang = ang
			best = m
	return best


func _human_throw(charge: float) -> void:
	var origin := get_hold_point()
	var speed := lerpf(12.0, 24.0, charge)
	var target: Vector3
	if _aim_lock:
		target = _aim_lock.global_position + Vector3.UP * 1.1  # donde ESTÁ, no donde va a estar
	else:
		target = global_position + _aim_dir * 9.0 + Vector3.UP * 1.0
	var spread := 0.12 + charge * 0.4
	target += Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(-0.15, 0.15), _rng.randf_range(-spread, spread))
	var dd := target - origin
	var t := dd.length() / speed
	var vel := dd / t
	vel.y += 0.5 * GRAVITY * t
	holding_ball = false
	var kt := Ball.KickType.BURN_THROW if match_ref.can_burn() else Ball.KickType.THROW
	ball.kick(self, vel, Vector3.ZERO, kt, false)
	visual.play_action("throw", 6)
	_action_cd = 0.5


func _show_aim() -> void:
	if not SHOW_KEEPER_AIM:
		return
	var c := maxf(_charge, 0.0)
	var length := 1.6 + c * 4.0
	var base := global_position + Vector3(0, 0.05, 0)
	_aim_arrow.global_transform = Transform3D(Basis.looking_at(_aim_dir, Vector3.UP), base + _aim_dir * (0.5 + length / 2))
	_aim_arrow.scale = Vector3(1, 1, length)
	var burn: bool = match_ref.can_burn()
	_aim_mat.albedo_color = Color(1, 0.85 - c * 0.6, 0.1, 0.85) if burn else Color(0.3, 0.8, 1.0, 0.8)
	_aim_arrow.visible = true
	_aim_ring.visible = _aim_lock != null
	if _aim_lock:
		_aim_ring.global_position = _aim_lock.global_position + Vector3(0, 0.06, 0)


func _hide_aim() -> void:
	if _aim_arrow:
		_aim_arrow.visible = false
		_aim_ring.visible = false


## Cancha "Calle": lo pasó a llevar un auto (scripts/gameplay/traffic.gd). Sale disparado hacia el lado,
## cae y se queda en el suelo un rato. No cambia el puntaje. Si es el arquero con la pelota, no la suelta.
func run_over(push: Vector3) -> void:
	_stun = Traffic.STUN
	_fling_t = 0.7
	_dive_t = 0.0
	_catch_t = 0.0
	_buffer_t = 0.0
	_charge = -1.0
	velocity = Vector3(push.x, 3.4, push.z)
	var right := Vector3(-facing.z, 0, facing.x)  # derecha del jugador
	var anim_name := "keeper_dive_r" if push.dot(right) > 0.0 else "keeper_dive_l"
	visual.play_action(anim_name, 6, Traffic.STUN)
	if _aim_arrow:
		_aim_arrow.visible = false
		_aim_ring.visible = false


## Recibe un golpe (quemado) o termina una jugada en el suelo.
func stagger(seconds: float) -> void:
	_stun = seconds
	visual.play_action("hit", 1)


func celebrate(win: bool) -> void:
	visual._lock = 0.0
	visual.play_loop("celebrate" if win else "lament")
	visual._lock = 999.0
