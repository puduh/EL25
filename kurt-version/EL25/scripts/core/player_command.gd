class_name PlayerCommand
extends RefCounted
## Paquete de órdenes que recibe un futbolista en cada tick de física.
##
## Regla de oro del proyecto: el futbolista NO sabe quién lo controla.
## El mando (HumanController), la computadora (AIController) o, en el futuro,
## internet (NetworkController) llenan este mismo paquete.

## Dirección de movimiento en el MUNDO (plano XZ). Largo entre 0 y 1.
var move := Vector3.ZERO
var sprint := false
## Botones "recién apretados" en este tick.
var pass_pressed := false
var shoot_pressed := false
## Tiro mantenido (el arquero humano carga la fuerza del lanzamiento).
var shoot_held := false
var lob_pressed := false
var skill_pressed := false
var call_ball := false
## true si el movimiento viene de teclas (8 direcciones): el arquero gira la flecha en vez de saltar.
var move_digital := false
## Dirección exacta para apuntar (mouse o cámara cercana). ZERO = no hay; se apunta con el movimiento.
var aim := Vector3.ZERO
## Ayudas opcionales que solo usa la IA.
var aim_target := Vector3.INF
var target_player: Node3D = null


func reset() -> void:
	move = Vector3.ZERO
	sprint = false
	move_digital = false
	aim = Vector3.ZERO
	pass_pressed = false
	shoot_pressed = false
	shoot_held = false
	lob_pressed = false
	skill_pressed = false
	call_ball = false
	aim_target = Vector3.INF
	target_player = null
