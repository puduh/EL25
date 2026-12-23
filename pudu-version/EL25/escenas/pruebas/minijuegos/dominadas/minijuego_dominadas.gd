# minijuego_dominadas.gd — MINIJUEGO DE DOMINADAS (partida custom, antes de jugar): decide QUIÉN EMPIEZA AL ARCO.
# LARGO (~185 líneas): turnos + pelota difícil van juntos. En la versión base: la "pelota difícil" en su propio nodo.
# Por turnos, cada jugador pasa al centro con la pelota en el piso: la levanta con Dominar y domina lo más que pueda.
# El turno termina cuando la pelota toca el piso (o se acaba el tiempo). Solo cuenta las dominadas (apretar Dominar y
#   pegarle, incluida la que la levanta): los roces con el cuerpo no cuentan. Cámara en 3/4, para ver la profundidad.
# [mixto-kurt] CPU AL TIRO (cpu_al_tiro): los CPU no dominan en pantalla, su número sale al azar; solo juegan los humanos.
# El que hizo MENOS toques va al arco. Si empatan, repiten solo los empatados. Los CPU dominan DE VERDAD (con sus animaciones):
# se acomodan bajo la pelota y la dominan hasta un número al azar de toques; ahí la dejan caer.
# SOLO AQUÍ la pelota es más difícil: después de cada dominada se desvía un poco al azar (costados, adelante o atrás),
# y MÁS mientras peor fue el toque (fuera de la zona buena del cuerpo, lejos del punto dulce): hay que moverse para acomodarse. Pase, remate y chilena no funcionan, y no hay cargas ni sus luces (ni mira de tiro).
# Abierta directo con F6: juega PLAYER 1 con teclado y los demás son CPU.
# Depende de: GameManager (autoload: humano_de, nombre_puesto, apariencia_de, vestir, ir_al_tutorial),
#   la pelota (señales golpeada y toco_piso) y jugador.tscn (se crean aquí, uno por puesto).
# [mixto-kurt] Antes del primer turno de cada humano aparece "CÓMO DOMINAR" (kurt/scripts/ui/aviso_dominar.gd) y al
#   final pasa por el tutorial (las instrucciones; "pasar_por_tutorial" apagado = directo a la partida).
# [online] En una partida online juega el anfitrión y los demás lo ven y mandan sus botones (red/red_minijuego.gd).
extends Node3D

const JUGADOR := preload("res://escenas/pruebas/jugador/jugador.tscn")
const RED_MINIJUEGO := preload("res://escenas/pruebas/red/red_minijuego.gd")  # [online]
const AVISO_DOMINAR := preload("res://kurt/scripts/ui/aviso_dominar.gd")

@export var pelota: RigidBody3D
## Donde domina el que tiene el turno (los pies del jugador; la pelota parte justo delante).
@export var lugar_turno: Vector3 = Vector3(0, 0, 1)
## Los que esperan: en fila, en esta z, separados por "separacion" metros.
@export var fila_z: float = 4.5
@export var separacion: float = 2.2
## Segundos que tiene cada uno para dominar.
@export var tiempo_por_turno: float = 20.0
## Pausa (s) entre un turno y otro, para leer el resultado.
@export var pausa_entre_turnos: float = 1.6
@export_group("Ayuda y después")
## [mixto-kurt] Antes del primer turno de cada humano: cuadro "CÓMO DOMINAR" con sus teclas (se cierra al soltar Dominar;
## el tiempo parte después). Apagado = como antes.
@export var mostrar_como_dominar: bool = true
## [mixto-kurt] Al terminar: encendido = pasa por el tutorial (como antes); apagado = va directo a la partida.
@export var pasar_por_tutorial: bool = true
## [mixto-kurt] Encendido = los CPU no dominan en pantalla: su número de toques sale al azar al tiro (entre
## toques_cpu_minimo y toques_cpu_maximo) y solo se ve jugar a los humanos. Apagado = los CPU dominan de verdad, como antes.
@export var cpu_al_tiro: bool = true
@export_group("Pelota difícil (solo en este minijuego)")
## Después de cada dominada, la pelota se desvía hacia un lado al azar con esta rapidez (m/s):
## "desvio_toque_bueno" con un toque perfecto (calidad 1) y "desvio_toque_malo" con uno pésimo (calidad 0).
@export var desvio_toque_bueno: float = 0.15
@export var desvio_toque_malo: float = 1.6

