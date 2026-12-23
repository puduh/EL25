extends Node3D
## EL 25 — Ambiente de sonido de cada cancha de Kurt (también de fondo en el menú, porque ahí también hay cancha).
## [mixto] La parte de "ambiente" del SoundBoard de Kurt (kurt-version scripts/audio/sound_board.gd), sola:
##   barrio: ciudad, pajaritos y un perro · calle: ciudad más fuerte · sintético (noche): grillos ·
##   valparaíso: mar, ciudad, gaviotas, la sirena de un barco y los ascensores (motor mientras andan, campana al partir/llegar).
## [2026-12-23] CAMBIA CON EL PARTIDO: con un golpe fuerte los pájaros o los grillos se callan un momento y con un gol o una
##   falta ladra un perro del barrio; desde los 20 puntos el fondo baja de a poco (tensión) y vuelve al reiniciar.
## Lo crea cancha_kurt.gd. Depende de los .wav de kurt/assets/audio/ (sintetizados por Kurt). No emite señales.

const DIR := "res://kurt/assets/audio/"

## Cancha: "barrio", "sintetico", "calle" o "valparaiso".
@export var court_id := "barrio"
## Volumen general del ambiente (dB). Se suma a cada sonido.
@export var volumen := 0.0
## Bus de sonido (los de Pudú: Master, Musica, Efectos).
@export var bus := &"Efectos"

## Con el partido: rapidez (m/s) de un golpe que los calla, segundos de silencio, y cuánto baja el fondo desde los 20 (dB).
@export var golpe_que_asusta := 17.0
@export var silencio := 5.0
@export var bajada_tension := 9.0

var _fondos := []     # [reproductor, volumen normal]
var _callados := 0.0  # segundos que faltan para que vuelvan los pájaros
var _tension := 0.0
var _puntos: Node
var _pelota: RigidBody3D

var _random_t := {}   # sonido suelto -> segundos hasta el próximo
var _lifts := []      # [carro, sonido 3D, última posición, ¿se movía?, segundos quieto]


func _ready() -> void:
	match court_id:
		"valparaiso":
			_loop2d("mar_loop", -15.0)
			_loop2d("ciudad_loop", -24.0)
			_random_t = {"gaviota": 3.0, "sirena_barco": 25.0}
			_buscar_ascensores.call_deferred()
		"sintetico":
			_loop2d("grillos_loop", -14.0)
			_loop2d("ciudad_loop", -22.0)
			_random_t = {"perro": 20.0}
		"calle":
			_loop2d("ciudad_loop", -13.0)
			_random_t = {"pajaros": 6.0, "perro": 15.0}
		_:
			_loop2d("ciudad_loop", -16.0)
			_random_t = {"pajaros": 4.0, "perro": 18.0}
	_escuchar_partido.call_deferred()


## En un partido (hay árbitro y puntos): escucha los golpes, los goles y las faltas. En el menú y los minijuegos, nada.
func _escuchar_partido() -> void:
	var escena := get_tree().current_scene
	var arbitro := escena.get_node_or_null("Arbitro") if escena != null else null
	if arbitro == null:
		return
	_puntos = escena.get_node_or_null("Puntos")
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	arbitro.gol.connect(func(_por, _golpe): _ladrar())
	arbitro.falta.connect(func(_j, _motivo): _ladrar())


func _ladrar() -> void:
	if _random_t.has("perro"):
		_random_t["perro"] = minf(_random_t["perro"], randf_range(0.6, 1.4))


func _segun_el_partido(delta: float) -> void:
	if _pelota != null and is_instance_valid(_pelota) and _pelota.linear_velocity.length() > golpe_que_asusta:
		_callados = silencio
		if _random_t.has("pajaros"):
			_random_t["pajaros"] = maxf(_random_t["pajaros"], silencio + randf_range(0.0, 3.0))
	_callados = maxf(_callados - delta, 0.0)
	var meta := 1.0 if _puntos != null and is_instance_valid(_puntos) and _puntos.puntos >= 20 else 0.0
	_tension = move_toward(_tension, meta, delta * 0.4)
	for f in _fondos:
		var baja := _tension * bajada_tension + (14.0 if _callados > 0.0 and f[2] else 0.0)
		f[0].volume_db = move_toward(f[0].volume_db, f[1] - baja, delta * 18.0)


