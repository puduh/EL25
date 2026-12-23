# marcador_25.gd — Lo que el jugador VE de la partida (pantalla del juego, no de depuración).
# LARGO (~300 líneas): [mixto-kurt] tablero + avisos + nombre de abajo juntos en el prototipo. En la versión base: una
# escena "hud" con un nodo por pieza (Tablero, AvisoGol, AvisoFalta, NombreConPelota).
# [mixto-kurt] 2026-12-15, estilo "Barrio Pro" (letras y colores de los menús, kurt/scripts/ui/street_ui.gd):
#   · TABLERO chico y semitransparente arriba a la IZQUIERDA (para no tapar la cancha): el puntaje "/25" con una barra
#     fina de 25 (las del 15 al 24, naranjas: ahí se puede quemar), quién está AL ARCO (con su color), los TOQUES de la
#     cadena y los goles de cada jugador en su color.
#   · AVISO DE GOL animado ("¡GOL DE CABEZA! +10" + quién lo hizo, con su color) y AVISO DE FALTA: una franja
#     chica arriba al centro, el rato que el juego queda en pausa (arbitro_25.gd, pausa_falta).
#   · Abajo, como en el FIFA/PES: el NOMBRE DE QUIEN TIENE LA PELOTA (el último que la tocó) con su color.
#     (2026-12-23: sin el comentario de la acción, "REMATE PIES"; vuelve con la casilla "mostrar_golpe").
#   · Un "25" chico sobre la cabeza de cada jugador, de su color (kurt/scripts/ui/numero_25_cabeza.gd).
# Escucha a puntos_25.gd (puntaje) y a arbitro_25.gd (toques, goles y faltas). No decide nada.
extends CanvasLayer

const UI := preload("res://kurt/scripts/ui/street_ui.gd")
const CABEZA := preload("res://kurt/scripts/ui/numero_25_cabeza.gd")

## De dónde salen el puntaje y las faltas.
@export var puntos: Node
@export var arbitro: Node

@export_group("Puntaje")
@export var tamano_letra: int = 64  # (ya no se usa: el tablero chico usa tamano_tablero)
## [mixto-kurt] Tamaño del puntaje en el tablero chico de la esquina.
@export var tamano_tablero: int = 34
## [mixto-kurt] Qué tan oscuro es el fondo del tablero (0 = invisible, 1 = negro).
@export_range(0.0, 1.0) var transparencia_tablero: float = 0.45
## Segundos que se ve el aviso "¡GOL DE CABEZA! +10".
@export var duracion_aviso: float = 2.2
## Color del puntaje lejos de la meta, a la mitad y cerca de ella.
@export var color_lejos: Color = Color.WHITE
@export var color_medio: Color = Color(1.0, 0.85, 0.1)
@export var color_cerca: Color = Color(1.0, 0.15, 0.1)

@export_group("Aviso de falta")
## Segundos que se ve el aviso "[nombre] AL ARCO" + la razón (igual que "pausa_falta" del Arbitro).
@export var duracion_aviso_falta: float = 1.2
@export var tamano_letra_falta: int = 30
## A cuántos píxeles del borde de arriba va (así no tapa la cancha).
@export var altura_aviso_falta: float = 18.0
@export var color_falta: Color = Color(1.0, 0.85, 0.1)

@export_group("Jugadores")  # [mixto-kurt]
## El nombre de cada jugador sobre su cabeza (chico, de su color). Antes era un "25"; la perilla conserva su nombre.
@export var numero_en_la_cabeza: bool = true
## Abajo de la pantalla, el nombre de quien tiene la pelota (el último que la tocó).
@export var nombre_con_pelota: bool = true
## Mostrar al lado del nombre lo que está haciendo ("REMATE PIES", "DOMINAR"...). Apagado: solo el nombre.
@export var mostrar_golpe: bool = false
## Segundos que sigue el nombre de abajo sin que nadie toque la pelota.
@export var duracion_nombre: float = 4.0
## Fichas de cada jugador (color, goles y puntos) bajo el tablero.
@export var fichas_jugadores: bool = true

