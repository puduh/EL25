# personajes_custom.gd — PARTIDA CUSTOM, después de unirse: se arma el PERSONAJE de cada puesto (humanos y CPU).
# Arriba dice a quién se arma (PLAYER 1, 2...: título, no botón); "Siguiente" pasa al que sigue. Las filas cambian su camiseta (color o equipo: Colo-Colo, U de Chile,
# Cobreloa, a wata pela), cuerpo, peinado, barba, color de pelo, piel (si el modelo la tiene) y guata.
# Las CAMISETAS NO SE REPITEN: al cambiar, se salta las que ya tiene otro. A la derecha se ve el personaje.
# Las flechas (o la cruz) se mueven entre las opciones; izquierda/derecha (o A, o clic) cambia la opción. "Al azar" sortea
# todo el personaje. "Siguiente" pasa al jugador que sigue y, con el último, al minijuego de dominadas. Esc o B vuelve al menú.
# LARGO (~170 líneas): pantalla con muchas opciones. En la versión base: las listas de opciones en un .tres de data/.
# [mixto-kurt] Estilo "Barrio Pro" (CREA TU JUGADOR): opciones en una columna a la izquierda, el personaje grande al
#   centro con su luz, su ficha a la derecha y la barra de botones abajo. Fila nueva "Personaje": elige uno de los 6
#   de Kurt (va a la partida como "personaje_kurt"). Con los personajes de Kurt, Camiseta, Color de pelo y Piel
#   les cambian el color (kurt_polera, kurt_short, kurt_medias, kurt_pelo, kurt_piel en modelo_kurt.gd; "El suyo" = como viene);
#   cuerpo, peinado y guata todavía no cambian nada: se ven como "Próximamente".
#   Ropero (solo con los personajes de Kurt): filas Polera, Pantalón, Zapatos y Sombrero, y Barba con barbas de verdad
#   (kurt_ropa_* en modelo_kurt.gd; lo viste kurt/scripts/visual/ropero_kurt.gd). "A wata pela" pasa de Camiseta a Polera.
# Depende de: GameManager (autoload: nombre_puesto, APARIENCIA_POR_PUESTO, ir_a_dominadas), jugador.tscn (vista previa)
#   y StreetUI (kurt/, colores y letras).
extends Control

const UI := preload("res://kurt/scripts/ui/street_ui.gd")
const MODELO_PERSONA := preload("res://escenas/pruebas/jugador/modelo/modelo_persona.gd")
## Los 6 personajes de Kurt (kurt/assets/characters/players/<id>.glb) y sus nombres en pantalla.
const PERSONAJES := ["nico", "tomi", "benja", "coke", "fena", "pato"]
const NOMBRES_PERSONAJES := ["Nico", "Tomi", "Benja", "Coke", "Feña", "Pato"]
## Filas de Pudú que los personajes de Kurt todavía no muestran.
const SOLO_MUNECO := ["Cuerpo", "Peinado", "Guata"]
## [mixto-kurt] Ropero de los personajes de Kurt: [valor para kurt_ropa_*, nombre en pantalla]. El primero = lo de siempre.
const ROPA := {
	"Polera": [["kit", "Camiseta de fútbol"], ["sin_polera", "A wata pela"], ["polera", "Polera"],
		["polera_manga_larga", "Polera manga larga"], ["camisa_rayas", "Camisa a rayas"], ["chaqueta", "Chaqueta"],
		["chaqueta_terno", "Terno"], ["tenida_mezclilla", "Tenida de mezclilla"], ["overol", "Overol"]],
	"Pantalón": [["kit_short", "Short de fútbol"], ["jeans", "Jeans"], ["pantalon_terno", "Pantalón de tela"],
		["short_mezclilla", "Short de mezclilla"], ["calzas", "Calzas"], ["falda", "Falda"]],
	"Zapatos": [["zapatillas_blancas", "Zapatillas blancas"], ["botines", "Botines de fútbol"], ["descalzo", "A pata pela"],
		["zapatillas_azules", "Zapatillas azules"], ["zapatillas_gastadas", "Zapatillas gastadas"],
		["zapatos_cafe", "Zapatos café"], ["zapatos_terno", "Zapatos de terno"], ["botas_trabajo", "Botas de trabajo"]],
	"Sombrero": [["", "No"], ["sombrero", "Sombrero"], ["sombrero_ladeado", "Sombrero ladeado"]],
	"Barba": [["", "No"], ["bigote_vikingo", "Bigote"], ["barba_vikinga", "Barba vikinga"], ["barba_fauno", "Barba de chivo"]],
}
## Poleras que traen el pantalón puesto (con ellas la fila Pantalón no cambia nada).
const CON_PANTALON := ["tenida_mezclilla", "overol"]
## [mixto-kurt] Tonos de piel para los personajes de Kurt (sRGB; el primero de la fila es "La suya", como viene).
const PIELES_KURT := [Color(0.93, 0.72, 0.58), Color(0.8, 0.58, 0.42), Color(0.64, 0.42, 0.28), Color(0.44, 0.27, 0.17), Color(0.3, 0.18, 0.11)]

