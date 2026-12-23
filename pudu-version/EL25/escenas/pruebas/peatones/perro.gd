# perro.gd — EL QUILTRO de la cancha "Calle" (equipo, 2026-12-16: eventos al azar). Cada cierto rato entra corriendo por la
# calle, busca la pelota y: JUEGA con ella (la empuja unas veces con el hocico) o SE LA LLEVA un ratito en el hocico, la suelta
# y se va. Nunca se la quita al arquero de las manos. Lo que hace el perro corta la cadena de toques (no provoca faltas).
# LARGO (~230 líneas): el perro se arma por código con formas simples (todavía no hay modelo). En la versión base: su escena.
# Dónde va: cancha_kurt.gd lo pone DENTRO del modelo de la calle, junto a los peatones (coordenadas de Kurt).
# ONLINE: lo decide el anfitrión y va en su foto (grupo "red_extra"), igual que autos y peatones.
# Depende de: la pelota (grupo "pelota": golpear, colocar) y los jugadores (grupo "jugadores"). No emite señales.
extends Node3D

## Segundos hasta la primera visita y entre una y otra (al azar entre x e y).
@export var primera_visita: Vector2 = Vector2(35.0, 60.0)
@export var entre_visitas: Vector2 = Vector2(50.0, 95.0)
## Rapidez corriendo (m/s).
@export var rapidez: float = 6.0
## Probabilidad de que se lleve la pelota (si no, juega con ella) y cuántos segundos la lleva.
@export_range(0.0, 1.0) var probabilidad_llevarsela: float = 0.35
@export var segundos_llevandola: float = 3.0
## Cuántos empujones le da si juega, y con qué fuerza (m/s).
@export var empujones: Vector2i = Vector2i(2, 4)
@export var fuerza_empujon: float = 4.5
## Si en estos segundos no la alcanza, se aburre y se va.
@export var paciencia: float = 9.0
## Por dónde entra y sale (x, z de Kurt): los dos lados de la calle que cruza.
@export var entradas: PackedVector2Array = PackedVector2Array([Vector2(-3.0, -30.0), Vector2(-3.0, 30.0)])

var _estado := "fuera"  # fuera, busca, lleva, se_va
var _falta := 0.0
var _t := 0.0
var _quedan := 0
var _se_la_lleva := false
var _espera := 0.0
var _destino := Vector3.ZERO
var _copia := false
var _paso := 0.0
var _antes := Vector3.ZERO
var _cuerpo: Node3D
var _patas: Array = []
var _cola: Node3D
var _cabeza: Node3D
var _ladrido: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("red_extra")
	_armar()
	visible = false
	_falta = randf_range(primera_visita.x, primera_visita.y)
	await get_tree().physics_frame
	await get_tree().physics_frame
	if get_tree().get_nodes_in_group("auto").is_empty():
		set_physics_process(false)  # minijuego: no molesta


## Que venga ya (pruebas). "llevarsela" fija lo que hace.
func venir_ahora(llevarsela: bool) -> void:
	_entrar()
	_se_la_lleva = llevarsela


func _entrar() -> void:
	var lado: Vector2 = entradas[randi() % entradas.size()]
	position = Vector3(lado.x, 0.0, lado.y)
	visible = true
	_estado = "busca"
	_t = 0.0
	_espera = 0.0
	_quedan = randi_range(empujones.x, empujones.y)
	_se_la_lleva = randf() < probabilidad_llevarsela
	_ladrido.play()


