extends Node
## Prueba visual de los efectos (street_vfx.gd). Solo para revisar: no es parte del juego.
## Uso:  godot --path . tools/vfx_test/vfx_test.tscn -- --vfx_out=/tmp/vfx --vfx_mode=kick|bicycle|dust
##   kick    : tiro fuerte al arco desde cerca (estallido + estela blanca + red que se infla)
##   net     : como kick, pero la cámara mira la red de costado después del gol
##   bicycle : lo mismo pero como chilena (estallido dorado, destello, estela dorada, cámara lenta)
##   cams    : con --autoplay --camera=tercera|primera, capturas de la cámara del juego
##   paredon : termina el partido y corre el paredón (--vfx_perdedor=ia|humano)
##   side    : el arquero se acomoda de lado (paso lateral) y mira hacia abajo en 1ª persona
##   carry   : el arquero camina con la pelota; de costado y luego en 1ª persona (con --autoplay --camera=primera)
##   hold    : el arquero agarra la pelota (para ver que quede en las manos)
##   dust    : partido automático; captura cuando alguien corre rápido y cuando el arquero se estira

var out := "/tmp/vfx"
var mode := "kick"
var _match: Node
var _mm: Node
var _cam: Camera3D
var _t := 0.0
var _shots: Array = []   # tiempos (reales) en que sacar captura después de patear
var _kick_t := -1.0
var _done := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vfx_out="):
			out = a.get_slice("=", 1)
		elif a.begins_with("--vfx_mode="):
			mode = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out)
	process_priority = -100 if mode == "paredon" else 100  # paredón: las teclas simuladas antes de que se lean
	_match = load("res://scenes/main/match.tscn").instantiate()
	add_child(_match)
	_mm = _match.get_node("MatchManager")
	_mm.goal_scored.connect(func(a, v, k):
		var fx := _match.get_node("Efectos")
		print("VFX_GOL ", a, " ", v, " tipo ", k, " red=", fx._net_mi, " vertices=", (fx._net_base[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if fx._net_mi else 0))
	_cam = Camera3D.new()
	_cam.fov = 55
	add_child(_cam)


func _process(delta: float) -> void:
	if _t > 120.0:
		get_tree().quit()
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	if int(_t) != int(_t - real):
		print("VFX_T ", _t, " fps ", Engine.get_frames_per_second())
	if mode == "dust":
		_dust_mode()
		return
	if mode == "cams":
		if GameManager.options.has("vfx_arquero"):
			# fuerza la 3ª persona sobre el arquero (este nodo corre después de la cámara)
			var cd: Node = _match.get_node("CameraDirector")
			cd.call("_third_person", _mm.keeper(), delta)
			# (usar con --camera=3/4: así la cámara no mezcla su propio seguimiento; aquí se ubica exacta cada cuadro)
		# usar con --autoplay --camera=tercera|primera : capturas de la cámara del juego
		for at in [3.0, 5.0, 7.0, 9.0]:
			if _t >= at and not _done.has(at):
				_done[at] = true
				var tag := "arquero" if GameManager.options.has("vfx_arquero") else String(GameManager.options.get("camera", "x")).replace("/", "-")
				_save("cam_%s_%d" % [tag, int(at)])
		if _t > 9.5:
			get_tree().quit()
		return
	if mode == "hold":
		_hold_mode()
		return
	if mode == "paredon":
		_paredon_mode(delta)
		return
	if mode == "side":
		_side_mode()
		return
	if mode == "carry":
		_carry_mode(delta)
		return
	var ball: Ball = _mm.ball
	if _t > 1.5 and _kick_t < 0.0:
		# sacar a todos del camino
		for p in _mm.all_players():
			p.global_position = Vector3(-6, p.global_position.y, p.global_position.z)
		ball.place(Vector3(6.2, 1.1, 0.6))
		_cam.global_position = Vector3(5.0, 1.6, 4.6)
		_cam.look_at(Vector3(8.6, 1.0, 0.4))
		_cam.make_current()
		var kt := Ball.KickType.BICYCLE if mode == "bicycle" else Ball.KickType.GROUND_SHOT
		ball.kick(_mm.all_players()[0], Vector3(19, 0.9, 0.35), Vector3.ZERO, kt)
		_kick_t = _t
		_shots = [0.25, 0.3, 0.36, 0.42, 0.5, 0.6, 0.8, 1.2] if mode == "net" else [0.02, 0.1, 0.2, 0.3, 0.45, 0.7, 1.0]
	if _kick_t >= 0.0:
		for p in _mm.all_players():
			p.global_position = Vector3(-6, p.global_position.y, p.global_position.z)
		if mode == "net" and _t - _kick_t > 0.2:
			_cam.global_position = Vector3(8.7, 1.5, 3.4)
			_cam.look_at(Vector3(10.3, 0.9, 0.6))
		if not _shots.is_empty() and _t - _kick_t >= _shots[0]:
			_save("%s_%03d" % [mode, int(_shots[0] * 100)])
			_shots.pop_front()
		if _shots.is_empty():
			get_tree().quit()


func _dust_mode() -> void:
	if _t > 90.0:
		get_tree().quit()
	if _t < 5.0:
		return
	for p in _mm.all_players():
		var v := Vector2(p.velocity.x, p.velocity.z).length()
		var anim: String = p.visual.current_anim() if p.visual else ""
		var key := ""
		if anim.begins_with("keeper_dive") and not _done.has("dive"):
			key = "dive"
		elif v > 6.4 and p.is_on_floor() and not _done.has("run"):
			key = "run"
		if key == "":
			continue
		_done[key] = _t
		_follow(p)
		await get_tree().create_timer(0.5 if key == "dive" else 0.45, true, false, false).timeout
		_follow(p)
		await get_tree().process_frame
		_save("dust_" + key)
		_match.get_node("CameraDirector")  # nada: la cámara propia queda hasta la próxima
		if _done.size() >= 2:
			get_tree().quit()
		return


var _hold_shots := [0.15, 0.6, 1.2]
func _hold_mode() -> void:
	var keeper: Player = null
	for p in _mm.all_players():
		if p.role == Player.Role.KEEPER:
			keeper = p
	if keeper == null:
		return
	if _t > 1.5 and _kick_t < 0.0:
		_kick_t = _t
		keeper.call("_catch")
	if _kick_t < 0.0:
		return
	var f: Vector3 = keeper.facing
	var side := f.cross(Vector3.UP)
	_cam.global_position = keeper.global_position + f * 2.2 + side * 1.0 + Vector3(0, 1.4, 0)
	_cam.look_at(keeper.global_position + Vector3(0, 1.0, 0))
	_cam.make_current()
	if not _hold_shots.is_empty() and _t - _kick_t >= _hold_shots[0]:
		_save("hold_%03d" % int(_hold_shots[0] * 100))
		_hold_shots.pop_front()
	if _hold_shots.is_empty():
		get_tree().quit()


## Arquero caminando con la pelota (usar con --autoplay --camera=primera):
## primero de costado (¿se mueven los pies?), después por sus ojos mientras avanza (¿se ve la cabeza por dentro?).
var _carry_shots := [0.1, 0.25, 0.4, 0.55, 0.7, 1.0, 1.3]
func _carry_mode(delta: float) -> void:
	var keeper: Player = _mm.keeper()
	if keeper == null:
		return
	if _t > 1.5 and _kick_t < 0.0:
		_kick_t = _t
		keeper.call("_catch")
	if _kick_t < 0.0:
		return
	var k := _t - _kick_t
	if k > 0.05 and keeper.is_physics_processing():
		keeper.set_physics_process(false)  # la prueba lo mueve a mano
		keeper.facing = Vector3(-1, 0, 0)
		keeper.rotation.y = atan2(1.0, 0.0)
		keeper.velocity = Vector3(-3, 0, 0)
		keeper.visual.play_loop("keeper_carry", 1.0)
	if not keeper.is_physics_processing():
		keeper.global_position += Vector3(-3.0, 0, 0) * delta
	if k < 0.85:
		_cam.global_position = keeper.global_position + Vector3(0.3, 1.2, 3.2)
		_cam.look_at(keeper.global_position + Vector3(0, 0.8, 0))
		_cam.make_current()
	else:
		(_match.get_node("CameraDirector/Camera3D") as Camera3D).make_current()
	if not _carry_shots.is_empty() and k >= _carry_shots[0]:
		_save("carry_%03d" % int(_carry_shots[0] * 100))
		_carry_shots.pop_front()
	if _carry_shots.is_empty():
		get_tree().quit()


## Arquero acomodándose de lado sin pelota (usar con --autoplay --camera=primera):
## de frente mientras va hacia SU derecha (¿da el paso hacia el lado correcto?) y luego mirando hacia abajo en 1ª persona.
var _side_shots := [0.1, 0.2, 0.3, 0.4, 0.5, 0.9, 1.1]
func _side_mode() -> void:
	var keeper: Player = _mm.keeper()
	if keeper == null or _t < 1.5:
		return
	if _kick_t < 0.0:
		_kick_t = _t
		keeper.set_physics_process(false)
		keeper.global_position = Vector3(8.6, keeper.global_position.y, 1.0)
		keeper.facing = Vector3(-1, 0, 0)
		keeper.rotation.y = atan2(1.0, 0.0)
	var k := _t - _kick_t
	var right := Vector3(0, 0, -1)  # con la vista hacia -X, su derecha es -Z
	keeper.velocity = right * 1.8
	keeper.global_position += right * 1.8 * get_process_delta_time()
	keeper.call("_animate")
	var cd: Node = _match.get_node("CameraDirector")
	if k < 0.7:
		_cam.global_position = keeper.global_position + Vector3(-3.2, 1.1, 0)
		_cam.look_at(keeper.global_position + Vector3(0, 0.8, 0))
		_cam.make_current()
	else:
		cd.set("_fp_pitch", deg_to_rad(-70.0 if k < 1.0 else -85.0))
		(cd.get_node("Camera3D") as Camera3D).make_current()
	if not _side_shots.is_empty() and k >= _side_shots[0]:
		_save("side_%03d" % int(_side_shots[0] * 100))
		_side_shots.pop_front()
	if _side_shots.is_empty():
		get_tree().quit()


## Paredón (Fase 4): --vfx_perdedor=ia (tú tiras tu turno) o humano (tú aguantas de espaldas). Simula apretar K.
var _pd_shots := {}
var _pd_hold := -1.0
func _paredon_mode(delta: float) -> void:
	if _kick_t < 0.0 and _t > 1.5:
		_kick_t = _t
		var loser: Player = _mm.keeper()
		if String(GameManager.options.get("vfx_perdedor", "ia")) == "humano":
			for p in _mm.all_players():
				if p.is_human:
					loser = p
		_mm.call("_finish", loser, "prueba")
	var pd: Node = _mm.get_node_or_null("Paredon")
	if pd == null:
		return
	var k := _t - _kick_t
	# tu turno: mantener K 0,6 s y soltar
	if not pd.get("_aiming") and _pd_hold < -1.0:
		_pd_hold = -1.0  # listo para el próximo turno humano
	if pd.get("_aiming") and _pd_hold > -1.5:
		var a := InputManager.action_name(pd.get("_aim_slot"), "shoot")  # el mando de quien tiene el turno
		if _pd_hold < 0.0:
			_pd_hold = 0.0
			Input.action_press(a)
		_pd_hold += delta
		if _pd_hold > 0.6:
			Input.action_release(a)
			_pd_hold = -2.0
		if not _pd_shots.has("apuntando") and _pd_hold > 0.3:
			_pd_shots["apuntando"] = true
			_save("paredon_apuntando")
	for at in [6.0, 8.0]:
		if k > at and not _pd_shots.has(at):
			_pd_shots[at] = true
			_save("paredon_%d" % int(at))
	if not _mm.penitence_running and k > 4.0:
		await get_tree().create_timer(0.8).timeout
		_save("paredon_final")
		get_tree().quit()


func _follow(p: Node3D) -> void:
	var pos := p.global_position
	var side := Vector3(p.velocity.z, 0, -p.velocity.x).normalized()
	if side == Vector3.ZERO:
		side = Vector3(0, 0, 1)
	_cam.global_position = pos + side * 3.2 + Vector3(0, 1.3, 0)
	_cam.look_at(pos + Vector3(0, 0.5, 0))
	_cam.make_current()


func _save(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("VFX_CAPTURA ", name)
