# controles.gd — Pestaña CONTROLES de Opciones: cada jugador (P1 a P4) cambia sus teclas y los botones de su mando.
# Se elige el jugador arriba; por cada acción hay un botón "Teclado" y uno "Mando": al apretarlo, la siguiente
# tecla o botón queda puesto (Esc cancela). "Restablecer" vuelve a las teclas de siempre (las del proyecto).
# Depende de: GameManager (autoload), que cambia el Mapa de entrada y lo guarda.
extends VBoxContainer

## Nombre que se muestra de cada acción (en el Mapa de entrada son p1_adelante, p1_atras…).
const NOMBRES := {"adelante": "Adelante", "atras": "Atrás", "izquierda": "Izquierda", "derecha": "Derecha",
	"correr": "Correr", "saltar": "Saltar", "dominar": "Dominar", "pasar": "Pase", "rematar": "Remate", "atajar": "Atajar"}
const BOTONES_MANDO := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "Cruz ↑",
	JOY_BUTTON_DPAD_DOWN: "Cruz ↓", JOY_BUTTON_DPAD_LEFT: "Cruz ←", JOY_BUTTON_DPAD_RIGHT: "Cruz →"}
## Un gatillo o stick cuenta como botón cuando se mueve más que esto (0 a 1).
const UMBRAL_STICK := 0.6

var _esperando: Array = []  # [acción, botón de la lista] mientras se espera la tecla nueva


func _ready() -> void:
	for numero in range(1, 5):
		%Jugador.add_item("Jugador %d" % numero)
	%Jugador.item_selected.connect(func(_i): _armar_lista())
	%Restablecer.pressed.connect(func():
		GameManager.restablecer_controles()
		_armar_lista())
	_armar_lista()


func _prefijo() -> String:
	return "p%d_" % (%Jugador.selected + 1)


## Arma las filas: acción | tecla | botón del mando.
func _armar_lista() -> void:
	for hijo in %Lista.get_children():
		hijo.queue_free()
	for titulo in ["Acción", "Teclado", "Mando"]:
		var encabezado := Label.new()
		encabezado.text = titulo
		%Lista.add_child(encabezado)
	for accion in GameManager.ACCIONES:
		var nombre := Label.new()
		nombre.text = NOMBRES[accion]
		%Lista.add_child(nombre)
		for es_mando in [false, true]:
			var boton := Button.new()
			boton.custom_minimum_size.x = 260
			boton.text = _texto(_prefijo() + accion, es_mando)
			boton.pressed.connect(func():
				_esperando = [_prefijo() + accion, boton]
				boton.text = "Aprieta… (Esc cancela)")
			%Lista.add_child(boton)


func _input(evento: InputEvent) -> void:
	if _esperando.is_empty() or not evento.is_pressed() or evento.is_echo():
		return
	var nuevo: InputEvent = null
	if evento is InputEventKey:
		if evento.physical_keycode != KEY_ESCAPE:
			nuevo = InputEventKey.new()
			nuevo.physical_keycode = evento.physical_keycode
	elif evento is InputEventJoypadButton:
		nuevo = InputEventJoypadButton.new()
		nuevo.button_index = evento.button_index
	elif evento is InputEventJoypadMotion and absf(evento.axis_value) > UMBRAL_STICK:
		nuevo = InputEventJoypadMotion.new()
		nuevo.axis = evento.axis
		nuevo.axis_value = signf(evento.axis_value)
	else:
		return
	get_viewport().set_input_as_handled()
	if nuevo != null:
		GameManager.cambiar_control(_esperando[0], nuevo)
	var boton: Button = _esperando[1]
	_esperando = []
	_armar_lista()
	await get_tree().process_frame
	if is_instance_valid(boton):
		%Jugador.grab_focus()


## Texto de lo que hay puesto en una acción: las teclas o los botones del mando, separados por " o ".
func _texto(accion: String, es_mando: bool) -> String:
	var partes: Array = []
	for evento in InputMap.action_get_events(accion):
		if evento is InputEventKey and not es_mando:
			partes.append(OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(evento.physical_keycode)))
		elif evento is InputEventJoypadButton and es_mando:
			partes.append(BOTONES_MANDO.get(evento.button_index, "Botón %d" % evento.button_index))
		elif evento is InputEventJoypadMotion and es_mando:
			partes.append(_texto_eje(evento.axis, evento.axis_value))
	return " o ".join(partes) if not partes.is_empty() else "—"


func _texto_eje(eje: int, valor: float) -> String:
	match eje:
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		JOY_AXIS_LEFT_X:
			return "Stick izq. ←" if valor < 0 else "Stick izq. →"
		JOY_AXIS_LEFT_Y:
			return "Stick izq. ↑" if valor < 0 else "Stick izq. ↓"
	return "Stick der."
