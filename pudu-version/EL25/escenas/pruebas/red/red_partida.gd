# red_partida.gd — PARTIDO ONLINE: copia la partida del ANFITRIÓN en los INVITADOS. Lo agrega partida_prueba.gd (nodo
# "RedPartida") solo si la partida viene de una sala online (GameManager.red.en_partida). Offline no existe.
# LARGO (~290 líneas): el anfitrión y el invitado son las dos mitades de lo mismo (lo que uno manda, el otro lo lee).
#   En la versión base: "foto" y "avisos" en scripts aparte.
# ANFITRIÓN: corre el partido de verdad. Los botones de cada invitado llegan por red al Control de su jugador
#   (control_teclado_mando.gd, variable "remoto"). Varias veces por segundo manda una FOTO (dónde está la pelota y cada
#   jugador, y cómo está: corriendo, al arco, con la pelota en las manos...) y reenvía los AVISOS (las señales: toque,
#   gol, falta, puntos, golpes...). Espera a que todos carguen la cancha antes de partir.
# INVITADO: no calcula nada. Apaga la física, la IA y las reglas, dibuja las fotos suavizadas (un poquito atrasadas,
#   "atraso", para que no se vea a tirones) y repite los avisos en sus propios nodos: así el marcador, los sonidos y las
#   animaciones funcionan igual que siempre, sin tocarlos. Su Control solo junta botones y los manda (solo_enviar).
# [mixto-kurt] EXTRAS DE LA CANCHA (grupo "red_extra": los autos y los peatones de la Calle): en el anfitrión cada uno
#   agrega su estado al final de la foto (red_foto()); en el invitado dejan de decidir solos (red_copiar()) y dibujan
#   lo que manda el anfitrión (red_dibujar(a, b, t)). Así todos ven el mismo auto y la misma gente al mismo tiempo.
# Depende de: GameManager.red (systems/red.gd), jugador.gd (espejo), control_teclado_mando.gd (remoto, solo_enviar) y
#   los nodos de Testing3d (pelota, Arbitro, Puntos, grupo "arco"). No emite señales.
extends Node

## Fotos por segundo que manda el anfitrión. Más = más suave pero más internet.
@export var fotos_por_segundo: int = 60
## Segundos de atraso con que el invitado dibuja la foto (más = más suave si el internet tiembla; menos = más al día).
@export var atraso: float = 0.06
## Si algo salta más que esto (m) entre dos fotos (un reinicio), se pone de una, sin deslizarlo.
@export var salto_maximo: float = 3.0
## Segundos que el anfitrión espera a que todos carguen la cancha antes de partir.
@export var espera_maxima: float = 20.0

## Los 4 jugadores, en orden de puesto (los pasa partida_prueba.gd antes de agregar este nodo).
var cuerpos: Array = []

# Banderas del estado de cada jugador en la foto (una por bit).
const PISO := 1
const ATAJANDO := 2
const CORRIENDO := 4
const ESTIRADA := 8
const LESIONADO := 16
const EN_MANOS := 32
const EN_EL_SUELO := 64
const AL_ARCO := 128
const QUEMAR := 256
const CUATRO_CARGAS := 512
const MANOS_ABIERTAS := 1024
const GOLPES_CARGA := ["Dominar", "Pase", "Remate"]
const TAMANO_JUGADOR := 16  # números por jugador en la foto
const TAMANO_PELOTA := 10

var _red: Node
var _pelota: RigidBody3D
var _arbitro: Node
var _puntos: Node
var _anfitrion: bool = false
var _esperando: bool = false
var _espera: float = 0.0
var _cada: int = 2  # manda una foto cada tantos ciclos de física
var _cargas_vistas: Array = []  # anfitrión: [golpe, fracción] de cada Control (de su señal carga_cambio)
# Invitado: fotos recibidas [hora del anfitrión, foto] y diferencia de reloj con el anfitrión.
var _fotos: Array = []
var _diferencia: float = INF
var _registro: float = 0.0
var _avisos: int = 0  # avisos recibidos (para el registro del modo de prueba)
var _segundos: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue mandando y recibiendo con el juego en pausa
	_red = GameManager.red
	_red.partida = self
	_anfitrion = _red.es_anfitrion()
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	_arbitro = get_parent().get_node_or_null("Arbitro")
	_puntos = get_parent().get_node_or_null("Puntos")
	_cada = maxi(1, roundi(Engine.physics_ticks_per_second / float(maxi(fotos_por_segundo, 1))))
	for i in cuerpos.size():
		_cargas_vistas.append(["", 0.0])
	if _anfitrion:
		_preparar_anfitrion()
	else:
		_preparar_invitado()


