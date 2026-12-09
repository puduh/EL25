class_name OptionsPanel
extends PanelContainer
## Pantalla de Opciones (se usa desde el menú principal y desde la pausa). Todo lo que cambias se guarda.

signal closed(quality_changed: bool)

const SENS := [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

var _first: Control
var _quality_start := 0
var _note: Label


func _ready() -> void:
	var sb := StreetUI.panel().get_theme_stylebox("panel")
	add_theme_stylebox_override("panel", sb)
	_quality_start = GameManager.graphics_quality
	var v := StreetUI.column(12)
	add_child(v)
	v.add_child(StreetUI.label("OPCIONES", 44, StreetUI.YELLOW))

	var q := ChoiceRow.make("Calidad gráfica", GameManager.QUALITY_NAMES, GameManager.graphics_quality)
	q.changed.connect(func(i: int) -> void:
		GameManager.graphics_quality = i
		GameManager.save_settings()
		_update_note())
	v.add_child(q)
	_first = q

	var fs := ChoiceRow.make("Pantalla completa", ["No", "Sí"], 1 if GameManager.fullscreen else 0)
	fs.changed.connect(func(i: int) -> void:
		if (i == 1) != GameManager.fullscreen:
			GameManager.toggle_fullscreen()
			fs.index = 1 if GameManager.fullscreen else 0
			fs._refresh())
	v.add_child(fs)

	var names: Array = []
	for n in CameraDirector.MODE_NAMES:
		names.append(String(n).trim_prefix("Cámara "))
	var cam := ChoiceRow.make("Cámara", names, maxi(GameManager.camera_mode, 0))
	cam.changed.connect(func(i: int) -> void:
		GameManager.camera_mode = i
		GameManager.save_settings()
		get_tree().call_group(&"camera_director", &"set_mode", i))  # en el partido, cambia al tiro
	v.add_child(cam)

	var si := SENS.find(GameManager.mouse_sens)
	var sens_names: Array = []
	for x in SENS:
		sens_names.append("x" + String.num(x, 2).replace(".", ","))
	var sens := ChoiceRow.make("Sensibilidad del mouse", sens_names, si if si >= 0 else 2)
	sens.changed.connect(func(i: int) -> void:
		GameManager.mouse_sens = SENS[i]
		GameManager.save_settings())
	v.add_child(sens)

	var vols := [0.0, 0.25, 0.5, 0.65, 0.8, 1.0]
	var vi := 0
	for i in vols.size():
		if absf(vols[i] - GameManager.sound_volume) < absf(vols[vi] - GameManager.sound_volume):
			vi = i
	var vol := ChoiceRow.make("Volumen", ["Sin sonido", "25%", "50%", "65%", "80%", "100%"], vi)
	vol.changed.connect(func(i: int) -> void:
		GameManager.sound_volume = vols[i]
		GameManager.save_settings()
		if SoundBoard.inst:
			SoundBoard.inst.apply_volume())
	v.add_child(vol)

	var fps := ChoiceRow.make("Contador de FPS", ["No", "Sí"], 1 if GameManager.show_fps else 0)
	fps.changed.connect(func(i: int) -> void:
		GameManager.show_fps = i == 1
		GameManager.save_settings()
		get_tree().call_group(&"fps_counter", &"set_shown", i == 1))
	v.add_child(fps)

	_note = StreetUI.label("", 18, StreetUI.TEXT_DIM)
	v.add_child(_note)
	_update_note()

	var back := StreetUI.button("VOLVER", 26, 560)
	back.pressed.connect(_close)
	v.add_child(back)


func open() -> void:
	visible = true
	_quality_start = GameManager.graphics_quality
	_update_note()
	if _first:
		_first.grab_focus()


func _update_note() -> void:
	if _note == null:
		return
	var t := "Se guarda solo. Cámara: también con C · girar con mouse o Q/E."
	if GameManager.graphics_quality != _quality_start and GameManager.in_match():
		t = "La calidad nueva se aplica al reiniciar el partido (R)."
	_note.text = t


func _close() -> void:
	visible = false
	closed.emit(GameManager.graphics_quality != _quality_start)


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
