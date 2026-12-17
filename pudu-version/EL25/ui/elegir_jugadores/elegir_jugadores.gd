# elegir_jugadores.gd — PARTIDA RÁPIDA (y PARTIDA CUSTOM), antes de jugar: 1) ¿cuántos jugadores? (1 a 4) y 2) UNIRSE: cada persona
# aprieta un botón para tomar su puesto.
#   · Con MANDO: A o Start → toma el primer puesto libre y ese mando pasa a ser el suyo.
#   · Con TECLADO: cualquier tecla de un jugador (P1: WASD, Espacio, K…; P2: flechas, Num…; P3: TFGH, V…) toma
#     ese puesto (P1, P2 o P3), si está libre.
# Cuando se unieron todos, empieza la partida: personajes y cancha al azar, cámara Lateral TV; los puestos que
# sobran los juega la IA. Esc o B vuelve atrás.
# En PARTIDA CUSTOM (GameManager.modo_custom), en vez de empezar la partida pasa a armar los personajes,
# y en el paso 1 aparecía el botón Cancha ([mixto] ahora oculto: la cancha se elige en el menú JUGAR).
# [mixto-kurt] Estilo "Barrio Pro": título en Anton, una TARJETA por puesto (color del jugador, teclado o mando,
#   ¿listo?) en vez de las líneas de texto, y la barra de botones abajo. La lógica de unirse no cambió: las tarjetas
#   solo muestran lo mismo que las etiquetas Puesto1..4 (que siguen ahí, ocultas, para las pruebas automáticas).
# [mixto-kurt] SIN EL PASO 1: ya no se pregunta "¿Cuántos juegan?" (se repetía con las tarjetas). Se abre directo en
#   UNIRSE: entra el que quiera (A o una tecla suya) y, cuando están todos, START o ENTER (o el botón EMPEZAR) parte la
#   partida; con los 4 adentro parte sola. Los puestos sin nadie los juega la IA.
# Depende de: GameManager (autoload) → empezar_partida(); StreetUI (kurt/, colores y letras).
extends Control

const UI := preload("res://kurt/scripts/ui/street_ui.gd")

## Segundos que se ve "¡Listos!" antes de empezar.
@export var espera_inicio: float = 1.0

var _cantidad: int = 0
var _humanos: Array = []  # {"prefijo": "p1_", "mando": n o −1}
var _escuchando: bool = false
var _tarjetas: Array = []  # por puesto: {"caja", "estilo", "dispositivo", "estado"}


func _ready() -> void:
	for numero in range(1, 5):
		var boton: Button = get_node("%%Cantidad%d" % numero)
		boton.pressed.connect(_elegir_cantidad.bind(numero))
	%Volver.pressed.connect(GameManager.ir_al_menu)
	%Cancha.visible = false  # [mixto] la cancha ya se elige en el menú JUGAR (estaba repetida; pedido de Pudú 2026-12-10)
	%Cancha.pressed.connect(_siguiente_cancha)
	if GameManager.modo_custom:
		$Panel/Columna/Titulo.text = "Partida custom"
	_estilo_barrio()
	_mostrar_cancha()
	_elegir_cantidad(GameManager.PUESTOS)  # [mixto-kurt] sin el paso 1: directo a unirse (los que no entran, IA)


## Botón Cancha (solo custom): pasa a la siguiente cancha; después de la última vuelve a "Al azar" (vacío).
func _siguiente_cancha() -> void:
	var opciones: Array = [""] + GameManager.canchas_disponibles()
	GameManager.cancha = opciones[(opciones.find(GameManager.cancha) + 1) % opciones.size()]
	_mostrar_cancha()


func _mostrar_cancha() -> void:
	%Cancha.text = "Cancha: " + (GameManager.cancha if GameManager.cancha != "" else "Al azar")


