# peatones.gd — [mixto-kurt] GENTE DEL BARRIO en la cancha "Calle": caminan por las veredas de la calle que cruza
# (y así cruzan el pasaje, por las cebras, en medio del partido), esperan la micro en el paradero mirando el celular y
# pasan mamás con sus hijos de la mano. La PELOTA REBOTA EN ELLOS (como en el auto: choque de verdad solo con la
# pelota; a los jugadores no los empujan). Si un jugador se les pone delante, se detienen un momento.
# LARGO (~230 líneas): rutas + personas + paradero juntos en el prototipo. En la versión base: una escena "peaton" aparte.
# Se arma solo, por código, con los modelos de kurt/assets/characters/peatones/ (kurt/tools/peatones/build_peaton.py).
# Dónde va: cancha_kurt.gd lo pone DENTRO del modelo de la calle (VisualKurt), así que todas las coordenadas de aquí
# son las de Kurt: x a lo largo del pasaje (hacia el arco), z a lo largo de la calle que cruza (+z = lado de la cámara).
# En los minijuegos (ahí no hay autos: los borran) solo quedan los que esperan micro, sin choque.
# ONLINE: los decide el anfitrión y los manda en su foto (grupo "red_extra", red_partida.gd); el invitado solo los dibuja.
# Depende de: jugadores en el grupo "jugadores". No emite señales.
extends Node3D

const DIR := "res://kurt/assets/characters/peatones/"
## Cada persona: colores (multiplican la textura de esa pieza), rapidez al caminar (m/s) y si es niño.
const PERSONAS := {
	"mama": {"tint": {"female_casualsuit01": Color(0.85, 0.6, 0.9), "ponytail01": Color(0.35, 0.25, 0.2)}, "rapidez": 1.15},
	"hijo": {"tint": {"male_casualsuit03": Color(0.6, 0.8, 1.0), "short01": Color(0.3, 0.22, 0.16)}, "rapidez": 1.15, "nino": true},
	"hija": {"tint": {"female_casualsuit01": Color(1.0, 0.62, 0.72), "braid01": Color(0.3, 0.2, 0.14)}, "rapidez": 1.15, "nino": true},
	"abuela": {"tint": {"female_elegantsuit01": Color(0.62, 0.45, 0.55)}, "rapidez": 0.8},
	"maestro": {"tint": {}, "rapidez": 1.35},
	"estudiante": {"tint": {"long01": Color(0.4, 0.28, 0.2)}, "rapidez": 1.3},
	"caballero": {"tint": {"male_elegantsuit01": Color(0.65, 0.6, 0.55)}, "rapidez": 0.95},
}
## Rutas por las veredas (x, z de Kurt). La del oeste y la del este cruzan el pasaje (la cancha) por las cebras.
const RUTA_OESTE := [Vector2(-8.1, -42.0), Vector2(-8.1, 38.0)]
const RUTA_ESTE := [Vector2(1.75, 36.0), Vector2(1.75, -9.4)]  # llega al paradero (o sigue por la orilla)
const RUTA_SIGUE := [Vector2(0.56, -10.6), Vector2(0.56, -18.5), Vector2(1.75, -20.0), Vector2(1.75, -42.0)]
## Dónde se para la gente a esperar la micro (frente a la banca) y hacia dónde mira (la calle, -x).
const PUESTOS_MICRO := [Vector2(1.42, -12.7), Vector2(1.48, -14.4)]

@export_group("Cuánta gente")
## Máximo de personas caminando a la vez (más los que esperan micro).
@export var max_caminando: int = 4
## Segundos entre una salida y la siguiente (al azar entre x e y).
@export var entre_salidas: Vector2 = Vector2(5.0, 12.0)
## Probabilidad de que la que sale sea una mamá con su hijo o hija.
@export_range(0.0, 1.0) var probabilidad_mama_con_hijo: float = 0.3
## Cuánto rato espera la micro cada uno antes de irse (s).
@export var espera_micro: Vector2 = Vector2(35.0, 80.0)
@export_group("Choque")
## Radio del choque con la pelota (m). El de los niños es 0,8 de este.
@export var radio_choque: float = 0.24
## Si un jugador está a menos de esto delante, se detiene (máximo segundos_esperar).
@export var distancia_ceder: float = 1.1
@export var segundos_ceder: float = 2.5