const JUGADOR := preload("res://escenas/pruebas/jugador/jugador.tscn")
## Camisetas de equipo: [valor de "camiseta" en el nodo Modelo, nombre en pantalla].
const EQUIPOS := [["Colo", "Colo-Colo"], ["U", "U de Chile"], ["Cobreloa", "Cobreloa"], ["a wata pela", "A wata pela"]]
## Peinados (valores de "pelo" en el nodo Modelo).
const PELOS := ["pelado", "corto", "moño", "calvo de arriba", "rastas", "mohicano", "cola", "partido", "engominado"]
## Nombres de los peinados en pantalla (mismo orden que PELOS).
const NOMBRES_PELO := ["Pelao", "Corto", "Moño", "Calvo de arriba", "Rastas", "Mohicano", "Cola", "Partido", "Langüetiao"]
const GUATAS := [0.0, 0.5, 1.0]
const NOMBRES_GUATA := ["Plana", "Marcada", "Waton"]
const FILAS := ["Personaje", "Camiseta", "Polera", "Pantalón", "Zapatos", "Sombrero", "Cuerpo", "Peinado", "Barba",
		"Color de pelo", "Piel", "Guata"]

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
## [mixto] Cuadros que el personaje anterior sigue a la vista al cambiar algo (el nuevo tarda en ponerse sus colores).
@export_range(1, 20) var cuadros_cambio: int = 6

var _puesto: int = 0  # el que se está armando
var _elegido: Array = []  # por puesto: {"Camiseta": i, "Cuerpo": i, ...}
var _filas: Array[Button] = []
var _con_piel: bool = false
var _vista: Node3D = null
## [mixto] Copia del nodo Modelo del jugador, SOLO lo que se ve (sin física, IA, golpes ni zonas): la vista previa
## se arma desde aquí en cada cambio, en vez de crear un jugador entero.
var _plantilla_modelo: Node3D = null
var _con_kurt: bool = false  # el nodo Modelo usa los personajes de Kurt (modelo_kurt.gd)
var _ficha_nombre: Label
var _ficha_puesto: Label
var _fondo_nombre: Label


func _ready() -> void:
	var prueba := JUGADOR.instantiate()
	var modelo := prueba.get_node("Cuerpo/Modelo")
	_con_piel = "color_piel" in modelo
	_con_kurt = "personaje_kurt" in modelo and bool(modelo.get("usar_personajes_kurt"))
	_plantilla_modelo = modelo.duplicate()
	_plantilla_modelo.set("cuerpo", null)  # sin jugador: solo respira (no corre, no golpea)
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
		if (fila == "Personaje" or (ROPA.has(fila) and fila != "Barba")) and not _con_kurt:
			continue
		var boton := Button.new()
		boton.alignment = HORIZONTAL_ALIGNMENT_LEFT
		boton.add_theme_font_size_override("font_size", 22)
		boton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		boton.set_meta("fila", fila)
		boton.pressed.connect(_cambiar.bind(fila, 1))
		boton.gui_input.connect(_flechas.bind(boton))
		%Filas.add_child(boton)
		if _con_kurt and fila in SOLO_MUNECO:
			boton.disabled = true  # todavía no se ve con los personajes de Kurt
			boton.focus_mode = Control.FOCUS_NONE
			continue
		_filas.append(boton)
	_estilo_barrio()
	# Arriba / abajo recorre las opciones en orden; izquierda / derecha cambia la opción.
	for i in _filas.size():
		_filas[i].focus_neighbor_top = _filas[i - 1].get_path() if i > 0 else NodePath()
		_filas[i].focus_neighbor_bottom = _filas[i + 1].get_path() if i < _filas.size() - 1 else %Siguiente.get_path()
	%Siguiente.focus_neighbor_top = _filas[-1].get_path()
	%Siguiente.pressed.connect(_siguiente)
	var azar := Button.new()  # [mixto-kurt] sortea todas las características del que se está armando
	azar.text = "Al azar"
	azar.add_theme_font_size_override("font_size", 24)
	azar.pressed.connect(_al_azar)
	%Siguiente.add_sibling(azar)
	%Siguiente.get_parent().move_child(azar, %Siguiente.get_index())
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
	var inicial := {"Personaje": puesto % PERSONAJES.size(), "Camiseta": camiseta if camiseta >= 0 else puesto % colores.size(), "Cuerpo": 1 if base.get("mujer", false) else 0,
			"Peinado": maxi(PELOS.find(base.get("pelo", "pelado")), 0), "Barba": 1 if base.get("barba", false) else 0,
			"Color de pelo": maxi(colores_pelo.find(base.get("color_pelo", colores_pelo[1])), 0),
			"Piel": maxi(colores_piel.find(base.get("color_piel", colores_piel[0])), 0), "Guata": 0,
			"Polera": 0, "Pantalón": 0, "Zapatos": 0, "Sombrero": 0}
	if _con_kurt:  # [mixto-kurt] parte con el pelo y la piel del personaje ("El suyo" / "La suya")
		inicial["Color de pelo"] = 0
		inicial["Piel"] = 0
		inicial["Barba"] = 0
	return inicial