func _elegir_cantidad(numero: int) -> void:
	_cantidad = numero
	_humanos = []
	%Paso1.visible = false
	%Paso2.visible = true
	_mostrar_puestos()
	await get_tree().create_timer(0.2).timeout  # que el mismo botón que eligió no cuente como "unirse"
	_escuchando = true


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_atras()
		return
	if not _escuchando or not evento.is_pressed() or evento.is_echo():
		return
	# [mixto-kurt] START o ENTER: empiezan los que ya entraron (el resto, IA).
	if (evento is InputEventJoypadButton and evento.button_index == JOY_BUTTON_START) \
			or (evento is InputEventKey and evento.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _es_tecla_de(evento, "p2_")):
		get_viewport().set_input_as_handled()
		_empezar()
		return
	if evento is InputEventJoypadButton and evento.button_index == JOY_BUTTON_A:
		if not _mando_usado(evento.device):
			var libre := _puesto_libre()
			if libre != "":
				_unir(libre, evento.device)
	elif evento is InputEventKey:
		for numero in range(1, 4):
			var prefijo := "p%d_" % numero
			if _es_tecla_de(evento, prefijo) and not _ocupado(prefijo):
				_unir(prefijo, -1)


func _atras() -> void:
	GameManager.ir_al_menu()  # [mixto-kurt] ya no hay paso 1 al que volver


func _unir(prefijo: String, mando: int) -> void:
	_humanos.append({"prefijo": prefijo, "mando": mando})
	_mostrar_puestos()
	if _humanos.size() >= _cantidad:
		_empezar()


## [mixto-kurt] Empiezan los que entraron (al menos uno): START, ENTER, el botón EMPEZAR o los 4 adentro.
func _empezar() -> void:
	if not _escuchando or _humanos.is_empty():
		return
	_escuchando = false
	%Aviso.text = "¡A jugar!"
	await get_tree().create_timer(espera_inicio).timeout
	if GameManager.modo_custom:
		GameManager.armar_personajes(_humanos)
	else:
		GameManager.empezar_partida(_humanos)


func _mostrar_puestos() -> void:
	for numero in range(1, 5):
		var prefijo := "p%d_" % numero
		var texto := "JUGADOR %d: " % numero
		var humano = _humano(prefijo)
		if humano != null:
			texto += "Listo"
		else:
			texto += "libre"
		get_node("%%Puesto%d" % numero).text = texto
		_pintar_tarjeta(numero, humano)
	if _escuchando or _cantidad > 0:  # [mixto-kurt] ya no hay "faltan n": entra el que quiera
		%Aviso.text = "Entren con A o una tecla suya. Cuando estén todos: START o ENTER." if _humanos.is_empty() \
				else "%d adentro. ¿Están todos? START o ENTER para jugar (los demás, la IA)." % _humanos.size()


func _humano(prefijo: String):
	for humano in _humanos:
		if humano.prefijo == prefijo:
			return humano
	return null


func _ocupado(prefijo: String) -> bool:
	return _humano(prefijo) != null


func _mando_usado(mando: int) -> bool:
	for humano in _humanos:
		if humano.mando == mando:
			return true
	return false


func _puesto_libre() -> String:
	for numero in range(1, 5):
		if not _ocupado("p%d_" % numero):
			return "p%d_" % numero
	return ""


## true si la tecla es de alguna acción de ese jugador (p1_saltar, p1_dominar…).
func _es_tecla_de(evento: InputEventKey, prefijo: String) -> bool:
	for accion in GameManager.ACCIONES:
		if InputMap.has_action(prefijo + accion) and evento.is_action(prefijo + accion):
			return true
	return false


