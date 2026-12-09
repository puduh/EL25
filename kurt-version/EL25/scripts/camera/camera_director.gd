class_name CameraDirector
extends Node3D
## Cámara BROADCAST: ángulo fijo; solo cambia de posición y de zoom.
##
## Cada cuadro:
##  1. junta los puntos importantes con un peso (pelota 3, arquero y arco 1,5,
##     jugadores cerca de la pelota 1),
##  2. calcula el centro (promedio ponderado) + un adelanto según la velocidad de la pelota,
##  3. calcula a qué distancia caben todos en pantalla (con margen),
##  4. se mueve suave con un "resorte amortiguado".
## Tecla C: cambia de cámara en este orden:
##   3/4 (transmisión) → lateral → 3ª persona → arquero en 1ª persona → 3/4 ...
## 3ª persona: detrás de tu jugador, mirando hacia la pelota (sigue el juego sola). Con el mouse, stick derecho
##   o Q/E la corriges; al soltar, en 1,5 s vuelve a seguir la pelota. W va hacia donde mira la cámara.
## 1ª persona: solo cuando TÚ estás al arco (por los ojos del arquero); sigue la pelota con la vista y también
##   se corrige con el mouse / stick derecho / Q/E.
##   Si juegas de campo, se ve en 3ª persona y cambia sola a 1ª cuando te toca ir al arco.
## En las cámaras cercanas el mouse queda "atrapado" en la ventana (no se ve la flecha). Esc (pausa) lo suelta;
## un clic lo vuelve a atrapar.
## Los controles ya siguen a la cámara (scripts/input/human_controller.gd), no hubo que cambiarlos.

enum Mode { THREE_QUARTER, LATERAL, THIRD_PERSON, FIRST_PERSON_KEEPER }
const MODE_NAMES := ["Cámara 3/4", "Cámara lateral", "Cámara 3ª persona", "Cámara arquero 1ª persona"]

@export var mode := Mode.THREE_QUARTER
@export var match_ref: MatchManager
@export_range(20.0, 70.0) var pitch_deg := 36.0
@export_range(-60.0, 0.0) var yaw_three_quarter := -30.0
@export var fov := 42.0
@export var min_distance := 10.5
@export var max_distance := 22.0
@export var margin := 1.18
@export var near_ball_radius := 8.0
@export var position_smooth := 0.35
@export var zoom_smooth := 0.9
@export var dead_zone := 0.5
@export var court_min := Vector2(-9.5, -6.0)
@export var court_max := Vector2(10.5, 6.0)

@onready var cam: Camera3D = $Camera3D

var _focus := Vector3(4, 0, 0)
var _focus_vel := Vector3.ZERO
var _target_focus := Vector3(4, 0, 0)
var _dist := 15.0
var _dist_vel := 0.0
var _yaw := 0.0
var _yaw_vel := 0.0

## Cámaras cercanas (3ª y 1ª persona)
@export var tp_distance := 4.3        ## 3ª persona: metros detrás del jugador
@export var tp_fov := 62.0
@export var fp_fov := 78.0
@export var mouse_sens := 0.0025      ## giro por cada pixel que se mueve el mouse
@export var stick_turn := 2.6         ## giro con stick derecho o Q/E (radianes por segundo)
@export var follow_turn := 2.8        ## qué tan rápido gira sola hacia la pelota
@export var manual_hold := 1.5        ## segundos que respeta tu giro manual antes de volver a seguir la pelota
var _manual_t := 0.0
const TP_PITCH_MIN := deg_to_rad(4.0)    # 3ª persona: casi a ras de piso ...
const TP_PITCH_MAX := deg_to_rad(55.0)   # ... hasta bastante desde arriba
const FP_PITCH_MIN := deg_to_rad(-85.0)  # 1ª persona: mirar abajo (hasta verte los pies) ...
const FP_PITCH_MAX := deg_to_rad(35.0)   # ... y arriba
const FP_NEAR := 0.12                    # 1ª persona: no dibuja lo que está muy pegado a la cámara
const FP_AHEAD := 0.13                   # 1ª persona: la cámara va justo delante de la cara (sin ver pelo ni cabeza)
const FP_CHEST_CLEAR := 0.3              # al mirar hacia abajo, la cámara pasa adelante del pecho (hueso Spine2) por
                                         # esta distancia: así se ven los pies y no la polera, aunque el arquero
                                         # esté agachado hacia adelante