## Nombres de las opciones de una fila.
func _opciones(fila: String) -> Array:
	match fila:
		"Personaje": return NOMBRES_PERSONAJES
		"Camiseta":  # [mixto-kurt] con Kurt, "A wata pela" está en la fila Polera
			return Array(nombres_colores) + EQUIPOS.slice(0, EQUIPOS.size() - (1 if _con_kurt else 0)).map(func(e): return e[1])
		"Polera", "Pantalón", "Zapatos", "Sombrero": return ROPA[fila].map(func(o): return o[1])
		"Cuerpo": return ["Hombre", "Mujer"]
		"Peinado": return NOMBRES_PELO
		"Barba": return ROPA["Barba"].map(func(o): return o[1]) if _con_kurt else ["No", "Sí"]
		"Color de pelo": return (["El suyo"] if _con_kurt else []) + Array(nombres_pelo)
		"Piel": return (["La suya"] if _con_kurt else []) + Array(nombres_piel)
		_: return NOMBRES_GUATA


## [mixto] Se arma solo a los que juegan ahora (los que se unieron, 1 a 4). Los puestos de la CPU parten con su
## personaje al azar.
func _cuantos_juegan() -> int:
	return clampi(GameManager.humanos.size(), 1, GameManager.PUESTOS)


## Izquierda / derecha sobre una fila: opción anterior / siguiente (sin mover la selección a otro botón).
func _flechas(evento: InputEvent, boton: Button) -> void:
	for par in [["ui_left", -1], ["ui_right", 1]]:
		if evento.is_action_pressed(par[0]):
			_cambiar(boton.get_meta("fila"), par[1])
			boton.accept_event()


## Pasa a la opción siguiente (paso = 1) o anterior (−1). En "Camiseta" se salta las que ya tiene otro.
func _cambiar(fila: String, paso: int) -> void:
	var cantidad := _opciones(fila).size()
	if cantidad < 2:
		return  # una sola opción: no se vuelve a armar el personaje (si no, tiembla)
	var indice: int = _elegido[_puesto][fila]
	for _intento in cantidad:
		indice = posmod(indice + paso, cantidad)
		if fila != "Camiseta" or not _camiseta_tomada(indice, _puesto):
			break
	_elegido[_puesto][fila] = indice
	_mostrar()


## [mixto-kurt] "Al azar": cada fila que se puede cambiar toma una opción cualquiera (la camiseta, una libre).
func _al_azar() -> void:
	for boton in _filas:
		var fila: String = boton.get_meta("fila")
		var cantidad := _opciones(fila).size()
		var indice := randi() % cantidad
		while fila == "Camiseta" and _camiseta_tomada(indice, _puesto):
			indice = randi() % cantidad
		_elegido[_puesto][fila] = indice
	_mostrar()


## Pasa al jugador que sigue. Devuelve false si ya era el último.
func _siguiente_jugador() -> bool:
	if _puesto + 1 >= _cuantos_juegan():
		return false
	_puesto += 1
	_mostrar()
	_filas[0].grab_focus()
	return true


func _camiseta_tomada(indice: int, menos_puesto: int) -> bool:
	for otro in _elegido.size():
		if otro != menos_puesto and _elegido[otro]["Camiseta"] == indice:
			return true
	return false


