# jugador.gd — Cuerpo del jugador: camina, salta, gira y lleva Pies y CuerpoFisico (empujan la pelota).
# LARGO (~230 líneas): se acepta en la prueba porque reúne lo que el jugador expone a los demás (moverse, golpes, manos, zonas). En la versión base: separar el rol al arco (manos) y las preguntas de zonas.
# Los botones los lee Control; los golpes viven en Golpes (uno por script) y se piden con intentar_golpe().
# Las zonas de toque las calcula Cuerpo/Zonas. Persona de 1,70 m: el centro está a 0,85 m de los pies.
# AL ARCO (al_arco): se mueve y golpea igual, pero además usa las manos (ZonaAtajada): atajar() la toma y,
# con la pelota en las manos, pase = saque y remate = quemar (si puede_quemar). El árbitro no le cobra doble toque.
extends CharacterBody3D

## El jugador le pegó a la pelota con este golpe ("dominar", "pase", "remate", "saque", "quemar").
signal golpeo(golpe: String)
## Se apretó un golpe pero la pelota no estaba en la zona de toque.
signal sin_alcance(golpe: String)
## Estando al arco, tomó la pelota con las manos.
signal atajada(pelota: Node3D)

## Nombre que aparece en pantalla en las faltas (por ejemplo "PLAYER 1 AL ARCO").
@export var nombre_jugador: String = "PLAYER 1"

@export_group("Rol")
## Empieza al arco. Durante el juego lo cambia el árbitro con poner_al_arco() (el que hace falta va al arco).
@export var al_arco: bool = false

@export_group("Movimiento")
## Rapidez al caminar (m/s).
@export var velocidad: float = 5.0
## Fuerza del salto (m/s hacia arriba).
@export var salto: float = 4.5
## Cuánto se conserva la velocidad hacia adelante al saltar y cuánto se puede mover en el aire
## (0 = salto recto hacia arriba, 1 = salta y avanza como si caminara). Más bajo = salto más vertical.
@export_range(0.0, 1.0) var control_en_el_aire: float = 0.3

@export_group("Cuerpo")
## Distancia del centro del jugador a sus pies (mitad de la altura del cuerpo: 1,70 / 2).
@export var media_altura: float = 0.85

## Hacia dónde mira el jugador (horizontal). Cambia al caminar.
var mirando: Vector3 = Vector3.FORWARD
## Hacia dónde quiere caminar (largo 0 a 1). La escribe el nodo Control en cada ciclo.
var direccion_deseada: Vector3 = Vector3.ZERO
## Al arco, el remate con la pelota en las manos quema. Lo decide el árbitro (del 20 al 24).
var puede_quemar: bool = false

var _pedir_salto: bool = false
var _ultimo_atajar_ms: int = -1000
# Dónde van las partes físicas respecto al centro del jugador (se lee de su posición en el editor).
var _partes_fisicas: Array[Node3D] = []
var _desfases: Array[Vector3] = []

@onready var _cuerpo: Node3D = $Cuerpo
@onready var _golpes: Node = $Golpes
@onready var _zonas: Node3D = $Cuerpo/Zonas
@onready var _manos: Area3D = $ZonaAtajada


func _ready() -> void:
	add_to_group("jugadores")
	# Pies y CuerpoFisico se mueven "sueltos" (top_level) y este script los lleva a su lugar en cada
	# ciclo de física. Colgados del jugador sin más, Godot no les calcula la velocidad y atraviesan la pelota.
	for parte in [$Pies, $CuerpoFisico]:
		_partes_fisicas.append(parte)
		_desfases.append(parte.position)
		parte.top_level = true
		parte.global_position = global_position + parte.position
	_manos.atajada.connect(func(pelota): atajada.emit(pelota))
	poner_al_arco(al_arco)


## Cambia el rol: al arco (usa las manos y empieza mirando a la cancha) o jugador.
func poner_al_arco(si: bool) -> void:
	al_arco = si
	_manos.activa = si
	_manos.soltar()
	if si:
		add_to_group("arquero")
		mirar_hacia(Vector3.BACK)
	else:
		remove_from_group("arquero")
		mirar_hacia(Vector3.FORWARD)


## Al arco: intenta tomar la pelota con las manos (el Control lo llama mientras se mantiene el botón).
func atajar() -> void:
	if al_arco:
		_ultimo_atajar_ms = Time.get_ticks_msec()
		_manos.tomar()


## Está al arco y manteniendo atajar ahora mismo (el modelo estira los brazos).
func esta_atajando() -> bool:
	return al_arco and Time.get_ticks_msec() - _ultimo_atajar_ms < 100


## Tiene la pelota en las manos (el modelo pone los brazos adelante).
func tiene_pelota_en_manos() -> bool:
	return _manos.pelota_en_manos != null


## Al arco: empieza con la pelota en las manos (al reiniciar el nivel).
func dar_pelota(pelota: RigidBody3D) -> void:
	if al_arco:
		_manos.sostener(pelota)


## Suelta la pelota de las manos sin lanzarla (al reiniciar).
func soltar_pelota() -> void:
	_manos.soltar()