func _process(delta: float) -> void:
	_segun_el_partido(delta)
	_update_random(delta)
	_update_lifts(delta)


func _sonido(nombre: String, loop := false) -> AudioStream:
	var ruta := DIR + nombre + ".wav"
	if not ResourceLoader.exists(ruta):
		return null
	var s := load(ruta) as AudioStreamWAV
	if s != null and loop:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _loop2d(nombre: String, vol_db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _sonido(nombre, true)
	p.volume_db = vol_db + volumen
	p.bus = bus
	add_child(p)
	p.play(randf() * 5.0)
	_fondos.append([p, p.volume_db, nombre == "grillos_loop"])


## Un sonido suelto en un lugar del mundo; se borra solo al terminar.
func _en(nombre: String, lugar: Vector3, vol_db: float, variacion := 0.08) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _sonido(nombre)
	p.volume_db = vol_db + volumen
	p.unit_size = 6.0
	p.max_db = 3.0
	p.bus = bus
	p.pitch_scale = 1.0 + randf_range(-variacion, variacion)
	add_child(p)
	p.global_position = lugar
	p.finished.connect(p.queue_free)
	p.play()


func _update_random(delta: float) -> void:
	for k in _random_t.keys():
		_random_t[k] -= delta
		if _random_t[k] > 0.0:
			continue
		match k:
			"gaviota":
				_en("gaviota%d" % (randi() % 3 + 1), Vector3(randf_range(-40, 40), randf_range(8, 30), randf_range(-70, -10)), -4.0, 0.1)
				_random_t[k] = randf_range(5.0, 13.0)
			"sirena_barco":
				var p := AudioStreamPlayer.new()
				p.stream = _sonido("sirena_barco")
				p.volume_db = -20.0 + volumen
				p.bus = bus
				add_child(p)
				p.finished.connect(p.queue_free)
				p.play()
				_random_t[k] = randf_range(50.0, 90.0)
			"pajaros":
				_en("pajaros", Vector3(randf_range(-20, 20), randf_range(5, 10), randf_range(-25, -10)), -8.0, 0.12)
				_random_t[k] = randf_range(6.0, 15.0)
			"perro":
				_en("perro", Vector3(randf_range(-40, 40), 0, randf_range(-50, -25)), -6.0, 0.1)
				_random_t[k] = randf_range(25.0, 55.0)


func _buscar_ascensores() -> void:
	for nombre in ["Ascensor_Carro", "Ascensor2_Carro"]:
		var carro := get_parent().find_child(nombre, true, false) as Node3D
		if carro == null:
			continue
		var p := AudioStreamPlayer3D.new()
		p.stream = _sonido("ascensor_loop", true)
		p.unit_size = 5.0
		p.volume_db = -4.0 + volumen
		p.bus = bus
		carro.add_child(p)
		_lifts.append([carro, p, carro.global_position, false, 1.0])


func _update_lifts(delta: float) -> void:
	for l in _lifts:
		var carro: Node3D = l[0]
		if not is_instance_valid(carro):
			continue
		l[4] = 0.0 if carro.global_position.distance_to(l[2]) > 0.0005 else l[4] + delta
		l[2] = carro.global_position
		var anda: bool = l[4] < 0.5
		var p: AudioStreamPlayer3D = l[1]
		if anda and not p.playing:
			p.play()
		elif not anda and p.playing:
			p.stop()
		if anda != l[3]:
			_en("campana", carro.global_position + Vector3(0, 3, 0), -6.0, 0.02)
			l[3] = anda