# ---------------------------------------------------------------- estilo "Barrio Pro" (solo se ve; no cambia la lógica)
## Panel a lo ancho, título grande, tarjetas de los puestos y barra de botones abajo.
func _estilo_barrio() -> void:
	var velo := ColorRect.new()
	velo.color = Color(UI.INK, 0.62)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	move_child(velo, $Fondo.get_index() + 1)
	$Panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Panel.offset_left = 48
	$Panel.offset_top = 40
	$Panel.offset_right = -48
	$Panel.offset_bottom = -78
	var titulo: Label = $Panel/Columna/Titulo
	titulo.text = titulo.text.to_upper()
	titulo.add_theme_font_override("font", UI.FONT_TITLE)
	titulo.add_theme_font_size_override("font_size", 46)
	for numero in range(1, 5):
		var boton: Button = get_node("%%Cantidad%d" % numero)
		boton.custom_minimum_size = Vector2(96, 76)
		boton.add_theme_font_override("font", UI.FONT_TITLE)
		boton.add_theme_font_size_override("font_size", 42)
		boton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		get_node("%%Puesto%d" % numero).visible = false
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 18)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	%Paso2.add_child(fila)
	%Paso2.move_child(fila, 0)
	for numero in range(1, 5):
		fila.add_child(_nueva_tarjeta(numero))
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 26)
	barra.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	barra.offset_left = 56
	barra.offset_top = -56
	barra.offset_bottom = -22
	barra.add_child(UI.hint("A", "Entrar"))
	barra.add_child(UI.hint("START", "Empezar"))  # [mixto-kurt]
	barra.add_child(UI.hint("B", "Volver"))
	add_child(barra)
	# [mixto-kurt] Botones para el mouse (Volver quedó en el paso 1, que ya no se ve). Sin foco: así A en el mando
	# sigue siendo "entrar" y no aprieta un botón.
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 18)
	botones.alignment = BoxContainer.ALIGNMENT_END
	%Paso2.add_child(botones)
	for dato in [["VOLVER", _atras], ["EMPEZAR", _empezar]]:
		var boton := Button.new()
		boton.text = dato[0]
		boton.focus_mode = Control.FOCUS_NONE
		boton.add_theme_font_override("font", UI.FONT_TITLE)
		boton.add_theme_font_size_override("font_size", 30)
		boton.custom_minimum_size = Vector2(200, 0)
		boton.pressed.connect(dato[1])
		botones.add_child(boton)


func _nueva_tarjeta(numero: int) -> Control:
	var color: Color = UI.PLAYER_COLORS[numero - 1]
	var caja := PanelContainer.new()
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.custom_minimum_size = Vector2(0, 250)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(color, 0.12)
	estilo.border_width_top = 6
	estilo.border_color = color
	estilo.content_margin_left = 18
	estilo.content_margin_right = 18
	estilo.content_margin_top = 14
	estilo.content_margin_bottom = 16
	caja.add_theme_stylebox_override("panel", estilo)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	caja.add_child(col)
	col.add_child(UI.title("P%d" % numero, 40, color))
	var dispositivo := UI.label("", 17, UI.TEXT_DIM, UI.FONT_UI)
	col.add_child(dispositivo)
	var hueco := Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(hueco)
	var estado := UI.label("", 24, UI.TEXT, UI.FONT_UI)
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(estado)
	_tarjetas.append({"caja": caja, "estilo": estilo, "dispositivo": dispositivo, "estado": estado})
	return caja


## Lo mismo que dice "JUGADOR n: Listo / libre", en la tarjeta: color, teclado o mando, y si entró.
func _pintar_tarjeta(numero: int, humano) -> void:
	if _tarjetas.size() < numero:
		return
	var t: Dictionary = _tarjetas[numero - 1]
	var color: Color = UI.PLAYER_COLORS[numero - 1]
	var en_juego := numero <= maxi(_cantidad, 1)
	(t.caja as Control).modulate.a = 1.0 if en_juego or humano != null else 0.45
	(t.estilo as StyleBoxFlat).bg_color = Color(color, 0.2 if humano != null else 0.08)
	if humano != null:
		t.dispositivo.text = "TECLADO" if humano.mando < 0 else "MANDO %d" % (humano.mando + 1)
		t.estado.text = "¡LISTO!"
		t.estado.label_settings.font_color = Color(0.24, 0.75, 0.35)
	elif en_juego:
		t.dispositivo.text = "LIBRE"
		t.estado.text = "Aprieta A o una tecla de P%d para entrar" % numero if numero <= 3 else "Aprieta A en un mando para entrar"
		t.estado.label_settings.font_color = UI.TEXT
	else:
		t.dispositivo.text = "CPU"
		t.estado.text = "Lo juega la IA"
		t.estado.label_settings.font_color = UI.TEXT_DIM