var _libres: Array = []       # modelos sin usar (id)
var _gente: Array = []        # cada uno: {nodo, id, ruta, i, rapidez, anim, estado, hasta, ...}
var _falta := 2.0
var _solo_adorno := false
var _copia := false  # online, invitado: los mueve red_dibujar() con lo que manda el anfitrión
const ANIMS := ["idle", "walk", "phone"]
var _t := 0.0  # tiempo de juego (con pausa y cámara lenta incluidas), no el reloj de la pared


func _ready() -> void:
	add_to_group("red_extra")  # online: va en la foto del anfitrión
	_libres = PERSONAS.keys()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _copia:
		return
	_solo_adorno = get_tree().get_nodes_in_group("auto").is_empty()  # minijuego: borraron los autos
	for p in PUESTOS_MICRO:  # al empezar ya hay gente esperando la micro
		var id := _sacar(["abuela", "caballero", "estudiante", "maestro"])
		if id != "":
			_esperar_micro(_crear(id, Vector3(p.x, 0.0, p.y)), p)


func _physics_process(delta: float) -> void:
	if _copia:
		return
	_t += delta
	if not _solo_adorno:
		_falta -= delta
		if _falta <= 0.0:
			_falta = randf_range(entre_salidas.x, entre_salidas.y)
			_salir_alguien()
	for g in _gente.duplicate():
		_mover(g, delta)


# ---------------------------------------------------------------- quién sale
func _salir_alguien() -> void:
	var caminando := _gente.filter(func(g): return g.estado != "espera").size()
	if caminando >= max_caminando:
		return
	var ruta: Array = RUTA_OESTE if randf() < 0.5 else RUTA_ESTE
	if ruta == RUTA_OESTE and randf() < 0.5:
		ruta = ruta.duplicate()
		ruta.reverse()  # la del oeste se camina en los dos sentidos
	if randf() < probabilidad_mama_con_hijo and caminando + 2 <= max_caminando and "mama" in _libres:
		var nino := _sacar(["hijo", "hija"])
		if nino != "":
			_libres.erase("mama")
			var mama := _caminar(_crear("mama", _v3(ruta[0])), ruta, 0.0)
			var hijo := _caminar(_crear(nino, _v3(ruta[0])), ruta, 0.55)  # al lado, hacia las casas
			hijo.rapidez = mama.rapidez
			return
	var id := _sacar(["maestro", "estudiante", "caballero", "abuela"])
	if id != "":
		_caminar(_crear(id, _v3(ruta[0])), ruta, 0.0)


func _sacar(opciones: Array) -> String:
	var hay := opciones.filter(func(x): return x in _libres)
	if hay.is_empty():
		return ""
	var id: String = hay.pick_random()
	_libres.erase(id)
	return id