const WALLS_MIN := Vector2(-10.5, -7.25)  # la cámara cercana no atraviesa los muros (ver court.gd)
const WALLS_MAX := Vector2(10.5, 7.05)
const GOAL_LINE_X := 9.45             # frente al arco (línea de gol en x = 9,6; ver Goal)
const GOAL_MOUTH_Z := 1.8             # ancho del arco (1,5) + margen
var _near_active := false             # venía de una cámara cercana (si no, se ubica de golpe, sin barrido)
var _look_yaw := 0.0                  # hacia dónde mira la cámara cercana (lo controla el jugador)
var _tp_pitch := deg_to_rad(17.0)
var _fp_pitch := deg_to_rad(-6.0)
var _tp_pos := Vector3.ZERO
var _fp_rel := Vector3.ZERO           # ojos respecto de los pies (suavizado; ver _first_person)
var _fp_was := false
var _default_near := 0.05
var _tagged: Player
var _headless: Player                 # a quién le escondimos la cabeza (1ª persona)                   # a quién le escondimos su etiqueta de nombre


func _ready() -> void:
	cam.fov = fov
	cam.current = true
	_default_near = cam.near
	add_to_group(&"camera_director")
	var opt := String(GameManager.options.get("camera", ""))
	var from_opt := ["3/4", "lateral", "tercera", "primera"].find(opt)
	if from_opt >= 0:
		mode = from_opt as Mode
	elif GameManager.camera_mode >= 0:
		mode = GameManager.camera_mode as Mode
	_yaw = _target_yaw()


func _target_yaw() -> float:
	return deg_to_rad(yaw_three_quarter) if mode == Mode.THREE_QUARTER else 0.0


func mode_name() -> String:
	var n: String = MODE_NAMES[mode]
	if mode >= Mode.THIRD_PERSON and GameManager.human_count() > 1:
		return "Cámara 3/4 (3ª/1ª persona: solo con 1 jugador)"
	if mode == Mode.FIRST_PERSON_KEEPER and not _human_is_keeper():
		n += " (al ir al arco)"
	return n


func _unhandled_input(event: InputEvent) -> void:
	if _near_active:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var r: Vector2 = event.relative * GameManager.mouse_sens  # sensibilidad elegida en Opciones
			if r.length() > 0.5:
				_manual_t = manual_hold
			_look_yaw -= r.x * mouse_sens
			_tp_pitch = clampf(_tp_pitch + r.y * mouse_sens, TP_PITCH_MIN, TP_PITCH_MAX)
			_fp_pitch = clampf(_fp_pitch - r.y * mouse_sens, FP_PITCH_MIN, FP_PITCH_MAX)
		elif event is InputEventMouseButton and event.pressed and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("camera_toggle"):
		set_mode(((mode + 1) % MODE_NAMES.size()) as Mode)


## Cambia de cámara (tecla C o menú de Opciones) y lo guarda.
func set_mode(m: int) -> void:
	mode = m as Mode
	GameManager.camera_mode = mode
	GameManager.save_settings()
	var extra := ""
	if mode == Mode.FIRST_PERSON_KEEPER and not _human_is_keeper():
		extra = "  ·  se activa cuando vayas al arco"
	GameManager.notice.emit(MODE_NAMES[mode] + extra)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if match_ref == null or match_ref.ball == null:
		return
	var p := _followed()
	# con varios humanos en la misma pantalla, las cámaras cercanas no sirven (siguen a uno solo): transmisión
	if p and (mode == Mode.THIRD_PERSON or mode == Mode.FIRST_PERSON_KEEPER) and GameManager.human_count() <= 1:
		if not _near_active:
			# recién entrando: mirar hacia donde mira el jugador (o hacia la cancha si es arquero)
			_look_yaw = _yaw_of(_to_field(p) if p.role == Player.Role.KEEPER else _flat(p.facing))
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_turn_with_keys(delta)
		if mode == Mode.FIRST_PERSON_KEEPER and p.role == Player.Role.KEEPER:
			_hide_head(p)
			_first_person(p, delta)
		else:
			_hide_head(null)
			_third_person(p, delta)
		_near_active = true
		_hide_tag(p)
		return
	_hide_tag(null)
	_hide_head(null)
	_fp_was = false
	cam.near = _default_near
	if _near_active:
		# vuelve a la transmisión sin barrer toda la cancha
		_near_active = false
		cam.fov = fov
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_broadcast(delta)