func _physics_process(delta: float) -> void:
	if _copia:
		return
	if _estado == "fuera":
		_falta -= delta
		if _falta <= 0.0:
			_entrar()
		return
	_t += delta
	_espera -= delta
	var pelota := get_tree().get_first_node_in_group("pelota") as RigidBody3D
	match _estado:
		"busca":
			if pelota == null or _t > paciencia:
				_irse()
				return
			var lugar := _en_la_calle(pelota.global_position)
			var falta := lugar - position
			falta.y = 0.0
			if falta.length() > 0.55:
				_correr(falta, delta)
			elif _espera <= 0.0 and pelota.global_position.y - global_position.y < 0.7 and not _en_las_manos(pelota):
				if _se_la_lleva:
					_estado = "lleva"
					_t = 0.0
					_destino = _punto_en_la_cancha()
					_avisar(pelota)
				else:
					_empujar(pelota)
		"lleva":
			if pelota == null:
				_irse()
				return
			var falta := _destino - position
			if falta.length() < 0.4:
				_destino = _punto_en_la_cancha()
			_correr(falta, delta, 0.7)
			var hocico := global_position + global_basis.z.normalized() * 0.5 + Vector3.UP * 0.42
			if _t < segundos_llevandola:
				pelota.colocar(hocico)
			else:
				pelota.colocar(hocico, global_basis.z.normalized() * 1.5)
				_avisar(pelota)
				_ladrido.play()
				_irse()
		"se_va":
			var falta := _destino - position
			if falta.length() < 0.6:
				_estado = "fuera"
				visible = false
				_falta = randf_range(entre_visitas.x, entre_visitas.y)
			else:
				_correr(falta, delta)


func _empujar(pelota: RigidBody3D) -> void:
	var lejos := global_basis.z.normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
	pelota.golpear(lejos * fuerza_empujon + Vector3.UP * randf_range(1.5, 3.0), null, "calle perro")
	_espera = 0.5
	_quedan -= 1
	if randf() < 0.4:
		_ladrido.play()
	if _quedan <= 0:
		_irse()


## El árbitro corta la cadena de toques: la tocó el perro, no un jugador.
func _avisar(pelota: RigidBody3D) -> void:
	pelota.golpeada.emit(null, "calle perro")


func _irse() -> void:
	_estado = "se_va"
	var cerca := entradas[0]
	for e in entradas:
		if absf(e.y - position.z) < absf(cerca.y - position.z):
			cerca = e
	_destino = Vector3(cerca.x, 0.0, cerca.y)


func _correr(hacia: Vector3, delta: float, parte := 1.0) -> void:
	hacia.y = 0.0
	if hacia.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(hacia.x, hacia.z), minf(1.0, delta * 9.0))
	position += hacia.normalized() * minf(rapidez * parte * delta, hacia.length())


## Un lugar del mundo, en las coordenadas de la calle, a la altura del piso y dentro de la cancha.
func _en_la_calle(mundo: Vector3) -> Vector3:
	var cancha := get_tree().get_first_node_in_group("cancha")
	if cancha != null and cancha.get("area_de_juego") is Rect2 and (cancha.area_de_juego as Rect2).has_area():
		var r: Rect2 = (cancha.area_de_juego as Rect2).grow(-0.5)
		mundo.x = clampf(mundo.x, r.position.x, r.end.x)
		mundo.z = clampf(mundo.z, r.position.y, r.end.y)
	var lugar: Vector3 = (get_parent() as Node3D).to_local(mundo)
	lugar.y = 0.0
	return lugar


func _punto_en_la_cancha() -> Vector3:
	return _en_la_calle(global_position + Vector3(randf_range(-5.0, 5.0), 0.0, randf_range(-5.0, 5.0)))


func _en_las_manos(pelota: RigidBody3D) -> bool:
	for j in get_tree().get_nodes_in_group("jugadores"):
		var manos := j.get_node_or_null("ZonaAtajada")
		if manos != null and manos.pelota_en_manos == pelota:
			return true
	return false


## Patas, cola y cabeza se mueven según lo que avanza (también en el invitado online).
func _process(delta: float) -> void:
	if not visible or delta <= 0.0:
		return
	var avance := position.distance_to(_antes)
	_antes = position
	var corre := clampf(avance / delta / rapidez, 0.0, 1.0) if avance < 2.0 else 0.0
	_paso += minf(avance, 0.5) * 9.0
	for i in _patas.size():
		_patas[i].rotation.x = sin(_paso + (0.0 if i < 2 else PI) + (i % 2) * 0.5) * 0.9 * corre
	_cuerpo.position.y = 0.34 + absf(sin(_paso)) * 0.05 * corre
	_cola.rotation.z = sin(Time.get_ticks_msec() / 55.0) * 0.6
	_cabeza.rotation.x = 0.15 * sin(_paso * 0.5)