@export_group("CPU")
## Toques que intenta hacer un CPU (al azar entre estos dos); si la pelota se le arranca, hace menos.
@export var toques_cpu_minimo: int = 2
@export var toques_cpu_maximo: int = 12
## Altura (m sobre los pies) a la que el CPU le pega cuando la pelota viene bajando.
@export var altura_toque_cpu: float = 0.3
## A qué distancia (m) delante de él se acomoda la pelota el CPU.
@export var distancia_cpu: float = 0.45

@export_group("Los que esperan (que no se vean tiesos)")
## [mixto] Cada uno, por su cuenta y a tiempos al azar, hace uno de estos gestos sutiles (armados en modelo_kurt.gd,
## GESTOS_SUTILES), nunca el mismo dos veces seguidas. También sirve cualquier animación de Kurt (ej. "idle" = estirarse).
@export var gestos_espera: PackedStringArray = ["el25/mirar_izquierda", "el25/mirar_derecha", "el25/mirar_suelo",
		"el25/ladear_cabeza", "el25/cambiar_peso"]
## Segundos al azar entre un gesto y el siguiente (mínimo, máximo): cada jugador tiene su propio reloj.
@export var cada_cuanto_gesto: Vector2 = Vector2(6.0, 14.0)
## Rapidez del gesto, al azar entre estas dos (1 = normal; menos = más tranquilo): así no se mueven iguales.
@export var rapidez_gesto: Vector2 = Vector2(0.7, 0.95)
## Prendido: solo se ve el que está dominando; los demás se esconden hasta su turno.
@export var solo_mostrar_al_que_juega: bool = false

var _cuerpos: Array = []  # un jugador por puesto
var _ya_explicado := {}  # puestos que ya vieron "CÓMO DOMINAR"
var _toques: Array[int] = []
var _turno: int = -1  # puesto que está dominando (−1 = nadie)
var _contando: bool = false
var _tiempo: float = 0.0
var _cpu: CharacterBody3D = null  # CPU que está dominando (lo mueve _physics_process)
var _meta_cpu: int = 0  # toques que va a hacer antes de dejarla caer
var _red_mini: Node = null  # [online] la copia por red; null = offline
var _turno_visible: int = -1  # de quién es el turno (en un invitado lo dice el anfitrión)
var _botones_guardados := {}  # acción → sus botones (pase y remate se apagan mientras dura el minijuego)


func _ready() -> void:
	_poner_cancha()
	# [mixto] En la Calle, durante las dominadas no pasan autos (atropellaban al que dominaba). En la partida siguen igual.
	for auto in get_tree().get_nodes_in_group("auto"):
		auto.queue_free()
	for puesto in GameManager.PUESTOS:
		var cuerpo: CharacterBody3D = JUGADOR.instantiate()
		for sobra in ["Cargas", "IndicadorCargas", "MiraTiro", "Golpes/Chilena"]:  # sin cargas, ni sus luces, ni chilena
			cuerpo.get_node(sobra).free()
		GameManager.vestir(cuerpo.get_node("Cuerpo/Modelo"), GameManager.apariencia_de(puesto))
		cuerpo.nombre_jugador = GameManager.nombre_puesto(puesto)
		cuerpo.golpeo.connect(_al_golpear.bind(cuerpo))
		cuerpo.get_node("IA").activa = false
		add_child(cuerpo)
		cuerpo.colocar(_lugar_en_fila(puesto))
		cuerpo.mirar_hacia(Vector3.FORWARD, true)
		_quieto(cuerpo, true)
		_cuerpos.append(cuerpo)
		_toques.append(0)
		_gestos_mientras_espera(cuerpo)
	pelota.toco_piso.connect(_al_picar)
	pelota.reinicio_con_r = false
	_apagar_ayudas.call_deferred()
	_apagar_pase_y_remate()
	_red_mini = RED_MINIJUEGO.agregar(self, _cuerpos, pelota, _estado_online, _mostrar_online, true)
	if _red_mini != null:
		if not _red_mini.es_anfitrion():
			return  # [online] el invitado solo mira y manda sus botones
		%Aviso.text = "Esperando a todos…"
		await _red_mini.esperar_a_todos()
	if GameManager.solo_dominadas:
		$Hud/Pantalla/Titulo.text = "SOLO DOMINADAS: gana el que hace más"
	_jugar(_los_que_juegan())


