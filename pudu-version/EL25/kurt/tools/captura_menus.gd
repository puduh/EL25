# captura_menus.gd — (mixto-kurt) Fotos de los menús con el estilo "Barrio Pro", para revisarlos sin abrir el juego.
#   Godot --path . res://kurt/tools/captura_menus.tscn -- --salida=/tmp/menus
# Saca: inicio, ARMA TU PARTIDO, opciones encima, elegir jugadores y la pantalla de carga. No toca nada del juego.
extends Node

var _salida := "/tmp/menus"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			_salida = a.substr(9)
	DirAccess.make_dir_recursive_absolute(_salida)
	var solo := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--solo="):
			solo = a.substr(7)
	if solo == "ropa":
		await _ropa()
		get_tree().quit()
		return
	if solo == "colores":
		await _colores()
		get_tree().quit()
		return
	if solo == "dominadas":
		await _dominadas()
		get_tree().quit()
		return
	if solo == "tutorial":  # [mixto-kurt] imágenes del tutorial (captura_tutorial.gd)
		var tutorial: Node = load("res://kurt/tools/captura_tutorial.gd").new()
		add_child(tutorial)
		await tutorial.sacar(_salida)
		get_tree().quit()
		return
	if solo == "revision":  # [mixto-kurt] tutorial, Crea tu jugador (1 jugador) y el minijuego de patadas
		await _revision()
		get_tree().quit()
		return
	if solo == "parpadeo":  # [mixto] Crea tu jugador sin flashazo + los que esperan en las dominadas
		await _parpadeo()
		get_tree().quit()
		return
	if solo == "pantallas":
		await _pantallas()
		get_tree().quit()
		return
	var escena: PackedScene = load("res://ui/menu_kurt/menu_kurt.tscn")
	escena.get_state()  # (carga el script)
	load("res://ui/menu_kurt/menu_kurt.gd").set("_ya_abierto", true)  # sin la cortina de carga del arranque
	var menu: Node = escena.instantiate()
	add_child(menu)
	await _esperar(90)
	await _foto("1_inicio")
	menu.call("_mostrar", "jugar")
	await _esperar(110)
	await _foto("2_arma_tu_partido")
	menu.call("_mostrar", "inicio")
	await _esperar(20)
	var botones: Array = menu.find_children("*", "Button", true, false)
	for b in botones:
		if (b as Button).text == "OPCIONES":
			(b as Button).emit_signal("pressed")
			break
	await _esperar(30)
	await _foto("3_opciones")
	menu.queue_free()
	await _esperar(5)
	var elegir: Node = load("res://ui/elegir_jugadores/elegir_jugadores.tscn").instantiate()
	add_child(elegir)
	await _esperar(30)
	await _foto("4_elegir_jugadores")
	elegir.queue_free()
	var carga = load("res://ui/pantalla_carga/pantalla_carga.gd")
	carga.tapar("Valparaíso")
	await _esperar(20)
	await _foto("5_carga")
	get_tree().quit()


func _esperar(cuadros: int) -> void:
	for i in cuadros:
		await get_tree().process_frame


func _foto(nombre: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_salida, nombre])
	print("FOTO ", nombre)


## Elegir jugadores (3 juegan, P1 entró), Crea tu jugador y la previa del partido.
func _pantallas() -> void:
	var elegir: Node = load("res://ui/elegir_jugadores/elegir_jugadores.tscn").instantiate()
	add_child(elegir)
	await _esperar(5)
	elegir.call("_elegir_cantidad", 3)
	await _esperar(20)
	elegir.call("_unir", "p1_", -1)
	elegir.call("_unir", "p2_", 0)
	await _esperar(10)
	await _foto("6_elegir_paso2")
	elegir.queue_free()
	var custom: Node = load("res://ui/personajes_custom/personajes_custom.tscn").instantiate()
	add_child(custom)
	await _esperar(60)
	await _foto("7_crea_tu_jugador")
	custom.queue_free()
	await _esperar(5)
	var partido: Node = load("res://Testing3d.tscn").instantiate()
	add_child(partido)
	await _esperar(60)
	var carga = load("res://ui/pantalla_carga/pantalla_carga.gd").new()
	carga.call("_armar", "La Joya del Pacífico, Valparaíso")
	carga.set("_escena", "res://Testing3d.tscn")
	carga.set("_fase", 3)
	add_child(carga)
	carga.call("_armar_previa")
	await _esperar(20)
	await _foto("8_previa")


