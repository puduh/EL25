extends Node
## InputManager (autoload): crea el mapa de controles y lo separa por jugador.
##
## El Input Map de Godot es GLOBAL: "shoot" se activaría con cualquier mando.
## Por eso, para cada jugador humano creamos acciones con prefijo
## ("p0_shoot", "p1_shoot"...) que solo escuchan SU dispositivo.
##
## Un jugador solo = teclado + primer mando. Con varios (Fase 6), cada uno usa SU dispositivo:
## el del teclado solo el teclado (y el mouse), cada mando solo el suyo. Ver configure_players().

const BASE_ACTIONS := [
	"move_up", "move_down", "move_left", "move_right",
	"sprint", "pass", "shoot", "lob_shot", "skill", "call_ball",
]

## Teclas por defecto del jugador 0.
const KEYS := {
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT], "pass": [KEY_J], "shoot": [KEY_K], "lob_shot": [KEY_L],
	"skill": [KEY_I], "call_ball": [KEY_SPACE],
}
## Botones de mando (diseño tipo Xbox; Godot traduce PlayStation/Nintendo).
const PAD_BUTTONS := {
	"sprint": [JOY_BUTTON_RIGHT_SHOULDER], "pass": [JOY_BUTTON_A], "shoot": [JOY_BUTTON_B],
	"lob_shot": [JOY_BUTTON_X], "skill": [JOY_BUTTON_Y], "call_ball": [JOY_BUTTON_LEFT_SHOULDER],
}
const PAD_AXES := {
	"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
}
## Acciones generales (no son de un jugador).
const GLOBAL_KEYS := {
	"camera_toggle": [KEY_C], "camera_left": [KEY_Q], "camera_right": [KEY_E], "restart_match": [KEY_R], "pause_game": [KEY_ESCAPE, KEY_P],
	"difficulty_cycle": [KEY_F2], "quality_cycle": [KEY_F3], "fps_toggle": [KEY_F4], "fullscreen_toggle": [KEY_F11],
}

signal device_changed(device: int, connected: bool)


func _ready() -> void:
	for a in GLOBAL_KEYS:
		_ensure_action(a)
		for k in GLOBAL_KEYS[a]:
			_add_key(a, k)
	var start := InputEventJoypadButton.new()
	start.button_index = JOY_BUTTON_START
	InputMap.action_add_event("pause_game", start)
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_BACK
	InputMap.action_add_event("camera_toggle", back)
	setup_player(0, true, 0)
	Input.joy_connection_changed.connect(_on_joy_changed)


## Crea las acciones "p<slot>_<acción>" para un jugador.
## use_keyboard: si este jugador también usa el teclado. pad_device: número de mando (-1 = ninguno).
func setup_player(slot: int, use_keyboard: bool, pad_device: int) -> void:
	for base in BASE_ACTIONS:
		var a := action_name(slot, base)
		_ensure_action(a)
		InputMap.action_erase_events(a)
		if use_keyboard and KEYS.has(base):
			for k in KEYS[base]:
				_add_key(a, k)
		if pad_device >= 0:
			if PAD_BUTTONS.has(base):
				for b in PAD_BUTTONS[base]:
					var ev := InputEventJoypadButton.new()
					ev.button_index = b
					ev.device = pad_device
					InputMap.action_add_event(a, ev)
			if PAD_AXES.has(base):
				var m := InputEventJoypadMotion.new()
				m.axis = PAD_AXES[base][0]
				m.axis_value = PAD_AXES[base][1]
				m.device = pad_device
				InputMap.action_add_event(a, m)


## Asigna los controles a cada jugador humano. players = [{"device": -1 (teclado) o nº de mando}, ...].
func configure_players(players: Array) -> void:
	_mouse_slot = -1
	for i in GameManager.MAX_HUMANS:
		if i >= players.size():
			setup_player(i, false, -1)  # sin controles: nadie maneja ese número
			continue
		var dev := int(players[i]["device"])
		if players.size() == 1:
			# uno solo: teclado y primer mando juntos (si eligió un mando, ese mando + teclado)
			setup_player(0, true, dev if dev >= 0 else 0)
			_mouse_slot = 0
		else:
			setup_player(i, dev == GameManager.KEYBOARD, dev)
			if dev == GameManager.KEYBOARD:
				_mouse_slot = i


var _mouse_slot := 0


## ¿Este jugador usa el mouse? (solo el del teclado)
func slot_uses_mouse(slot: int) -> bool:
	return slot == _mouse_slot


## "Mando de PlayStation", "Mando de Xbox"... para mostrar en la sala.
func pad_label(device: int) -> String:
	if device < 0:
		return "Teclado"
	var n := Input.get_joy_name(device).to_lower()
	if n.contains("ps") or n.contains("dualsense") or n.contains("dualshock") or n.contains("playstation") or n.contains("sony"):
		return "Mando PlayStation %d" % (device + 1)
	if n.contains("xbox") or n.contains("xinput"):
		return "Mando Xbox %d" % (device + 1)
	return "Mando %d" % (device + 1)


func action_name(slot: int, base: String) -> String:
	return "p%d_%s" % [slot, base]


## Stick o teclas de un jugador, de -1 a 1 (y positivo = hacia abajo de la pantalla).
func get_move(slot: int) -> Vector2:
	return Input.get_vector(action_name(slot, "move_left"), action_name(slot, "move_right"),
		action_name(slot, "move_up"), action_name(slot, "move_down"))


func pressed(slot: int, base: String) -> bool:
	return Input.is_action_pressed(action_name(slot, base))


func just_pressed(slot: int, base: String) -> bool:
	return Input.is_action_just_pressed(action_name(slot, base))


func connected_pads() -> Array[int]:
	return Input.get_connected_joypads()


func _on_joy_changed(device: int, connected: bool) -> void:
	device_changed.emit(device, connected)


func _ensure_action(a: String) -> void:
	if not InputMap.has_action(a):
		InputMap.add_action(a, 0.25)


func _add_key(a: String, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(a, ev)
