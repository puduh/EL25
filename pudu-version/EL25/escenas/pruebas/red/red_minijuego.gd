# red_minijuego.gd — MINIJUEGOS ONLINE (dominadas, patadas y pelotazos): lo mismo que red_partida.gd pero para los
# minijuegos. Lo agrega cada minijuego con agregar(); offline devuelve null y el minijuego sigue como siempre.
# LARGO (~260 líneas): anfitrión e invitado son las dos mitades de lo mismo. En la versión base: junto con red_partida.gd.
# ANFITRIÓN: juega el minijuego de verdad. Varias veces por segundo manda una FOTO: dónde está cada muñeco y la pelota, y
#   el "estado" que arma el minijuego (textos, barras, de quién es el turno). Los gestos, golpes y sonidos van como avisos.
#   Espera a que todos carguen antes de partir (esperar_a_todos()).
# INVITADO: no calcula nada: dibuja la foto y manda sus botones (Remate e izquierda/derecha; en las dominadas, todos los
#   botones por su Control, igual que en la partida).
# Depende de: GameManager.red (systems/red.gd). Señal: todos_listos (interna).
extends Node

signal todos_listos

## Fotos por segundo, atraso con que las dibuja el invitado (s) y espera máxima a que todos carguen (s).
@export var fotos_por_segundo: int = 40
@export var atraso: float = 0.07
@export var espera_maxima: float = 20.0

const NUMEROS := 16  # números por muñeco en la foto

## Los munecos, en orden de puesto, y la pelota (puede no haber).
var cuerpos: Array = []
var pelota: RigidBody3D = null
## ANFITRIÓN: función del minijuego que devuelve su estado (un diccionario). INVITADO: función que lo muestra.
var pedir_estado: Callable
var mostrar_estado: Callable
## Las dominadas usan el Control del jugador (se mueve y domina); los castigos, solo Remate y los lados.
var con_control: bool = false

var _red: Node
var _anfitrion := false
var _listos := false
var _espera := 0.0
var _entradas := {}  # puesto → último paquete del invitado
var _vistos := {}  # puesto → apretones de Remate ya usados
var _apretones := 0  # invitado: cuántas veces apretó Remate
var _flecha := 0.0  # invitado: dónde estaba la flecha al apretar
## INVITADO: dónde está ahora la flecha de la barra de timing (la pone el minijuego: así el apretón vale lo que TÚ viste).
var flecha_ahora := 0.0
var _fotos: Array = []
var _diferencia := INF


## Agrega este nodo al minijuego si la partida es online. Offline: null.
static func agregar(minijuego: Node, munecos: Array, balon: RigidBody3D, estado: Callable, mostrar: Callable, control := false) -> Node:
	if not GameManager.red.en_partida:
		return null
	var nodo = load("res://escenas/pruebas/red/red_minijuego.gd").new()
	nodo.name = "RedMinijuego"
	nodo.cuerpos = munecos
	nodo.pelota = balon
	nodo.pedir_estado = estado
	nodo.mostrar_estado = mostrar
	nodo.con_control = control
	minijuego.add_child(nodo)
	return nodo


func _ready() -> void:
	_red = GameManager.red
	_red.partida = self
	_anfitrion = _red.es_anfitrion()
	if _anfitrion:
		for puesto in cuerpos.size():
			cuerpos[puesto].golpeo.connect(func(golpe: String, calidad: float): avisar("golpeo", [puesto, golpe, calidad]))
			if con_control and es_remoto(puesto):
				cuerpos[puesto].get_node("Control").remoto = {"e": Vector2.ZERO}
		revisar_listos.call_deferred()
		return
	for puesto in cuerpos.size():
		var j: Node = cuerpos[puesto]
		j.set_physics_process(false)
		j.espejo = {"piso": true}
		j.get_node("IA").set_physics_process(false)
		for golpe in j.get_node("Golpes").get_children():
			golpe.set_physics_process(false)
		var control: Node = j.get_node("Control")
		control.solo_enviar = true
		var mio: bool = con_control and puesto == _red.puesto_local()
		control.process_mode = Node.PROCESS_MODE_INHERIT if mio else Node.PROCESS_MODE_DISABLED
		if mio:
			control.prefijo = "p1_"
			control.mando = GameManager.humano_de(puesto).get("mando", 90)
	if pelota != null:
		pelota.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		pelota.freeze = true
		pelota.contact_monitor = false
		pelota.set_physics_process(false)
		pelota.set_process_unhandled_input(false)
	_red.avisar_listo()