## Lo deja quieto en un lugar (al reiniciar el nivel), con sus partes físicas.
func colocar(lugar: Vector3) -> void:
	global_position = lugar
	velocity = Vector3.ZERO
	_pedir_salto = false
	for i in _partes_fisicas.size():
		_partes_fisicas[i].global_position = lugar + _desfases[i]


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _pedir_salto and is_on_floor():
		velocity.y = salto
		# Al despegar se pierde parte del avance: el salto sale más hacia arriba que hacia adelante.
		velocity.x *= control_en_el_aire
		velocity.z *= control_en_el_aire
	_pedir_salto = false
	if is_on_floor():
		if direccion_deseada.length() > 0.01:
			velocity.x = direccion_deseada.x * velocidad
			velocity.z = direccion_deseada.z * velocidad
			mirar_hacia(direccion_deseada)
		else:
			velocity.x = move_toward(velocity.x, 0.0, velocidad)
			velocity.z = move_toward(velocity.z, 0.0, velocidad)
	elif direccion_deseada.length() > 0.01:
		# En el aire solo se corrige un poco la dirección (control_en_el_aire de la velocidad normal).
		var objetivo := direccion_deseada * velocidad * control_en_el_aire
		velocity.x = move_toward(velocity.x, objetivo.x, velocidad * delta * 4.0)
		velocity.z = move_toward(velocity.z, objetivo.z, velocidad * delta * 4.0)
		mirar_hacia(direccion_deseada)
	move_and_slide()
	for i in _partes_fisicas.size():
		_partes_fisicas[i].global_position = global_position + _desfases[i]


## Pide un salto (sale en el próximo ciclo si está en el piso).
## Saltar de nuevo EN EL AIRE = chilena (no hay doble salto).
func saltar() -> void:
	if not is_on_floor():
		# ESPACIO PARA LA CHILENA: cuando exista Golpes/Chilena (golpes/golpe_chilena.gd), este segundo
		# salto la intenta. Hoy no hace nada: sin golpe, sin gesto, sin efecto.
		if _golpes.has_node("Chilena"):
			intentar_golpe("Chilena")
		return
	_pedir_salto = true


## Intenta un golpe por su nombre de nodo dentro de Golpes ("Dominar", "Pase", "Remate").
## "variante": "" normal, "globo" = pase alto (mantener pase + apretar dominar).
## Si sale, avisa golpeo y devuelve true; si la pelota no está al alcance, avisa sin_alcance y devuelve false.
func intentar_golpe(nombre: String, carga: float = 0.0, variante: String = "") -> bool:
	if _manos.pelota_en_manos != null:
		# Con la pelota en las manos: pase = saque, remate = quemar (si se puede; si no, saque).
		if nombre == "Dominar":
			return false
		var quemar: bool = nombre == "Remate" and puede_quemar
		_manos.lanzar(quemar)
		golpeo.emit("quemar" if quemar else "saque")
		return true
	var golpe := _golpes.get_node_or_null(nombre)
	if golpe == null:
		push_warning("jugador.gd: no hay un golpe llamado '%s' dentro de Golpes." % nombre)
		return false
	golpe.motivo_fallo = ""
	golpe.carga = carga
	golpe.variante = variante
	if golpe.intentar(self):
		golpeo.emit(nombre.to_lower())
		return true
	else:
		sin_alcance.emit(nombre.to_lower() + golpe.motivo_fallo)
	return false


## ¿Saldría ese golpe ahora? Lo usa el buffer del Control (un apretón temprano espera a la pelota).
func golpe_listo(nombre: String) -> bool:
	var golpe := _golpes.get_node_or_null(nombre)
	return golpe != null and _manos.pelota_en_manos == null and golpe.se_puede(self)


## Gira el cuerpo (no la raíz, para no girar la cámara pegada al jugador) hacia una dirección horizontal.
func mirar_hacia(direccion: Vector3) -> void:
	direccion.y = 0.0
	if direccion.length() < 0.01:
		return
	mirando = direccion.normalized()
	_cuerpo.rotation.y = atan2(-mirando.x, -mirando.z)


# ---------------------------------------------------------------- Zonas de toque (las calcula Cuerpo/Zonas)

## La pelota si está en alguna zona de toque; si no, null.
func pelota_en_zona() -> RigidBody3D:
	return _pelota() if zona_de_la_pelota() != "" else null


## Zona donde está la pelota: "pies", "taco", "rodilla", "pecho", "frente", "cabeza" o "" (ninguna).
func zona_de_la_pelota() -> String:
	return _zonas.zona_de(_pelota())


## Altura del centro de algo (la pelota) medida desde los pies del jugador.
func altura_sobre_pies(cosa: Node3D) -> float:
	return cosa.global_position.y - (global_position.y - media_altura)


## Con qué parte la tocó cuando choca SIN botón con Pies o CuerpoFisico (lo pregunta la pelota):
## "taco", "pies", "pecho" o "cuerpo".
func tipo_de_toque(parte: Node, pelota: Node3D) -> String:
	var zona: String = _zonas.zona_de(pelota)
	if parte.name == "Pies":
		return "taco" if zona == "taco" else "pies"
	return "pecho" if zona == "pecho" else "cuerpo"


func _pelota() -> RigidBody3D:
	return get_tree().get_first_node_in_group("pelota") as RigidBody3D