var _numero: Label
var _barra: Array[Panel] = []
var _arquero_nombre: Label
var _arquero_punto: ColorRect
var _toques: Label
var _fichas := {}            # jugador -> {"goles": Label, "pts": Label, "goles_n": int, "pts_n": int}
var _aviso: PanelContainer
var _aviso_titulo: Label
var _aviso_quien: Label
var _aviso_falta: PanelContainer
var _falta_titulo: Label
var _falta_motivo: Label
var _abajo: PanelContainer
var _abajo_color: ColorRect
var _abajo_nombre: Label
var _abajo_golpe: Label
var _ultimo_toque_ms := 0
var _arquero: Node = null
var _texto_aviso := 0  # para no borrar un aviso más nuevo


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # el aviso de falta se anima con el juego en pausa
	_crear_tablero()
	_crear_aviso_gol()
	_crear_aviso_falta()
	_crear_abajo()
	_mostrar(0)
	if puntos != null:
		puntos.puntos_cambiaron.connect(_al_cambiar_puntos)
		puntos.llegaron_a_la_meta.connect(func(): _anunciar_gol("¡%d! FIN DEL JUEGO" % puntos.meta, null, puntos.espera_reinicio))
	if arbitro != null:
		arbitro.falta.connect(_al_falta)
		arbitro.toque.connect(_al_toque)
	# los jugadores ya están vestidos un momento después de empezar
	await get_tree().process_frame
	await get_tree().process_frame
	for j in _jugadores():
		if numero_en_la_cabeza:
			CABEZA.poner(j)
		if fichas_jugadores:
			_crear_ficha(j)


func _process(_delta: float) -> void:
	var arquero: Node = null
	for j in _jugadores():
		if j.get("al_arco"):
			arquero = j
	if arquero != _arquero:
		_arquero = arquero
		_arquero_nombre.text = "P%d" % (CABEZA.puesto_de(arquero) + 1) if arquero else "—"
		_arquero_punto.color = CABEZA.color_de(arquero) if arquero else UI.TEXT_DIM
	if arbitro != null:
		_toques.text = str(arbitro.toques_en_cadena)
	if _abajo.visible and Time.get_ticks_msec() - _ultimo_toque_ms > duracion_nombre * 1000.0:
		_abajo.visible = false


func _jugadores() -> Array:
	var lista := get_tree().get_nodes_in_group("jugadores").filter(func(j): return "nombre_jugador" in j)
	lista.sort_custom(func(a, b): return CABEZA.puesto_de(a) < CABEZA.puesto_de(b))  # [online] por puesto (antes por nombre: "PLAYER n")
	return lista


# ---------------------------------------------------------------- lo que pasa
## "por" = quién hizo el gol (viene en el mismo aviso: antes se guardaba aparte, llegaba tarde y salía el del gol ANTERIOR).
func _al_cambiar_puntos(total: int, suma: int, tipo: String, por: Node) -> void:
	_mostrar(total)
	_saltito(_numero)
	if tipo == "":
		return  # volvió a 0 después de la meta
	if suma > 0 and por != null and _fichas.has(por):
		var f: Dictionary = _fichas[por]
		f.goles_n += 1
		f.pts_n += suma
		f.goles.text = str(f.goles_n)
		f.pts.text = "(+%d)" % f.pts_n
		_saltito(f.goles)
	var nombre_tipo := "" if tipo == "normal" else " DE " + tipo.to_upper()
	var texto := "¡GOL%s!  +%d" % [nombre_tipo, suma] if suma > 0 \
			else "¡GOL%s!  SOLO UNA CHILENA TERMINA" % nombre_tipo
	_anunciar_gol(texto, por, duracion_aviso)


