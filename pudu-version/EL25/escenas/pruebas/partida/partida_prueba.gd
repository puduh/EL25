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
# PARTIDA CUSTOM: los personajes no se sortean (puesto 1 = pj, 2 = pj2…), cada uno como lo armaron, y
# empieza al arco el que perdió el minijuego de dominadas (cambia de lugar con el que estaba al arco).
# El que perdió la partida anterior (GameManager.perdedor) juega con la etiqueta "WEON PENCA" sobre la cabeza.
# CANCHA: si la partida viene del menú, cambia el nodo "Cancha" por la de GameManager.cancha (vacía = una al azar).
# Siempre anota en GameManager.participantes quién jugó y cómo se ve (para el minijuego de patadas).
# [online] Si viene de una sala online, cada PC maneja su puesto y agrega RedPartida (escenas/pruebas/red/red_partida.gd).
extends Node3D

const PRIMERA_PERSONA := preload("res://kurt/scripts/camera/primera_persona_kurt.gd")
const TERCERA_PERSONA := preload("res://kurt/scripts/camera/tercera_persona_sigue_pelota.gd")
const SEGUIR_PELOTA := preload("res://escenas/pruebas/partida/seguir_pelota.gd")  # [mixto]
const MARCADOR_PELOTA := preload("res://escenas/pruebas/feedback/marcador_pelota.gd")  # flecha sobre la pelota
const RED_PARTIDA := preload("res://escenas/pruebas/red/red_partida.gd")  # [online]

## Casilla única para ver u ocultar todas las ayudas visuales al empezar.
@export var mostrar_ayudas: bool = true
## Tecla para prenderlas y apagarlas mientras se juega.
@export var tecla_ayudas: Key = KEY_BACKSPACE

## Etiqueta que lleva sobre la cabeza el que perdió la partida anterior, y su altura (m sobre el centro del cuerpo).
@export var etiqueta_perdedor: String = "WEON PENCA"
@export var altura_etiqueta: float = 1.25

## Flechita sobre la pelota para no perderla nunca (se ve aunque algo la tape; en el borde si sale de la pantalla).
@export var flecha_de_la_pelota: bool = true

@export_group("Cámaras")
## Tecla para pasar a la siguiente cámara.
@export var tecla_camara: Key = KEY_F2
## Botón del mando (cualquier mando) para pasar a la siguiente cámara. Por defecto: Select/Back/View.
@export var boton_camara: JoyButton = JOY_BUTTON_BACK
## [mixto] Rig de cámara que SIGUE LA PELOTA (seguir_pelota.gd, se agrega al empezar; sus perillas en el nodo
## "SeguirPelota" que cuelga del rig, en la pestaña Remoto). Vacío = ninguna.
@export var rig_con_seguimiento: String = "CamaraLateralTV"

@export_group("Cámara FIFA 23 (sigue el balón)")
## [mixto] Rig de la cámara lateral baja "FIFA 23": también sigue el balón, más pegada que la Lateral TV (su ángulo,
## alto y distancia quedan como en el editor). Vacío = quieta, como antes.
@export var rig_fifa: String = "vfifa23"
## Cuánto lo sigue a lo ancho (a lo largo de la línea lateral) y a lo hondo (hacia el arco). 1 = lo sigue entero.
@export_range(0.0, 1.0) var fifa_seguimiento_ancho: float = 0.85
@export_range(0.0, 1.0) var fifa_seguimiento_hondo: float = 0.45
## Metros alrededor del centro en que no se mueve (más chico = más pegada al balón).
@export var fifa_zona_muerta: float = 0.4
## Suavizado (más = lo alcanza más rápido) con el balón en cuadro y cuando se le escapa del cuadro.
@export var fifa_suavidad: float = 2.5
@export var fifa_suavidad_fuera: float = 5.0
## Cuánto lo sigue cuando el balón se sale del cuadro (1 = entero, para no perderlo).
@export_range(0.0, 1.0) var fifa_seguimiento_fuera: float = 1.0
## Límites: cuánto se aleja de su lugar del editor (m) y su rapidez máxima (m/s, para que nunca pegue tirones).
@export var fifa_maximo: float = 10.0
@export var fifa_rapidez_maxima: float = 9.0


