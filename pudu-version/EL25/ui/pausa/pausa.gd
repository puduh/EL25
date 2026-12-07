# pausa.gd — PAUSA de la partida: Esc (teclado) o Start (cualquier mando) la abre y la cierra.
# Congela el juego (get_tree().paused) y muestra: Continuar · Reiniciar · Opciones · Volver al menú.
# Este nodo sigue funcionando con el juego en pausa (Process → Mode = Always).
# Si otro ya pausó el juego (la pantalla final), la tecla no hace nada.
# Depende de: GameManager (autoload) y ui/opciones/opciones.tscn.
extends CanvasLayer

const OPCIONES := preload("res://ui/opciones/opciones.tscn")

## Tecla que pausa (además de Start del mando).
@export var tecla_pausa: Key = KEY_ESCAPE

var _mouse_antes: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _opciones: Node = null


func _ready() -> void:
	visible = false
	%Continuar.pressed.connect(cerrar)
	%Reiniciar.pressed.connect(GameManager.reiniciar_partida)
	%Opciones.pressed.connect(_abrir_opciones)
	%VolverMenu.pressed.connect(GameManager.ir_al_menu)


func _input(evento: InputEvent) -> void:
	var es_tecla: bool = evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == tecla_pausa
	var es_start: bool = evento is InputEventJoypadButton and evento.pressed and evento.button_index == JOY_BUTTON_START
	if not (es_tecla or es_start) or _opciones != null:
		return
	if visible:
		get_viewport().set_input_as_handled()
		cerrar()
	elif not get_tree().paused:
		get_viewport().set_input_as_handled()
		abrir()


func abrir() -> void:
	_mouse_antes = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	visible = true
	%Continuar.grab_focus()


func cerrar() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _mouse_antes


func _abrir_opciones() -> void:
	_opciones = OPCIONES.instantiate()
	add_child(_opciones)
	_opciones.cerrado.connect(func():
		_opciones.queue_free()
		_opciones = null
		%Opciones.grab_focus())
