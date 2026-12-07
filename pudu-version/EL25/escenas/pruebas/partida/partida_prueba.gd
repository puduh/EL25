# partida_prueba.gd — Raíz de la escena de prueba (Testing3d). Las reglas están en sus hijos:
#   Arbitro (arbitro_25.gd) decide · Puntos (puntos_25.gd) cuenta · Marcador (marcador_25.gd) muestra al jugador
#   · PanelDebug (panel_partida.gd) muestra datos para depurar.
# Este script solo maneja dos interruptores:
#   1) AYUDAS VISUALES (debug, tecla Retroceso = la de borrar): todo lo del grupo "ayudas_visuales" (panel de texto,
#      zonas de colores) se prende o apaga junto. Apagadas, se ve el juego "como juego": queda el marcador, el aviso
#      de falta, el anillo de carga y estamina y el destello, que son parte del juego.
#   2) CÁMARAS (F2 o Select/Back del mando): pasa a la siguiente Camera3D de la escena, en el orden del árbol.
extends Node3D

## Casilla única para ver u ocultar todas las ayudas visuales al empezar.
@export var mostrar_ayudas: bool = true
## Tecla para prenderlas y apagarlas mientras se juega.
@export var tecla_ayudas: Key = KEY_BACKSPACE

@export_group("Cámaras")
## Tecla para pasar a la siguiente cámara.
@export var tecla_camara: Key = KEY_F2
## Botón del mando (cualquier mando) para pasar a la siguiente cámara. Por defecto: Select/Back/View.
@export var boton_camara: JoyButton = JOY_BUTTON_BACK


func _ready() -> void:
	# Al final del primer ciclo: así cada ayuda ya entró a su grupo.
	_aplicar_ayudas.call_deferred()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo:
		if evento.keycode == tecla_ayudas:
			mostrar_ayudas = not mostrar_ayudas
			_aplicar_ayudas()
		elif evento.keycode == tecla_camara:
			siguiente_camara()
	elif evento is InputEventJoypadButton and evento.pressed and evento.button_index == boton_camara:
		siguiente_camara()


func _aplicar_ayudas() -> void:
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		ayuda.visible = mostrar_ayudas


## Prende la cámara que sigue a la actual (después de la última vuelve a la primera).
func siguiente_camara() -> void:
	var camaras := find_children("*", "Camera3D", true, false)
	if camaras.is_empty():
		return
	var actual := camaras.find(get_viewport().get_camera_3d())
	(camaras[(actual + 1) % camaras.size()] as Camera3D).current = true