func _al_falta(jugador: Node, motivo: String) -> void:
	_falta_titulo.text = "%s AL ARCO" % arbitro.nombre(jugador)
	_falta_titulo.label_settings.font_color = CABEZA.color_de(jugador)
	_falta_motivo.text = motivo.to_upper()
	_texto_aviso += 1
	var mio := _texto_aviso
	_aviso_falta.visible = true
	_aviso_falta.pivot_offset = _aviso_falta.size * 0.5
	_aviso_falta.scale = Vector2(0.6, 0.6)
	create_tween().tween_property(_aviso_falta, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(duracion_aviso_falta).timeout
	if mio == _texto_aviso:
		_aviso_falta.visible = false


func _al_toque(por: Node, golpe: String) -> void:
	if not nombre_con_pelota or por == null:
		return
	_ultimo_toque_ms = Time.get_ticks_msec()
	_abajo_nombre.text = String(por.get("nombre_jugador"))
	_abajo_color.color = CABEZA.color_de(por)
	_abajo_golpe.visible = mostrar_golpe
	_abajo_golpe.text = ("ARQUERO · " if por.get("al_arco") else "") + golpe.to_upper()
	if not _abajo.visible:
		_abajo.visible = true
		_abajo.modulate.a = 0.0
		create_tween().tween_property(_abajo, "modulate:a", 1.0, 0.15)


func _mostrar(total: int) -> void:
	_numero.text = str(total)
	var meta: int = puntos.meta if puntos != null else 25
	var desde_quemar: int = puntos.desde_quemar if puntos != null else 15
	var t := clampf(float(total) / meta, 0.0, 1.0)
	var color := color_lejos.lerp(color_medio, t * 2.0) if t < 0.5 else color_medio.lerp(color_cerca, (t - 0.5) * 2.0)
	_numero.label_settings.font_color = color
	for i in _barra.size():
		var sb := _barra[i].get_theme_stylebox("panel") as StyleBoxFlat
		var lleno := i < total
		var zona_quemar := i >= desde_quemar
		var base := UI.ORANGE if zona_quemar else UI.YELLOW
		sb.bg_color = base if lleno else Color(1, 1, 1, 0.12)


func _anunciar_gol(texto: String, quien: Node, segundos: float) -> void:
	_aviso_titulo.text = texto
	_aviso_quien.visible = quien != null
	if quien:
		_aviso_quien.text = "▌ " + String(quien.get("nombre_jugador"))
		_aviso_quien.label_settings.font_color = UI.INK
	_texto_aviso += 1
	var mio := _texto_aviso
	_aviso.visible = true
	_aviso.pivot_offset = _aviso.size * 0.5
	_aviso.scale = Vector2(1.6, 1.6)
	_aviso.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_aviso, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_aviso, "modulate:a", 1.0, 0.15)
	await get_tree().create_timer(segundos).timeout
	if mio == _texto_aviso:
		create_tween().tween_property(_aviso, "modulate:a", 0.0, 0.25)


func _saltito(c: Control) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := create_tween()
	tw.tween_property(c, "scale", Vector2(1.35, 1.35), 0.08)
	tw.tween_property(c, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- el tablero (chico, arriba a la izquierda)
## Una cajita oscura y semitransparente en la esquina, para no tapar la cancha:
##   12 /25  │ AL ARCO  P4 │ TOQUES 1
##   ▮▮▮▮▮▮▮▮▮▮▮▮▯▯▯▯▯▯▯▯▯▯▯▯▯   (barra fina; del 15 al 24 en naranjo: se quema)
##   P1 0 · P2 1 · P3 0 · P4 0  (goles de cada uno, en su color)
func _crear_tablero() -> void:
	var caja := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, transparencia_tablero)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	caja.add_theme_stylebox_override("panel", sb)
	caja.position = Vector2(16, 14)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	caja.add_child(v)
	# fila 1: puntaje · al arco · toques
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	v.add_child(fila)
	_numero = UI.title("0", tamano_tablero, UI.TEXT)
	fila.add_child(_numero)
	var meta_txt := UI.label("/%d" % (puntos.meta if puntos else 25), int(tamano_tablero * 0.42), UI.TEXT_DIM, UI.FONT_UI)
	meta_txt.size_flags_vertical = Control.SIZE_SHRINK_END
	fila.add_child(meta_txt)
	fila.add_child(_separador())
	var arco := VBoxContainer.new()
	arco.add_theme_constant_override("separation", -4)
	arco.add_child(UI.label("AL ARCO", 11, UI.TEXT_DIM, UI.FONT_UI))
	var ha := HBoxContainer.new()
	ha.add_theme_constant_override("separation", 5)
	_arquero_punto = ColorRect.new()
	_arquero_punto.custom_minimum_size = Vector2(4, 14)
	_arquero_punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ha.add_child(_arquero_punto)
	_arquero_nombre = UI.label("—", 18, UI.TEXT, UI.FONT_UI)
	ha.add_child(_arquero_nombre)
	arco.add_child(ha)
	arco.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(arco)
	fila.add_child(_separador())
	var toques := VBoxContainer.new()
	toques.add_theme_constant_override("separation", -4)
	toques.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toques.add_child(UI.label("TOQUES", 11, UI.TEXT_DIM, UI.FONT_UI))
	_toques = UI.label("0", 18, UI.TEXT, UI.FONT_UI)
	toques.add_child(_toques)
	fila.add_child(toques)
	# fila 2: barra fina de 25
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 2)
	for i in (puntos.meta if puntos else 25):
		var c := Panel.new()
		c.custom_minimum_size = Vector2(6, 3)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_stylebox_override("panel", StyleBoxFlat.new())
		barra.add_child(c)
		_barra.append(c)
	v.add_child(barra)
	# fila 3: goles de cada uno (se llena cuando están los jugadores)
	var fichas := HBoxContainer.new()
	fichas.name = "Fichas"
	fichas.add_theme_constant_override("separation", 10)
	v.add_child(fichas)


