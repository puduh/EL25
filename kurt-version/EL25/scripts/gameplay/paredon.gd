class_name Paredon
extends Node3D
## FASE 4 — El paredón (castigo del que perdió). Pasa DESPUÉS del partido: no cambia ninguna regla del 25.
## Decidido por Kurt:
##  - el que perdió se para DE ESPALDAS, mirando el grafiti EL25 del muro del fondo. No ataja ni se tira
##    (v0.11.1), pero SÍ puede moverse de lado a lado pegado al muro para esquivar (v0.15.2, pedido de Kurt:
##    A/D o el stick; la IA también se mueve). Si le pegan: se queja del dolor un rato y después se repone;
##  - si perdiste tú, la cámara queda detrás de ti mirando al muro: no ves venir los tiros, solo el aviso;
##  - cada uno de los que se salvaron le tira UN pelotazo, por turno, desde unos 7 m;
##  - si perdió otro, en tu turno apuntas (mouse, A/D o stick) y cargas con K (como la quemada);
##    los demás tiran solos.
## Al final avisa cuántos pelotazos le dieron (señal finished) y aparece la pantalla de Revancha / Menú.

signal finished(hits: int, shots: int)

const WALL_Z := -7.6                       # cara del muro del fondo (tools/court/build_court_v2.py)
const LOSER_Z := -7.05                     # el perdedor, pegado al muro
const CENTER_X := 4.3                      # centro del grafiti EL25 (x de 1,2 a 7,4)
const X_MIN := 1.9                         # hasta dónde puedes apuntar (dentro del grafiti)
const X_MAX := 6.7
const MARK := Vector3(4.3, 0.11, -0.1)     # dónde se pone la pelota: ~7 m del muro
## Fila de los que tiran: al costado de la marca, para no tapar la cámara.
const QUEUE := [Vector3(2.6, 0, 0.3), Vector3(1.7, 0, 0.6), Vector3(0.8, 0, 0.2), Vector3(-0.1, 0, 0.5),
		Vector3(-1.0, 0, 0.2)]
const BODY_RADIUS := 0.42                  # cuerpo (0,3) + pelota (0,11), un poco generoso

var mm: Node
var ball: Ball
var loser: Player
var shooters: Array[Player] = []
var hits := 0
var shots := 0

var _rng := RandomNumberGenerator.new()
var _cam: Camera3D
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _aiming := false
var _aim_x := CENTER_X
var _charge := -1.0
var _fire := false
var _last_mouse := Vector2.INF
var _shot_live := false
var _shot_t := 0.0
var _shot_kicker: Player
var _aim_slot := 0  # de quién es el turno (J1 = 0...)
var _aim_mouse := true
var _shake := 0.0  # sacudón de cámara cuando te pegan
## v0.15.2: el que perdió se mueve de lado (pegado al muro) y, si le pegan, se queja y se repone.
const DODGE_SPEED := 2.6                   # m/s de lado (paso del clip "keeper_side")
const PAIN_TIME := 1.6                     # segundos quejándose después del pelotazo (no se mueve)
## IA: cada cuánto cambia de lugar y qué tan rápido (Fácil / Normal / Difícil)
const AI_DODGE_SPEED := [1.2, 1.8, 2.4]
var _pain := 0.0
var _ai_target_x := CENTER_X
var _ai_retarget := 0.0
var _dodge_anim := ""


