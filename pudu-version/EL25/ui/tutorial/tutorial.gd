# tutorial.gd — TUTORIAL: una página por golpe (imagen con sus botones + una línea), justo después del minijuego de dominadas (partida custom).
# Siguiente: A del mando, Dominar de cualquier jugador, Enter o flecha derecha.
# Atrás: B del mando, Pase de cualquier jugador, Retroceso (borrar) o flecha izquierda.
# Saltar todo: Start del mando o Esc. En la última página, "siguiente" también empieza la partida.
# Las páginas (título, imagen y texto) se cambian en el Inspector del nodo raíz; las imágenes están en ui/tutorial/imagenes/.
# [mixto-kurt] Con el estilo de los menús de Kurt (StreetUI) y las imágenes con el gráfico actual.
# [mixto-kurt] "Pantalla de carga" (prendida): en vez de pasar todas las páginas, muestra UNA al azar con una barra de
#   carga y la partida empieza sola (A, Dominar o Start la empiezan antes). Apagada = el tutorial de antes, página por página.
# Depende de: GameManager (autoload: empieza_al_arco, empezar_con_arquero) y StreetUI (kurt/). Señales: ninguna.
extends Control

const UI := preload("res://kurt/scripts/ui/street_ui.gd")

## Título de cada página (mismo orden que imagenes y textos).
@export var titulos: PackedStringArray = []
## Imagen de cada página.
@export var imagenes: Array[Texture2D] = []
## Texto corto de cada página.
@export var textos: PackedStringArray = []
## Segundos al empezar en que no se escuchan botones (que el último toque de las dominadas no pase de página).
@export var espera_inicio: float = 0.5
## [mixto-kurt] Prendido: una página al azar, como pantalla de carga, y la partida empieza sola. Apagado = todas las páginas.
@export var pantalla_de_carga: bool = true
## Segundos que dura la pantalla de carga.
@export var segundos_carga: float = 4.0

var _pagina: int = 0
var _escuchando: bool = false
var _terminado: bool = false


func _ready() -> void:
	_estilo_barrio()
	if pantalla_de_carga and not titulos.is_empty():
		_pagina = randi() % titulos.size()
	_mostrar()
	if pantalla_de_carga:
		_cargar()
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
	if paso == 99 or (pantalla_de_carga and paso == 1):
		_terminar()
	elif pantalla_de_carga:
		return  # en la pantalla de carga no se cambia de página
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
	%Titulo.text = titulos[_pagina].to_upper()
	%Imagen.texture = imagenes[_pagina] if _pagina < imagenes.size() else null
	%Texto.text = textos[_pagina] if _pagina < textos.size() else ""
	%Pagina.text = "%d / %d" % [_pagina + 1, titulos.size()]


## [mixto-kurt] Mismo estilo que los menús ("Barrio Pro" de Kurt): fondo carbón, título amarillo en Anton y textos en
## Barlow. Solo se ve distinto; las páginas y los botones no cambian. (Las imágenes las saca kurt/tools/captura_tutorial.gd.)
func _estilo_barrio() -> void:
	$Fondo.color = UI.INK
	var ajustes := [[%Titulo, UI.FONT_TITLE, 56, UI.YELLOW], [%Texto, UI.FONT_TEXT, 30, UI.TEXT],
			[$Columna/Abajo/Ayuda, UI.FONT_UI, 22, UI.TEXT_DIM], [%Pagina, UI.FONT_UI, 22, UI.YELLOW]]
	for a in ajustes:
		var etiqueta: Label = a[0]
		var letra := LabelSettings.new()
		letra.font = a[1]
		letra.font_size = a[2]
		letra.font_color = a[3]
		etiqueta.label_settings = letra


## [mixto-kurt] Barra de carga (simulada) bajo la imagen; al llenarse, empieza la partida.
func _cargar() -> void:
	%Pagina.visible = false
	$Columna/Abajo/Ayuda.text = "Cargando…   ·   A o Dominar: empezar ya"
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size.y = 10
	$Columna.add_child(barra)
	$Columna.move_child(barra, $Columna/Abajo.get_index())
	var t := create_tween()
	t.tween_property(barra, "value", barra.max_value, segundos_carga)
	t.tween_callback(_terminar)


func _terminar() -> void:
	if _terminado:
		return  # la barra y un botón no la empiezan dos veces
	_terminado = true
	_escuchando = false
	GameManager.empezar_con_arquero(GameManager.empieza_al_arco)