func _exit_tree() -> void:
	if _red != null and _red.partida == self:
		_red.partida = null


func es_anfitrion() -> bool:
	return _anfitrion


## ¿Este puesto lo juega una persona desde OTRO PC?
func es_remoto(puesto: int) -> bool:
	var humano: Dictionary = GameManager.humano_de(puesto)
	return not humano.is_empty() and int(humano.get("red", 0)) != _red.mi_id()


# ---------------------------------------------------------------- Anfitrión

## Espera a que todos los invitados carguen el minijuego (o a que pase la espera máxima).
func esperar_a_todos() -> void:
	if not _listos:
		await todos_listos


func revisar_listos() -> void:
	if _listos or not _anfitrion:
		return
	if _espera <= espera_maxima:
		for miembro in _red.miembros:
			if int(miembro.id) != 0 and int(miembro.id) != _red.mi_id() and not int(miembro.id) in _red.listos:
				return
	_listos = true
	todos_listos.emit()


func recibir_entrada(id: int, paquete: Dictionary) -> void:
	var puesto: int = _red.puesto_de(id)
	if puesto < 0 or puesto >= cuerpos.size() or paquete.is_empty():
		return
	if con_control:
		cuerpos[puesto].get_node("Control").remoto = paquete
	elif not _entradas.has(puesto):
		_vistos[puesto] = int(paquete.get("r", 0))
	_entradas[puesto] = paquete


## Le toca a un puesto: olvida lo que apretó mientras esperaba.
func empezar_turno(puesto: int) -> void:
	if con_control:
		var control: Node = cuerpos[puesto].get_node("Control")
		control._vistos.clear()
		control.olvidar()
	else:
		_vistos[puesto] = int(_entradas.get(puesto, {}).get("r", 0))


## ¿El invitado de ese puesto apretó Remate? (cada apretón se cuenta una vez). Si se fue de la sala, aprieta solo.
func apreto(puesto: int) -> bool:
	if GameManager.humano_de(puesto).is_empty():
		return true
	var van := int(_entradas.get(puesto, {}).get("r", 0))
	if van == int(_vistos.get(puesto, 0)):
		return false
	_vistos[puesto] = int(_vistos.get(puesto, 0)) + 1
	return true


## Dónde veía la flecha de la barra ese invitado cuando apretó.
func flecha(puesto: int) -> float:
	return float(_entradas.get(puesto, {}).get("f", 0.0))


## Izquierda/derecha del invitado (−1 a 1).
func eje(puesto: int) -> float:
	return float(_entradas.get(puesto, {}).get("x", 0.0))


## Repite algo en los invitados: "golpeo" [puesto, golpe, calidad], "animar" [puesto, función, animación],
## "sonar" [ruta del sonido, tono] o "fulgor" [].
func avisar(que: String, datos: Array) -> void:
	if _anfitrion:
		_red.enviar_aviso("", que, datos)


## Un invitado se fue (red.gd ya lo pasó a CPU en GameManager.humanos).
func se_fue(_id: int) -> void:
	revisar_listos()


func _physics_process(delta: float) -> void:
	var ciclos := Engine.get_physics_frames()
	if not _anfitrion:
		if not con_control:
			if Input.is_action_just_pressed("p1_rematar"):
				_apretones += 1
				_flecha = flecha_ahora
			_red.enviar_entrada({"r": _apretones, "f": _flecha, "x": Input.get_axis("p1_izquierda", "p1_derecha")})
		return
	if not _listos:
		_espera += delta
		revisar_listos()
	if ciclos % maxi(1, roundi(Engine.physics_ticks_per_second / float(fotos_por_segundo))) == 0:
		_red.enviar_foto_minijuego(_sacar_foto(), pedir_estado.call())


func _sacar_foto() -> PackedFloat32Array:
	var f := PackedFloat32Array([Time.get_ticks_msec()])
	var q := Quaternion.IDENTITY
	var p := Vector3.ZERO
	if pelota != null:
		q = pelota.global_transform.basis.get_rotation_quaternion()
		p = pelota.global_position
	f.append_array([p.x, p.y, p.z, q.x, q.y, q.z, q.w])
	for j: Node in cuerpos:
		var c: Node3D = j.get_node("Cuerpo")
		f.append_array([j.global_position.x, j.global_position.y, j.global_position.z, j.velocity.x, j.velocity.y, j.velocity.z,
				j.mirando.x, j.mirando.z, c.position.x, c.position.y, c.position.z, c.rotation.x, c.rotation.y, c.rotation.z,
				1.0 if j.is_on_floor() else 0.0, 1.0 if j.visible else 0.0])
	return f


