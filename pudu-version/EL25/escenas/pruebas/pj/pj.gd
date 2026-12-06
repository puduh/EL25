# pj.gd — Jugador de prueba (greybox), controlado con teclado.
# Qué hace: se mueve, salta y le pega a la pelota con 4 golpes:
#           levantar (G1), dominar (G1 encadenado), pasar (G2) y rematar (G3).
#           La "zona de toque" vive aquí mismo (función pelota_en_zona): por ahora no es un nodo aparte.
# Depende de: acciones del Mapa de entrada (p1_izquierda, p1_derecha, p1_adelante, p1_atras,
#             p1_saltar, p1_levantar, p1_dominar, p1_pasar, p1_rematar);
#             una pelota en el grupo "pelota" con la función golpear() (pelota.gd);
#             opcional: un bloque en el grupo "bloque" (destino del pase) y un arco en el grupo "arco".
# Señales que emite: golpeo(golpe), sin_alcance(golpe).
# Nodos: Cuerpo (gira hacia donde mira: Malla + Nariz), CollisionShape3D.
extends CharacterBody3D

## El PJ le pegó a la pelota con este golpe ("levantar", "dominar", "pasar", "rematar").
signal golpeo(golpe: String)
## Se apretó un golpe pero la pelota no estaba en la zona de toque.
signal sin_alcance(golpe: String)

@export_group("Movimiento")
## Rapidez al caminar (m/s).
@export var velocidad: float = 5.0
## Fuerza del salto (m/s hacia arriba).
@export var salto: float = 4.5

@export_group("Zona de toque")
## Distancia horizontal máxima entre el centro del PJ y la pelota para poder tocarla (m).
@export var alcance: float = 1.2
## Altura máxima de la pelota, medida desde los pies, para poder tocarla (m).
@export var altura_maxima_toque: float = 2.2
## Distancia del centro del PJ a sus pies (mitad de la altura del cuerpo).
@export var media_altura: float = 1.0

@export_group("G1 levantar")
## Cuánto sube la pelota al levantarla desde el piso (m).
@export var altura_levantar: float = 1.6
## Dónde cae la pelota: metros delante del PJ.
@export var avance_levantar: float = 0.6
## Altura máxima del CENTRO de la pelota (desde los pies) para poder levantarla: tiene que estar abajo.
## Con la pelota quieta en el piso, su centro está a 0,11 m (el radio).
@export var altura_maxima_levantar: float = 0.8

@export_group("G1 dominar")
## Cuánto sube la pelota en cada toque de dominio (m).
@export var altura_dominar: float = 1.0
## Dónde cae la pelota: metros delante del PJ.
@export var avance_dominar: float = 0.5
## Altura mínima del CENTRO de la pelota (desde los pies) para dominar: tiene que estar en el aire
## (en el piso el centro está a 0,11 m).
@export var altura_minima_dominar: float = 0.45

@export_group("G2 pase")
## Ángulo de salida del pase (grados). 0 = a ras de piso, 45 = globo.
@export var angulo_pase: float = 15.0
## Si no hay bloque, el pase va esta cantidad de metros hacia donde mira el PJ.
@export var distancia_pase_libre: float = 10.0

@export_group("G3 remate")
## Rapidez de salida del remate (m/s).
@export var rapidez_remate: float = 16.0
## Ángulo de salida del remate (grados).
@export var angulo_remate: float = 8.0

## Hacia dónde mira el PJ (horizontal). Cambia al caminar.
var mirando: Vector3 = Vector3.FORWARD

@onready var _cuerpo: Node3D = $Cuerpo


func _ready() -> void:
	add_to_group("jugadores")


func _physics_process(delta: float) -> void:
	_mover(delta)
	if Input.is_action_just_pressed("p1_levantar"):
		levantar()
	if Input.is_action_just_pressed("p1_dominar"):
		dominar()
	if Input.is_action_just_pressed("p1_pasar"):
		pasar()
	if Input.is_action_just_pressed("p1_rematar"):
		rematar()


