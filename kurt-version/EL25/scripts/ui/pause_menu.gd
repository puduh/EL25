class_name PauseMenu
extends CanvasLayer
## Menú de pausa (Esc o Start): Continuar · Reiniciar · Opciones · Menú principal.
## Funciona con el juego en pausa (process_mode ALWAYS). La pausa la maneja GameManager.

var _root: Control
var _main: Control
var _options: OptionsPanel


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	# centrado: así no tapa el marcador ni los avisos
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var p := StreetUI.panel()
	center.add_child(p)
	var v := StreetUI.column(14)
	p.add_child(v)
	v.add_child(StreetUI.label("PAUSA", 54, StreetUI.YELLOW))
	var items := [["CONTINUAR", func() -> void: GameManager.set_paused(false)],
		["REINICIAR", GameManager.restart_match],
		["OPCIONES", _open_options],
		["MENÚ PRINCIPAL", func() -> void: GameManager.go_to_menu()]]
	for it in items:
		var b := StreetUI.button(it[0], 28, 460)
		b.pressed.connect(it[1])
		v.add_child(b)
	_main = p

	_options = OptionsPanel.new()
	_options.visible = false
	_options.closed.connect(func(_q: bool) -> void:
		_main.visible = true
		_focus_first())
	center.add_child(_options)

	_root.visible = false
	GameManager.pause_changed.connect(_on_pause)


func _on_pause(on: bool) -> void:
	_root.visible = on
	_options.visible = false
	_main.visible = true
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_focus_first()


func _open_options() -> void:
	_main.visible = false
	_options.open()


func _focus_first() -> void:
	for c in _main.find_children("*", "Button", true, false):
		(c as Button).grab_focus()
		return
