class_name ChoiceRow
extends Button
## Fila "Nombre:   ◀ valor ▶" para elegir entre opciones. Es un solo botón, así funciona igual con
## mouse (clic = siguiente; clic en la mitad izquierda = anterior), teclado (← →, Enter) y mando (cruceta, A).

signal changed(index: int)

var title := ""
var choices: Array = []
var index := 0


static func make(title_text: String, options: Array, current: int, width := 560.0) -> ChoiceRow:
	var r := ChoiceRow.new()
	r.title = title_text
	r.choices = options
	r.index = clampi(current, 0, maxi(options.size() - 1, 0))
	var styled := StreetUI.button("", 24, width, StreetUI.FONT_UI)
	r.add_theme_font_override("font", StreetUI.FONT_UI)
	# copia el estilo del botón del menú
	var normal := (styled.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
	normal.bg_color = Color(StreetUI.TEXT, 0.07)  # una fila de opción sí muestra su caja aunque no tenga el foco
	r.add_theme_stylebox_override("normal", normal)
	for t in ["hover", "focus", "pressed", "hover_pressed"]:
		r.add_theme_stylebox_override(t, styled.get_theme_stylebox(t))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		r.add_theme_color_override(c, styled.get_theme_color(c))
	r.add_theme_font_size_override("font_size", 24)
	r.custom_minimum_size = styled.custom_minimum_size
	r.alignment = HORIZONTAL_ALIGNMENT_LEFT
	r.focus_mode = Control.FOCUS_ALL
	styled.free()
	r.mouse_entered.connect(func() -> void: r.grab_focus())
	# [mixto] sin SoundBoard de Kurt (no es autoload de Pudú)
	r._refresh()
	return r


func _ready() -> void:
	gui_input.connect(_on_gui_input)


func _refresh() -> void:
	var v := String(choices[index]) if not choices.is_empty() else "—"
	text = "%s   ◀  %s  ▶" % [title, v]


func step(d: int) -> void:
	if choices.is_empty():
		return
	index = wrapi(index + d, 0, choices.size())
	_refresh()
	changed.emit(index)


func _on_gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left"):
		step(-1)
		accept_event()
	elif e.is_action_pressed("ui_right"):
		step(1)
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		# mitad izquierda = anterior, mitad derecha = siguiente
		step(-1 if e.position.x < size.x * 0.5 else 1)
		accept_event()


func _pressed() -> void:
	# Enter / A del mando: siguiente (el clic del mouse ya lo maneja _on_gui_input)
	step(1)
