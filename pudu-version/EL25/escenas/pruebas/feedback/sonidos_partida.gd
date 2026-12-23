# sonidos_partida.gd — EFECTOS DE SONIDO de la partida (bus "Efectos": el volumen de efectos del menú de opciones).
# Solo escucha señales; no cambia nada del juego. Suenan:
#   · los golpes de cada jugador: pase (y globo), remate, chilena, quemar y saque. Mejor calidad (punto dulce) = más fuerte y un poco más agudo;
#     en remates, a veces un grito del jugador; y la chilena fallida (señal sin_alcance);
#   · la pelota: bote en el piso, roce con el cuerpo (pecho, cabeza, rodilla sin golpe) y choque con reja, muro o poste (más fuerte si va rápida);
#   · la atajada, el gol, la falta (faltas.wav de Pudú + el beep), la pelota fuera (sin falta; [mixto] apagado) y el final (se llegó a 25);
#   · y de fondo, todo el partido, el ambiente (pájaros en los árboles), encima de la música.
# La dominada NO está aquí: tiene su propio sonido en feedback_dominadas.gd.
# Los sonidos están en audio/efectos/ (Mixkit, licencia libre sin crédito obligatorio: ver su LICENCIA.txt). Cada uno se cambia en el Inspector.
# Depende de: los grupos "pelota", "arco" y "jugadores", y de los nodos Arbitro y Puntos (se arrastran al Inspector). Señales: ninguna.
extends Node

@export var arbitro: Node
@export var puntos: Node

@export_group("Golpes")
@export var pase: Array[AudioStream] = [preload("res://audio/efectos/pase_1.wav"), preload("res://audio/efectos/pase_2.wav"), preload("res://audio/efectos/pase_3.wav")]
## Remate, chilena y quemar.
@export var remate: Array[AudioStream] = [preload("res://audio/efectos/remate_1.wav"), preload("res://audio/efectos/remate_2.wav"), preload("res://audio/efectos/remate_3.wav")]
## Volumen (dB) de un golpe sin calidad y de uno en el punto dulce.
@export var volumen_golpe_malo: float = -8.0
@export var volumen_golpe_dulce: float = 0.0
## Grito del jugador en remates, chilenas y quemar (encima del golpe): a veces el de esfuerzo, menos veces el de karateka.
@export var grito_esfuerzo: AudioStream = preload("res://audio/efectos/grito_esfuerzo.wav")
@export var grito_karate: AudioStream = preload("res://audio/efectos/grito_karate.wav")
## Probabilidad (0 a 1) de que un remate lleve grito, y de que ese grito sea el de karateka.
@export_range(0.0, 1.0) var probabilidad_grito: float = 0.4
@export_range(0.0, 1.0) var probabilidad_karate: float = 0.1
## Chilena que no le pegó a la pelota: el jugador bota el aire al caer.
@export var chilena_fallida: AudioStream = preload("res://audio/efectos/chilena_fallida.wav")
## [Pudú++] Silbido de "flotar" del globo apuntado (suena solo si el Pase tiene "Globo Apuntado").
@export var globo_flotar: AudioStream = preload("res://audio/efectos/globo_flotar.wav")

@export_group("Pelota")
@export var bote: Array[AudioStream] = [preload("res://audio/efectos/bote_1.wav"), preload("res://audio/efectos/bote_2.wav"), preload("res://audio/efectos/bote_3.wav")]
@export var roce_cuerpo: Array[AudioStream] = [preload("res://audio/efectos/cuerpo_1.wav"), preload("res://audio/efectos/cuerpo_2.wav")]
## Reja, muro, poste: todo lo que no es piso ni jugador.
@export var choque: Array[AudioStream] = [preload("res://audio/efectos/reja_1.wav"), preload("res://audio/efectos/reja_2.wav")]
## Más lenta que esto (m/s), la pelota no suena al chocar (así no suena cuando rueda o queda quieta).
@export var velocidad_minima: float = 1.5
## A esta velocidad (m/s) o más, el choque suena a todo volumen.
@export var velocidad_fuerte: float = 14.0
## Volumen (dB) del choque más suave.
@export var volumen_choque_suave: float = -20.0
## Tras un golpe, los roces con el cuerpo no suenan este tiempo (s): el golpe ya sonó.
@export var silencio_tras_golpe: float = 0.15