func _exit_tree() -> void:
	if _red.partida == self:
		_red.partida = null


# ---------------------------------------------------------------- Anfitrión

func _preparar_anfitrion() -> void:
	for puesto in cuerpos.size():
		var control: Node = cuerpos[puesto].get_node("Control")
		var humano: Dictionary = GameManager.humanos[puesto] if puesto < GameManager.humanos.size() else {}
		if humano.has("red") and humano.red != _red.mi_id():
			control.remoto = {"e": Vector2.ZERO}  # sus botones llegan por red (hasta el primer paquete: quieto)
		control.carga_cambio.connect(func(golpe: String, fraccion: float): _cargas_vistas[puesto] = [golpe, fraccion])
	for fuente in _fuentes():
		var nodo: Node = fuente[0]
		var ruta := str(get_parent().get_path_to(nodo))
		nodo.connect(fuente[1], func(a = null, b = null, c = null, d = null): _reenviar(ruta, fuente[1], [a, b, c, d]))
	_esperando = _red.miembros.size() > 1
	if _esperando:
		get_tree().paused = true  # hasta que todos carguen la cancha
		revisar_listos()


## Las señales que se repiten en los invitados: [nodo, señal].
func _fuentes() -> Array:
	var lista := []
	if _pelota != null:
		for senal in ["toco_piso", "toco_cuerpo", "golpeada", "reiniciada", "body_entered"]:
			lista.append([_pelota, senal])
	for arco in get_tree().get_nodes_in_group("arco"):
		lista.append([arco, "gol"])
		lista.append([arco, "fuera"])
	for cuerpo: Node in cuerpos:
		for senal in ["golpeo", "sin_alcance", "atajada"]:
			lista.append([cuerpo, senal])
		if cuerpo.has_node("Cargas"):
			lista.append([cuerpo.get_node("Cargas"), "cargas_cambiaron"])
		if cuerpo.has_node("Golpes/Chilena"):
			lista.append([cuerpo.get_node("Golpes/Chilena"), "empezo"])
	if _arbitro != null:
		for senal in ["toque", "falta", "gol", "evento"]:
			lista.append([_arbitro, senal])
	if _puntos != null:
		for senal in ["puntos_cambiaron", "llegaron_a_la_meta"]:
			lista.append([_puntos, senal])
	return lista


## Manda un aviso a los invitados. Los nodos van como su ruta (cada PC tiene los suyos).
func _reenviar(ruta: String, senal: String, argumentos: Array) -> void:
	var cuantos: int = 0
	for info in get_parent().get_node(ruta).get_signal_list():
		if info.name == senal:
			cuantos = info.args.size()
	var lista := []
	for i in cuantos:
		var valor = argumentos[i]
		lista.append({"nodo": str(get_parent().get_path_to(valor))} if valor is Node else valor)
	_red.enviar_aviso(ruta, senal, lista)


## Un invitado ya cargó: si están todos (o pasó la espera), parte el partido.
func revisar_listos() -> void:
	if not _esperando:
		return
	for miembro in _red.miembros:
		if int(miembro.id) != 0 and int(miembro.id) != _red.mi_id() and not int(miembro.id) in _red.listos:
			return
	_partir()


func _partir() -> void:
	_esperando = false
	get_tree().paused = false


## Llegaron los botones de un invitado: van al Control de su jugador.
func recibir_entrada(id: int, paquete: Dictionary) -> void:
	var puesto: int = _red.puesto_de(id)
	if puesto >= 0 and puesto < cuerpos.size() and not paquete.is_empty():
		cuerpos[puesto].get_node("Control").remoto = paquete


## Un invitado se fue: su jugador lo juega la IA desde ahora.
func se_fue(id: int) -> void:
	for puesto in cuerpos.size():
		var humano: Dictionary = GameManager.humanos[puesto] if puesto < GameManager.humanos.size() else {}
		if humano.get("red", 0) == id:
			cuerpos[puesto].get_node("Control").remoto = {}
			cuerpos[puesto].get_node("IA").activar(true)
	revisar_listos()


