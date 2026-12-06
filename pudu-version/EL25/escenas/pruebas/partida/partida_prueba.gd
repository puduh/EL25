# partida_prueba.gd — Árbitro de la escena de prueba + panel de datos en pantalla.
# Qué hace: escucha los avisos de la pelota (toques, piso, reinicio), del arco (gol, fuera)
#           y del arquero (atajada), los muestra en pantalla y reinicia la pelota cuando corresponde.
#           Marca las FALTAS con un aviso grande "PLAYER 1 AL ARCO":
#             - doble toque: el mismo jugador toca → la pelota pica en el piso → la vuelve a tocar
#               (también cuenta el empujón de los pies al caminar);
#             - fuera: la pelota pega en el muro del arco, fuera del área de gol;
#             - directo al arquero: el arquero la ataja.
#           Si la pelota se va de la cancha por otro lado (costados o por encima de todo), solo reinicia.
# Depende de: nodos en los grupos "pelota", "arco", "arquero" y "jugadores" (cada script se agrega solo),
#             y de un nodo hijo PanelDebug/Texto (Label). El aviso grande lo crea este script solo.
# Señales que emite: ninguna (solo escucha). Más adelante esto lo hará arbitro_25.gd.
extends Node3D

## Segundos que espera antes de reiniciar la pelota después de un gol, falta o salida.
@export var espera_reinicio: float = 1.5
## Si la pelota pasa más allá de esta distancia del centro (en X o Z), salió de la cancha.
@export var limite_cancha: float = 16.0
## Si la pelota sube por encima de esta altura, salió por arriba.
@export var altura_maxima: float = 12.0
## Altura de la superficie del piso (para mostrar la altura real de la pelota).
@export var altura_piso: float = 0.25

@export_group("Aviso de falta")
## Segundos que se ve el aviso grande "PLAYER 1 AL ARCO".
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

@onready var _texto: Label = $PanelDebug/Texto


func _ready() -> void:
	_crear_aviso()
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	if _pelota != null:
		_pelota.golpeada.connect(_al_tocar_pelota)
		_pelota.toco_piso.connect(_al_picar)
		_pelota.reiniciada.connect(_reiniciar_cadena)
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null:
		arco.gol.connect(func(_p): _evento("¡GOL!", true))
		arco.fuera.connect(func(_p): _falta_o_evento("tiró FUERA", "FUERA (lado o arriba del arco)"))
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null:
		arquero.atajada.connect(func(_p): _falta_o_evento("DIRECTO AL ARQUERO", "Atajada del arquero"))
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		jugador.sin_alcance.connect(func(golpe): _evento("Sin alcance para " + golpe))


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
		"Mover: WASD / flechas (según la cámara) · Saltar: Espacio\nJ levantar · K dominar · L pasar · U rematar · R reiniciar pelota"]


# ---------------------------------------------------------------- Cadena de toques

func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if por == null or _reiniciando:
		return
	if por == _ultimo_toque and _pico_despues_del_toque:
		_falta(por, "DOBLE TOQUE (toque → piso → toque)")
		return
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


func _falta(jugador: Node, motivo: String) -> void:
	var titulo := "%s AL ARCO" % _nombre(jugador)
	_aviso.text = "%s\n%s" % [titulo, motivo]
	_aviso.visible = true
	_evento("FALTA: %s (%s)" % [titulo, motivo], true)
	await get_tree().create_timer(duracion_aviso).timeout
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