# ---------------------------------------------------------------- una persona
func _crear(id: String, lugar: Vector3) -> Dictionary:
	var raiz := Node3D.new()
	raiz.name = "Peaton_" + id
	add_child(raiz)
	raiz.position = lugar
	var modelo: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	raiz.add_child(modelo)
	var datos: Dictionary = PERSONAS[id]
	for n in modelo.find_children("*", "MeshInstance3D", true, false):  # colores de la ropa y el pelo
		var mi := n as MeshInstance3D
		for parte in datos.tint:
			if String(mi.name).ends_with(parte):
				for s in mi.mesh.get_surface_count():
					var m := mi.mesh.surface_get_material(s)
					if m is StandardMaterial3D:
						var c := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
						c.albedo_color = datos.tint[parte]
						mi.set_surface_override_material(s, c)
	var nino: bool = datos.get("nino", false)
	if not _solo_adorno:  # choque de verdad con la pelota (capa mundo), no con los jugadores
		var cuerpo := AnimatableBody3D.new()
		cuerpo.collision_layer = 1
		cuerpo.collision_mask = 0
		var rebote := PhysicsMaterial.new()
		rebote.bounce = 0.45  # la pelota rebota en la gente (algo menos que en un muro)
		rebote.friction = 0.6
		cuerpo.physics_material_override = rebote
		var forma := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = radio_choque * (0.8 if nino else 1.0)
		cap.height = 1.15 if nino else 1.7
		forma.shape = cap
		forma.position.y = cap.height * 0.5
		cuerpo.add_child(forma)
		raiz.add_child(cuerpo)
		for j in get_tree().get_nodes_in_group("jugadores"):
			if j is PhysicsBody3D:
				cuerpo.add_collision_exception_with(j)
	var anim: AnimationPlayer = modelo.find_child("AnimationPlayer", true, false)
	var g := {"nodo": raiz, "id": id, "anim": anim, "nino": nino, "rapidez": float(datos.rapidez) * randf_range(0.92, 1.08),
			"estado": "camina", "ruta": [], "i": 1, "lado": 0.0, "hasta": 0.0, "cedio": 0.0}
	_gente.append(g)
	return g


func _caminar(g: Dictionary, ruta: Array, lado: float) -> Dictionary:
	g.ruta = ruta
	g.i = 1
	g.lado = lado
	g.estado = "camina"
	g.nodo.position = _v3(ruta[0]) + _corrido(ruta[0], ruta[1], lado)
	_animar(g, "walk")
	return g


func _esperar_micro(g: Dictionary, puesto: Vector2) -> void:
	g.estado = "espera"
	g.puesto = puesto
	g.hasta = _t + randf_range(espera_micro.x, espera_micro.y)
	g.nodo.position = _v3(puesto)
	g.nodo.rotation.y = -PI * 0.5  # mira hacia la calle (-x)
	_animar(g, "phone" if randf() < 0.6 else "idle")
	if g.anim:
		g.anim.seek(randf() * 2.0, true)  # que no se muevan todos al mismo tiempo


func _mover(g: Dictionary, delta: float) -> void:
	var ahora := _t
	if g.estado == "espera":
		if ahora > g.hasta:  # se aburrió: se va caminando por la orilla
			_caminar(g, [g.puesto] + RUTA_SIGUE, 0.0)
		return
	var ruta: Array = g.ruta
	var meta: Vector3 = _v3(ruta[g.i]) + _corrido(ruta[g.i - 1], ruta[g.i], g.lado)
	var falta: Vector3 = meta - g.nodo.position
	falta.y = 0.0
	if falta.length() < 0.15:
		g.i += 1
		if g.i >= ruta.size():
			_llego(g)
		return
	var dir := falta.normalized()
	g.nodo.rotation.y = lerp_angle(g.nodo.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 6.0))
	if _hay_jugador_delante(g, dir) and ahora - g.cedio < segundos_ceder:
		_animar(g, "idle")
		return
	if not _hay_jugador_delante(g, dir):
		g.cedio = ahora
	_animar(g, "walk")
	g.nodo.position += dir * g.rapidez * delta


func _llego(g: Dictionary) -> void:
	if g.ruta == RUTA_ESTE:  # llegó al paradero: si hay puesto, espera; si no, sigue de largo
		for p in PUESTOS_MICRO:
			if not _gente.any(func(o): return o.estado == "espera" and o.get("puesto") == p):
				_esperar_micro(g, p)
				return
		_caminar(g, [Vector2(g.nodo.position.x, g.nodo.position.z)] + RUTA_SIGUE, 0.0)
		return
	_gente.erase(g)  # salió de la vista: queda libre para otra pasada
	_libres.append(g.id)
	g.nodo.queue_free()