func _mover(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if Input.is_action_just_pressed("p1_saltar") and is_on_floor():
		velocity.y = salto
	# Movimiento en ejes del mundo: adelante = hacia el arco (−Z).
	var entrada := Input.get_vector("p1_izquierda", "p1_derecha", "p1_adelante", "p1_atras")
	var direccion := Vector3(entrada.x, 0.0, entrada.y).normalized()
	if direccion != Vector3.ZERO:
		velocity.x = direccion.x * velocidad
		velocity.z = direccion.z * velocidad
		mirar_hacia(direccion)
	else:
		velocity.x = move_toward(velocity.x, 0.0, velocidad)
		velocity.z = move_toward(velocity.z, 0.0, velocidad)
	move_and_slide()


## Gira el cuerpo (no la raíz, para no girar la cámara pegada al PJ) hacia una dirección horizontal.
func mirar_hacia(direccion: Vector3) -> void:
	direccion.y = 0.0
	if direccion.length() < 0.01:
		return
	mirando = direccion.normalized()
	_cuerpo.rotation.y = atan2(-mirando.x, -mirando.z)


# ---------------------------------------------------------------- Zona de toque

## Devuelve la pelota si está dentro de la zona de toque; si no, null.
func pelota_en_zona() -> RigidBody3D:
	var pelota := _buscar_pelota()
	if pelota == null:
		return null
	var diferencia := pelota.global_position - global_position
	diferencia.y = 0.0
	var altura := _altura_sobre_pies(pelota)
	if diferencia.length() <= alcance and altura >= -0.1 and altura <= altura_maxima_toque:
		return pelota
	return null


func _buscar_pelota() -> RigidBody3D:
	return get_tree().get_first_node_in_group("pelota") as RigidBody3D


func _altura_sobre_pies(pelota: Node3D) -> float:
	return pelota.global_position.y - (global_position.y - media_altura)


func _gravedad_de(pelota: RigidBody3D) -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity")) * pelota.gravity_scale


# ---------------------------------------------------------------- Golpes

## G1 levantar: la pelota tiene que estar abajo. Sube "altura_levantar" y cae delante del PJ.
func levantar() -> void:
	var pelota := pelota_en_zona()
	if pelota == null or _altura_sobre_pies(pelota) > altura_maxima_levantar:
		sin_alcance.emit("levantar")
		return
	_tirar_hacia_arriba(pelota, altura_levantar, avance_levantar, "levantar")


## G1 dominar: la pelota tiene que estar en el aire. Sube "altura_dominar" y cae delante del PJ.
func dominar() -> void:
	var pelota := pelota_en_zona()
	if pelota == null or _altura_sobre_pies(pelota) < altura_minima_dominar:
		sin_alcance.emit("dominar")
		return
	_tirar_hacia_arriba(pelota, altura_dominar, avance_dominar, "dominar")


## G2 pase: hacia el bloque más cercano (grupo "bloque"); si no hay, hacia donde mira el PJ.
func pasar() -> void:
	var pelota := pelota_en_zona()
	if pelota == null:
		sin_alcance.emit("pasar")
		return
	var destino := global_position + mirando * distancia_pase_libre
	var bloque := _bloque_mas_cercano()
	if bloque != null:
		destino = bloque.global_position
	var hacia := destino - pelota.global_position
	hacia.y = 0.0
	var distancia := hacia.length()
	var g := _gravedad_de(pelota)
	var angulo := deg_to_rad(angulo_pase)
	# Fórmula del alcance: v = √(distancia · g / sin 2θ)
	var rapidez := sqrt(distancia * g / sin(2.0 * angulo))
	var salida := hacia.normalized() * rapidez * cos(angulo) + Vector3.UP * rapidez * sin(angulo)
	mirar_hacia(hacia)
	pelota.golpear(salida, self, "pasar")
	golpeo.emit("pasar")


## G3 remate: hacia el centro del arco (grupo "arco"); si no hay arco, hacia donde mira el PJ.
func rematar() -> void:
	var pelota := pelota_en_zona()
	if pelota == null:
		sin_alcance.emit("rematar")
		return
	var hacia := mirando
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null and arco.has_method("centro_del_arco"):
		hacia = arco.centro_del_arco() - pelota.global_position
	hacia.y = 0.0
	var angulo := deg_to_rad(angulo_remate)
	var salida := hacia.normalized() * rapidez_remate * cos(angulo) + Vector3.UP * rapidez_remate * sin(angulo)
	mirar_hacia(hacia)
	pelota.golpear(salida, self, "rematar")
	golpeo.emit("rematar")


## Sube la pelota "altura" metros y calcula la velocidad horizontal para que caiga
## "avance" metros delante del PJ. Fórmulas: subida v = √(2·g·h); tiempo en el aire t = 2·v / g.
func _tirar_hacia_arriba(pelota: RigidBody3D, altura: float, avance: float, golpe: String) -> void:
	var g := _gravedad_de(pelota)
	var subida := sqrt(2.0 * g * altura)
	var tiempo_en_el_aire := 2.0 * subida / g
	var destino := global_position + mirando * avance
	var hacia := destino - pelota.global_position
	hacia.y = 0.0
	var salida := hacia / tiempo_en_el_aire + Vector3.UP * subida
	pelota.golpear(salida, self, golpe)
	golpeo.emit(golpe)


func _bloque_mas_cercano() -> Node3D:
	var mejor: Node3D = null
	var mejor_distancia := INF
	for bloque in get_tree().get_nodes_in_group("bloque"):
		var d := global_position.distance_to(bloque.global_position)
		if d < mejor_distancia:
			mejor = bloque
			mejor_distancia = d
	return mejor
