# primera_persona_kurt.gd — (mixto-kurt) La cámara 1A del jugador 1 con el comportamiento de la 1.ª persona de Kurt
# (kurt-version/EL25/scripts/camera/camera_director.gd, modo arquero en 1.ª persona):
#   · Va en los OJOS del personaje (hueso de la cabeza, sigue la animación) y la propia cabeza no se ve (ocultar_cabeza.gd).
#   · AL ARCO la vista sigue a la pelota sola, también hacia arriba y abajo; con la pelota en tus manos mira a la cancha.
#     De jugador de campo la mueves tú (W va hacia donde mira: si girara sola, correrías hacia la pelota sin querer).
#   · El mouse o el stick derecho la giran (lo hace control_teclado_mando.gd); al soltar, en "espera_manual" s vuelve a la pelota.
#   · Al mirar hacia abajo la cámara pasa por delante del pecho: se ven los pies, no la polera.
#   · [mixto-kurt] No atraviesa paredes: si los ojos (o la cámara delante del pecho) quedarían dentro de un muro, se
#     corre hacia el centro del jugador.
#   · "cambiar_sola": si vas en 3.ª persona y te toca ir al arco, pasa sola a 1.ª persona; al salir del arco vuelve a la 3.ª.
# Solo se ve; no cambia el juego. Va como hijo de "Camara1a"; lo agrega partida_prueba.gd al empezar.
# LARGO (~150 líneas): ojos, seguir la pelota, giro manual, pecho y cambio solo son la misma cámara; en la versión base
# irían en el rig de cámara (entities/camera_rig/).
extends Node

const OCULTAR_CABEZA := preload("res://kurt/scripts/camera/ocultar_cabeza.gd")

## Apertura del lente (grados) y qué tan cerca deja de dibujar (m).
@export var fov: float = 78.0
@export var cerca: float = 0.12
## Qué tan rápido sigue a la pelota con la vista (más = más rápido).
@export var rapidez_seguir: float = 4.5
## Segundos que respeta tu giro con mouse o stick antes de volver a seguir la pelota.
@export var espera_manual: float = 1.5
## Lo más que mira hacia abajo y hacia arriba (grados).
@export var limite_abajo: float = 85.0
@export var limite_arriba: float = 35.0
## Metros por delante de la cara (para no ver el pelo) y por delante del pecho al mirar abajo.
@export var delante_cara: float = 0.13
@export var delante_pecho: float = 0.45
## [mixto-kurt] Metros que deja entre la cámara y un muro (capa mundo) que tenga delante.
@export var margen_muro: float = 0.15
## Encendido = la vista sigue a la pelota solo estando al arco (como en la versión de Kurt). Apagado = también de campo.
@export var seguir_solo_al_arco: bool = true
## Pasa sola a 1.ª persona cuando tu jugador va al arco (si venías en 3.ª persona) y vuelve al salir.
@export var cambiar_sola: bool = true

var _camara: Camera3D
var _yaw := 0.0
var _pitch := deg_to_rad(-6.0)
var _ojos_rel := Vector3.ZERO  # ojos respecto de los pies, suavizado
var _activa_antes := false
var _ultima := Basis()
var _manual := 0.0
var _puesta_sola := false
var _al_arco_antes := false
var _esqueleto: Skeleton3D
var _ocultar: SkeletonModifier3D
var _cerca_antes := 0.05
var _fov_antes := 75.0


func _ready() -> void:
	_camara = get_parent() as Camera3D
	if _camara != null:
		_cerca_antes = _camara.near
		_fov_antes = _camara.fov


func _process(delta: float) -> void:
	var jugador := _jugador()
	if _camara == null or jugador == null:
		return
	_cambio_solo(jugador)
	if not _camara.current:
		if _activa_antes:
			_apagar()
		return
	_buscar_esqueleto(jugador)
	var ojos := _hueso("mixamorig_Head", jugador.global_position + Vector3.UP * 0.75, 0.09)
	var rel := ojos - jugador.global_position
	if not _activa_antes:  # recién prendida, a la altura de los ojos: el arquero mira a la cancha; los demás, a donde ya miraba
		_activa_antes = true
		var mira := -_camara.global_basis.z
		_yaw = _yaw_de(_frente_al_campo(jugador)) if jugador.get("al_arco") == true else atan2(-mira.x, -mira.z)
		_pitch = deg_to_rad(-6.0)
		_ojos_rel = rel
		_manual = 0.0
		_camara.near = cerca
		_camara.fov = fov
		if _ocultar != null:
			_ocultar.active = true
	elif not _camara.global_basis.is_equal_approx(_ultima):
		# La giró el mouse o el stick (control_teclado_mando.gd): se toma su giro y se respeta un rato.
		var mira := -_camara.global_basis.z
		_yaw = atan2(-mira.x, -mira.z)
		_pitch = asin(clampf(mira.y, -1.0, 1.0))
		_manual = espera_manual
	_manual = maxf(_manual - delta, 0.0)
	var sigue: bool = jugador.get("al_arco") == true or not seguir_solo_al_arco
	if _manual <= 0.0 and sigue:
		var meta_yaw := _yaw
		var meta_pitch := deg_to_rad(-6.0)
		var pelota := _la_pelota()
		if jugador.has_method("tiene_pelota_en_manos") and jugador.tiene_pelota_en_manos():
			meta_yaw = _yaw_de(_frente_al_campo(jugador))
		elif pelota != null:
			var hacia := pelota.global_position - ojos
			var plano := Vector2(hacia.x, hacia.z).length()
			if plano > 0.6:
				meta_yaw = atan2(-hacia.x, -hacia.z)
			meta_pitch = atan2(hacia.y, maxf(plano, 0.01))
		var k := 1.0 - exp(-rapidez_seguir * delta)
		_yaw = lerp_angle(_yaw, meta_yaw, k)
		_pitch = lerpf(_pitch, meta_pitch, k)
	_pitch = clampf(_pitch, deg_to_rad(-limite_abajo), deg_to_rad(limite_arriba))
	# Solo se suaviza el movimiento de la cabeza respecto del cuerpo (respirar), no el avance: si no, quedaría atrás al correr.
	_ojos_rel = _ojos_rel.lerp(rel, 1.0 - exp(-18.0 * delta))
	var plano := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var abajo := clampf((-_pitch - deg_to_rad(15.0)) / deg_to_rad(55.0), 0.0, 1.0)  # 0 = al frente, 1 = mirando los pies
	var delante := delante_cara
	if abajo > 0.0:
		var pecho := _hueso("mixamorig_Spine2", Vector3.INF, 0.0)
		if pecho != Vector3.INF:
			var falta := (pecho - jugador.global_position).dot(plano) + delante_pecho - _ojos_rel.dot(plano)
			delante = lerpf(delante_cara, maxf(delante_cara, falta), abajo)
	_camara.global_position = _sin_atravesar(jugador.global_position + Vector3.UP * _ojos_rel.y, jugador.global_position + _ojos_rel + plano * delante)
	var mirar := Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))
	_camara.look_at(_camara.global_position + mirar, Vector3.UP)
	_ultima = _camara.global_basis


