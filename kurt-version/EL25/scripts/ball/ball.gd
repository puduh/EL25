class_name Ball
extends RigidBody3D
## La pelota: física arcade sobre Jolt.
##
## - LIBRE: física normal (rebota en piso, rejas, postes; pierde velocidad).
## - EN MANOS: el arquero la tiene; la pelota sigue su mano (física congelada).
## No existe "conducción": en el 25 se juega a un toque.
##
## La pelota NO choca con los jugadores por física: los contactos con personas
## se calculan en código (Player.gd) para controlar caños, atajadas y quemadas.

signal touched(player: Node3D, kind: StringName)
signal kicked(player: Node3D, kick_type: KickType)

enum State { FREE, HELD }
enum KickType {
	NONE, GROUND_SHOT, GROUND_PASS, LOB, VOLLEY, VOLLEY_PASS, HEADER, HEADER_PASS,
	BICYCLE, BACKHEEL, THROW, BURN_THROW, PARRY, BODY,
}

const RADIUS := 0.11
const MAX_SPEED := 32.0

## Fuerza del efecto (curva) en el aire. 0 = sin curva.
@export var magnus := 0.0022

var state := State.FREE
var holder: Node3D = null
## Aumenta con cada patada: sirve para saber si "ya decidí qué hacer con ESTA pelota".
var kick_id := 0
var last_kicker: Node3D = null  ## último jugador de CAMPO que la tocó
var last_kick_type := KickType.NONE
var last_toucher: Node3D = null  ## cualquiera (incluye arquero)
var bounced := true  ## ¿tocó el piso desde la última patada?
var burn_active := false
var burn_thrower: Node3D = null
var nutmeg_flag := false  ## pasó entre las piernas del arquero
var since_kick := 99.0


func _ready() -> void:
	continuous_cd = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	can_sleep = false


## Solo se ve: cuando el arquero la tiene, la malla de la pelota se dibuja entre sus manos (según la animación).
## El punto "de juego" (get_hold_point) no cambia, así que lanzamientos y reglas quedan igual.
## Al soltarla, la malla vuelve suave al centro real en ~0,1 s.
func _process(delta: float) -> void:
	var mesh := get_node_or_null("Mesh") as Node3D
	if mesh == null:
		return
	var want := Vector3.ZERO
	if state == State.HELD and is_instance_valid(holder) and "visual" in holder and holder.visual:
		var hands: Vector3 = holder.visual.hands_point()
		if hands != Vector3.INF and hands.distance_to(global_position) < 0.9:
			want = global_basis.inverse() * (hands - global_position)
	mesh.position = mesh.position.lerp(want, 1.0 - exp(-delta * 28.0))


func is_on_ground() -> bool:
	return global_position.y <= RADIUS + 0.04


func _physics_process(delta: float) -> void:
	if state == State.HELD:
		if is_instance_valid(holder):
			global_position = holder.get_hold_point()
		return
	since_kick += delta
	if is_on_ground() and since_kick > 0.05 and not bounced:
		bounced = true
		burn_active = false
	if since_kick > 1.6:
		burn_active = false
	if not is_on_ground():
		apply_central_force(magnus * angular_velocity.cross(linear_velocity))
	if linear_velocity.length() > MAX_SPEED:
		linear_velocity = linear_velocity.normalized() * MAX_SPEED


## Patear o lanzar. field_kick = lo hizo un jugador de campo (cuenta para reglas).
func kick(by: Node3D, velocity: Vector3, spin: Vector3, kick_type: KickType, field_kick := true) -> void:
	state = State.FREE
	holder = null
	freeze = false
	linear_velocity = velocity
	angular_velocity = spin
	kick_id += 1
	bounced = false
	since_kick = 0.0
	nutmeg_flag = false
	last_toucher = by
	if field_kick:
		last_kicker = by
		last_kick_type = kick_type
	burn_active = kick_type == KickType.BURN_THROW
	burn_thrower = by if burn_active else null
	touched.emit(by, &"kick")
	kicked.emit(by, kick_type)


## Rebote contra el cuerpo de alguien (no fue una patada intencional).
func deflect(by: Node3D, new_velocity: Vector3, field_player: bool) -> void:
	linear_velocity = new_velocity
	kick_id += 1
	last_toucher = by
	if field_player:
		last_kicker = by
		last_kick_type = KickType.BODY
	touched.emit(by, &"body")


## El arquero la atrapa.
func hold(by: Node3D) -> void:
	state = State.HELD
	holder = by
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	last_toucher = by
	burn_active = false
	kick_id += 1
	touched.emit(by, &"catch")


## Ubica la pelota a mano (reinicios y pruebas).
func place(pos: Vector3) -> void:
	state = State.FREE
	holder = null
	freeze = false
	global_position = pos
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	bounced = true
	burn_active = false


## Dónde estará la pelota dentro de t segundos (aproximación sin rebotes).
func predict(t: float) -> Vector3:
	var p := global_position + linear_velocity * t
	if not is_on_ground() or linear_velocity.y > 0.5:
		p.y += -0.5 * 9.8 * t * t
	p.y = maxf(p.y, RADIUS)
	return p