func start(match_ref: Node, lost: Player) -> void:
	mm = match_ref
	ball = mm.ball
	loser = lost
	_rng.randomize()
	# todos dejan de "jugar": desde ahora los mueve el paredón
	for p in mm.all_players():
		p.set_physics_process(false)
		p.velocity = Vector3.ZERO
		p.holding_ball = false
		if p.has_method("_hide_aim"):
			p.call("_hide_aim")
		p.visual._lock = 0.0
		if p.tag:
			p.tag.visible = false  # los nombres flotando tapan la vista en esta cámara
		if p != loser:
			shooters.append(p)
	# tu turno va segundo: alcanzas a ver un tiro antes del tuyo
	for i in shooters.size():
		if shooters[i].is_human and shooters.size() > 1:
			var h: Player = shooters[i]
			shooters.remove_at(i)
			shooters.insert(1, h)
			break
	ball.place(MARK)
	loser.global_position = Vector3(CENTER_X, 0, LOSER_Z)
	_face(loser, Vector3(0, 0, -1))  # de espaldas: mirando el muro
	loser.visual.play_loop("idle")
	for i in shooters.size():
		shooters[i].global_position = QUEUE[i % QUEUE.size()]
		_face(shooters[i], Vector3(-0.3, 0, -1).normalized())
		shooters[i].visual.play_loop("idle")
	_build_camera()
	_build_marker()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var solo := loser.is_human and GameManager.human_count() <= 1
	var who := "¡TÚ!" if solo else loser.display_name
	mm.announce.emit("¡AL PAREDÓN, %s!" % who, &"burn")
	if loser.is_human:
		_hint("Al paredón: de espaldas. Muévete de lado (A/D o stick) para que no te lleguen")
	_run()


func _log(t: String) -> void:
	if GameManager.is_test_run() or GameManager.options.has("vfx_mode"):
		print("PAREDON ", t)


func _face(p: Player, dir: Vector3) -> void:
	p.facing = dir
	p.rotation.y = atan2(-dir.x, -dir.z)


func _hint(t: String) -> void:
	GameManager.notice.emit(t)


# ---------------------------------------------------------------- los turnos
func _run() -> void:
	await _wait(2.0)
	for s in shooters:
		if not is_instance_valid(s):
			continue
		await _walk(s, Vector3(MARK.x + 0.15, 0, MARK.z + 0.75))
		_face(s, (Vector3(_aim_x, 0, LOSER_Z) - s.global_position).normalized())
		s.visual.play_loop("idle")
		ball.place(MARK)
		await _wait(0.3)
		if loser.is_human:
			mm.announce.emit("¡Ahí va %s!" % s.display_name, &"info")  # no lo ves venir: solo el aviso
		if s.is_human:
			await _human_turn(s)
		else:
			await _ai_turn(s)
		while _shot_live:
			await get_tree().physics_frame
		await _wait(1.1)
		_walk_back(s)
	await _wait(1.0)
	_log("FIN %d de %d · se movió hasta x=%.2f" % [hits, shots, loser.global_position.x])
	finished.emit(hits, shots)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout


## Camina (trote) hasta un punto. Sin física: es una escena armada.
func _walk(p: Player, to: Vector3) -> void:
	p.visual.play_loop("jog", 1.0)
	while is_instance_valid(p):
		var d := to - p.global_position
		d.y = 0
		if d.length() < 0.06:
			break
		if get_tree().paused:
			await get_tree().process_frame
			continue
		var dt := get_process_delta_time()
		_face(p, d.normalized())
		p.global_position += d.normalized() * minf(3.2 * dt, d.length())
		await get_tree().process_frame
	if is_instance_valid(p):
		p.visual.play_loop("idle")


func _walk_back(p: Player) -> void:
	var i := shooters.find(p)
	await _walk(p, QUEUE[i % QUEUE.size()])
	if is_instance_valid(p):
		_face(p, (Vector3(CENTER_X, 0, LOSER_Z) - p.global_position).normalized())


func _ai_turn(s: Player) -> void:
	await _wait(_rng.randf_range(0.5, 0.9))  # mira, apunta... suspenso
	var acc: float = s.data.accuracy if s.data else 0.7
	var x := loser.global_position.x + _rng.randf_range(-1.0, 1.0) * (1.15 - acc) * 1.1
	await _kick(s, x, _rng.randf_range(0.45, 0.95))


func _human_turn(s: Player) -> void:
	_aiming = true
	_aim_x = loser.global_position.x
	_charge = -1.0
	_fire = false
	_marker.visible = true
	_aim_slot = maxi(s.human_slot, 0)
	_aim_mouse = InputManager.slot_uses_mouse(_aim_slot)
	_marker_mat.albedo_color = GameManager.slot_color(_aim_slot)
	var who := "Tu turno" if GameManager.human_count() <= 1 else "Turno de %s" % s.display_name
	_hint(who + ": apunta (mouse, A/D o stick) · mantén K / ○ y suelta para tirar")
	while not _fire:
		await get_tree().process_frame
	_aiming = false
	_marker.visible = false
	await _kick(s, _aim_x, _charge)