## Antes de que los jugadores arranquen (su _ready), así la IA y el Control parten ya configurados.
func _enter_tree() -> void:
	var cuerpos: Array = []
	var con_camaras: Node = null  # el jugador del que cuelgan las cámaras 1A y 3.ª persona (pj)
	for hijo in get_children():
		if hijo.has_node("Camara1a") or hijo.has_node("Camara3aPersona"):
			con_camaras = hijo
		if hijo.has_node("Control") and hijo.has_node("IA"):
			cuerpos.append(hijo)
	if GameManager.partida_lista:
		_poner_cancha()
		_armar(cuerpos, con_camaras)
		if GameManager.red.en_partida:
			_conectar_online(cuerpos)
	# Anota quién es quién (puesto, nombre, apariencia) para el minijuego de patadas del final.
	GameManager.participantes = []
	for i in cuerpos.size():
		var cuerpo: Node = cuerpos[i]
		cuerpo.set_meta("puesto", i)
		var humano: Dictionary = GameManager.humanos[i] if GameManager.partida_lista and i < GameManager.humanos.size() else {}
		GameManager.participantes.append({"nombre": cuerpo.nombre_jugador, "cpu": humano.is_empty(),
				"apariencia": GameManager.leer_apariencia(cuerpo.get_node("Cuerpo/Modelo"))})


## Partida armada desde el menú: humanos, IA, personajes armados y quién empieza al arco.
func _armar(cuerpos: Array, con_camaras: Node) -> void:
	mostrar_ayudas = false
	if GameManager.personajes_al_azar and not GameManager.modo_custom:
		cuerpos.shuffle()
	for i in cuerpos.size():
		var cuerpo: Node = cuerpos[i]
		var humano: Dictionary = GameManager.humanos[i] if i < GameManager.humanos.size() else {}
		cuerpo.get_node("IA").activa = humano.is_empty()
		cuerpo.nombre_jugador = GameManager.nombre_puesto(i)  # "PLAYER n" (todos, también la CPU)
		if not humano.is_empty():
			cuerpo.get_node("Control").prefijo = humano.prefijo
			cuerpo.get_node("Control").mando = humano.mando if humano.mando >= 0 else 90
			if i == GameManager.puesto_local() and con_camaras != null and con_camaras != cuerpo:  # [online] el de este PC
				_mover_camaras(con_camaras, cuerpo)
		if i < GameManager.apariencias.size():  # el personaje sorteado o el armado en la custom
			GameManager.vestir(cuerpo.get_node("Cuerpo/Modelo"), GameManager.apariencias[i])
	if GameManager.empieza_al_arco >= 0 and GameManager.empieza_al_arco < cuerpos.size():
		_poner_al_arco(cuerpos, cuerpos[GameManager.empieza_al_arco])
	if GameManager.perdedor >= 0 and GameManager.perdedor < cuerpos.size() and etiqueta_perdedor != "":
		_etiquetar(cuerpos[GameManager.perdedor])


## [online] Partida de una sala online: agrega la copia del partido (escenas/pruebas/red/red_partida.gd), que en el
## anfitrión manda lo que pasa y en los invitados lo dibuja.
func _conectar_online(cuerpos: Array) -> void:
	var copia: Node = RED_PARTIDA.new()
	copia.name = "RedPartida"
	copia.cuerpos = cuerpos
	add_child(copia)


## Cambia la cancha de la escena por la elegida en el menú (mismo nombre y lugar en el árbol).
func _poner_cancha() -> void:
	var nombre: String = GameManager.cancha
	if nombre == "" and GameManager.cancha_de_esta_partida != "":  # [mixto] la que ya anunció la pantalla de carga
		nombre = GameManager.cancha_de_esta_partida
		GameManager.cancha_de_esta_partida = ""  # al reiniciar, otra al azar como antes
	if nombre == "":
		nombre = GameManager.canchas_disponibles().pick_random()
	var ruta: String = GameManager.CANCHAS.get(nombre, "")
	var vieja := get_node_or_null("Cancha")
	if ruta == "" or vieja == null or vieja.scene_file_path == ruta or not ResourceLoader.exists(ruta):
		return
	var nueva: Node = load(ruta).instantiate()
	var lugar := vieja.get_index()
	remove_child(vieja)
	vieja.free()
	nueva.name = "Cancha"
	add_child(nueva)
	move_child(nueva, lugar)


