# online.gd — Pantalla ONLINE (la sala de Steam). Se abre desde el menú: JUGAR → ONLINE.
#   · Sin sala: CREAR SALA (eres el anfitrión) · BUSCAR SALAS (aparecen las salas de EL25 abiertas; clic = entrar) · VOLVER.
#   · En la sala: los 4 puestos (los vacíos los juega la CPU). El personaje se elige después de EMPEZAR, de a uno
#     (seleccion.tscn). Al terminar una partida se puede volver aquí sin cortar la sala. Anfitrión: fila Al arco parte
#     (dominadas o el de siempre), filas Cancha y Modo (parten con las de ARMA TU PARTIDO; los invitados
#     las ven), INVITAR AMIGOS (ventana de Steam) y EMPEZAR. Todos: SALIR DE LA SALA.
#   · FONDO: una chilena animada en una cancha de Kurt (fondo_chilena.gd).
# Toda la pantalla se arma aquí con StreetUI (kurt/scripts/ui/street_ui.gd): online.tscn es solo la raíz con este script.
# Se maneja con mouse, teclado o mando (A = elegir, B o Esc = volver).
# Depende de: GameManager.red (systems/red.gd, la conexión). No emite señales.
extends Control

const UI := preload("res://kurt/scripts/ui/street_ui.gd")
const FONDO := preload("res://ui/online/fondo_chilena.gd")
const AL_ARCO := ["Dominadas", "Al azar"]
const FILA := preload("res://kurt/scripts/ui/choice_row.gd")
const ANCHO := 460.0
const AL_AZAR := "Al azar"

var _red: Node
var _estado: Label
var _afuera: VBoxContainer  # botones sin sala
var _salas: VBoxContainer  # lista de BUSCAR SALAS
var _sala: VBoxContainer  # dentro de la sala
var _puestos: VBoxContainer
var _info: Label
var _invitar: Button
var _empezar: Button
var _fila_arco: ChoiceRow
var _fila_pelota: ChoiceRow
var _fila_cancha: ChoiceRow
var _fila_modo: ChoiceRow
var _canchas: Array = []  # las de la fila Cancha (la última es "Al azar")
var _estaba_en_sala := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_red = GameManager.red
	_armar()
	_red.estado_cambio.connect(_poner_estado)
	_red.miembros_cambiaron.connect(_actualizar)
	_red.salas_encontradas.connect(_mostrar_salas)
	_poner_estado(_red.aviso if _red.aviso != "" else "Juega con tus amigos por Steam. Todos con Steam abierto y la misma versión.")
	_actualizar()
	if _red.prueba == "anfitrion" and not _red.activa:
		_red.crear_sala()
	elif _red.prueba == "invitado" and not _red.activa:
		_red.unirse(-1)
	elif _red.unirse_pendiente != 0:
		var lobby: int = _red.unirse_pendiente
		_red.unirse_pendiente = 0
		_red.unirse(lobby)
	elif not _red.activa:
		_red.iniciar_steam()


func _armar() -> void:
	add_child(FONDO.new())
	add_child(UI.side_shade(0.8))
	var panel := UI.panel()
	panel.position = Vector2(56, 24)
	add_child(panel)
	var columna := UI.column(6)
	panel.add_child(columna)
	columna.add_child(UI.title("ONLINE", 44, UI.YELLOW))
	_estado = UI.label("", 18, UI.TEXT_DIM)
	_estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_estado.custom_minimum_size.x = ANCHO
	columna.add_child(_estado)
	# Sin sala
	_afuera = UI.column(6)
	columna.add_child(_afuera)
	_boton(_afuera, "CREAR SALA", func(): _red.crear_sala(), 30)
	_boton(_afuera, "BUSCAR SALAS", func(): _red.buscar_salas(), 30)
	_salas = UI.column(4)
	_afuera.add_child(_salas)
	_boton(_afuera, "VOLVER", _volver, 22)
	# En la sala
	_sala = UI.column(4)
	columna.add_child(_sala)
	_puestos = UI.column(2)
	_sala.add_child(_puestos)
	_canchas = GameManager.canchas_disponibles()
	_canchas.append(AL_AZAR)
	_fila_cancha = _fila("Cancha", _canchas, func(_i: int): _cambiar_sala())
	_fila_modo = _fila("Modo", GameManager.MODOS, func(_i: int): _cambiar_sala())
	_fila_pelota = _fila("Pelota", GameManager.TIPOS_PELOTA.TIPOS.keys(), func(i: int): _red.pelota_sala = GameManager.TIPOS_PELOTA.TIPOS.keys()[i])
	_fila_arco = _fila("Al arco parte", AL_ARCO, func(i: int): _red.dominadas_sala = i == 0)
	_poner_fila(_fila_arco, 0 if _red.dominadas_sala else 1)
	_info = UI.label("", 17, UI.TEXT_DIM)  # lo que eligió el anfitrión (los invitados no tienen las filas)
	_sala.add_child(_info)
	_invitar = _boton(_sala, "INVITAR AMIGOS", func(): _red.invitar(), 24)
	_empezar = _boton(_sala, "EMPEZAR", func(): _red.empezar(), 30)
	_boton(_sala, "SALIR DE LA SALA", _salir_de_la_sala, 22)


