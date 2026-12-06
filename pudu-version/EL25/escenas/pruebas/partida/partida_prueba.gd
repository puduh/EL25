# partida_prueba.gd — Árbitro de prueba + panel de datos en pantalla (más adelante: arbitro_25.gd).
# Escucha a la pelota, el arco y a los jugadores. Faltas ("[nombre] AL ARCO" + la razón): doble toque, fuera y
# directo al arquero. Con "reiniciar_en_falta", la falta reinicia el nivel: todos a su lugar de inicio y el que
# hizo la falta pasa a ser el arquero (cambia de lugar con el arquero anterior). El marcador NO se reinicia.
# Gol y salida de la cancha reinician solo la pelota. Crea el marcador del 25 (marcador_25.gd).
extends Node3D

const MARCADOR := preload("marcador_25.gd")

## Segundos que espera antes de reiniciar la pelota después de un gol, falta o salida.
@export var espera_reinicio: float = 1.5
## Si la pelota pasa más allá de esta distancia del centro (en X o Z), salió de la cancha.
@export var limite_cancha: float = 16.0
## Si la pelota sube por encima de esta altura, salió por arriba.
@export var altura_maxima: float = 12.0
## Altura de la superficie del piso (para mostrar la altura real de la pelota).
@export var altura_piso: float = 0.25

@export_group("Aviso de falta")
## Encendido: la falta reinicia el nivel y el que la hizo va al arco. Apagado: solo se avisa y la pelota
## sigue en juego (para probar muchos toques).
@export var reiniciar_en_falta: bool = true
## Segundos que se ve el aviso grande "[nombre] AL ARCO" + la razón.
@export var duracion_aviso: float = 2.5
## Tamaño de la letra del aviso grande.
@export var tamano_letra_aviso: int = 64

var _pelota: RigidBody3D
var _ultimo_evento: String = "—"
var _reiniciando: bool = false
# Cadena de toques: quién tocó último y si la pelota picó en el piso después de ese toque.
var _ultimo_toque: Node = null
var _pico_despues_del_toque: bool = false
var _toques_en_cadena: int = 0
var _aviso: Label
# Lugar de inicio de cada jugador. El lugar del arco pasa al que hace falta.
var _inicio: Dictionary = {}

@onready var _texto: Label = $PanelDebug/Texto


func _ready() -> void:
	_crear_aviso()
	add_child(MARCADOR.new())
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	if _pelota != null:
		_pelota.golpeada.connect(_al_tocar_pelota)
		_pelota.toco_piso.connect(_al_picar)
		_pelota.reiniciada.connect(_reiniciar_cadena)
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null:
		arco.gol.connect(func(_p): _evento("¡GOL!", true))
		arco.fuera.connect(func(_p): _falta_o_evento("tiró fuera", "FUERA (lado o arriba del arco)"))
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		_inicio[jugador] = jugador.global_position
		jugador.sin_alcance.connect(func(golpe): _evento("Sin alcance para " + golpe))
		jugador.atajada.connect(func(_p): _al_atajar(jugador))


func _physics_process(_delta: float) -> void:
	if _pelota == null or _reiniciando:
		return
	var p := _pelota.global_position
	if abs(p.x) > limite_cancha or abs(p.z) > limite_cancha or p.y > altura_maxima:
		_evento("Salió de la cancha: reinicio", true)


func _process(_delta: float) -> void:
	if _pelota == null:
		return
	# Altura de la parte de abajo de la pelota sobre el piso (por eso se resta el radio).
	var altura: float = _pelota.global_position.y - altura_piso - _pelota.radio()
	var rapidez := _pelota.linear_velocity.length()
	var quien := "—" if _ultimo_toque == null else _nombre(_ultimo_toque)
	_texto.text = "Pelota: altura %.2f m · rapidez %.1f m/s\nÚltimo toque: %s · toques en la cadena: %d · picó: %s\nÚltimo evento: %s\n\n%s" % [
		max(altura, 0.0), rapidez, quien, _toques_en_cadena, "sí" if _pico_despues_del_toque else "no",
		_ultimo_evento,
		"P1: WASD, Espacio, K dominar · L pase · J remate · P2: flechas, Num0, Num1/2/3 · P3: TFGH, Y, V/B/N\nGolpes al soltar (mantener = más fuerte) · el arquero no golpea, ataja · falta = al arco · R reinicia la pelota"]


