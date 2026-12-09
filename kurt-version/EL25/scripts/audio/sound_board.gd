class_name SoundBoard
extends Node
## SONIDO de EL 25 (v0.16.2). Lo crea GameManager al abrir el juego y vive siempre (no es parte de ninguna escena).
## No toca el juego: solo ESCUCHA lo que pasa y suena.
##  - Pelota: patadas (según el tipo de remate), botes en el piso, golpes en el muro, la reja que tiembla, la red
##    con el gol, atajadas y pelotazos a una persona (paredón). Los choques se detectan por el cambio brusco de
##    velocidad de la pelota (la física no cambia).
##  - Partido: pito al poder quemar y triple pitazo al final, aplausos del barrio en los goles y jugadas lindas,
##    bocina y motor del auto en la Calle.
##  - Ambiente de cada cancha (también de fondo en el menú): ciudad y pajaritos en el barrio, grillos de noche,
##    y en Valparaíso el mar, gaviotas, la sirena de un barco y los ascensores (motor y campana).
##  - Menú: un "tic" al moverse y otro al elegir.
## Archivos: assets/audio/*.wav (tools/audio/gen_sounds.py). Volumen: Opciones -> "Volumen" (GameManager.sound_volume).

const DIR := "res://assets/audio/"
const POOL := 14

static var inst: SoundBoard = null

var _streams := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _pool_i := 0
var _ui: AudioStreamPlayer
var _scene: Node = null
var _amb: Array[Node] = []          ## lo que suena mientras dura la escena actual
var _ball: Ball
var _court: Node
var _prev_v := Vector3.ZERO
var _impact_cd := 0.0
var _skip := 0.0
var _random_t := {}                 ## sonidos sueltos del paisaje: segundos hasta el próximo
var _lifts := []                    ## [carro, player3d, última posición, ¿se movía?, segundos quieto]
var _engine: AudioStreamPlayer3D
var _started := 0.0


# ---------------------------------------------------------------- uso desde cualquier parte
## Sonido en un lugar del mundo (se oye más fuerte cerca de la cámara).
static func at(sound: String, pos: Vector3, vol_db := 0.0, pitch_var := 0.07) -> void:
	if inst:
		inst._play3d(sound, pos, vol_db, pitch_var)


## Sonido "de pantalla" (sin lugar): pito, aplausos, menú.
static func ui(sound: String, vol_db := 0.0) -> void:
	if inst:
		inst._play_ui(sound, vol_db)


func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 6.0
		p.max_db = 3.0
		p.bus = &"Master"
		add_child(p)
		_pool.append(p)
	_ui = AudioStreamPlayer.new()
	add_child(_ui)
	apply_volume()


func apply_volume() -> void:
	var v := float(GameManager.sound_volume)
	AudioServer.set_bus_mute(0, v <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))


func stream(sound: String, loop := false) -> AudioStream:
	if _streams.has(sound):
		return _streams[sound]
	var path := DIR + sound + ".wav"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s is AudioStreamWAV and loop:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	_streams[sound] = s
	return s


func _play3d(sound: String, pos: Vector3, vol_db: float, pitch_var: float) -> void:
	if GameManager.options.has("sonido-log"):
		print("SONIDO ", sound, " ", pos.snapped(Vector3.ONE * 0.1), " ", snappedf(vol_db, 0.1))
	var s := stream(sound)
	if s == null:
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % POOL
	p.stream = s
	p.global_position = pos
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()


func _play_ui(sound: String, vol_db: float) -> void:
	if GameManager.options.has("sonido-log"):
		print("SONIDO ", sound, " (pantalla)")
	var s := stream(sound)
	if s == null:
		return
	if sound.begins_with("ui_"):
		if Time.get_ticks_msec() / 1000.0 - _started < 0.6:
			return   # al abrir el menú el foco se pone solo: sin "tic"
		_ui.stream = s
		_ui.volume_db = vol_db
		_ui.play()
		return
	var p := AudioStreamPlayer.new()   # los largos (pito, aplausos) en su propio reproductor
	p.stream = s
	p.volume_db = vol_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# ---------------------------------------------------------------- escenas
