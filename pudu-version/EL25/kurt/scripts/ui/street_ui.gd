class_name StreetUI
extends RefCounted
## Estilo de los menús de EL 25 ("Barrio Pro"): paneles carbón con franja amarilla arriba, placas inclinadas
## amarillas para lo elegido, Anton para títulos y Barlow Condensed para el resto. El mismo estilo está en
## ui/tema.tres (pantallas de Pudú). Todo se arma por código para que un color o tamaño se cambie en un solo lugar.
## Botones: se usan con mouse, teclado (flechas + Enter, Esc = volver) o mando (cruceta/stick + A, B = volver).

const YELLOW := Color(1.0, 0.824, 0.122)     # #FFD21F · foco y acción
const ORANGE := Color(1.0, 0.478, 0.102)     # #FF7A1A · acento
const DARK := Color(0.071, 0.071, 0.078, 0.9)  # carbón #121214
const RED := Color(0.95, 0.25, 0.2)
const INK := Color(0.071, 0.071, 0.078)      # texto sobre amarillo
const TEXT := Color(0.96, 0.95, 0.93)        # tiza #F5F3EE
const TEXT_DIM := Color(0.96, 0.95, 0.93, 0.65)
const SKEW := -0.12
## Colores de cada jugador (P1 a P4).
const PLAYER_COLORS := [Color(1.0, 0.824, 0.122), Color(1.0, 0.478, 0.102), Color(0.184, 0.769, 0.839), Color(0.91, 0.392, 0.604)]
const FONT_TITLE := preload("res://kurt/assets/fonts/Anton-Regular.woff2")
const FONT_UI := preload("res://kurt/assets/fonts/BarlowCondensed-ExtraBold.woff2")
const FONT_TEXT := preload("res://kurt/assets/fonts/BarlowCondensed-SemiBold.woff2")


static func panel(color := DARK, skew := SKEW) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.skew = Vector2(skew, 0)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 18
	sb.content_margin_bottom = 20
	sb.border_width_top = 4
	sb.border_color = YELLOW
	p.add_theme_stylebox_override("panel", sb)
	return p


static func label(text: String, size := 22, color := TEXT, font: Font = FONT_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(3, size / 10)
	ls.outline_color = Color(0, 0, 0, 0.6)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Título grande (Anton).
static func title(text: String, size := 40, color := TEXT) -> Label:
	return label(text, size, color, FONT_TITLE)


## Glifo de un botón del mando: un círculo de color con la letra (A verde, B rojo, X azul, Y amarillo) o una
## etiqueta con borde (LB, RB, START...). Va con su texto al lado: "A  Elegir".
static func hint(button_name: String, text: String, size := 16) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var colors := {"A": Color(0.24, 0.75, 0.35), "B": Color(0.89, 0.27, 0.24), "X": Color(0.23, 0.48, 0.88), "Y": Color(0.95, 0.76, 0.19)}
	var glyph := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	if colors.has(button_name):
		sb.bg_color = colors[button_name]
		sb.set_corner_radius_all(64)
		glyph.custom_minimum_size = Vector2(size * 1.5, size * 1.5)
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_border_width_all(2)
		sb.border_color = Color(TEXT, 0.7)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
	glyph.add_theme_stylebox_override("panel", sb)
	var letter := label(button_name, size - 2 if colors.has(button_name) else size - 4, INK if colors.has(button_name) else TEXT, FONT_UI)
	letter.label_settings.outline_size = 0
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_child(letter)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(glyph)
	var t := label(text, size, TEXT, FONT_TEXT)
	t.label_settings.outline_size = 0
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(t)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return hb


## Botón del menú. Sin foco: texto tiza sobre un velo apenas visible. Con el mouse encima o el foco (teclado/mando):
## placa amarilla inclinada con texto carbón. "font": Anton para las opciones grandes, Barlow para filas chicas.
static func button(text: String, size := 30, width := 420.0, font: Font = FONT_TITLE) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, size * 1.7)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(TEXT, 0.72))
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_hover_pressed_color", INK)
	b.add_theme_constant_override("outline_size", 0)
	var hot := _box(YELLOW)
	hot.shadow_color = Color(YELLOW, 0.22)
	hot.shadow_size = 10
	b.add_theme_stylebox_override("normal", _box(Color(TEXT, 0.0)))
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", _box(YELLOW.darkened(0.12)))
	b.add_theme_stylebox_override("hover_pressed", hot)
	# el mouse encima también le da el foco: así teclado y mouse nunca marcan dos botones distintos
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	# [mixto] sin SoundBoard de Kurt (no es un autoload de Pudú):
	#b.focus_entered.connect(func() -> void: SoundBoard.ui("ui_mover", -8.0))
	#b.pressed.connect(func() -> void: SoundBoard.ui("ui_ok", -6.0))
	return b


static func _box(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.skew = Vector2(SKEW, 0)
	sb.content_margin_left = 26
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	return sb


## Barra de una característica (velocidad, tiro...). value de 0 a 1.
static func stat_bar(title: String, value: float) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var l := label(title, 20, TEXT_DIM)
	l.custom_minimum_size = Vector2(130, 0)
	hb.add_child(l)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(240, 14)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = clampf(value, 0.05, 1.0)
	var fill := StyleBoxFlat.new()
	fill.bg_color = YELLOW
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.15)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(bar)
	return hb


## Sombra para que el texto se lea sobre la cancha: negro a la izquierda que se desvanece a la derecha.
static func side_shade(strength := 0.75) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 0.8])
	g.colors = PackedColorArray([Color(0, 0, 0, strength), Color(0, 0, 0, strength * 0.55), Color(0, 0, 0, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Columna vertical de controles con separación estándar.
static func column(sep := 14) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v