# ---------------------------------------------------------------- Cadena de toques

func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if por == null or _reiniciando:
		return
	if por == _ultimo_toque and _pico_despues_del_toque:
		_falta(por, "la tocó dos veces")
		if reiniciar_en_falta:
			return
		# Sin reinicio: este toque empieza una cadena nueva.
		_toques_en_cadena = 0
	if por != _ultimo_toque:
		_toques_en_cadena = 0
	_ultimo_toque = por
	_pico_despues_del_toque = false
	_toques_en_cadena += 1
	_evento("Toque de %s: %s" % [_nombre(por), golpe])


func _al_picar() -> void:
	if _ultimo_toque != null:
		_pico_despues_del_toque = true


func _reiniciar_cadena() -> void:
	_ultimo_toque = null
	_pico_despues_del_toque = false
	_toques_en_cadena = 0


# ---------------------------------------------------------------- Faltas y eventos

## Si alguien tocó la pelota, es falta de ese jugador; si nadie la tocó (por ejemplo, la pelota cayó
## sola al reiniciar), solo se anota el evento.
func _falta_o_evento(motivo: String, texto_sin_culpable: String) -> void:
	if _reiniciando:
		return
	if _ultimo_toque != null:
		_falta(_ultimo_toque, motivo)
	else:
		_evento(texto_sin_culpable, true)


## Atajó el arquero: si la tiró otro, es falta de ese ("directo al arquero"); si no, solo se reinicia la pelota.
func _al_atajar(arquero: Node) -> void:
	if _reiniciando:
		return
	if _ultimo_toque != null and _ultimo_toque != arquero:
		_falta(_ultimo_toque, "tiró directo al arquero")
	else:
		_evento("Atajada de " + _nombre(arquero), true)


func _falta(jugador: Node, motivo: String) -> void:
	var titulo := "%s AL ARCO" % _nombre(jugador)
	_evento("FALTA: %s (%s)" % [titulo, motivo])
	_anunciar("%s\n%s" % [titulo, motivo])
	if reiniciar_en_falta:
		_reiniciar_nivel(jugador)


## Todos vuelven a su lugar de inicio; el culpable cambia de lugar y de rol con el arquero. El marcador sigue.
func _reiniciar_nivel(culpable: Node) -> void:
	if _reiniciando:
		return
	_reiniciando = true
	await get_tree().create_timer(espera_reinicio).timeout
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null and arquero != culpable and _inicio.has(culpable):
		var lugar_del_arco: Vector3 = _inicio[arquero]
		_inicio[arquero] = _inicio[culpable]
		_inicio[culpable] = lugar_del_arco
		arquero.poner_de_arquero(false)
		culpable.poner_de_arquero(true)
	for jugador in _inicio:
		jugador.colocar(_inicio[jugador])
	_pelota.reiniciar()
	_reiniciando = false


## Muestra un texto grande en el centro de la pantalla por "duracion_aviso" segundos.
func _anunciar(texto: String) -> void:
	_aviso.text = texto
	_aviso.visible = true
	await get_tree().create_timer(duracion_aviso).timeout
	if _aviso.text == texto:  # si otro aviso lo reemplazó, ese se encarga de esconderse
		_aviso.visible = false


func _evento(texto: String, reiniciar_pelota: bool = false) -> void:
	_ultimo_evento = texto
	print("[evento] ", texto)
	if reiniciar_pelota and not _reiniciando:
		_reiniciando = true
		await get_tree().create_timer(espera_reinicio).timeout
		_pelota.reiniciar()
		_reiniciando = false


func _nombre(jugador: Node) -> String:
	var nombre = jugador.get("nombre_jugador")
	return nombre if nombre is String else str(jugador.name)


## Crea el letrero grande del centro de la pantalla (oculto hasta que haya una falta).
func _crear_aviso() -> void:
	_aviso = Label.new()
	_aviso.name = "AvisoFalta"
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aviso.add_theme_font_size_override("font_size", tamano_letra_aviso)
	_aviso.add_theme_color_override("font_color", Color(1.0, 0.85, 0.1))
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.add_theme_constant_override("outline_size", 12)
	_aviso.visible = false
	$PanelDebug.add_child(_aviso)