func _process(delta: float) -> void:
	var cs := get_tree().current_scene
	if cs != _scene:
		_scene = cs
		_setup_scene()
	if _scene == null:
		return
	_update_random(delta)
	_update_lifts(delta)
	_update_traffic()


func _setup_scene() -> void:
	for n in _amb:
		if is_instance_valid(n):
			n.queue_free()
	_amb.clear()
	_lifts.clear()
	_random_t.clear()
	_ball = null
	_court = null
	_engine = null
	_started = Time.get_ticks_msec() / 1000.0
	if _scene == null:
		return
	for n in _scene.find_children("*", "", true, false):
		if n is Ball and _ball == null:
			_ball = n
			_ball.kicked.connect(_on_kicked)
			_ball.touched.connect(_on_touched)
			_prev_v = Vector3.ZERO
		elif n is Court and _court == null:
			_court = n
	var mm := _scene.get_node_or_null("MatchManager")
	if mm:
		mm.goal_scored.connect(_on_goal)
		mm.announce.connect(_on_announce)
		mm.match_finished.connect(func(_a, _b) -> void: ui("pito_final", -4.0))
	if _court == null:
		return
	# ambiente de la cancha (más bajo en el menú)
	var menu := mm == null
	var base := -6.0 if menu else 0.0
	match String(GameManager.court_id):
		"valparaiso":
			_loop2d("mar_loop", -15.0 + base)
			_loop2d("ciudad_loop", -24.0 + base)
			_loop3d("mar_loop", Vector3(70, -30, -5), -2.0 + base, 40.0)
			_random_t = {"gaviota": 3.0, "sirena_barco": 25.0}
			for nm in ["Ascensor_Carro", "Ascensor2_Carro"]:
				var car := _court.find_child(nm, true, false) as Node3D
				if car:
					var p := AudioStreamPlayer3D.new()
					p.stream = stream("ascensor_loop", true)
					p.unit_size = 5.0
					p.volume_db = -4.0 + base
					car.add_child(p)
					_lifts.append([car, p, car.global_position, false, 1.0])
		"sintetico":
			_loop2d("grillos_loop", -14.0 + base)
			_loop2d("ciudad_loop", -22.0 + base)
			_random_t = {"perro": 20.0}
		"calle":
			_loop2d("ciudad_loop", -13.0 + base)
			_random_t = {"pajaros": 6.0, "perro": 15.0}
		_:
			_loop2d("ciudad_loop", -16.0 + base)
			_random_t = {"pajaros": 4.0, "perro": 18.0}


func _loop2d(sound: String, vol_db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound, true)
	p.volume_db = vol_db
	add_child(p)
	p.play(randf() * 5.0)
	_amb.append(p)


func _loop3d(sound: String, pos: Vector3, vol_db: float, unit: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound, true)
	p.volume_db = vol_db
	p.unit_size = unit
	add_child(p)
	p.global_position = pos
	p.play(randf() * 5.0)
	_amb.append(p)


## Sonidos sueltos del paisaje, cada tanto y en lugares al azar.
func _update_random(delta: float) -> void:
	for k in _random_t.keys():
		_random_t[k] -= delta
		if _random_t[k] > 0.0:
			continue
		match k:
			"gaviota":
				at("gaviota%d" % (randi() % 3 + 1), Vector3(randf_range(10, 70), randf_range(8, 30), randf_range(-50, 40)), -4.0, 0.1)
				_random_t[k] = randf_range(5.0, 13.0)
			"sirena_barco":
				ui("sirena_barco", -20.0)
				_random_t[k] = randf_range(50.0, 90.0)
			"pajaros":
				at("pajaros", Vector3(randf_range(-20, 20), randf_range(5, 10), randf_range(-20, -10)), -8.0, 0.12)
				_random_t[k] = randf_range(6.0, 15.0)
			"perro":
				at("perro", Vector3(randf_range(-40, 40), 0, randf_range(-50, -25)), -6.0, 0.1)
				_random_t[k] = randf_range(25.0, 55.0)


