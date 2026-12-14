# seguir_pelota.gd — (rama mixto) La cámara SIGUE LA PELOTA (no al jugador): corre el rig de la cámara en paralelo,
# sin cambiar su ángulo, alto ni distancia (los que Pudú ajusta a mano en el editor quedan tal cual).
#   · Con la pelota dentro del cuadro: movimiento sutil (solo una fracción de lo que se mueve la pelota, con zona muerta
#     al centro y suavizado lento).
#   · Si la pelota sale del cuadro: sigue más (fracción mayor) y más rápido, pero siempre suavizado (sin saltos).
#   · Solo trabaja cuando la cámara del rig es la que se está viendo.
# Lo agrega partida_prueba.gd como hijo del rig "CamaraLateralTV" (nombre en "rig_con_seguimiento") y del rig
# "vfifa23" (nombre en "rig_fifa", con sus propias perillas). No emite señales.
# Depende de: la pelota (grupo "pelota") y un Camera3D dentro del rig.
extends Node

## Punto de la cancha que la cámara mira tal como está en el editor (centro de la media cancha).
@export var centro: Vector3 = Vector3.ZERO
## Cuánto de lo que se aleja la pelota del centro se mueve la cámara: a lo ancho (a lo largo de la línea lateral)
## y a lo hondo (hacia el arco / la mitad). 0 = quieta · 1 = la sigue entera.
@export_range(0.0, 1.0) var seguimiento_ancho: float = 0.35
@export_range(0.0, 1.0) var seguimiento_hondo: float = 0.15
## Zona muerta: metros alrededor del centro en que la cámara no se mueve.
@export var zona_muerta: float = 1.5
## Suavidad con la pelota en cuadro (más = la alcanza más rápido; 1,5 ≈ tarda ~2 s).
@export var suavidad: float = 1.5
## Con la pelota fuera del cuadro: cuánto la sigue y con qué rapidez (sigue suave, sin saltos).
@export_range(0.0, 1.0) var seguimiento_fuera: float = 0.8
@export var suavidad_fuera: float = 4.0
## Margen del cuadro (fracción de la pantalla) para decir que la pelota "salió".
@export_range(0.0, 0.3) var margen_cuadro: float = 0.08
## Cuánto puede alejarse la cámara de su lugar del editor (m).
@export var maximo: float = 6.0
## Tope de rapidez de la cámara (m/s): aunque la pelota salte (reinicio, saque), la cámara nunca pega un tirón.
@export var rapidez_maxima: float = 4.0

var _rig: Node3D
var _camara: Camera3D
var _base: Vector3
var _corrimiento := Vector3.ZERO
var _fuera := false


func _ready() -> void:
	_rig = get_parent() as Node3D
	_base = _rig.global_position
	var camaras := _rig.find_children("*", "Camera3D", true, false)
	_camara = camaras[0] if not camaras.is_empty() else null
	process_physics_priority = 100  # después de que la pelota se movió


func _physics_process(delta: float) -> void:
	if _camara == null or not _camara.current:
		return
	var pelota := _la_pelota()
	if pelota == null:
		return
	# Ejes de la cámara en el piso: a lo ancho (derecha de la pantalla) y a lo hondo (hacia donde mira).
	var ancho := _camara.global_basis.x
	ancho.y = 0.0
	ancho = ancho.normalized()
	var hondo := Vector3.UP.cross(ancho).normalized()
	var lejos := pelota.global_position - centro
	lejos.y = 0.0
	var en_ancho := _sin_zona_muerta(lejos.dot(ancho))
	var en_hondo := _sin_zona_muerta(lejos.dot(hondo))
	_fuera = _fuera_del_cuadro(pelota.global_position)
	var parte_ancho := seguimiento_fuera if _fuera else seguimiento_ancho
	var parte_hondo := seguimiento_fuera * 0.5 if _fuera else seguimiento_hondo
	var meta := ancho * en_ancho * parte_ancho + hondo * en_hondo * parte_hondo
	meta = meta.limit_length(maximo)
	var k := 1.0 - exp(-(suavidad_fuera if _fuera else suavidad) * delta)
	var paso := (meta - _corrimiento) * k
	_corrimiento += paso.limit_length(rapidez_maxima * delta)
	_rig.global_position = _base + _corrimiento


## Lo que pasa de la zona muerta (con el mismo signo), para que el movimiento empiece suave desde 0.
func _sin_zona_muerta(valor: float) -> float:
	return signf(valor) * maxf(absf(valor) - zona_muerta, 0.0)


func _fuera_del_cuadro(punto: Vector3) -> bool:
	if _camara.is_position_behind(punto):
		return true
	var tamano := _camara.get_viewport().get_visible_rect().size
	var p := _camara.unproject_position(punto)
	var m := tamano * margen_cuadro
	return p.x < m.x or p.y < m.y or p.x > tamano.x - m.x or p.y > tamano.y - m.y


## [mixto] La pelota (grupo "pelota"): se busca una vez y queda guardada (antes se buscaba en cada cuadro).
var _pelota_guardada: Node3D = null


func _la_pelota() -> Node3D:
	if not is_instance_valid(_pelota_guardada):
		_pelota_guardada = get_tree().get_first_node_in_group("pelota") as Node3D
	return _pelota_guardada