func _boton(padre: Control, texto: String, al_apretar: Callable, tamano := 28) -> Button:
	var b := UI.button(texto, tamano, ANCHO)
	b.pressed.connect(al_apretar)
	padre.add_child(b)
	return b


func _fila(titulo: String, opciones: Array, al_cambiar: Callable) -> ChoiceRow:
	var f := FILA.make(titulo, opciones, 0, ANCHO)
	f.add_theme_font_size_override("font_size", 20)
	f.changed.connect(al_cambiar)
	_sala.add_child(f)
	return f


## ANFITRIÓN: movió la fila Cancha o Modo.
func _cambiar_sala() -> void:
	var cancha: String = _canchas[_fila_cancha.index]
	_red.cambiar_sala("" if cancha == AL_AZAR else cancha, GameManager.MODOS[_fila_modo.index])


## Pone una fila en una opción sin avisar (cuando el cambio viene de la sala).
func _poner_fila(fila: ChoiceRow, indice: int) -> void:
	if indice >= 0 and fila.index != indice:
		fila.index = indice
		fila._refresh()


func _poner_estado(texto: String) -> void:
	_estado.text = texto


## Muestra lo de afuera o lo de la sala, y los 4 puestos con quién juega cada uno.
func _actualizar() -> void:
	var en_sala: bool = _red.activa and not _red.miembros.is_empty()
	_afuera.visible = not _red.activa
	_sala.visible = en_sala
	for hijo in _puestos.get_children():
		hijo.queue_free()
	for puesto in GameManager.PUESTOS:
		var nombre: String = _red.nombre_de_puesto(puesto)
		var texto := "%d.  %s" % [puesto + 1, nombre.to_upper() if nombre != "" else "CPU"]
		if puesto == 0 and nombre != "":
			texto += "   (anfitrión)"
		var color: Color = UI.PLAYER_COLORS[puesto] if nombre != "" else UI.TEXT_DIM
		_puestos.add_child(UI.label(texto, 24, color, UI.FONT_UI))
	var anfitrion: bool = _red.es_anfitrion()
	_info.text = "Cancha: %s   ·   Modo: %s" % [_red.cancha_sala if _red.cancha_sala != "" else "al azar", _red.modo_sala]
	_info.visible = not anfitrion
	_fila_cancha.visible = anfitrion
	_fila_modo.visible = anfitrion
	_fila_arco.visible = anfitrion
	_fila_pelota.visible = anfitrion
	if en_sala:
		_poner_fila(_fila_cancha, _canchas.find(_red.cancha_sala if _red.cancha_sala != "" else AL_AZAR))
		_poner_fila(_fila_modo, GameManager.MODOS.find(_red.modo_sala))
		_poner_fila(_fila_pelota, GameManager.TIPOS_PELOTA.TIPOS.keys().find(_red.pelota_sala))
	_empezar.visible = anfitrion
	_invitar.visible = anfitrion and _red.prueba == ""
	# el foco se pone solo al entrar o salir de la sala (si no, cada cambio de otro te movería la selección)
	if en_sala and not _estaba_en_sala:
		_enfocar(_empezar if anfitrion else _sala)
	elif not _red.activa and _estaba_en_sala:
		_enfocar(_afuera)
	elif not _red.activa and not _estaba_en_sala and get_viewport().gui_get_focus_owner() == null:
		_enfocar(_afuera)
	_estaba_en_sala = en_sala


## La lista de BUSCAR SALAS: un botón por sala.
func _mostrar_salas(salas: Array) -> void:
	for hijo in _salas.get_children():
		hijo.queue_free()
	for sala in salas:
		var texto := "SALA DE %s  (%d/%d)" % [str(sala.nombre).to_upper(), sala.jugadores, _red.MAX_JUGADORES]
		var id: int = sala.id
		_boton(_salas, texto, func(): _red.unirse(id), 22)
	if not salas.is_empty():
		_enfocar(_salas)


func _enfocar(donde: Control) -> void:
	if donde is Button and donde.visible:
		_enfocar_luego.call_deferred(donde)
		return
	for b in donde.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() or donde.visible:
			_enfocar_luego.call_deferred(b)
			return


## [mixto-kurt] El foco se pone un ciclo después; si para entonces la pantalla ya cambió (empezó la partida) o el
## botón se borró, no se hace nada (antes: error "!is_inside_tree()" en la consola del invitado).
func _enfocar_luego(boton: Control) -> void:
	if is_instance_valid(boton) and boton.is_inside_tree():
		boton.grab_focus()


func _salir_de_la_sala() -> void:
	_red.salir()
	_red.aviso = ""
	_poner_estado("Saliste de la sala.")
	_actualizar()


func _volver() -> void:
	if _red.activa:
		_red.salir()
	GameManager.ir_al_menu()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _red.activa:
			_salir_de_la_sala()
		else:
			_volver()