## El tiro: más fuerza = más rápido pero menos preciso (igual que la quemada del arquero).
func _kick(s: Player, x: float, charge: float) -> void:
	s.visual.play_action("shoot", 0, 0.7)
	await _wait(0.22)  # el pie llega a la pelota
	var acc: float = s.data.accuracy if s.data else 0.7
	var power: float = s.data.shot_power if s.data else 1.0
	var speed := lerpf(15.0, 24.0, charge) * power
	var spread := (0.15 + charge * 0.45) * (1.25 - acc)
	var target := Vector3(x + _rng.randf_range(-spread, spread), 1.0 + _rng.randf_range(-0.25, 0.35), LOSER_Z)
	var d := target - ball.global_position
	var t := d.length() / speed
	var vel := d / t
	vel.y += 0.5 * Player.GRAVITY * t
	ball.kick(s, vel, Vector3.ZERO, Ball.KickType.GROUND_SHOT, false)
	shots += 1
	_shot_kicker = s
	_shot_live = true
	_shot_t = 0.0


# ---------------------------------------------------------------- cada cuadro
func _process(delta: float) -> void:
	if loser == null:
		return
	if _shake > 0.0 and _cam:
		_shake = maxf(_shake - delta, 0.0)
		_cam.h_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.25
		_cam.v_offset = _rng.randf_range(-1.0, 1.0) * _shake * 0.25
	if _aiming:
		_update_aim(delta)
	_update_loser(delta)


## El que perdió: se queja si le pegaron; si no, puede moverse de lado pegado al muro (siempre mirando el muro).
func _update_loser(delta: float) -> void:
	if get_tree().paused:
		return
	if _pain > 0.0:
		_pain -= delta
		if _pain <= 0.0:
			_log("se repuso (%s)" % loser.visual.current_anim())
			_dodge_anim = ""
			loser.visual._lock = 0.0
			loser.visual.play_loop("idle")
		return
	if loser.visual.is_locked():
		return  # terminando la animación del golpe
	var mx := 0.0
	var speed := DODGE_SPEED
	if loser.is_human:
		mx = clampf(InputManager.get_move(maxi(loser.human_slot, 0)).x, -1.0, 1.0)
	else:
		speed = AI_DODGE_SPEED[clampi(GameManager.difficulty_level, 0, 2)]
		_ai_retarget -= delta
		if _ai_retarget <= 0.0:
			_ai_retarget = _rng.randf_range(0.6, 1.6)
			_ai_target_x = _rng.randf_range(X_MIN, X_MAX)
		var dx := _ai_target_x - loser.global_position.x
		mx = clampf(dx * 2.0, -1.0, 1.0) if absf(dx) > 0.08 else 0.0
	var x := clampf(loser.global_position.x + mx * speed * delta, X_MIN - 0.8, X_MAX + 0.8)
	loser.global_position.x = x
	_face(loser, Vector3(0, 0, -1))
	var anim := "idle"
	var k := 1.0
	if absf(mx) > 0.15:
		anim = "keeper_side" if loser.visual.has_anim("keeper_side") else "jog"
		k = clampf(absf(mx) * speed / 2.6, 0.5, 1.3) * (-1.0 if mx > 0.0 else 1.0)  # +X = a su derecha
	if anim != _dodge_anim or anim != "idle":
		loser.visual.play_loop(anim, k)
		_dodge_anim = anim


func _physics_process(delta: float) -> void:
	if not _shot_live:
		return
	_shot_t += delta
	var b := ball.global_position
	if _hits_body(b):
		_shot_live = false
		hits += 1
		loser.visual.play_action("hit", 1)
		_pain_after_hit()
		if loser.is_human:
			_shake = 0.35
		# rebota en el cuerpo
		var v := ball.linear_velocity
		ball.linear_velocity = Vector3(v.x * 0.25, 2.4, -v.z * 0.22)
		var who := "¡TE DIERON!" if loser.is_human and GameManager.human_count() <= 1 else "¡LE DIERON!"
		mm.announce.emit("%s  %d de %d" % [who, hits, shots], &"goal")
		_log("le dio %s" % _shot_kicker.display_name)
	elif b.z < LOSER_Z - 0.25 or _shot_t > 2.2:
		_shot_live = false
		mm.announce.emit("¡Pasó cerquita! Te salvaste" if loser.is_human and GameManager.human_count() <= 1 else "¡Se salvó!", &"info")
		_log("falló %s" % _shot_kicker.display_name)