func _separador() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.15)
	r.custom_minimum_size = Vector2(1, 26)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


func _crear_ficha(j: Node) -> void:
	var fichas: HBoxContainer = find_child("Fichas", true, false)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.add_child(UI.label("P%d" % (CABEZA.puesto_de(j) + 1), 13, CABEZA.color_de(j), UI.FONT_UI))
	var goles := UI.label("0", 13, UI.TEXT, UI.FONT_UI)
	h.add_child(goles)
	var pts := UI.label("", 11, UI.TEXT_DIM, UI.FONT_UI)  # los puntos que aportó, solo si hizo goles
	pts.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(pts)
	fichas.add_child(h)
	_fichas[j] = {"goles": goles, "pts": pts, "goles_n": 0, "pts_n": 0}


# ---------------------------------------------------------------- avisos
func _crear_aviso_gol() -> void:
	_aviso = _panel(UI.YELLOW, 34, 10)
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_aviso.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aviso.grow_vertical = Control.GROW_DIRECTION_BOTH
	_aviso.position.y -= 40  # bajo el tablero, sobre la cancha
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_aviso.add_child(v)
	_aviso_titulo = UI.title("", 54, UI.INK)
	_aviso_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_aviso_titulo)
	_aviso_quien = UI.title("", 26, UI.INK)
	_aviso_quien.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_aviso_quien)
	_aviso.visible = false
	add_child(_aviso)


func _crear_aviso_falta() -> void:
	_aviso_falta = _panel(Color(0.07, 0.07, 0.08, 0.8), 22, 5, UI.RED)
	_aviso_falta.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_aviso_falta.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aviso_falta.position.y = altura_aviso_falta
	var v := HBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_aviso_falta.add_child(v)
	_falta_titulo = UI.title("", tamano_letra_falta, color_falta)
	_falta_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_falta_titulo)
	_falta_motivo = UI.label("", 16, UI.TEXT, UI.FONT_UI)
	_falta_motivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_falta_motivo)
	_aviso_falta.visible = false
	add_child(_aviso_falta)


## Abajo al centro, como en la tele: barra de color + nombre de quien tiene la pelota + el golpe.
func _crear_abajo() -> void:
	_abajo = _panel(Color(0.07, 0.07, 0.08, 0.85), 18, 6)
	_abajo.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_abajo.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_abajo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_abajo.position.y -= 26
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_abajo.add_child(h)
	_abajo_color = ColorRect.new()
	_abajo_color.custom_minimum_size = Vector2(8, 30)
	_abajo_color.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_abajo_color)
	_abajo_nombre = UI.title("", 30, UI.TEXT)
	h.add_child(_abajo_nombre)
	_abajo_golpe = UI.label("", 18, UI.TEXT_DIM, UI.FONT_UI)
	_abajo_golpe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_abajo_golpe)
	_abajo.visible = false
	add_child(_abajo)


## Caja inclinada como los menús (borde de color arriba).
func _panel(fondo: Color, margen_x: float, margen_y: float, borde: Color = UI.YELLOW) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.skew = Vector2(UI.SKEW, 0)
	sb.content_margin_left = margen_x
	sb.content_margin_right = margen_x
	sb.content_margin_top = margen_y
	sb.content_margin_bottom = margen_y
	sb.border_width_top = 3
	sb.border_color = borde
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p