## [mixto-kurt] De "desde" (el centro del jugador a la altura de los ojos) a "hasta": si hay un muro entremedio, queda delante de él.
func _sin_atravesar(desde: Vector3, hasta: Vector3) -> Vector3:
	var rayo := PhysicsRayQueryParameters3D.create(desde, hasta + (hasta - desde).normalized() * margen_muro, 1)  # capa 1 = mundo
	var choque := _camara.get_world_3d().direct_space_state.intersect_ray(rayo)
	if choque.is_empty():
		return hasta
	return desde + (hasta - desde).limit_length(maxf(desde.distance_to(choque.position) - margen_muro, 0.0))


## Vas en 3.ª persona y te toca el arco → 1.ª persona; sales del arco → vuelve a la 3.ª (solo si la puso ella).
## Cambia solo en el MOMENTO de llegar al arco o de salir: entremedio F2 / Select cambian de cámara libremente.
func _cambio_solo(jugador: Node3D) -> void:
	var tercera := jugador.get_node_or_null("Camara3aPersona/Pivot/Camera3D") as Camera3D
	var al_arco: bool = jugador.get("al_arco") == true
	var llego := al_arco and not _al_arco_antes
	var salio := _al_arco_antes and not al_arco
	_al_arco_antes = al_arco
	if not _camara.current:
		_puesta_sola = false
	if not cambiar_sola or tercera == null:
		return
	if llego and tercera.current:
		_camara.current = true
		_puesta_sola = true
	elif salio and _puesta_sola and _camara.current:
		tercera.current = true
		_puesta_sola = false


## Al dejar de verse: la cabeza vuelve a verse y el lente queda como estaba.
func _apagar() -> void:
	_activa_antes = false
	_camara.near = _cerca_antes
	_camara.fov = _fov_antes
	if _ocultar != null:
		_ocultar.active = false


func _jugador() -> Node3D:
	return get_parent().get_parent() as Node3D if get_parent() != null else null


## El esqueleto del personaje (se arma un momento después de empezar) y su "ocultar cabeza".
func _buscar_esqueleto(jugador: Node3D) -> void:
	if is_instance_valid(_esqueleto):
		return
	var modelo := jugador.get_node_or_null("Cuerpo/Modelo")
	_esqueleto = modelo.find_child("Skeleton3D", true, false) as Skeleton3D if modelo != null else null
	if _esqueleto != null:
		_ocultar = OCULTAR_CABEZA.new()
		_ocultar.name = "OcultarCabeza"
		_ocultar.active = _camara.current
		_esqueleto.add_child(_ocultar)


## Posición de un hueso ahora mismo (según la animación), corrida "arriba" metros hacia la coronilla. Sin él: "si_no".
func _hueso(nombre: String, si_no: Vector3, arriba: float) -> Vector3:
	if _esqueleto == null:
		return si_no
	var i := _esqueleto.find_bone(nombre)
	if i < 0:
		return si_no
	var t := _esqueleto.global_transform * _esqueleto.get_bone_global_pose(i)
	return t.origin + t.basis.y.normalized() * arriba


## Hacia la cancha desde el arco (grupo "arco"); sin arco, hacia donde mira el jugador.
func _frente_al_campo(jugador: Node3D) -> Vector3:
	var arco := get_tree().get_first_node_in_group("arco") as Node3D
	var hacia := -arco.global_position if arco != null else Vector3.ZERO
	hacia.y = 0.0
	if hacia.length() < 0.5:
		var mirando = jugador.get("mirando")
		return mirando if mirando is Vector3 else Vector3.FORWARD
	return hacia.normalized()


static func _yaw_de(direccion: Vector3) -> float:
	return atan2(-direccion.x, -direccion.z)


## [mixto] La pelota (grupo "pelota"): se busca una vez y queda guardada (antes se buscaba en cada cuadro).
var _pelota_guardada: Node3D = null


func _la_pelota() -> Node3D:
	if not is_instance_valid(_pelota_guardada):
		_pelota_guardada = get_tree().get_first_node_in_group("pelota") as Node3D
	return _pelota_guardada