@export_group("Partida")
@export var atajada: AudioStream = preload("res://audio/efectos/atajada.wav")
## Gol: un golpe de espada metálica y, encima, una notificación de "desbloqueado".
@export var gol: AudioStream = preload("res://audio/efectos/gol.wav")
@export var gol_festejo: AudioStream = preload("res://audio/efectos/gol_festejo.wav")
## Falta: [mixto] suenan JUNTOS el sonido que eligió Pudú (FALTASS → faltas.wav) y el beep de siempre (falta.wav).
## Tono: 1 = normal; más = más rápido y agudo; menos = más lento y grave.
@export var falta: AudioStream = preload("res://audio/efectos/faltas.wav")
@export_range(0.3, 2.0) var tono_falta: float = 1.2
@export var falta_beep: AudioStream = preload("res://audio/efectos/falta.wav")
@export_range(0.3, 1.5) var tono_falta_beep: float = 0.7
## Pelota fuera sin falta: [mixto] sin sonido (pedido de Pudú 2026-12-10; era res://audio/efectos/fuera.wav).
@export var fuera: AudioStream = null
@export var fin: AudioStream = preload("res://audio/efectos/fin.wav")

@export_group("Ambiente")
## Suena todo el partido, en bucle, encima de la música (vacío = sin ambiente).
@export var ambiente: AudioStream = preload("res://audio/efectos/pajaros.wav")
## Volumen (dB) del ambiente: que se escuche sin tapar la música.
@export var volumen_ambiente: float = 0.0
## Con un golpe más rápido que esto (m/s) los pájaros se espantan: se callan estos segundos y vuelven de a poco.
@export var golpe_que_espanta: float = 17.0
@export var segundos_espantados: float = 5.0

@export_group("Solo la pelota (fondo del menú)")
## [mixto] Encendido = solo suenan los golpes de la pelota (bote, roce con el cuerpo, pies, reja): sin faltas, gol,
## atajada, gritos, final ni ambiente. Lo prende el menú para su partido de fondo; en la partida va apagado.
@export var solo_pelota: bool = false
## Decibeles que se suman a todos los sonidos (negativo = más bajo). El menú lo baja para su fondo.
@export var volumen_extra: float = 0.0

var _pelota: RigidBody3D
var _pajaros: AudioStreamPlayer
var _espantados: float = 0.0
var _velocidad_previa: float = 0.0
var _ultimo_golpe_ms: int = -100000
var _cuadro_falta: int = -1


func _ready() -> void:
	# Espera un ciclo: la pelota, el arco y los jugadores entran a sus grupos en su propio _ready.
	_sonar_ambiente()
	await get_tree().process_frame
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	if _pelota != null:
		_pelota.body_entered.connect(_al_chocar_pelota)
		_pelota.golpeada.connect(_al_golpear_pelota)
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null:
		arco.fuera.connect(func(_p): _al_salir_fuera.call_deferred())
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		jugador.golpeo.connect(_al_golpear)
		jugador.sin_alcance.connect(_al_no_alcanzar)
		jugador.atajada.connect(func(_p): _sonar(atajada))
	if arbitro != null:
		arbitro.gol.connect(func(_por, _golpe): _sonar(gol); _sonar(gol_festejo))
		arbitro.falta.connect(_al_cobrar_falta)
	if puntos != null:
		puntos.llegaron_a_la_meta.connect(func(): _sonar(fin))


func _physics_process(delta: float) -> void:
	# La velocidad de ANTES del choque: cuando avisa el choque, la pelota ya rebotó.
	if _pelota != null:
		_velocidad_previa = _pelota.linear_velocity.length()
	_espantados = segundos_espantados if _velocidad_previa > golpe_que_espanta else maxf(_espantados - delta, 0.0)
	if _pajaros != null:
		_pajaros.volume_db = move_toward(_pajaros.volume_db, -40.0 if _espantados > 0.0 else volumen_ambiente, delta * (120.0 if _espantados > 0.0 else 20.0))