## Ascensores: el motor suena mientras el carro anda; la campana, al partir y al llegar.
func _update_lifts(delta: float) -> void:
	for l in _lifts:
		var car: Node3D = l[0]
		if not is_instance_valid(car):
			continue
		# quieto = casi no se movió durante medio segundo (al llegar frena suave: sin esto la campana repetía)
		l[4] = 0.0 if car.global_position.distance_to(l[2]) > 0.0005 else l[4] + delta
		l[2] = car.global_position
		var moving: bool = l[4] < 0.5
		var p: AudioStreamPlayer3D = l[1]
		if moving and not p.playing:
			p.play()
		elif not moving and p.playing:
			p.stop()
		if moving != l[3]:
			at("campana", car.global_position + Vector3(0, 3, 0), -6.0, 0.02)
			l[3] = moving


## Calle: el motor va pegado al auto mientras cruza (la distancia hace que se acerque y se aleje).
func _update_traffic() -> void:
	var tr := Traffic.current
	var car: Node3D = tr._car if is_instance_valid(tr) and tr.phase == Traffic.Phase.COMING else null
	if car and is_instance_valid(car):
		if _engine == null:
			_engine = AudioStreamPlayer3D.new()
			_engine.stream = stream("motor_loop", true)
			_engine.unit_size = 7.0
			add_child(_engine)
			_amb.append(_engine)
		_engine.global_position = car.global_position
		if not _engine.playing:
			_engine.play()
	elif _engine and _engine.playing:
		_engine.stop()


# ---------------------------------------------------------------- pelota
func _on_kicked(by: Node3D, kick_type: int) -> void:
	_skip = 0.08
	var pos := _ball.global_position
	var speed := _ball.linear_velocity.length()
	var k := clampf(speed / 24.0, 0.2, 1.0)
	var vol := linear_to_db(0.35 + 0.65 * k)
	match kick_type:
		Ball.KickType.HEADER, Ball.KickType.HEADER_PASS:
			at("cabezazo", pos, vol)
		Ball.KickType.THROW:
			pass
		Ball.KickType.PARRY:
			at("atajada", pos, vol)
		Ball.KickType.GROUND_PASS, Ball.KickType.VOLLEY_PASS, Ball.KickType.BACKHEEL, Ball.KickType.LOB:
			at("pase", pos, vol)
		_:
			at("patada_fuerte" if speed > 15.0 else "patada", pos, vol)


func _on_touched(by: Node3D, kind: StringName) -> void:
	if _ball == null:
		return
	if kind == &"catch":
		at("atajada", _ball.global_position, -2.0)
		_skip = 0.1
	elif kind == &"body":
		at("golpe", _ball.global_position, 0.0)
		_skip = 0.1


func _physics_process(delta: float) -> void:
	if _ball == null or not is_instance_valid(_ball):
		return
	_impact_cd -= delta
	_skip -= delta
	var v := _ball.linear_velocity
	if _ball.state != Ball.State.FREE:
		_prev_v = v
		return
	var dv := (v - _prev_v).length()
	var pv := _prev_v
	_prev_v = v
	if _skip > 0.0 or _impact_cd > 0.0 or dv < 2.2:
		return
	_impact_cd = 0.07
	var p := _ball.global_position
	var k := clampf(dv / 14.0, 0.15, 1.0)
	var vol := linear_to_db(0.25 + 0.75 * k)
	var end_x: float = _court.get("end_x") if _court else 10.85
	var back_z: float = _court.get("back_z") if _court else -7.6
	var front_z: float = _court.get("front_z") if _court else 7.35
	if p.y < 0.35 and pv.y < -1.0:
		at("bote", p, vol - 2.0)
	elif absf(p.x) > end_x - 0.7:
		at("reja", p, vol)
	elif p.z < back_z + 0.7 or p.z > front_z - 0.7:
		at("muro", p, vol)
	else:
		at("bote", p, vol - 4.0)


# ---------------------------------------------------------------- partido
func _on_goal(at_pos: Vector3, _vel: Vector3, _kt: int) -> void:
	at("red", at_pos, 0.0, 0.05)
	get_tree().create_timer(0.25).timeout.connect(func() -> void: ui("aplausos", -9.0))


func _on_announce(_text: String, kind: StringName) -> void:
	match kind:
		&"burn":
			ui("pito", -6.0)
		&"auto":
			ui("bocina", -8.0)
		&"skill":
			ui("aplausos", -12.0)