## [mixto-kurt] Para revisar la ronda del 2026-12-10: tutorial, Crea tu jugador con 1 jugador y el castigo de patadas.
func _revision() -> void:
	var tutorial: Node = load(GameManager.TUTORIAL).instantiate()
	add_child(tutorial)
	await _esperar(20)
	await _foto("r1_tutorial")
	tutorial.queue_free()
	GameManager.humanos = [{"prefijo": "p1_", "mando": -1}]
	var custom: Node = load(GameManager.PERSONAJES_CUSTOM).instantiate()
	add_child(custom)
	await _esperar(60)
	await _foto("r2_crea_tu_jugador")
	custom.queue_free()
	GameManager.cancha = "Calle"
	var patadas: Node = load(GameManager.MINIJUEGO_PATADAS).instantiate()
	add_child(patadas)
	await _esperar(150)
	await _foto("r3_patadas_espera")
	await _esperar(900)
	await _foto("r4_patadas_turno")
	GameManager.cancha = ""


## [mixto] Crea tu jugador: cuadro a cuadro al cambiar Color de pelo (no debe verse otra polera ni un hueco);
## después, los que esperan en las dominadas (fotos separadas: cada uno con sus gestos, a destiempo).
func _parpadeo() -> void:
	GameManager.humanos = [{"prefijo": "p1_", "mando": -1}]
	var custom: Node = load(GameManager.PERSONAJES_CUSTOM).instantiate()
	add_child(custom)
	await _esperar(60)
	custom.call("_cambiar", "Color de pelo", 1)
	for i in 8:
		await _foto("f%d" % i)
	custom.queue_free()
	GameManager.cancha = "Barrio"
	var mini: Node = load(GameManager.MINIJUEGO_DOMINADAS).instantiate()
	add_child(mini)
	for i in 4:
		await _esperar(90)
		await _foto("d%d" % i)
	GameManager.cancha = ""


## El minijuego de dominadas en cada cancha (la de la partida).
func _dominadas() -> void:
	for nombre in GameManager.canchas_disponibles():
		GameManager.cancha = nombre
		var mini: Node = load(GameManager.MINIJUEGO_DOMINADAS).instantiate()
		add_child(mini)
		await _esperar(60)
		await _foto("dominadas_" + nombre.get_slice(" ", 0).to_lower())
		mini.queue_free()
		await _esperar(5)
	GameManager.cancha = ""
	GameManager.cancha_de_esta_partida = ""


## Crea tu jugador con colores cambiados: [personaje, camiseta, color de pelo, piel] (índices de las filas).
func _colores() -> void:
	var custom: Node = load("res://ui/personajes_custom/personajes_custom.tscn").instantiate()
	add_child(custom)
	await _esperar(30)
	var pruebas := [[0, 0, 0, 0], [0, 2, 4, 2], [1, 9, 0, 4], [2, 4, 5, 1], [3, 10, 3, 5], [4, 11, 6, 0]]
	for i in pruebas.size():
		var p: Array = pruebas[i]
		var elegido: Dictionary = custom.get("_elegido")[0]
		elegido.merge({"Personaje": p[0], "Camiseta": p[1], "Color de pelo": p[2], "Piel": p[3]}, true)
		custom.call("_mostrar")
		await _esperar(40)
		await _foto("color_%d" % i)


## Crea tu jugador con ropa distinta en cada personaje: [personaje, polera, pantalón, zapatos, sombrero, barba] (índices).
func _ropa() -> void:
	var custom: Node = load("res://ui/personajes_custom/personajes_custom.tscn").instantiate()
	add_child(custom)
	await _esperar(30)
	var pruebas := [[0, 6, 2, 6, 1, 0], [1, 1, 3, 2, 0, 2], [2, 8, 0, 7, 0, 3], [3, 4, 5, 1, 0, 1], [4, 7, 0, 4, 2, 0], [5, 2, 1, 5, 0, 2]]
	for i in pruebas.size():
		var p: Array = pruebas[i]
		var elegido: Dictionary = custom.get("_elegido")[0]
		elegido.merge({"Personaje": p[0], "Polera": p[1], "Pantalón": p[2], "Zapatos": p[3], "Sombrero": p[4], "Barba": p[5]}, true)
		custom.call("_mostrar")
		await _esperar(40)
		await _foto("ropa_%d" % i)
