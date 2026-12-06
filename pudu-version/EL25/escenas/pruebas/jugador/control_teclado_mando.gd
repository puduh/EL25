# control_teclado_mando.gd — El ÚNICO script que lee botones (la IA será otro "Control" que llama a lo mismo).
# WASD/stick → dirección según la cámara activa; Espacio salta; K dominar (golpea al soltar: mantener = carga);
# L pase; U remate. Acciones del Mapa de entrada con prefijo: p1_izquierda, p1_dominar...
extends Node

## El jugador que este control mueve (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## Prefijo de las acciones del Mapa de entrada. "p1_" = jugador 1; un segundo jugador usaría "p2_".
@export var prefijo: String = "p1_"
## Encendido: W = hacia el fondo de la pantalla según la cámara activa. Apagado: W = siempre hacia el arco (−Z).
@export var mover_segun_camara: bool = true
## Dominar: si mantienes K menos que esto (s), es un toque normal sin carga.
@export var toque_corto: float = 0.12
## Dominar: segundos manteniendo K para llegar a la carga máxima.
@export var tiempo_carga_max: float = 0.5

var _inicio_carga_ms: int = 0


func _ready() -> void:
	# Este nodo corre ANTES que el jugador en cada ciclo de física, así el jugador usa los botones de este ciclo.
	process_physics_priority = -1


func _physics_process(_delta: float) -> void:
	if jugador == null:
		return
	var entrada := Input.get_vector(prefijo + "izquierda", prefijo + "derecha", prefijo + "adelante", prefijo + "atras")
	jugador.direccion_deseada = _direccion_segun_camara(entrada)
	if Input.is_action_just_pressed(prefijo + "saltar"):
		jugador.saltar()
	# Dominar se suelta para golpear: mientras más tiempo mantienes K, más carga (más alto sube).
	if Input.is_action_just_pressed(prefijo + "dominar"):
		_inicio_carga_ms = Time.get_ticks_msec()
	if Input.is_action_just_released(prefijo + "dominar"):
		var segundos := (Time.get_ticks_msec() - _inicio_carga_ms) / 1000.0
		jugador.intentar_golpe("Dominar", clampf((segundos - toque_corto) / (tiempo_carga_max - toque_corto), 0.0, 1.0))
	if Input.is_action_just_pressed(prefijo + "pasar"):
		jugador.intentar_golpe("Pase")
	if Input.is_action_just_pressed(prefijo + "rematar"):
		jugador.intentar_golpe("Remate")


## Convierte las teclas en una dirección en la cancha.
## Con "mover_segun_camara": W = alejarse de la cámara, S = acercarse, A/D = izquierda/derecha de la pantalla.
func _direccion_segun_camara(entrada: Vector2) -> Vector3:
	var camara := get_viewport().get_camera_3d()
	if not mover_segun_camara or camara == null:
		return Vector3(entrada.x, 0.0, entrada.y).limit_length(1.0)
	# Frente y derecha de la cámara, aplastados al piso (sin la inclinación hacia abajo).
	var frente := -camara.global_basis.z
	frente.y = 0.0
	var derecha := camara.global_basis.x
	derecha.y = 0.0
	if frente.length() < 0.01:
		# Cámara mirando justo hacia abajo: se usa su "arriba" de pantalla como frente.
		frente = camara.global_basis.y
		frente.y = 0.0
	return (derecha.normalized() * entrada.x - frente.normalized() * entrada.y).limit_length(1.0)
