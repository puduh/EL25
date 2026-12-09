# personajes_custom.gd — PARTIDA CUSTOM, después de unirse: se arma el PERSONAJE de cada puesto (humanos y CPU).
# Fila "Jugador" elige a quién se arma; las demás filas cambian su camiseta (color o equipo: Colo-Colo, U de Chile,
# Cobreloa, a wata pela), cuerpo, peinado, barba, color de pelo, piel (si el modelo la tiene) y guata.
# Las CAMISETAS NO SE REPITEN: al cambiar, se salta las que ya tiene otro. A la derecha se ve el personaje.
# Las flechas (o la cruz) se mueven entre las opciones; izquierda/derecha (o A, o clic) cambia la opción. "Siguiente" pasa al minijuego de
# dominadas. Esc o B vuelve al menú.
# LARGO (~170 líneas): pantalla con muchas opciones. En la versión base: las listas de opciones en un .tres de data/.
# Depende de: GameManager (autoload: nombre_puesto, APARIENCIA_POR_PUESTO, ir_a_dominadas) y jugador.tscn (vista previa).
extends Control

const JUGADOR := preload("res://escenas/pruebas/jugador/jugador.tscn")
## Camisetas de equipo: [valor de "camiseta" en el nodo Modelo, nombre en pantalla].
const EQUIPOS := [["Colo", "Colo-Colo"], ["U", "U de Chile"], ["Cobreloa", "Cobreloa"], ["a wata pela", "A wata pela"]]
## Peinados (valores de "pelo" en el nodo Modelo).
const PELOS := ["pelado", "corto", "moño", "calvo de arriba", "rastas", "mohicano", "cola", "partido", "engominado"]
## Nombres de los peinados en pantalla (mismo orden que PELOS).
const NOMBRES_PELO := ["Pelao", "Corto", "Moño", "Calvo de arriba", "Rastas", "Mohicano", "Cola", "Partido", "Langüetiao"]
const GUATAS := [0.0, 0.5, 1.0]
const NOMBRES_GUATA := ["Plana", "Marcada", "Waton"]
const FILAS := ["Jugador", "Camiseta", "Cuerpo", "Peinado", "Barba", "Color de pelo", "Piel", "Guata"]

## Colores de camiseta propia, en orden. Los primeros cuatro son los de cada puesto al entrar.
@export var colores: Array[Color] = [
	Color(0.1, 0.3, 0.9), Color(1, 0.5, 0.05), Color(0.1, 0.6, 0.25), Color(0.85, 0.1, 0.12),
	Color(1, 0.85, 0.1), Color(0.5, 0.15, 0.75), Color(0.45, 0.8, 1), Color(0.08, 0.08, 0.08), Color(1, 0.45, 0.7)]
@export var nombres_colores: PackedStringArray = [
	"Azul", "Naranjo", "Verde", "Rojo", "Amarillo", "Morado", "Celeste", "Negro", "Rosado"]
@export var colores_pelo: Array[Color] = [
	Color(0.05, 0.04, 0.03), Color(0.25, 0.15, 0.08), Color(0.45, 0.28, 0.12), Color(0.85, 0.7, 0.35),
	Color(0.7, 0.25, 0.08), Color(0.75, 0.75, 0.75)]
@export var nombres_pelo: PackedStringArray = ["Negro", "Café", "Castaño", "Rubio", "Colorín", "Canoso"]
## Tonos de piel (tiñen la textura). Solo aparecen si el nodo Modelo tiene "color_piel".
@export var colores_piel: Array[Color] = [Color(1, 1, 1), Color(0.85, 0.7, 0.6), Color(0.7, 0.55, 0.45), Color(0.55, 0.4, 0.3), Color(0.45, 0.32, 0.25)]
@export var nombres_piel: PackedStringArray = ["Clara", "Trigueña", "Morena", "Oscura", "Muy oscura"]

var _puesto: int = 0  # el que se está armando
var _elegido: Array = []  # por puesto: {"Camiseta": i, "Cuerpo": i, ...}
var _filas: Array[Button] = []
var _con_piel: bool = false
var _vista: Node3D = null


func _ready() -> void:
	var prueba := JUGADOR.instantiate()
	_con_piel = "color_piel" in prueba.get_node("Cuerpo/Modelo")
	prueba.free()
	var total_camisetas: int = colores.size() + EQUIPOS.size()
	for puesto in GameManager.PUESTOS:
		var inicial: Dictionary = _inicial(puesto)
		while _elegido.any(func(otro): return otro["Camiseta"] == inicial["Camiseta"]):
			inicial["Camiseta"] = (inicial["Camiseta"] + 1) % total_camisetas  # nunca parte repetida
		_elegido.append(inicial)
	for fila in FILAS:
		if fila == "Piel" and not _con_piel:
			continue
		var boton := Button.new()
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.add_theme_font_size_override("font_size", 22)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.set_meta("fila", fila)
		boton.pressed.connect(_cambiar.bind(fila, 1))
		boton.gui_input.connect(_flechas.bind(boton))
		%Filas.add_child(boton)
		_filas.append(boton)
	# Arriba / abajo recorre las opciones en orden (están en dos columnas); izquierda / derecha cambia la opción.
	for i in _filas.size():
		_filas[i].focus_neighbor_top = _filas[i - 1].get_path() if i > 0 else NodePath()
		_filas[i].focus_neighbor_bottom = _filas[i + 1].get_path() if i < _filas.size() - 1 else %Siguiente.get_path()
	%Siguiente.focus_neighbor_top = _filas[-1].get_path()
	%Siguiente.pressed.connect(_siguiente)
	%Volver.pressed.connect(GameManager.ir_al_menu)
	_mostrar()
	_filas[0].grab_focus()


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		GameManager.ir_al_menu()