func _hay_jugador_delante(g: Dictionary, dir: Vector3) -> bool:
	var yo: Vector3 = g.nodo.global_position
	var adelante := global_basis * dir
	for j in get_tree().get_nodes_in_group("jugadores"):
		var d: Vector3 = (j as Node3D).global_position - yo
		d.y = 0.0
		if d.length() < distancia_ceder and d.normalized().dot(adelante.normalized()) > 0.5:
			return true
	return false


func _animar(g: Dictionary, nombre: String) -> void:
	var ap: AnimationPlayer = g.anim
	if ap == null:
		return
	if ap.current_animation != nombre:
		ap.play(nombre, 0.25)
		ap.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	# los pasos van con la rapidez (los niños dan pasos más cortos: más rápido)
	ap.speed_scale = (g.rapidez / 1.2) * (1.45 if g.nino else 1.0) if nombre == "walk" else 1.0


# ---------------------------------------------------------------- online (red_partida.gd)
## Anfitrión: por cada persona (siempre en el mismo orden): [está, x, z, giro, animación, rapidez de la animación].
func red_foto() -> Array:
	var f := []
	for id in PERSONAS:
		var g: Dictionary = _de(id)
		if g.is_empty():
			f.append_array([0.0, 0.0, 0.0, 0.0, 0.0, 1.0])
			continue
		var ap: AnimationPlayer = g.anim
		var anim := ANIMS.find(ap.current_animation) if ap else 0
		f.append_array([1.0, g.nodo.position.x, g.nodo.position.z, g.nodo.rotation.y, maxi(anim, 0),
				ap.speed_scale if ap else 1.0])
	return f


## Invitado: borra a la gente que sacó por su cuenta y desde ahora solo dibuja lo del anfitrión (sin choque: la pelota
## la mueve el anfitrión).
func red_copiar() -> void:
	_copia = true
	_solo_adorno = true
	for g in _gente.duplicate():
		_gente.erase(g)
		g.nodo.queue_free()
	_libres = PERSONAS.keys()


## Invitado: dibuja a cada persona entre dos fotos (a y b, t de 0 a 1).
func red_dibujar(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> void:
	var i := 0
	for id in PERSONAS:
		var g: Dictionary = _de(id)
		var esta := b[i] > 0.5
		if esta and g.is_empty():
			_libres.erase(id)
			g = _crear(id, Vector3(b[i + 1], 0.03, b[i + 2]))
			g.estado = "copia"
		elif not esta and not g.is_empty():
			_gente.erase(g)
			_libres.append(id)
			g.nodo.queue_free()
		if esta:
			var desde := Vector3(a[i + 1], 0.03, a[i + 2]) if a[i] > 0.5 else Vector3(b[i + 1], 0.03, b[i + 2])
			var hasta := Vector3(b[i + 1], 0.03, b[i + 2])
			g.nodo.position = hasta if desde.distance_to(hasta) > 3.0 else desde.lerp(hasta, t)
			g.nodo.rotation.y = lerp_angle(a[i + 3], b[i + 3], t)
			var ap: AnimationPlayer = g.anim
			if ap:
				var nombre: String = ANIMS[clampi(int(b[i + 4]), 0, ANIMS.size() - 1)]
				if ap.current_animation != nombre:
					ap.play(nombre, 0.25)
					ap.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
				ap.speed_scale = b[i + 5]
		i += 6


func _de(id: String) -> Dictionary:
	for g in _gente:
		if g.id == id:
			return g
	return {}


# ---------------------------------------------------------------- ayudantes
func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.03, p.y)


## Corrimiento al lado del camino (el niño va al lado de su mamá, hacia las casas: lejos del centro de la calle).
func _corrido(desde: Vector2, _hasta: Vector2, lado: float) -> Vector3:
	if lado == 0.0:
		return Vector3.ZERO
	return Vector3(signf(desde.x + 3.0) * lado, 0.0, 0.0)  # la calle que cruza va por x = -3
