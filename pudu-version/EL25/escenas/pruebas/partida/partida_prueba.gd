# partida_prueba.gd — Raíz de la escena de prueba (Testing3d). Las reglas están en sus hijos:
#   Arbitro (arbitro_25.gd) decide · Puntos (puntos_25.gd) cuenta · Marcador (marcador_25.gd) muestra al jugador
#   · PanelDebug (panel_partida.gd) muestra datos para depurar.
# Este script solo maneja el interruptor de AYUDAS VISUALES (debug): todo lo que está en el grupo
# "ayudas_visuales" (zonas de colores, panel de datos, contador de dominadas) se prende o apaga junto.
extends Node3D

## Casilla única para ver u ocultar todas las ayudas visuales al empezar.
@export var mostrar_ayudas: bool = true
## Tecla para prenderlas y apagarlas mientras se juega.
@export var tecla_ayudas: Key = KEY_F1


func _ready() -> void:
	# Al final del primer ciclo: así cada ayuda ya entró a su grupo.
	_aplicar_ayudas.call_deferred()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == tecla_ayudas:
		mostrar_ayudas = not mostrar_ayudas
		_aplicar_ayudas()


func _aplicar_ayudas() -> void:
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		ayuda.visible = mostrar_ayudas
