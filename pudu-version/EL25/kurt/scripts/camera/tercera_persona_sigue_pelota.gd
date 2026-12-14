# tercera_persona_sigue_pelota.gd — (mixto-kurt) La cámara en 3.ª persona del jugador 1 sigue el juego sola, como el
# director de cámara de la versión de Kurt (kurt-version/EL25/scripts/camera/camera_director.gd, modo 3.ª persona):
#   · Detrás de tu jugador, gira sola hacia la pelota (suave). Con la pelota muy cerca, mira hacia donde mira tu jugador;
#     el arquero con la pelota en las manos mira hacia el centro de la cancha.
#   · Si la giras con el mouse o el stick derecho (lo hace control_teclado_mando.gd), respeta tu giro "espera_manual"
#     segundos y después vuelve a seguir la pelota.
#   · Solo trabaja cuando esa cámara es la que se ve (F2 / Select la eligen). No cambia la inclinación (la del editor
#     o la que pongas con el mouse) ni nada del juego.
#   · [mixto-kurt] No atraviesa paredes: si entre tu jugador y la cámara hay un muro (capa mundo), se acerca hasta delante
#     de él; sin muro vuelve a su distancia.
# Va como hijo del rig "Camara3aPersona" (Rig → Pivot → Camera3D); lo agrega partida_prueba.gd al empezar.
extends Node

## Qué tan rápido gira sola hacia la pelota (más = más rápido).
@export var rapidez_giro: float = 2.8
## Segundos que respeta tu giro con mouse o stick antes de volver a seguir la pelota.
@export var espera_manual: float = 1.5
## Con la pelota más cerca que esto (m), mira hacia donde mira tu jugador (si no, daría vueltas locas).
@export var pelota_cerca: float = 2.2
## Apagado = la cámara queda como antes (solo la giras tú).
@export var activa: bool = true
## [mixto-kurt] Metros que deja entre la cámara y el muro que tiene detrás (y lo más cerca que llega del jugador).
@export var margen_muro: float = 0.3
@export var lo_mas_cerca: float = 0.8

var _pivot: Node3D
var _camara: Camera3D
var _ultimo_yaw := INF
var _ultimo_pitch := INF
var _manual := 0.0
var _distancia := 0.0  # la del editor (Camera3D en z del Pivot)


func _ready() -> void:
	_pivot = get_parent().get_node_or_null("Pivot") as Node3D
	if _pivot != null:
		_camara = _pivot.find_child("*", false, false) as Camera3D
		if _camara == null:
			for hijo in _pivot.get_children():
				if hijo is Camera3D:
					_camara = hijo
	if _camara != null:
		_distancia = _camara.position.z


func _process(delta: float) -> void:
	if not activa or _pivot == null or _camara == null or not _camara.current:
		_ultimo_yaw = INF
		return
	_no_atravesar()
	# ¿Lo giró alguien más (mouse o stick) desde el cuadro anterior? Entonces es a mano: se respeta un rato.
	if _ultimo_yaw != INF and (absf(angle_difference(_pivot.rotation.y, _ultimo_yaw)) > 0.0001 or absf(_pivot.rotation.x - _ultimo_pitch) > 0.0001):
		_manual = espera_manual
	_manual = maxf(_manual - delta, 0.0)
	if _manual <= 0.0:
		var hacia := _hacia_donde()
		if hacia != Vector3.ZERO:
			var rig := get_parent() as Node3D
			var meta := atan2(-hacia.x, -hacia.z) - rig.global_rotation.y  # la cámara mira por el −Z del Pivot
			_pivot.rotation.y = lerp_angle(_pivot.rotation.y, meta, 1.0 - exp(-rapidez_giro * delta))
	_ultimo_yaw = _pivot.rotation.y
	_ultimo_pitch = _pivot.rotation.x


## [mixto-kurt] Rayo del Pivot (la cabeza del jugador) a donde va la cámara: si choca con un muro, la cámara queda delante.
func _no_atravesar() -> void:
	var desde := _pivot.global_position
	var hasta := _pivot.global_transform * Vector3(0.0, 0.0, _distancia)
	var rayo := PhysicsRayQueryParameters3D.create(desde, hasta, 1)  # capa 1 = mundo (piso, muros, autos)
	var choque := _camara.get_world_3d().direct_space_state.intersect_ray(rayo)
	var largo := _distancia
	if not choque.is_empty():
		largo = maxf(desde.distance_to(choque.position) - margen_muro, lo_mas_cerca)
	_camara.position.z = largo


## Hacia dónde debería mirar (en el piso): la pelota, o lo que mira el jugador si está muy cerca.
func _hacia_donde() -> Vector3:
	var jugador := get_parent().get_parent() as Node3D
	var pelota := _la_pelota()
	if jugador == null or pelota == null:
		return Vector3.ZERO
	if jugador.has_method("tiene_pelota_en_manos") and jugador.tiene_pelota_en_manos():
		var al_centro := -jugador.global_position
		al_centro.y = 0.0
		return al_centro.normalized() if al_centro.length() > 0.5 else Vector3.ZERO
	var a_la_pelota := pelota.global_position - jugador.global_position
	a_la_pelota.y = 0.0
	if a_la_pelota.length() > pelota_cerca:
		return a_la_pelota.normalized()
	var mirando: Vector3 = jugador.get("mirando") if jugador.get("mirando") != null else Vector3.ZERO
	mirando.y = 0.0
	return mirando.normalized() if mirando.length() > 0.01 else Vector3.ZERO


## [mixto] La pelota (grupo "pelota"): se busca una vez y queda guardada (antes se buscaba en cada cuadro).
var _pelota_guardada: Node3D = null


func _la_pelota() -> Node3D:
	if not is_instance_valid(_pelota_guardada):
		_pelota_guardada = get_tree().get_first_node_in_group("pelota") as Node3D
	return _pelota_guardada