# ---------------------------------------------------------------- online (red_partida.gd)
func red_foto() -> Array:
	return [1.0 if visible else 0.0, position.x, position.z, rotation.y]


func red_copiar() -> void:
	_copia = true
	visible = false


func red_dibujar(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> void:
	if b[0] > 0.5 and not visible:
		_ladrido.play()
	visible = b[0] > 0.5
	if not visible:
		return
	var desde := Vector3(a[1], 0.0, a[2]) if a[0] > 0.5 else Vector3(b[1], 0.0, b[2])
	position = desde.lerp(Vector3(b[1], 0.0, b[2]), t)
	rotation.y = lerp_angle(a[3], b[3], t)


# ---------------------------------------------------------------- se arma (por código): quiltro café con pecho claro
func _armar() -> void:
	var cafe := _tinte(Color(0.5, 0.31, 0.16))
	var claro := _tinte(Color(0.86, 0.74, 0.56))
	var negro := _tinte(Color(0.05, 0.04, 0.04))
	_cuerpo = Node3D.new()
	_cuerpo.position.y = 0.34
	add_child(_cuerpo)
	_capsula(_cuerpo, 0.115, 0.56, Vector3.ZERO, Vector3(PI * 0.5, 0, 0), cafe)
	_capsula(_cuerpo, 0.105, 0.26, Vector3(0, -0.025, 0.15), Vector3(PI * 0.5, 0, 0), claro)
	_cabeza = Node3D.new()
	_cabeza.position = Vector3(0, 0.15, 0.31)
	_cuerpo.add_child(_cabeza)
	_capsula(_cuerpo, 0.07, 0.26, Vector3(0, 0.08, 0.24), Vector3(0.75, 0, 0), cafe)
	_capsula(_cabeza, 0.088, 0.2, Vector3.ZERO, Vector3(PI * 0.5, 0, 0), cafe)
	_capsula(_cabeza, 0.045, 0.18, Vector3(0, -0.03, 0.12), Vector3(PI * 0.5, 0, 0), claro)
	_capsula(_cabeza, 0.02, 0.04, Vector3(0, -0.01, 0.21), Vector3.ZERO, negro)
	for lado in [-1.0, 1.0]:
		_capsula(_cabeza, 0.032, 0.15, Vector3(0.075 * lado, 0.06, -0.03), Vector3(0.2, 0, 0.7 * lado), cafe)
		_capsula(_cabeza, 0.014, 0.03, Vector3(0.042 * lado, 0.03, 0.08), Vector3.ZERO, negro)
	for z in [0.19, -0.19]:
		for lado in [-1.0, 1.0]:
			var pata := Node3D.new()
			pata.position = Vector3(0.07 * lado, -0.05, z)
			_cuerpo.add_child(pata)
			_capsula(pata, 0.034, 0.3, Vector3(0, -0.14, 0), Vector3.ZERO, cafe)
			_capsula(pata, 0.036, 0.09, Vector3(0, -0.265, 0.015), Vector3(PI * 0.5, 0, 0), claro)
			_patas.append(pata)
	_cola = Node3D.new()
	_cola.position = Vector3(0, 0.07, -0.27)
	_cuerpo.add_child(_cola)
	_capsula(_cola, 0.024, 0.26, Vector3(0, 0.11, -0.05), Vector3(-0.5, 0, 0), cafe)
	_ladrido = AudioStreamPlayer3D.new()
	_ladrido.stream = load("res://kurt/assets/audio/perro.wav")
	_ladrido.unit_size = 10.0
	_ladrido.bus = &"Efectos"
	add_child(_ladrido)


func _tinte(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	return m


func _capsula(padre: Node3D, radio: float, alto: float, lugar: Vector3, giro: Vector3, material: Material) -> void:
	var forma := CapsuleMesh.new()
	forma.radius = radio
	forma.height = maxf(alto, radio * 2.0)
	forma.material = material
	var malla := MeshInstance3D.new()
	malla.mesh = forma
	malla.position = lugar
	malla.rotation = giro
	padre.add_child(malla)