## Pausa (Esc) o la ventana pierde el foco: suelta el mouse. Al volver, se atrapa de nuevo (o con un clic).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_UNPAUSED and _near_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Girar sin mouse: Q/E o stick derecho de cualquier mando.
func _turn_with_keys(delta: float) -> void:
	var x := Input.get_action_strength("camera_right") - Input.get_action_strength("camera_left")
	var y := 0.0
	for pad in Input.get_connected_joypads():
		var sx := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		var sy := Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)
		if absf(sx) > 0.2: x += sx
		if absf(sy) > 0.2: y += sy
	x = clampf(x, -1.0, 1.0)
	y = clampf(y, -1.0, 1.0)
	_manual_t = maxf(_manual_t - delta, 0.0)
	if absf(x) > 0.0 or absf(y) > 0.0:
		_manual_t = manual_hold
	_look_yaw -= x * stick_turn * delta
	_tp_pitch = clampf(_tp_pitch + y * stick_turn * 0.6 * delta, TP_PITCH_MIN, TP_PITCH_MAX)
	_fp_pitch = clampf(_fp_pitch - y * stick_turn * 0.6 * delta, FP_PITCH_MIN, FP_PITCH_MAX)


func _yaw_of(dir: Vector3) -> float:
	if dir.length() < 0.01:
		return _look_yaw
	return atan2(-dir.x, -dir.z)