## Lo que trae cada puesto al entrar: el personaje sorteado al empezar la custom (GameManager.apariencia_de).
func _inicial(puesto: int) -> Dictionary:
	var base: Dictionary = GameManager.apariencia_de(puesto)
	var camiseta: int = colores.find(base.get("color_polera", colores[0]))
	return {"Camiseta": camiseta if camiseta >= 0 else puesto % colores.size(), "Cuerpo": 1 if base.get("mujer", false) else 0,
			"Peinado": maxi(PELOS.find(base.get("pelo", "pelado")), 0), "Barba": 1 if base.get("barba", false) else 0,
			"Color de pelo": maxi(colores_pelo.find(base.get("color_pelo", colores_pelo[1])), 0),
			"Piel": maxi(colores_piel.find(base.get("color_piel", colores_piel[0])), 0), "Guata": 0}


## Nombres de las opciones de una fila.
func _opciones(fila: String) -> Array:
	match fila:
		"Jugador": return range(GameManager.PUESTOS).map(GameManager.nombre_puesto)
		"Camiseta": return Array(nombres_colores) + EQUIPOS.map(func(e): return e[1])
		"Cuerpo": return ["Hombre", "Mujer"]
		"Peinado": return NOMBRES_PELO
		"Barba": return ["No", "Sí"]
		"Color de pelo": return Array(nombres_pelo)
		"Piel": return Array(nombres_piel)
		_: return NOMBRES_GUATA


## Izquierda / derecha sobre una fila: opción anterior / siguiente (sin mover la selección a otro botón).
func _flechas(evento: InputEvent, boton: Button) -> void:
	for par in [["ui_left", -1], ["ui_right", 1]]:
		if evento.is_action_pressed(par[0]):
			_cambiar(boton.get_meta("fila"), par[1])
			boton.accept_event()


## Pasa a la opción siguiente (paso = 1) o anterior (−1). En "Camiseta" se salta las que ya tiene otro.
func _cambiar(fila: String, paso: int) -> void:
	var cantidad := _opciones(fila).size()
	if fila == "Jugador":
		_puesto = posmod(_puesto + paso, cantidad)
	else:
		var indice: int = _elegido[_puesto][fila]
		for _intento in cantidad:
			indice = posmod(indice + paso, cantidad)
			if fila != "Camiseta" or not _camiseta_tomada(indice, _puesto):
				break
		_elegido[_puesto][fila] = indice
	_mostrar()


func _camiseta_tomada(indice: int, menos_puesto: int) -> bool:
	for otro in _elegido.size():
		if otro != menos_puesto and _elegido[otro]["Camiseta"] == indice:
			return true
	return false


func _mostrar() -> void:
	for boton in _filas:
		var fila: String = boton.get_meta("fila")
		var indice: int = _puesto if fila == "Jugador" else _elegido[_puesto][fila]
		boton.text = "%s:  ◀ %s ▶" % [fila, _opciones(fila)[indice]]
	_vista_previa()


## Cómo se ve un puesto, listo para GameManager.vestir().
func apariencia(puesto: int) -> Dictionary:
	var e: Dictionary = _elegido[puesto]
	var a := {"mujer": e["Cuerpo"] == 1, "pelo": PELOS[e["Peinado"]], "barba": e["Barba"] == 1,
			"color_pelo": colores_pelo[e["Color de pelo"]], "guata": GUATAS[e["Guata"]], "con_polera": true}
	if _con_piel:
		a["color_piel"] = colores_piel[e["Piel"]]
	var camiseta: int = e["Camiseta"]
	if camiseta < colores.size():
		a.merge({"camiseta": "propia", "color_polera": colores[camiseta]})
	else:
		var equipo: String = EQUIPOS[camiseta - colores.size()][0]
		if equipo == "a wata pela":  # solo sin polera: la guata es la que se eligió arriba (no se agrega guata)
			a.merge({"camiseta": "propia", "con_polera": false}, true)
		else:
			a["camiseta"] = equipo
	return a


## Para las pruebas automáticas: el índice de camiseta elegido de un puesto.
func camiseta_de(puesto: int) -> int:
	return _elegido[puesto]["Camiseta"]


## El personaje que se está armando, a la derecha (se vuelve a crear con cada cambio).
func _vista_previa() -> void:
	if _vista != null:
		_vista.queue_free()
	_vista = JUGADOR.instantiate()
	GameManager.vestir(_vista.get_node("Cuerpo/Modelo"), apariencia(_puesto))
	_vista.get_node("IA").activa = false
	_vista.get_node("Control").process_mode = Node.PROCESS_MODE_DISABLED
	%Mundo.add_child(_vista)
	_vista.colocar(Vector3(0, _vista.media_altura, 0))
	_vista.mirar_hacia(Vector3.BACK, true)
	_sin_ayudas.call_deferred(_vista)


## Sin las zonas de colores ni textos de depuración (grupo "ayudas_visuales") en la vista previa.
func _sin_ayudas(vista: Node) -> void:
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		if is_instance_valid(vista) and vista.is_ancestor_of(ayuda):
			ayuda.visible = false


## Personajes listos (camisetas todas distintas): al minijuego de dominadas.
func _siguiente() -> void:
	var lista: Array = []
	for puesto in _elegido.size():
		lista.append(apariencia(puesto))
	GameManager.ir_a_dominadas(lista)
