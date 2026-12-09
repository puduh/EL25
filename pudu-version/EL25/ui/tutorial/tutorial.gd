# tutorial.gd — TUTORIAL: una página por golpe (imagen con sus botones + una línea), justo después del minijuego de dominadas (partida custom).
# Siguiente: A del mando, Dominar de cualquier jugador, Enter o flecha derecha.
# Atrás: B del mando, Pase de cualquier jugador, Retroceso (borrar) o flecha izquierda.
# Saltar todo: Start del mando o Esc. En la última página, "siguiente" también empieza la partida.
# Las páginas (título, imagen y texto) se cambian en el Inspector del nodo raíz; las imágenes están en ui/tutorial/imagenes/.
# Depende de: GameManager (autoload: empieza_al_arco, empezar_con_arquero). Señales: ninguna.
extends Control

## Título de cada página (mismo orden que imagenes y textos).
@export var titulos: PackedStringArray = []
## Imagen de cada página.
@export var imagenes: Array[Texture2D] = []
## Texto corto de cada página.
@export var textos: PackedStringArray = []
## Segundos al empezar en que no se escuchan botones (que el último toque de las dominadas no pase de página).
@export var espera_inicio: float = 0.5

var _pagina: int = 0
var _escuchando: bool = false


func _ready() -> void:
	_mostrar()
	await get_tree().create_timer(espera_inicio).timeout
	_escuchando = true


func _unhandled_input(evento: InputEvent) -> void:
	if not _escuchando or not evento.is_pressed() or evento.is_echo():
		return
	var paso := 0  # 1 = siguiente, −1 = atrás, 99 = saltar todo
	if _es_saltar(evento):
		paso = 99
	elif _es_siguiente(evento):
		paso = 1
	elif _es_atras(evento):
		paso = -1
	if paso == 0:
		return
	get_viewport().set_input_as_handled()  # antes de cambiar de escena
	if paso == 99:
		_terminar()
	else:
		_cambiar(paso)


func _es_saltar(evento: InputEvent) -> bool:
	return (evento is InputEventJoypadButton and evento.button_index == JOY_BUTTON_START) \
			or (evento is InputEventKey and evento.keycode == KEY_ESCAPE)


func _es_siguiente(evento: InputEvent) -> bool:
	if evento is InputEventJoypadButton and evento.button_index == JOY_BUTTON_A:
		return true
	if evento is InputEventKey and evento.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT]:
		return true
	return _accion_de_alguien(evento, "dominar")


func _es_atras(evento: InputEvent) -> bool:
	if evento is InputEventJoypadButton and evento.button_index == JOY_BUTTON_B:
		return true
	if evento is InputEventKey and evento.keycode in [KEY_BACKSPACE, KEY_LEFT]:
		return true
	return _accion_de_alguien(evento, "pasar")


## La acción ("dominar" o "pasar") de cualquiera de los 4 jugadores.
func _accion_de_alguien(evento: InputEvent, accion: String) -> bool:
	for numero in range(1, 5):
		if evento.is_action_pressed("p%d_%s" % [numero, accion]):
			return true
	return false


func _cambiar(paso: int) -> void:
	if _pagina + paso >= titulos.size():
		_terminar()
		return
	_pagina = clampi(_pagina + paso, 0, titulos.size() - 1)
	_mostrar()


func _mostrar() -> void:
	if titulos.is_empty():
		return
	%Titulo.text = titulos[_pagina]
	%Imagen.texture = imagenes[_pagina] if _pagina < imagenes.size() else null
	%Texto.text = textos[_pagina] if _pagina < textos.size() else ""
	%Pagina.text = "%d / %d" % [_pagina + 1, titulos.size()]


func _terminar() -> void:
	_escuchando = false
	GameManager.empezar_con_arquero(GameManager.empieza_al_arco)