func _physics_process(_delta: float) -> void:
	if not _anfitrion:
		return
	if _esperando:
		_espera += get_physics_process_delta_time()
		if _espera > espera_maxima:
			_partir()
	if Engine.get_physics_frames() % _cada == 0:
		_red.enviar_foto(_sacar_foto())
	if _red.prueba != "" and Engine.get_physics_frames() % Engine.physics_ticks_per_second == 0:
		print("[red] anfitrión: pelota en ", _pelota.global_position.snapped(Vector3.ONE * 0.01),
				" · jugador del invitado en ", (cuerpos[1] as Node3D).global_position.snapped(Vector3.ONE * 0.01))


## La foto: [hora, pelota (10), jugadores (16 cada uno), árbitro (3), puntos (1)].
func _sacar_foto() -> PackedFloat32Array:
	var f := PackedFloat32Array([Time.get_ticks_msec()])
	var q := _pelota.global_transform.basis.get_rotation_quaternion()
	var p := _pelota.global_position
	var v := _pelota.linear_velocity
	f.append_array([p.x, p.y, p.z, q.x, q.y, q.z, q.w, v.x, v.y, v.z])
	for puesto in cuerpos.size():
		var j: Node = cuerpos[puesto]
		var cuerpo: Node3D = j.get_node("Cuerpo")
		var cargas: Node = j.get_node_or_null("Cargas")
		var banderas := 0
		banderas |= PISO if j.is_on_floor() else 0
		banderas |= ATAJANDO if j.esta_atajando() else 0
		banderas |= CORRIENDO if j.esta_corriendo() else 0
		banderas |= ESTIRADA if j.esta_en_estirada() else 0
		banderas |= LESIONADO if j.esta_lesionado() else 0
		banderas |= EN_MANOS if j.tiene_pelota_en_manos() else 0
		banderas |= EN_EL_SUELO if j.esta_en_el_suelo() else 0
		banderas |= AL_ARCO if j.al_arco else 0
		banderas |= QUEMAR if j.puede_quemar else 0
		banderas |= CUATRO_CARGAS if cargas != null and cargas.tiene_4_cargas else 0
		banderas |= MANOS_ABIERTAS if j.manos_abiertas() else 0
		var carga: Array = _cargas_vistas[puesto]
		f.append_array([j.global_position.x, j.global_position.y, j.global_position.z, j.velocity.x, j.velocity.y, j.velocity.z,
				j.mirando.x, j.mirando.z, cuerpo.rotation.y, cuerpo.rotation.z, banderas, j.estamina, j.segundos_lesion(),
				GOLPES_CARGA.find(carga[0]), carga[1], cargas.cargas if cargas != null else 0])
	var ultimo: Node = _arbitro.ultimo_toque if _arbitro != null else null
	f.append_array([_arbitro.toques_en_cadena if _arbitro != null else 0, cuerpos.find(ultimo),
			1 if _arbitro != null and _arbitro.pico_despues_del_toque else 0, _puntos.puntos if _puntos != null else 0])
	for extra in _extras():  # [mixto-kurt] autos y peatones: [cuántos números, los números...]
		var datos: PackedFloat32Array = PackedFloat32Array(extra.red_foto())
		f.append(datos.size())
		f.append_array(datos)
	return f


## [mixto-kurt] Lo de la cancha que también va en la foto (grupo "red_extra"), siempre en el mismo orden en todos los PC.
func _extras() -> Array:
	var lista := get_tree().get_nodes_in_group("red_extra")
	lista.sort_custom(func(a, b): return str(a.get_path()) < str(b.get_path()))
	return lista


# ---------------------------------------------------------------- Invitado

