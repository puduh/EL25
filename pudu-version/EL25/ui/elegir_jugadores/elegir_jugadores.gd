# elegir_jugadores.gd — PARTIDA RÁPIDA (y PARTIDA CUSTOM), antes de jugar: 1) ¿cuántos jugadores? (1 a 4) y 2) UNIRSE: cada persona
# aprieta un botón para tomar su puesto.
#   · Con MANDO: A o Start → toma el primer puesto libre y ese mando pasa a ser el suyo.
#   · Con TECLADO: cualquier tecla de un jugador (P1: WASD, Espacio, K…; P2: flechas, Num…; P3: TFGH, V…) toma
#     ese puesto (P1, P2 o P3), si está libre.
# Cuando se unieron todos, empieza la partida: personajes y cancha al azar, cámara Lateral TV; los puestos que
# sobran los juega la IA. Esc o B vuelve atrás.
# En PARTIDA CUSTOM (GameManager.modo_custom), en vez de empezar la partida pasa a armar los personajes,
# y en el paso 1 aparece el botón Cancha (cada clic pasa a la siguiente: Al azar, Cancha baby, Pasaje…).
# Depende de: GameManager (autoload) → empezar_partida().
extends Control

## Segundos que se ve "¡Listos!" antes de empezar.
@export var espera_inicio: float = 1.0

var _cantidad: int = 0
var _humanos: Array = []  # {"prefijo": "p1_", "mando": n o −1}
var _escuchando: bool = false


func _ready() -> void:
	for numero in range(1, 5):
		var boton: Button = get_node("%%Cantidad%d" % numero)
		boton.pressed.connect(_elegir_cantidad.bind(numero))
	%Volver.pressed.connect(GameManager.ir_al_menu)
	%Cantidad1.grab_focus()
	%Cancha.visible = GameManager.modo_custom
	%Cancha.pressed.connect(_siguiente_cancha)
	if GameManager.modo_custom:
		$Panel/Columna/Titulo.text = "Partida custom"
	_mostrar_cancha()
	_mostrar_puestos()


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
	if evento is InputEventJoypadButton and evento.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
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
	if %Paso2.visible:
		_escuchando = false
		%Paso2.visible = false
		%Paso1.visible = true
		%Cantidad1.grab_focus()
	else:
		GameManager.ir_al_menu()


func _unir(prefijo: String, mando: int) -> void:
	_humanos.append({"prefijo": prefijo, "mando": mando})
	_mostrar_puestos()
	if _humanos.size() >= _cantidad:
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
	if _cantidad > 0:
		%Aviso.text = "Faltan %d. Aprieten A o Dominar para entrar." % (_cantidad - _humanos.size())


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