## Después del golpe: la animación "hit" (~0,6 s) y luego se queja (se agarra, "lament") hasta reponerse.
## Antes se quedaba pegado para siempre en la última pose del golpe.
func _pain_after_hit() -> void:
	_pain = PAIN_TIME
	_dodge_anim = "pain"
	await _wait(0.55)
	if is_instance_valid(loser) and _pain > 0.0:
		loser.visual._lock = 0.0
		loser.visual.play_loop("lament" if loser.visual.has_anim("lament") else "idle", 1.3)
		loser.visual._lock = maxf(_pain, 0.1)


## ¿La pelota toca el cuerpo? Se mide contra la línea pies → ojos (sigue la animación: si se tira, el cuerpo
## queda acostado y la línea también).
func _hits_body(b: Vector3) -> bool:
	var feet := loser.global_position + Vector3(0, 0.15, 0)
	var eyes: Vector3 = loser.visual.eyes_point() if loser.visual else Vector3.INF
	if eyes == Vector3.INF:
		eyes = loser.global_position + Vector3(0, 1.6, 0)
	var seg := eyes - feet
	var k := clampf((b - feet).dot(seg) / maxf(seg.length_squared(), 0.001), 0.0, 1.0)
	return b.distance_to(feet + seg * k) < BODY_RADIUS


# ---------------------------------------------------------------- tu tiro
func _update_aim(delta: float) -> void:
	var mp := get_viewport().get_mouse_position()
	if _aim_mouse and _last_mouse != Vector2.INF and mp.distance_to(_last_mouse) > 1.5:
		var from := _cam.project_ray_origin(mp)
		var dir := _cam.project_ray_normal(mp)
		if dir.z < -0.01:
			var hit := from + dir * ((LOSER_Z - from.z) / dir.z)
			_aim_x = hit.x
	_last_mouse = mp
	_aim_x += InputManager.get_move(_aim_slot).x * 3.0 * delta
	_aim_x = clampf(_aim_x, X_MIN - 0.8, X_MAX + 0.8)
	if InputManager.pressed(_aim_slot, "shoot"):
		_charge = 0.0 if _charge < 0.0 else minf(_charge + delta / 0.9, 1.0)
	elif _charge >= 0.0:
		_fire = true
	var c := maxf(_charge, 0.0)
	_marker.global_position = Vector3(_aim_x, 1.0, LOSER_Z + 0.35)
	_marker.scale = Vector3.ONE * lerpf(1.0, 1.6, c)  # más fuerza = menos preciso: la mira se agranda
	_marker_mat.albedo_color = GameManager.slot_color(_aim_slot).lerp(Color(1, 0.2, 0.1), c * 0.7)


# ---------------------------------------------------------------- cámara y mira
func _build_camera() -> void:
	_cam = Camera3D.new()
	add_child(_cam)
	if loser.is_human:
		# perdiste: 3ª persona detrás de ti, mirando al muro. Los que tiran quedan detrás de la cámara.
		_cam.fov = 60.0
		_cam.global_position = Vector3(CENTER_X + 0.35, 1.85, LOSER_Z + 2.3)
		_cam.look_at(Vector3(CENTER_X, 1.15, WALL_Z), Vector3.UP)
	else:
		_cam.fov = 52.0
		_cam.global_position = Vector3(CENTER_X + 1.6, 2.6, 4.4)
		_cam.look_at(Vector3(CENTER_X - 0.4, 0.9, -5.0), Vector3.UP)
	_cam.make_current()


func _build_marker() -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.34  # se ve desde 7 m: un poco más grande que el cuerpo
	tm.outer_radius = 0.44
	_marker = MeshInstance3D.new()
	_marker.mesh = tm
	_marker.rotation_degrees.x = 90.0  # de frente a la cámara (el anillo queda parado)
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.no_depth_test = true
	_marker_mat.albedo_color = Color(1, 0.85, 0.1, 0.9)
	_marker.material_override = _marker_mat
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)