## Solo dominadas: juegan las personas (la CPU saca su número al azar: ganaría sin jugar). Antes de la partida: todos.
func _los_que_juegan() -> Array:
	var todos := range(GameManager.PUESTOS)
	var personas := todos.filter(func(p): return not GameManager.humano_de(p).is_empty())
	return personas if GameManager.solo_dominadas and not personas.is_empty() else todos


## [online] Lo que el anfitrión le cuenta a los invitados, y cómo lo muestran.
func _estado_online() -> Dictionary:
	return {"a": %Aviso.text, "t": %Tiempo.text if %Tiempo.visible else "", "q": _turno, "n": _toques}


func _mostrar_online(estado: Dictionary) -> void:
	%Aviso.text = estado.a
	%Tiempo.visible = estado.t != ""
	%Tiempo.text = estado.t
	_turno_visible = estado.q
	if str(_toques) != str(estado.n):
		_toques.assign(estado.n)
		_mostrar_tabla()


## [mixto-kurt] Cambia la cancha de la escena por la de esta partida (la partida después usa la misma).
func _poner_cancha() -> void:
	var ruta: String = GameManager.CANCHAS.get(GameManager.cancha_para_jugar(), "")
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


func _process(delta: float) -> void:
	if _red_mini == null or _red_mini.es_anfitrion():
		_turno_visible = _turno
	if not _contando:
		return
	if _cpu == null and GameManager.humano_de(_turno).is_empty():
		_terminar_turno()  # [online] el que dominaba se fue de la sala
		return
	_tiempo -= delta
	%Tiempo.text = "%d s" % ceili(maxf(_tiempo, 0.0))
	if _tiempo <= 0.0:
		_terminar_turno()


## CPU con el turno: camina para dejar la pelota delante de sus pies y la domina cuando viene bajando,
## hasta llegar a su meta de toques; después la deja caer (y el turno termina solo al tocar el piso).
func _physics_process(_delta: float) -> void:
	if _cpu == null:
		return
	var punto: Vector3 = pelota.global_position - _cpu.mirando * distancia_cpu
	var falta: Vector3 = punto - _cpu.global_position
	falta.y = 0.0
	_cpu.direccion_deseada = falta.normalized() if falta.length() > 0.12 else Vector3.ZERO
	if _toques[_turno] >= _meta_cpu:
		return
	var en_el_piso: bool = _toques[_turno] == 0
	var bajando: bool = pelota.linear_velocity.y < 0.0 and _cpu.altura_sobre_pies(pelota) < altura_toque_cpu
	if en_el_piso or bajando:
		_cpu.intentar_golpe("Dominar")


## Juega una ronda con esos puestos; si hay empate en el mínimo, repite solo con los empatados.
func _jugar(puestos: Array) -> void:
	for puesto in puestos:
		await _un_turno(puesto)
	if GameManager.solo_dominadas:
		_terminar_solo_dominadas(puestos)
		return
	var minimo: int = puestos.map(func(p): return _toques[p]).min()
	var peores: Array = puestos.filter(func(p): return _toques[p] == minimo)
	if peores.size() > 1:
		%Aviso.text = "¡EMPATE con %d! Repiten:\n%s" % [minimo, ", ".join(peores.map(GameManager.nombre_puesto))]
		await get_tree().create_timer(pausa_entre_turnos * 1.5).timeout
		_jugar(peores)
		return
	for cuerpo in _cuerpos:  # al final se ven todos (también con "solo mostrar al que juega")
		cuerpo.visible = true
	%Aviso.text = "%s VA AL ARCO (%d %s)" % [GameManager.nombre_puesto(peores[0]), minimo, "toque" if minimo == 1 else "toques"]
	await get_tree().create_timer(pausa_entre_turnos * 2.0).timeout
	if pasar_por_tutorial:
		GameManager.ir_al_tutorial(peores[0])
	else:  # [mixto-kurt] directo a la partida, con el que perdió al arco (el tutorial sigue en el menú: CÓMO JUGAR)
		GameManager.empezar_con_arquero(peores[0])