func _mostrar() -> void:
	for boton in %Filas.get_children():
		var fila: String = boton.get_meta("fila")
		if (boton as Button).disabled:
			boton.text = "%s   ·   Próximamente" % fila
			continue
		var indice: int = _elegido[_puesto][fila]
		if _opciones(fila).size() == 1:
			boton.text = "%s   %s" % [fila, _opciones(fila)[0]]  # una sola opción: fija, sin flechas
		else:
			boton.text = "%s   ◀  %s  ▶" % [fila, _opciones(fila)[indice]]
			if fila == "Pantalón" and ROPA["Polera"][_elegido[_puesto]["Polera"]][0] in CON_PANTALON:
				boton.text = "%s   (va con la polera)" % fila
	_vista_previa()
	_pintar_ficha()


## Cómo se ve un puesto, listo para GameManager.vestir().
func apariencia(puesto: int) -> Dictionary:
	var e: Dictionary = _elegido[puesto]
	var a := {"mujer": e["Cuerpo"] == 1, "pelo": PELOS[e["Peinado"]], "barba": e["Barba"] == 1,
			"color_pelo": colores_pelo[maxi(e["Color de pelo"] - (1 if _con_kurt else 0), 0)], "guata": GUATAS[e["Guata"]], "con_polera": true}
	if _con_piel and not _con_kurt:
		a["color_piel"] = colores_piel[e["Piel"]]
	if _con_kurt:
		a["personaje_kurt"] = PERSONAJES[e["Personaje"]]
		var nada := Color(0, 0, 0, 0)
		a["kurt_pelo"] = colores_pelo[e["Color de pelo"] - 1] if e["Color de pelo"] > 0 else nada
		a["kurt_piel"] = PIELES_KURT[e["Piel"] - 1] if e["Piel"] > 0 else nada
		for par in [["Polera", "kurt_ropa_polera"], ["Pantalón", "kurt_ropa_pantalon"], ["Zapatos", "kurt_ropa_zapatos"],
				["Sombrero", "kurt_ropa_sombrero"], ["Barba", "kurt_ropa_barba"]]:
			a[par[1]] = ROPA[par[0]][e[par[0]]][0]
	var camiseta: int = e["Camiseta"]
	if camiseta < colores.size():
		a.merge({"camiseta": "propia", "color_polera": colores[camiseta]})
		if _con_kurt:
			a.merge({"kurt_polera": colores[camiseta], "kurt_short": Color(0, 0, 0, 0), "kurt_medias": colores[camiseta]})
	else:
		var equipo: String = EQUIPOS[camiseta - colores.size()][0]
		if _con_kurt:  # [mixto-kurt] los colores del equipo (los de modelo_persona: polera, borde, short)
			var del_equipo: Array = MODELO_PERSONA.EQUIPOS.get(equipo, [])
			var nada := Color(0, 0, 0, 0)
			a["kurt_polera"] = del_equipo[0] if del_equipo.size() > 2 else nada
			a["kurt_short"] = del_equipo[2] if del_equipo.size() > 2 else nada
			a["kurt_medias"] = del_equipo[3] if del_equipo.size() > 3 else nada  # [mixto-kurt] medias del equipo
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
	if _vista != null:  # [mixto] el anterior se queda unos cuadros, hasta que el nuevo ya tiene sus colores (sin flashazo)
		_sacar_despues(_vista)
	_vista = _plantilla_modelo.duplicate()  # [mixto] solo el personaje que se ve (nada de física)
	GameManager.vestir(_vista, apariencia(_puesto))
	%Mundo.add_child(_vista)
	_vista.position = Vector3.ZERO  # los pies en el piso
	_vista.rotation.y = PI  # mirando a la cámara


func _sacar_despues(vieja: Node) -> void:
	for _i in cuadros_cambio:
		await get_tree().process_frame
	if is_instance_valid(vieja):
		vieja.queue_free()


## La plantilla no está en la escena: se borra a mano al salir de la pantalla.
func _exit_tree() -> void:
	if is_instance_valid(_plantilla_modelo):
		_plantilla_modelo.free()


## Pasa al jugador que sigue; con el último (camisetas todas distintas), al minijuego de dominadas.
func _siguiente() -> void:
	if _siguiente_jugador():
		return
	var lista: Array = []
	for puesto in _elegido.size():
		lista.append(apariencia(puesto))
	GameManager.ir_a_dominadas(lista)