## Apaga todo lo que calcula (física, IA, reglas): en el invitado solo se dibuja lo que manda el anfitrión.
func _preparar_invitado() -> void:
	var mio: int = _red.puesto_local()
	for puesto in cuerpos.size():
		var j: Node = cuerpos[puesto]
		j.set_physics_process(false)
		j.espejo = {"piso": true}
		j.get_node("IA").activar(false)
		j.get_node("IA").set_physics_process(false)
		var control: Node = j.get_node("Control")
		control.solo_enviar = puesto == mio
		control.set_physics_process(puesto == mio)
		for golpe in j.get_node("Golpes").get_children():
			golpe.set_physics_process(false)
			golpe.set_process(false)
		j.get_node("ZonaAtajada").set_physics_process(false)
	_pelota.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_pelota.freeze = true
	_pelota.contact_monitor = false
	_pelota.set_physics_process(false)
	_pelota.set_process_unhandled_input(false)  # la R reinicia solo en el anfitrión
	for regla in [_arbitro, _puntos]:
		if regla != null:
			regla.set_physics_process(false)
			regla.set_process(false)
	for arco in get_tree().get_nodes_in_group("arco"):
		for area in arco.find_children("*", "Area3D", false, false):
			area.set_deferred("monitoring", false)
	for extra in _extras():  # [mixto-kurt] autos y peatones: los decide el anfitrión
		extra.red_copiar()
	_soltar_reglas.call_deferred()
	_red.avisar_listo()


## Corta las conexiones que harían que el invitado decida cosas solo (las reglas, la IA, los toques de la pelota):
## sus avisos llegan del anfitrión. Se hace después de que todos se conectaron (algunos se conectan un ciclo tarde).
func _soltar_reglas() -> void:
	await get_tree().process_frame
	var nodos: Array = [_pelota, _arbitro, _puntos]
	nodos.append_array(get_tree().get_nodes_in_group("arco"))
	for j: Node in cuerpos:
		nodos.append_array([j, j.get_node("IA"), j.get_node_or_null("Cargas"), j.get_node("ZonaAtajada")])
		nodos.append_array(j.get_node("Golpes").get_children())
	for nodo in nodos:
		if nodo == null:
			continue
		for conexion in nodo.get_incoming_connections():
			var senal: Signal = conexion.signal
			if senal.is_connected(conexion.callable):
				senal.disconnect(conexion.callable)


## Llegó un aviso del anfitrión: se repite la misma señal en el nodo de este PC.
func recibir_aviso(ruta: String, senal: String, argumentos: Array) -> void:
	var nodo := get_parent().get_node_or_null(ruta)
	if nodo == null:
		return
	_avisos += 1
	var lista := []
	for valor in argumentos:
		lista.append(get_parent().get_node_or_null(valor.nodo) if valor is Dictionary and valor.has("nodo") else valor)
	nodo.callv("emit_signal", [senal] + lista)
	if nodo == _arbitro and senal == "falta":
		_arbitro.congelar()  # la pausa de la falta también en este PC (no se mandan botones)


func recibir_foto(foto: PackedFloat32Array) -> void:
	if _anfitrion or foto.size() < 1 + TAMANO_PELOTA + TAMANO_JUGADOR * cuerpos.size() + 4:
		return
	var ahora := float(Time.get_ticks_msec())
	_diferencia = minf(_diferencia, foto[0] - ahora)  # la foto que llegó más rápido marca la diferencia de reloj
	_fotos.append(foto)
	while _fotos.size() > 30:
		_fotos.pop_front()