## El jugador que siguen las cámaras cercanas: tu jugador. En partidas solo-IA: el arquero si la cámara es la
## del arquero; si no, el más cerca de la pelota.
func _followed() -> Player:
	if mode == Mode.FIRST_PERSON_KEEPER and GameManager.is_autoplay() and match_ref.keeper():
		return match_ref.keeper()
	var best: Player = null
	var best_d := INF
	for p in match_ref.all_players():
		if p.is_human:
			return p
		var d := p.global_position.distance_to(match_ref.ball.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _human_is_keeper() -> bool:
	if match_ref == null:
		return false
	var p := _followed()
	return p != null and p.role == Player.Role.KEEPER


## En las cámaras cercanas tu nombre ("TÚ") quedaría pegado a la cámara: se esconde. El anillo en el piso queda.
func _hide_tag(p: Player) -> void:
	if _tagged == p:
		return
	if is_instance_valid(_tagged):
		_tagged.tag.visible = true
	_tagged = p
	if p:
		p.tag.visible = false


## En 1ª persona se esconde la cabeza del arquero: si no, al mirar hacia abajo se veía desde arriba o por dentro.
func _hide_head(p: Player) -> void:
	if _headless == p:
		return
	if is_instance_valid(_headless) and _headless.visual:
		_headless.visual.set_head_hidden(false)
	_headless = p
	if p and p.visual:
		p.visual.set_head_hidden(true)


# ---------------------------------------------------------------- 3ª persona
## Hacia dónde gira sola la cámara cercana: hacia la pelota. Con la pelota en tus pies, hacia donde miras;
## con la pelota en tus manos (arquero), hacia la cancha (si siguiera tu puntería, la vista giraría sin parar).
func _auto_dir(p: Player) -> Vector3:
	var ball := match_ref.ball
	if ball.state == Ball.State.HELD and ball.holder == p:
		return _to_field(p)
	var to_ball := _flat(ball.global_position - p.global_position)
	if to_ball.length() > 2.2:
		return to_ball.normalized()
	return _flat(p.facing).normalized()


func _third_person(p: Player, delta: float) -> void:
	var snap := not _near_active or _fp_was
	_fp_was = false
	cam.near = _default_near
	if _manual_t <= 0.0:
		_look_yaw = lerp_angle(_look_yaw, _yaw_of(_auto_dir(p)), 1.0 - exp(-delta * follow_turn))
	var fwd := Vector3(-sin(_look_yaw), 0, -cos(_look_yaw))
	var pivot := p.global_position + Vector3.UP * 1.1
	var want_pos := pivot - fwd * (tp_distance * cos(_tp_pitch)) + Vector3.UP * (tp_distance * sin(_tp_pitch))
	var max_x := WALLS_MAX.x
	if absf(want_pos.z) < GOAL_MOUTH_Z:
		max_x = GOAL_LINE_X  # no se mete dentro del arco: el travesaño y la red taparían la vista
	want_pos.x = clampf(want_pos.x, WALLS_MIN.x, max_x)
	want_pos.z = clampf(want_pos.z, WALLS_MIN.y, WALLS_MAX.y)
	# si un muro o el arco no la deja alejarse, sube lo que no pudo alejarse (mira por encima en vez de pegarse)
	var lost := maxf(tp_distance * cos(_tp_pitch) - _flat(want_pos - p.global_position).length(), 0.0)
	want_pos.y += lost * 0.35
	# el giro (mouse) se aplica al instante; el suavizado solo quita tirones al seguir al jugador
	_tp_pos = want_pos if snap else _tp_pos.lerp(want_pos, 1.0 - exp(-delta * 14.0))
	# cuando la cámara quedó más cerca (muro o arco), mira un poco más adelante (no hacia el piso) y abre el lente
	# para que el jugador siga entrando abajo
	var ahead := 1.6 + clampf(lost, 0.0, 4.0) * 0.12
	cam.global_position = _tp_pos
	cam.look_at(pivot + fwd * ahead, Vector3.UP)
	var want_fov := tp_fov + minf(lost * 4.0, 15.0)
	cam.fov = want_fov if snap else lerpf(cam.fov, want_fov, 1.0 - exp(-delta * 6.0))


## Hacia el centro de la cancha (hacia donde mira el arquero al llegar al arco).
func _to_field(p: Player) -> Vector3:
	var d := _flat(Vector3(0.5, 0, 0) - p.global_position)
	return d.normalized() if d.length() > 0.5 else Vector3(-1, 0, 0)


# ---------------------------------------------------------------- 1ª persona (arquero)
func _first_person(p: Player, delta: float) -> void:
	var eye: Vector3 = p.visual.eyes_point() if p.visual else Vector3.INF
	if eye == Vector3.INF:
		eye = p.global_position + Vector3.UP * 1.62
	var rel := eye - p.global_position
	if not _fp_was:
		# recién llega al arco (o recién elegiste esta cámara): mira a la cancha
		_look_yaw = _yaw_of(_to_field(p))
		_fp_pitch = deg_to_rad(-6.0)
		_fp_rel = rel
		cam.fov = fp_fov
	_fp_was = true
	if _manual_t <= 0.0:
		# la vista sigue a la pelota (arriba/abajo también); con la pelota en tus manos, mira a la cancha
		var ball := match_ref.ball
		var want_pitch := deg_to_rad(-6.0)
		if not (ball.state == Ball.State.HELD and ball.holder == p):
			var to := ball.global_position - eye
			want_pitch = clampf(atan2(to.y, _flat(to).length()), FP_PITCH_MIN, FP_PITCH_MAX)
		var k := 1.0 - exp(-delta * follow_turn * 1.6)
		_look_yaw = lerp_angle(_look_yaw, _yaw_of(_auto_dir(p)), k)
		_fp_pitch = lerpf(_fp_pitch, want_pitch, k)
	# Se suaviza solo el movimiento de la cabeza respecto del cuerpo (respirar, estirarse), no el avance:
	# si la cámara se quedara atrás al correr, quedaría dentro de la cabeza (lo que se veía antes).
	_fp_rel = _fp_rel.lerp(rel, 1.0 - exp(-delta * 18.0))
	cam.near = FP_NEAR
	var look := Vector3(-sin(_look_yaw) * cos(_fp_pitch), sin(_fp_pitch), -cos(_look_yaw) * cos(_fp_pitch))
	var down := clampf((-_fp_pitch - deg_to_rad(15.0)) / deg_to_rad(55.0), 0.0, 1.0)  # 0 = al frente, 1 = abajo
	var flat := Vector3(-sin(_look_yaw), 0, -cos(_look_yaw))
	var ahead := FP_AHEAD
	var chest: Vector3 = p.visual.chest_point() if p.visual else Vector3.INF
	if chest != Vector3.INF and down > 0.0:
		var eye_ahead := _fp_rel.dot(flat)
		var need := (chest - p.global_position).dot(flat) + FP_CHEST_CLEAR - eye_ahead
		ahead = lerpf(FP_AHEAD, maxf(FP_AHEAD, need), down)
	cam.global_position = p.global_position + _fp_rel + flat * ahead
	cam.look_at(cam.global_position + look, Vector3.UP)
	cam.fov = lerpf(cam.fov, fp_fov, 1.0 - exp(-delta * 6.0))


# ---------------------------------------------------------------- transmisión (3/4 y lateral)
func _broadcast(delta: float) -> void:


	# --- 1. puntos importantes
	var pts: Array[Vector3] = []
	var weights: Array[float] = []
	var ball := match_ref.ball
	var bp := ball.global_position
	bp.y = 0
	_add(pts, weights, bp, 3.0)
	var g := match_ref.goal.center()
	_add(pts, weights, g, 1.5)
	if match_ref.keeper():
		_add(pts, weights, _flat(match_ref.keeper().global_position), 1.5)
	for p in match_ref.field_players():
		var fp := _flat(p.global_position)
		if fp.distance_to(bp) < near_ball_radius or p.is_human:
			_add(pts, weights, fp, 1.0)
	# --- 2. centro ponderado + adelanto
	var center := Vector3.ZERO
	var wsum := 0.0
	for i in pts.size():
		center += pts[i] * weights[i]
		wsum += weights[i]
	center /= wsum
	var lead := _flat(ball.linear_velocity) * 0.3
	center += lead.limit_length(2.5)
	center.x = clampf(center.x, court_min.x, court_max.x)
	center.z = clampf(center.z, court_min.y, court_max.y)
	if center.distance_to(_target_focus) > dead_zone:
		_target_focus = _target_focus.move_toward(center, center.distance_to(_target_focus) - dead_zone)
	# --- 3. distancia necesaria
	_yaw = _smooth_f(_yaw, _target_yaw(), "_yaw_vel", 0.6, delta)
	var pitch := deg_to_rad(pitch_deg)
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var half_w := 0.0
	var half_d := 0.0
	for p in pts:
		var o := p - _target_focus
		half_w = maxf(half_w, absf(o.dot(right)))
		half_d = maxf(half_d, absf(o.dot(fwd)))
	var vfov := deg_to_rad(cam.fov)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var tan_v := tan(vfov / 2)
	var tan_h := tan_v * aspect
	var need := maxf(half_w / tan_h, half_d * sin(pitch) / tan_v) * margin + 3.0
	need = clampf(need, min_distance, max_distance)
	# --- 4. suavizado
	_focus = _smooth_v(_focus, _target_focus, delta)
	_dist = _smooth_f(_dist, need, "_dist_vel", zoom_smooth, delta)
	var back := Vector3(sin(_yaw) * cos(pitch), sin(pitch), cos(_yaw) * cos(pitch))
	var look_at_pt := _focus + Vector3(0, 0.9, 0)
	cam.global_position = look_at_pt + back * _dist
	cam.look_at(look_at_pt, Vector3.UP)


func _add(pts: Array[Vector3], w: Array[float], p: Vector3, weight: float) -> void:
	pts.append(p)
	w.append(weight)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


## Resorte amortiguado (como SmoothDamp): llega suave, sin pasarse.
func _smooth_v(cur: Vector3, target: Vector3, delta: float) -> Vector3:
	var omega := 2.0 / position_smooth
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := cur - target
	var temp := (_focus_vel + change * omega) * delta
	_focus_vel = (_focus_vel - temp * omega) * e
	return target + (change + temp) * e


func _smooth_f(cur: float, target: float, vel_prop: String, smooth_time: float, delta: float) -> float:
	var vel: float = get(vel_prop)
	var omega := 2.0 / smooth_time
	var x := omega * delta
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := cur - target
	var temp := (vel + change * omega) * delta
	set(vel_prop, (vel - temp * omega) * e)
	return target + (change + temp) * e
