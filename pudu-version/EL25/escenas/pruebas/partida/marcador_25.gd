# marcador_25.gd — Lo que el jugador VE de la partida (pantalla del juego, no de depuración):
#   · el puntaje arriba al centro (como el tiempo en un juego de peleas), que cambia de color cerca de 25;
#   · debajo, el aviso del gol ("GOL DE CABEZA +10");
#   · al centro, el aviso grande de falta ("PLAYER 1 AL ARCO" + la razón).
# Escucha a puntos_25.gd (puntaje) y a arbitro_25.gd (faltas). No decide nada.
extends CanvasLayer

## De dónde salen el puntaje y las faltas.
@export var puntos: Node
@export var arbitro: Node

@export_group("Puntaje")
@export var tamano_letra: int = 64
## Segundos que se ve el aviso "GOL DE CABEZA +10".
@export var duracion_aviso: float = 2.0
## Color lejos de la meta, a la mitad y cerca de ella.
@export var color_lejos: Color = Color.WHITE
@export var color_medio: Color = Color(1.0, 0.85, 0.1)
@export var color_cerca: Color = Color(1.0, 0.15, 0.1)

@export_group("Aviso de falta")
## Segundos que se ve el aviso grande "[nombre] AL ARCO" + la razón.
@export var duracion_aviso_falta: float = 2.5
@export var tamano_letra_falta: int = 64
@export var color_falta: Color = Color(1.0, 0.85, 0.1)

var _numero: Label
var _aviso: Label
var _aviso_falta: Label


func _ready() -> void:
	_numero = _crear_label(tamano_letra, 8)
	_aviso = _crear_label(tamano_letra / 3, 8 + tamano_letra * 1.5)
	_aviso.visible = false
	_crear_aviso_falta()
	_mostrar(0)
	if puntos != null:
		puntos.puntos_cambiaron.connect(_al_cambiar_puntos)
		puntos.llegaron_a_la_meta.connect(func(): _anunciar(_aviso, "¡%d! FIN DEL JUEGO" % puntos.meta, puntos.espera_reinicio))
	if arbitro != null:
		arbitro.falta.connect(func(jugador, motivo):
			_anunciar(_aviso_falta, "%s AL ARCO\n%s" % [arbitro.nombre(jugador), motivo], duracion_aviso_falta))


func _al_cambiar_puntos(total: int, suma: int, tipo: String) -> void:
	_mostrar(total)
	if tipo == "":
		return  # volvió a 0 después de la meta
	var nombre_tipo := "NORMAL" if tipo == "normal" else "DE " + tipo.to_upper()
	var texto := "GOL %s  +%d" % [nombre_tipo, suma] if suma > 0 \
			else "GOL NORMAL: del %d al %d no cuenta" % [puntos.inicio_tramo_final, puntos.meta]
	_anunciar(_aviso, texto, duracion_aviso)


func _mostrar(total: int) -> void:
	_numero.text = str(total)
	var meta: int = puntos.meta if puntos != null else 25
	var t := clampf(float(total) / meta, 0.0, 1.0)
	var color := color_lejos.lerp(color_medio, t * 2.0) if t < 0.5 else color_medio.lerp(color_cerca, (t - 0.5) * 2.0)
	_numero.add_theme_color_override("font_color", color)


## Muestra un texto por unos segundos; si otro lo reemplaza antes, ese se encarga de borrarse.
func _anunciar(label: Label, texto: String, segundos: float) -> void:
	label.text = texto
	label.visible = true
	await get_tree().create_timer(segundos).timeout
	if label.text == texto:
		label.visible = false


## Texto centrado arriba de la pantalla, a "arriba" píxeles del borde, con caja oscura detrás.
func _crear_label(tamano: int, arriba: float) -> Label:
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position.y = arriba
	label.add_theme_font_size_override("font_size", tamano)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", maxi(6, tamano / 6))
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0, 0, 0, 0.55)
	fondo.set_corner_radius_all(8)
	fondo.set_content_margin_all(maxf(4.0, tamano * 0.15))
	label.add_theme_stylebox_override("normal", fondo)
	add_child(label)
	return label


## El letrero grande del centro de la pantalla (oculto hasta que haya una falta).
func _crear_aviso_falta() -> void:
	_aviso_falta = Label.new()
	_aviso_falta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aviso_falta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso_falta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aviso_falta.add_theme_font_size_override("font_size", tamano_letra_falta)
	_aviso_falta.add_theme_color_override("font_color", color_falta)
	_aviso_falta.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso_falta.add_theme_constant_override("outline_size", 12)
	_aviso_falta.visible = false
	add_child(_aviso_falta)