func _al_golpear(golpe: String, calidad: float) -> void:
	_ultimo_golpe_ms = Time.get_ticks_msec()
	var lista: Array[AudioStream] = []
	if golpe.begins_with("pase") or golpe == "saque":
		lista = pase
	elif golpe.begins_with("remate") or golpe.begins_with("chilena") or golpe == "quemar":
		lista = remate
	if lista.is_empty():
		return  # dominar: suena en feedback_dominadas.gd
	var fraccion := 0.6 if calidad < 0.0 else clampf(calidad, 0.0, 1.0)  # saque y quemar: sin calidad
	_sonar(lista.pick_random(), lerpf(volumen_golpe_malo, volumen_golpe_dulce, fraccion), 1.0 + 0.1 * fraccion, true)
	if lista == remate and randf() < probabilidad_grito:
		_sonar(grito_karate if randf() < probabilidad_karate else grito_esfuerzo)


func _al_no_alcanzar(golpe: String) -> void:
	if golpe.begins_with("chilena"):
		_sonar(chilena_fallida)


func _al_chocar_pelota(cuerpo: Node) -> void:
	if _velocidad_previa < velocidad_minima:
		return
	var fuerza := clampf(inverse_lerp(velocidad_minima, velocidad_fuerte, _velocidad_previa), 0.0, 1.0)
	var volumen := lerpf(volumen_choque_suave, 0.0, fuerza)
	if cuerpo.is_in_group("piso"):
		_sonar(bote.pick_random(), volumen, 1.0, true)
	elif cuerpo.is_in_group("partes_jugador"):
		if Time.get_ticks_msec() - _ultimo_golpe_ms > silencio_tras_golpe * 1000.0:
			_sonar(roce_cuerpo.pick_random(), volumen, 1.0, true)
	else:
		_sonar(choque.pick_random(), volumen, 1.0, true)


func _al_cobrar_falta(_jugador: Node, _motivo: String) -> void:
	_cuadro_falta = Engine.get_physics_frames()
	_sonar(falta, 0.0, tono_falta)
	_sonar(falta_beep, 0.0, tono_falta_beep)


## Fuera sin falta (el árbitro decide en el mismo cuadro: si cobró falta, ya sonó el pito de falta).
func _al_salir_fuera() -> void:
	if _cuadro_falta != Engine.get_physics_frames():
		_sonar(fuera)


## Toca un sonido en un reproductor nuevo que se borra solo al terminar (así varios pueden sonar a la vez).
## "de_pelota" = es la pelota pegando en algo (piso, cuerpo, pie, reja): lo único que suena con "solo_pelota".
func _sonar(sonido: AudioStream, volumen: float = 0.0, tono: float = 1.0, de_pelota: bool = false) -> void:
	if sonido == null or (solo_pelota and not de_pelota):
		return
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = sonido
	reproductor.volume_db = volumen + volumen_extra
	reproductor.pitch_scale = tono
	reproductor.bus = &"Efectos"
	reproductor.process_mode = Node.PROCESS_MODE_ALWAYS  # el de la falta suena con el juego en pausa
	add_child(reproductor)
	reproductor.finished.connect(reproductor.queue_free)
	reproductor.play()


## El ambiente de fondo: un reproductor propio que vuelve a empezar cada vez que termina.
func _sonar_ambiente() -> void:
	if ambiente == null or solo_pelota:
		return
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = ambiente
	reproductor.volume_db = volumen_ambiente
	reproductor.bus = &"Efectos"
	add_child(reproductor)
	reproductor.finished.connect(reproductor.play)
	reproductor.play()
	_pajaros = reproductor


## [Pudú++] Globo apuntado: además del pase, suena el silbido de flotar.
func _al_golpear_pelota(por: Node, golpe: String) -> void:
	if por == null or not golpe.begins_with("pase") or not por.has_node("Golpes/Pase"):
		return
	var pase: Node = por.get_node("Golpes/Pase")
	if pase.get("globo_apuntado") and pase.variante == "globo":
		_sonar(globo_flotar, -2.0)