## Le pone al que perdió la partida anterior su etiqueta sobre la cabeza (siempre mirando a la cámara).
func _etiquetar(cuerpo: Node3D) -> void:
	var etiqueta := Label3D.new()
	etiqueta.name = "EtiquetaPerdedor"
	etiqueta.text = etiqueta_perdedor
	etiqueta.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiqueta.no_depth_test = true
	etiqueta.font_size = 56
	etiqueta.outline_size = 14
	etiqueta.pixel_size = 0.009
	etiqueta.modulate = Color(1, 0.25, 0.2)
	etiqueta.position = Vector3.UP * altura_etiqueta
	cuerpo.add_child(etiqueta)


## El elegido empieza al arco: cambia de lugar con el que estaba al arco en la escena.
func _poner_al_arco(cuerpos: Array, elegido: Node3D) -> void:
	for cuerpo: Node3D in cuerpos:
		if cuerpo.al_arco and cuerpo != elegido:
			var lugar := cuerpo.transform
			cuerpo.transform = elegido.transform
			elegido.transform = lugar
		cuerpo.al_arco = cuerpo == elegido


## Las cámaras 1A y 3.ª persona pasan al personaje del primer jugador humano (mismo lugar relativo).
func _mover_camaras(desde: Node, hacia: Node) -> void:
	for nombre in ["Camara1a", "Camara3aPersona"]:
		var camara := desde.get_node_or_null(nombre)
		if camara != null:
			for nodo in [camara] + camara.find_children("*", "", true, false):
				nodo.owner = null  # solo durante el juego: así Godot no reclama al cambiarla de jugador
			camara.reparent(hacia, false)  # false = conserva su posición relativa al jugador


func _ready() -> void:
	if flecha_de_la_pelota:
		add_child(MARCADOR_PELOTA.new())
	_poner_camara_inicial()
	_agregar_seguimiento()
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


## [mixto] La cámara del rig "rig_con_seguimiento" y la FIFA 23 ("rig_fifa") siguen la pelota, suave (seguir_pelota.gd). No cambian su ángulo.
func _agregar_seguimiento() -> void:
	_tercera_persona_sigue_pelota()
	_primera_persona_kurt()
	_seguir_con(rig_con_seguimiento, {})
	# [mixto] La FIFA 23 también, con sus propias perillas (grupo "Cámara FIFA 23").
	_seguir_con(rig_fifa, {"seguimiento_ancho": fifa_seguimiento_ancho, "seguimiento_hondo": fifa_seguimiento_hondo,
			"zona_muerta": fifa_zona_muerta, "suavidad": fifa_suavidad, "seguimiento_fuera": fifa_seguimiento_fuera,
			"suavidad_fuera": fifa_suavidad_fuera, "maximo": fifa_maximo, "rapidez_maxima": fifa_rapidez_maxima})


## [mixto-kurt] La 3.ª persona (Camara3aPersona, del jugador 1) gira sola hacia la pelota, como el director de cámara de
## Kurt; el mouse o el stick derecho la corrigen y al soltar vuelve a seguir la pelota (kurt/scripts/camera/).
func _tercera_persona_sigue_pelota() -> void:
	for rig in find_children("Camara3aPersona", "", true, false):
		var sigue := Node.new()
		sigue.name = "SiguePelota"
		sigue.set_script(TERCERA_PERSONA)
		rig.add_child(sigue)


## [mixto-kurt] La 1A (Camara1a, del jugador 1) con la 1.ª persona de Kurt: en los ojos, sin ver la propia cabeza, la
## vista sigue a la pelota y pasa sola a 1.ª persona al ir al arco si venías en 3.ª (kurt/scripts/camera/).
func _primera_persona_kurt() -> void:
	for camara in find_children("Camara1a", "Camera3D", true, false):
		var ojos := Node.new()
		ojos.name = "PrimeraPersona"
		ojos.set_script(PRIMERA_PERSONA)
		camara.add_child(ojos)


## Le cuelga seguir_pelota.gd al rig con ese nombre (si existe), con estas perillas cambiadas (vacío = las de siempre).
func _seguir_con(nombre_rig: String, perillas: Dictionary) -> void:
	var rig := find_child(nombre_rig, false, false) if nombre_rig != "" else null
	if rig == null:
		return
	var seguir := Node.new()
	seguir.name = "SeguirPelota"
	seguir.set_script(SEGUIR_PELOTA)
	for perilla in perillas:
		seguir.set(perilla, perillas[perilla])
	rig.add_child(seguir)