# ---------------------------------------------------------------- estilo "Barrio Pro" (solo se ve; no cambia la lógica)
## Columna de opciones a la izquierda, personaje grande al centro (fondo transparente y una luz en el piso), ficha a la
## derecha y barra de botones abajo.
func _estilo_barrio() -> void:
	var velo := ColorRect.new()
	velo.color = Color(UI.INK, 0.88)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	move_child(velo, $Fondo.get_index() + 1)
	_fondo_nombre = UI.title("", 230, Color(UI.YELLOW, 0.07))
	_fondo_nombre.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_fondo_nombre.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_fondo_nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fondo_nombre.position.y = 40
	_fondo_nombre.label_settings.outline_size = 0
	add_child(_fondo_nombre)
	move_child(_fondo_nombre, velo.get_index() + 1)
	var luz := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(UI.YELLOW, 0.35), Color(UI.YELLOW, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	luz.texture = gt
	luz.stretch_mode = TextureRect.STRETCH_SCALE
	luz.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	luz.offset_left = -170
	luz.offset_right = 170
	luz.offset_top = -150
	luz.offset_bottom = -90
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(luz)
	move_child(luz, _fondo_nombre.get_index() + 1)
	# columna de opciones a la izquierda, a todo lo alto
	$Panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	$Panel.offset_left = 40
	$Panel.offset_top = 36
	$Panel.offset_right = 470
	$Panel.offset_bottom = -78
	var titulo: Label = $Panel/Columna/Titulo
	titulo.text = "CREA TU JUGADOR"
	%Filas.columns = 1
	%Filas.add_theme_constant_override("v_separation", 4)
	$Panel/Columna.add_theme_constant_override("separation", 10)
	$Panel/Columna/Pregunta.visible = false
	var fila_chica := StyleBoxFlat.new()
	fila_chica.bg_color = Color(UI.TEXT, 0.07)
	fila_chica.skew = Vector2(UI.SKEW, 0)
	fila_chica.content_margin_left = 18
	fila_chica.content_margin_top = 4
	fila_chica.content_margin_bottom = 4
	var fila_foco := fila_chica.duplicate()
	fila_foco.bg_color = UI.YELLOW
	for boton in %Filas.get_children():
		var b := boton as Button
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_stylebox_override("normal", fila_chica)
		b.add_theme_stylebox_override("disabled", fila_chica)
		for estado in ["focus", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(estado, fila_foco)
	for b in [%Volver, %Siguiente]:
		(b as Button).add_theme_font_size_override("font_size", 24)
	# el personaje al centro, grande y sin fondo
	$Vista.set_anchors_preset(Control.PRESET_CENTER)
	$Vista.offset_left = -140
	$Vista.offset_right = 260
	$Vista.offset_top = -300
	$Vista.offset_bottom = 300
	var sv: SubViewport = $Vista/SubViewport
	sv.transparent_bg = true
	var ambiente: Environment = ($Vista/SubViewport/Mundo/WorldEnvironment as WorldEnvironment).environment
	ambiente.background_mode = Environment.BG_CLEAR_COLOR
	# ficha a la derecha
	var ficha := PanelContainer.new()
	ficha.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ficha.offset_left = -300
	ficha.offset_right = -40
	ficha.offset_top = 36
	add_child(ficha)
	var col := UI.column(2)
	ficha.add_child(col)
	_ficha_puesto = UI.label("", 16, UI.YELLOW, UI.FONT_UI)
	col.add_child(_ficha_puesto)
	_ficha_nombre = UI.title("", 44)
	col.add_child(_ficha_nombre)
	var nota := UI.label("Cuerpo, peinado y guata llegan cuando los personajes tengan pelo y cuerpo por piezas.", 15, UI.TEXT_DIM)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nota.custom_minimum_size.x = 220
	nota.visible = _con_kurt
	col.add_child(nota)
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 26)
	barra.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	barra.offset_left = 56
	barra.offset_top = -56
	barra.offset_bottom = -22
	barra.add_child(UI.hint("◀▶", "Cambiar"))
	barra.add_child(UI.hint("A", "Siguiente opción"))
	barra.add_child(UI.hint("B", "Volver al menú"))
	add_child(barra)


func _pintar_ficha() -> void:
	if _ficha_nombre == null:
		return
	var color: Color = UI.PLAYER_COLORS[_puesto % UI.PLAYER_COLORS.size()]
	_ficha_puesto.text = GameManager.nombre_puesto(_puesto).to_upper()
	$Panel/Columna/Titulo.text = "CREA TU JUGADOR · %s" % _ficha_puesto.text  # título, no botón
	if not %Siguiente.has_meta("texto"):
		%Siguiente.set_meta("texto", %Siguiente.text)
	%Siguiente.text = "Siguiente jugador" if _puesto + 1 < _cuantos_juegan() else %Siguiente.get_meta("texto")
	_ficha_puesto.label_settings.font_color = color
	var nombre: String = NOMBRES_PERSONAJES[_elegido[_puesto]["Personaje"]] if _con_kurt else GameManager.nombre_puesto(_puesto)
	_ficha_nombre.text = nombre.to_upper()
	_fondo_nombre.text = nombre.to_upper()
