class_name StreetUI
extends RefCounted
## Estilo de los menús de EL 25: el mismo del marcador (paneles oscuros inclinados con franja amarilla).
## Todo se arma por código para que cambiar un color o tamaño se haga en un solo lugar.
## Botones: se usan con mouse, teclado (flechas + Enter, Esc = volver) o mando (cruceta/stick + A, B = volver).

const YELLOW := Color(1.0, 0.82, 0.1)
const DARK := Color(0.06, 0.06, 0.07, 0.86)
const RED := Color(0.95, 0.25, 0.2)
const TEXT := Color(1, 1, 1)
const TEXT_DIM := Color(1, 1, 1, 0.65)
const SKEW := -0.12


static func panel(color := DARK, skew := SKEW) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.skew = Vector2(skew, 0)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 18
	sb.content_margin_bottom = 20
	sb.border_width_left = 6
	sb.border_color = YELLOW
	p.add_theme_stylebox_override("panel", sb)
	return p


static func label(text: String, size := 22, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 7)
	ls.outline_color = Color(0, 0, 0, 0.9)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Botón grande del menú. Al pasar el mouse o tener el foco (teclado/mando) se pinta amarillo.
static func button(text: String, size := 30, width := 420.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(width, size * 1.9)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.08, 0.08))
	b.add_theme_color_override("font_focus_color", Color(0.08, 0.08, 0.08))
	b.add_theme_color_override("font_pressed_color", Color(0.08, 0.08, 0.08))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.08, 0.08, 0.08))
	b.add_theme_constant_override("outline_size", 0)
	var normal := _box(DARK, YELLOW)
	var hot := _box(YELLOW, Color.WHITE)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", _box(YELLOW.darkened(0.15), Color.WHITE))
	b.add_theme_stylebox_override("hover_pressed", hot)
	# el mouse encima también le da el foco: así teclado y mouse nunca marcan dos botones distintos
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	# [mixto] sin SoundBoard de Kurt (no es un autoload de Pudú):
	#b.focus_entered.connect(func() -> void: SoundBoard.ui("ui_mover", -8.0))
	#b.pressed.connect(func() -> void: SoundBoard.ui("ui_ok", -6.0))
	return b


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.skew = Vector2(SKEW, 0)
	sb.border_width_left = 6
	sb.border_color = border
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
