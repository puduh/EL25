# creditos.gd — CRÉDITOS: el equipo y las licencias de lo que usamos (modelos, animaciones, texturas, Godot).
# Se abre ENCIMA de otra pantalla (menú inicial o pausa). Volver, Esc o B del mando la cierran.
# El texto se cambia en el nodo Texto (Inspector → Text). Señales: cerrado.
extends Control

signal cerrado


func _ready() -> void:
	%Volver.pressed.connect(func(): cerrado.emit())
	%Volver.grab_focus()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrado.emit()