func _process(delta: float) -> void:
	if _anfitrion or _fotos.is_empty():
		return
	# Hora del anfitrión que toca dibujar (un poquito atrás, para tener siempre dos fotos entre las que suavizar).
	var hora := float(Time.get_ticks_msec()) + _diferencia - atraso * 1000.0
	var a: PackedFloat32Array = _fotos[0]
	var b: PackedFloat32Array = _fotos[0]
	for i in _fotos.size():
		if _fotos[i][0] <= hora:
			a = _fotos[i]
			b = _fotos[mini(i + 1, _fotos.size() - 1)]
	var t := 0.0 if b[0] <= a[0] else clampf((hora - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	_dibujar(a, b, t)
	_anotar_en_registro(delta)


func _dibujar(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> void:
	var p := _mezclar(a, b, 1, t)
	var qa := Quaternion(a[4], a[5], a[6], a[7])
	var qb := Quaternion(b[4], b[5], b[6], b[7])
	_pelota.global_transform = Transform3D(Basis(qa.slerp(qb, t)), p)
	for puesto in cuerpos.size():
		var j: Node = cuerpos[puesto]
		var i := 1 + TAMANO_PELOTA + puesto * TAMANO_JUGADOR
		j.global_position = _mezclar(a, b, i, t)
		j.velocity = Vector3(b[i + 3], b[i + 4], b[i + 5])
		j.mirando = Vector3(b[i + 6], 0.0, b[i + 7])
		var cuerpo: Node3D = j.get_node("Cuerpo")
		cuerpo.rotation.y = lerp_angle(a[i + 8], b[i + 8], t)
		cuerpo.rotation.z = lerpf(a[i + 9], b[i + 9], t)
		var banderas := int(b[i + 10])
		if bool(banderas & AL_ARCO) != j.al_arco:
			j.poner_al_arco(bool(banderas & AL_ARCO))
		j.puede_quemar = bool(banderas & QUEMAR)
		j.estamina = b[i + 11]
		j.espejo = {"piso": bool(banderas & PISO), "atajando": bool(banderas & ATAJANDO),
				"corriendo": bool(banderas & CORRIENDO), "estirada": bool(banderas & ESTIRADA),
				"lesionado": bool(banderas & LESIONADO), "segundos_lesion": int(b[i + 12]),
				"en_manos": bool(banderas & EN_MANOS), "en_el_suelo": bool(banderas & EN_EL_SUELO),
				"manos_abiertas": bool(banderas & MANOS_ABIERTAS)}
		_carga(j, puesto, int(b[i + 13]), b[i + 14])
		var cargas: Node = j.get_node_or_null("Cargas")
		if cargas != null:
			cargas.cargas = int(b[i + 15])
			cargas.tiene_4_cargas = bool(banderas & CUATRO_CARGAS)
	var k := 1 + TAMANO_PELOTA + cuerpos.size() * TAMANO_JUGADOR
	if _arbitro != null:
		_arbitro.toques_en_cadena = int(b[k])
		_arbitro.ultimo_toque = cuerpos[int(b[k + 1])] if int(b[k + 1]) >= 0 else null
		_arbitro.pico_despues_del_toque = b[k + 2] > 0.5
	if _puntos != null:
		_puntos.puntos = int(b[k + 3])
	var e := k + 4  # [mixto-kurt] autos y peatones
	for extra in _extras():
		if e >= b.size() or e >= a.size():
			break
		var n := int(b[e])
		if int(a[e]) == n and e + 1 + n <= b.size():
			extra.red_dibujar(a.slice(e + 1, e + 1 + n), b.slice(e + 1, e + 1 + n), t)
		e += 1 + n


## Posición (3 números desde "i") entre dos fotos. Si saltó mucho (un reinicio), la de la foto nueva, sin deslizar.
func _mezclar(a: PackedFloat32Array, b: PackedFloat32Array, i: int, t: float) -> Vector3:
	var desde := Vector3(a[i], a[i + 1], a[i + 2])
	var hasta := Vector3(b[i], b[i + 1], b[i + 2])
	return hasta if desde.distance_to(hasta) > salto_maximo else desde.lerp(hasta, t)


## El anillo de carga y la mira del invitado: la carga que manda el anfitrión (señal carga_cambio del Control).
func _carga(j: Node, puesto: int, golpe: int, fraccion: float) -> void:
	var nombre: String = GOLPES_CARGA[golpe] if golpe >= 0 else ""
	var antes: Array = _cargas_vistas[puesto]
	if antes[0] != nombre or absf(antes[1] - fraccion) > 0.01:
		_cargas_vistas[puesto] = [nombre, fraccion]
		j.get_node("Control").carga_cambio.emit(nombre, fraccion)


## Modo de prueba escondido: cada segundo escribe dónde ve la pelota y cuántos avisos le llegaron (para comparar las
## dos ventanas). Con --red-probar-botones, a los 5 s el invitado "aprieta" adelante 1,5 s (prueba sus botones por red).
func _anotar_en_registro(delta: float) -> void:
	if _red.prueba == "":
		return
	_segundos += delta
	if "--red-probar-botones" in OS.get_cmdline_user_args():
		if _segundos > 5.0 and _segundos < 6.5:
			Input.action_press("p1_adelante")
		elif _segundos >= 6.5 and Input.is_action_pressed("p1_adelante"):
			Input.action_release("p1_adelante")
	_registro += delta
	if _registro >= 1.0:
		_registro = 0.0
		print("[red] invitado ve la pelota en ", _pelota.global_position.snapped(Vector3.ONE * 0.01),
				" · su jugador en ", (cuerpos[_red.puesto_local()] as Node3D).global_position.snapped(Vector3.ONE * 0.01),
				" · avisos ", _avisos, " · marcador ", _puntos.puntos if _puntos != null else -1)
