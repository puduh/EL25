# partida_prueba.gd — Raíz de la escena de prueba (Testing3d). Las reglas están en sus hijos:
#   Arbitro (arbitro_25.gd) decide · Puntos (puntos_25.gd) cuenta · Marcador (marcador_25.gd) muestra al jugador
#   · PanelDebug (panel_partida.gd) muestra datos para depurar.
# Este script solo maneja dos interruptores:
#   1) AYUDAS VISUALES (debug, tecla Retroceso = la de borrar): todo lo del grupo "ayudas_visuales" (panel de texto,
#      zonas de colores) se prende o apaga junto. Apagadas, se ve el juego "como juego": queda el marcador, el aviso
#      de falta, el anillo de carga y estamina y el destello, que son parte del juego.
#   2) CÁMARAS (F2 o Select/Back del mando): pasa a la siguiente Camera3D de la escena, en el orden del árbol.
# Y si la partida viene ARMADA DESDE EL MENÚ (GameManager.partida_lista), al entrar: cada humano toma un personaje
# (al azar), con su prefijo de teclas y su mando; los demás personajes los juega la IA; empieza la cámara elegida
# y las ayudas visuales apagadas. Abierta directo con F6, la escena queda tal como está en el editor.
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


## Antes de que los jugadores arranquen (su _ready), así la IA y el Control parten ya configurados.
func _enter_tree() -> void:
	if not GameManager.partida_lista:
		return
	mostrar_ayudas = false
	var cuerpos: Array = []
	var con_camaras: Node = null  # el jugador del que cuelgan las cámaras 1A y 3.ª persona (pj)
	for hijo in get_children():
		if hijo.has_node("Camara1a") or hijo.has_node("Camara3aPersona"):
			con_camaras = hijo
		if hijo.has_node("Control") and hijo.has_node("IA"):
			cuerpos.append(hijo)
	if GameManager.personajes_al_azar:
		cuerpos.shuffle()
	var cpu := 0
	for i in cuerpos.size():
		var cuerpo: Node = cuerpos[i]
		var humano: Dictionary = GameManager.humanos[i] if i < GameManager.humanos.size() else {}
		cuerpo.get_node("IA").activa = humano.is_empty()
		if humano.is_empty():
			cpu += 1
			cuerpo.nombre_jugador = "CPU %d" % cpu
		else:
			cuerpo.nombre_jugador = "PLAYER %s" % humano.prefijo.substr(1, 1)
			cuerpo.get_node("Control").prefijo = humano.prefijo
			cuerpo.get_node("Control").mando = humano.mando if humano.mando >= 0 else 90
			if i == 0 and con_camaras != null and con_camaras != cuerpo:
				_mover_camaras(con_camaras, cuerpo)


## Las cámaras 1A y 3.ª persona pasan al personaje del primer jugador humano (mismo lugar relativo).
func _mover_camaras(desde: Node, hacia: Node) -> void:
	for nombre in ["Camara1a", "Camara3aPersona"]:
		var camara := desde.get_node_or_null(nombre)
		if camara != null:
			for nodo in [camara] + camara.find_children("*", "", true, false):
				nodo.owner = null  # solo durante el juego: así Godot no reclama al cambiarla de jugador
			camara.reparent(hacia, false)  # false = conserva su posición relativa al jugador


func _ready() -> void:
	_poner_camara_inicial()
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


## Prende la cámara elegida en el menú (la Camera3D que cuelga del nodo con ese nombre).
func _poner_camara_inicial() -> void:
	if not GameManager.partida_lista or GameManager.camara_inicial == "":
		return
	var rig := find_child(GameManager.camara_inicial, false, false)
	if rig != null:
		var camaras := rig.find_children("*", "Camera3D", true, false)
		if not camaras.is_empty():
			(camaras[0] as Camera3D).current = true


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
