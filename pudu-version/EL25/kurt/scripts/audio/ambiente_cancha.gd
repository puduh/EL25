extends Node3D
## EL 25 — Ambiente de sonido de cada cancha de Kurt (también de fondo en el menú, porque ahí también hay cancha).
## [mixto] La parte de "ambiente" del SoundBoard de Kurt (kurt-version scripts/audio/sound_board.gd), sola:
##   barrio: ciudad, pajaritos y un perro · calle: ciudad más fuerte · sintético (noche): grillos ·
##   valparaíso: mar, ciudad, gaviotas, la sirena de un barco y los ascensores (motor mientras andan, campana al partir/llegar).
## Lo crea cancha_kurt.gd. Depende de los .wav de kurt/assets/audio/ (sintetizados por Kurt). No emite señales.

const DIR := "res://kurt/assets/audio/"

## Cancha: "barrio", "sintetico", "calle" o "valparaiso".
@export var court_id := "barrio"
## Volumen general del ambiente (dB). Se suma a cada sonido.
@export var volumen := 0.0
## Bus de sonido (los de Pudú: Master, Musica, Efectos).
@export var bus := &"Efectos"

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


func _process(delta: float) -> void:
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