## Juego de barrio "solo dominadas": gana el que hizo más; Dominar = otra ronda, Pausa o Esc = al menú.
func _terminar_solo_dominadas(puestos: Array) -> void:
	var maximo: int = puestos.map(func(p): return _toques[p]).max()
	var ganadores: Array = puestos.filter(func(p): return _toques[p] == maximo)
	for cuerpo in _cuerpos:
		cuerpo.visible = true
	%Aviso.text = "¡%s con %d!\nEnter o A: otra ronda   ·   Esc o B: al menú" % [
			("" if puestos.size() == 1 else ("GANA " if ganadores.size() == 1 else "EMPATAN ")) + ", ".join(ganadores.map(GameManager.nombre_puesto)), maximo]
	while is_inside_tree():
		await get_tree().process_frame
		if Input.is_action_just_pressed("ui_accept"):
			_jugar(_los_que_juegan())
			return
		if Input.is_action_just_pressed("ui_cancel"):
			GameManager.ir_al_menu()
			return


func _un_turno(puesto: int) -> void:
	var cuerpo: CharacterBody3D = _cuerpos[puesto]
	_toques[puesto] = 0
	if cpu_al_tiro and GameManager.humano_de(puesto).is_empty():  # [mixto-kurt] el CPU no se ve: su número al azar
		_toques[puesto] = randi_range(toques_cpu_minimo, toques_cpu_maximo)
		_mostrar_tabla()
		%Aviso.text = "%s (CPU): %d" % [cuerpo.nombre_jugador, _toques[puesto]]
		await get_tree().create_timer(pausa_entre_turnos * 0.5).timeout
		return
	cuerpo.colocar(lugar_turno + Vector3.UP * cuerpo.media_altura)
	cuerpo.mirar_hacia(Vector3.FORWARD, true)
	if solo_mostrar_al_que_juega:  # [mixto] los que esperan se esconden; el de turno se ve
		for otro in _cuerpos:
			otro.visible = otro == cuerpo
	pelota.colocar(lugar_turno + Vector3(0, pelota.radio(), -0.5))
	var humano := GameManager.humano_de(puesto)
	if humano.is_empty():
		%Aviso.text = "%s está dominando…" % cuerpo.nombre_jugador
		_meta_cpu = randi_range(toques_cpu_minimo, toques_cpu_maximo)
		_cpu = cuerpo
		cuerpo.fijar_mirada = true  # se acomoda sin darse vuelta
	else:
		var control: Node = cuerpo.get_node("Control")
		control.prefijo = humano.prefijo
		control.mando = humano.mando if humano.mando >= 0 else 90
		if mostrar_como_dominar and _red_mini == null and not _ya_explicado.has(puesto) and DisplayServer.get_name() != "headless":
			_ya_explicado[puesto] = true  # [mixto-kurt] la primera vez, cómo se domina (con sus teclas)
			%Aviso.text = ""
			var aviso := AVISO_DOMINAR.new()
			add_child(aviso)
			aviso.mostrar(cuerpo.nombre_jugador, humano.prefijo, humano.mando, StreetUI.PLAYER_COLORS[puesto % StreetUI.PLAYER_COLORS.size()])
			await aviso.listo
		%Aviso.text = "%s: ¡levántala con Dominar!" % cuerpo.nombre_jugador
		if _red_mini != null and _red_mini.es_remoto(puesto):
			_red_mini.empezar_turno(puesto)
		_quieto(cuerpo, false)
	_turno = puesto
	_tiempo = tiempo_por_turno
	_contando = true
	%Tiempo.visible = true
	while _turno == puesto:
		await get_tree().process_frame
	_quieto(cuerpo, true)
	_cpu = null
	cuerpo.direccion_deseada = Vector3.ZERO
	cuerpo.fijar_mirada = false
	_mostrar_tabla()
	%Aviso.text = "%s: %d" % [cuerpo.nombre_jugador, _toques[puesto]]
	await get_tree().create_timer(pausa_entre_turnos).timeout
	cuerpo.colocar(_lugar_en_fila(puesto))
	cuerpo.mirar_hacia(Vector3.FORWARD, true)