# ---------------------------------------------------------------- Invitado

func recibir_foto_minijuego(foto: PackedFloat32Array, estado: Dictionary) -> void:
	if _anfitrion or foto.size() != 8 + NUMEROS * cuerpos.size():
		return
	_diferencia = minf(_diferencia, foto[0] - float(Time.get_ticks_msec()))
	_fotos.append(foto)
	while _fotos.size() > 30:
		_fotos.pop_front()
	mostrar_estado.call(estado)


func recibir_aviso(_ruta: String, que: String, datos: Array) -> void:
	match que:
		"golpeo":
			cuerpos[datos[0]].golpeo.emit(datos[1], datos[2])
		"animar":
			var modelo: Node = cuerpos[datos[0]].get_node_or_null("Cuerpo/Modelo")
			if modelo != null and modelo.has_method(datos[1]):
				modelo.call(datos[1], datos[2])
		"sonar":
			sonar(self, load(datos[0]), datos[1])
		"fulgor":
			if pelota != null:
				pelota.get_node("Fulgor").encender()


func _process(_delta: float) -> void:
	if _anfitrion or _fotos.is_empty():
		return
	var hora := float(Time.get_ticks_msec()) + _diferencia - atraso * 1000.0
	var a: PackedFloat32Array = _fotos[0]
	var b: PackedFloat32Array = _fotos[0]
	for i in _fotos.size():
		if _fotos[i][0] <= hora:
			a = _fotos[i]
			b = _fotos[mini(i + 1, _fotos.size() - 1)]
	var t := 0.0 if b[0] <= a[0] else clampf((hora - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	if pelota != null:
		pelota.global_transform = Transform3D(Basis(Quaternion(a[4], a[5], a[6], a[7]).slerp(Quaternion(b[4], b[5], b[6], b[7]), t)), _mezclar(a, b, 1, t))
	for puesto in cuerpos.size():
		var j: Node = cuerpos[puesto]
		var i := 8 + puesto * NUMEROS
		j.global_position = _mezclar(a, b, i, t)
		j.velocity = Vector3(b[i + 3], b[i + 4], b[i + 5])
		j.mirando = Vector3(b[i + 6], 0.0, b[i + 7])
		var c: Node3D = j.get_node("Cuerpo")
		c.position = _mezclar(a, b, i + 8, t)
		c.rotation = Vector3(lerp_angle(a[i + 11], b[i + 11], t), lerp_angle(a[i + 12], b[i + 12], t), lerp_angle(a[i + 13], b[i + 13], t))
		j.espejo = {"piso": b[i + 14] > 0.5}
		j.visible = b[i + 15] > 0.5


func _mezclar(a: PackedFloat32Array, b: PackedFloat32Array, i: int, t: float) -> Vector3:
	var desde := Vector3(a[i], a[i + 1], a[i + 2])
	var hasta := Vector3(b[i], b[i + 1], b[i + 2])
	return hasta if desde.distance_to(hasta) > 1.5 else desde.lerp(hasta, t)


# ---------------------------------------------------------------- Compartido

## Un sonido de una vez por el bus Efectos.
static func sonar(donde: Node, sonido: AudioStream, tono: float) -> void:
	if sonido == null:
		return
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = sonido
	reproductor.pitch_scale = tono
	reproductor.bus = &"Efectos"
	donde.add_child(reproductor)
	reproductor.finished.connect(reproductor.queue_free)
	reproductor.play()


## Botones del final de un castigo. Anfitrión: Otra partida, Volver a la sala, Volver al menú. Invitado: solo salir (el
## anfitrión decide qué sigue).
static func acomodar_botones(otra: Button, volver: Button) -> void:
	if not GameManager.red.en_partida:
		return
	if GameManager.red.es_anfitrion():
		boton_sala(volver)
	else:
		otra.visible = false
		volver.text = "Salir de la sala"


## Agrega "Volver a la sala" antes de "Volver al menú" (copia de ese botón). Solo la aprieta el anfitrión: van todos.
static func boton_sala(volver: Button) -> Button:
	var boton := volver.duplicate(0) as Button  # 0 = sin copiar sus conexiones
	boton.unique_name_in_owner = false
	boton.name = "VolverSala"
	boton.text = "Volver a la sala"
	boton.pressed.connect(GameManager.red.volver_a_la_sala)
	volver.add_sibling(boton)
	volver.get_parent().move_child(boton, volver.get_index())
	return boton