## Dominada del que tiene el turno (apretó Dominar y le pegó; los roces con el cuerpo no cuentan): suma un toque y
## la pelota se desvía según qué tan bueno fue (calidad 0 a 1).
func _al_golpear(golpe: String, calidad: float, cuerpo: Node) -> void:
	if _turno >= 0 and cuerpo == _cuerpos[_turno] and golpe == "dominar":
		_toques[_turno] += 1
		%Aviso.text = str(_toques[_turno])
		_desviar(lerpf(desvio_toque_malo, desvio_toque_bueno, clampf(calidad, 0.0, 1.0)))


## La pelota recién golpeada se va hacia un lado al azar (después de que el golpe ya la lanzó).
func _desviar(rapidez: float) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var lado := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	pelota.colocar(pelota.global_position, pelota.linear_velocity + lado * rapidez * randf_range(0.7, 1.0))


## Pase y remate no funcionan en este minijuego: se les sacan los botones y se devuelven al salir.
func _apagar_pase_y_remate() -> void:
	for numero in range(1, 5):
		for accion in ["p%d_pasar" % numero, "p%d_rematar" % numero]:
			if InputMap.has_action(accion):
				_botones_guardados[accion] = InputMap.action_get_events(accion)
				InputMap.action_erase_events(accion)


func _exit_tree() -> void:
	for accion in _botones_guardados:
		for evento in _botones_guardados[accion]:
			InputMap.action_add_event(accion, evento)


func _al_picar() -> void:
	if _turno >= 0 and _toques[_turno] > 0:
		_terminar_turno()


func _terminar_turno() -> void:
	_contando = false
	_turno = -1
	%Tiempo.visible = false


## Quieto = no lee botones (espera su turno o ya jugó).
func _quieto(cuerpo: Node, si: bool) -> void:
	cuerpo.get_node("Control").process_mode = Node.PROCESS_MODE_DISABLED if si else Node.PROCESS_MODE_INHERIT


## [mixto] Mientras no le toca, cada jugador hace un gesto de vez en cuando (a su propio tiempo, no todos juntos).
func _gestos_mientras_espera(cuerpo: Node) -> void:
	if gestos_espera.is_empty():
		return
	await get_tree().create_timer(randf_range(1.0, cada_cuanto_gesto.y)).timeout  # el primero, también al azar
	var anterior := ""
	while is_instance_valid(cuerpo) and cuerpo.is_inside_tree():
		var modelo: Node = cuerpo.get_node("Cuerpo/Modelo")
		var le_toca: bool = _turno_visible >= 0 and _cuerpos[_turno_visible] == cuerpo
		var dura := 0.0  # lo que dura el gesto: la espera se cuenta después de que termina
		var animador: AnimationPlayer = modelo.get("_kurt")
		if not le_toca and modelo.has_method("gesto") and animador != null:
			var opciones := Array(gestos_espera).filter(func(g): return g != anterior)
			var nombre: String = opciones.pick_random() if not opciones.is_empty() else gestos_espera[0]
			anterior = nombre
			var rapidez := randf_range(rapidez_gesto.x, rapidez_gesto.y)
			modelo.gesto(nombre, rapidez)
			if animador.has_animation(nombre):
				dura = animador.get_animation(nombre).length / rapidez
		await get_tree().create_timer(dura + randf_range(cada_cuanto_gesto.x, cada_cuanto_gesto.y)).timeout


func _lugar_en_fila(puesto: int) -> Vector3:
	var x := (puesto - (GameManager.PUESTOS - 1) / 2.0) * separacion
	return Vector3(x, _cuerpos[0].media_altura if not _cuerpos.is_empty() else 0.85, fila_z)


func _mostrar_tabla() -> void:
	var lineas: Array = []
	for puesto in _cuerpos.size():
		if GameManager.solo_dominadas and not puesto in _los_que_juegan():
			continue
		lineas.append("%s: %d" % [_cuerpos[puesto].nombre_jugador, _toques[puesto]])
	%Tabla.text = "\n".join(lineas)


## Las zonas de colores y textos de depuración (grupo "ayudas_visuales") no se ven en el minijuego.
func _apagar_ayudas() -> void:
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		ayuda.visible = false
