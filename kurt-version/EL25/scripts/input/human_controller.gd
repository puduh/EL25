class_name HumanController
extends Node
## Convierte el teclado/mando de un jugador humano en un PlayerCommand.
## El movimiento es relativo a la cámara: "arriba" en el stick = hacia el fondo de la pantalla.

@export var slot := 0  ## número de jugador humano (J1 = 0)
var uses_mouse := true  ## solo el jugador del teclado apunta con el mouse

var _cmd := PlayerCommand.new()
var _mouse_aim := false               # el último en apuntar fue el mouse (o la cámara cercana), no las teclas
var _last_mouse := Vector2.INF
var _last_cam_fwd := Vector3.ZERO


func get_command(_p: Node) -> PlayerCommand:
	_cmd.reset()
	var v: Vector2 = InputManager.get_move(slot)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var fwd := -cam.global_basis.z
		fwd.y = 0
		var right := cam.global_basis.x
		right.y = 0
		_cmd.move = (right.normalized() * v.x + fwd.normalized() * -v.y).limit_length(1.0)
	else:
		_cmd.move = Vector3(v.x, 0, v.y)
	# teclas = 8 direcciones exactas (0, ±0,707 o ±1); el stick da cualquier valor
	_cmd.move_digital = _is_digital(v)
	if uses_mouse and cam:
		_cmd.aim = _mouse_aim_dir(_p as Node3D, cam, v)
	_cmd.sprint = InputManager.pressed(slot, "sprint")
	_cmd.pass_pressed = InputManager.just_pressed(slot, "pass")
	_cmd.shoot_pressed = InputManager.just_pressed(slot, "shoot")
	_cmd.shoot_held = InputManager.pressed(slot, "shoot")
	_cmd.lob_pressed = InputManager.just_pressed(slot, "lob_shot")
	_cmd.skill_pressed = InputManager.just_pressed(slot, "skill")
	_cmd.call_ball = InputManager.just_pressed(slot, "call_ball")
	return _cmd


static func _is_digital(v: Vector2) -> bool:
	for c in [absf(v.x), absf(v.y)]:
		if not (c < 0.01 or absf(c - 0.7071) < 0.01 or absf(c - 1.0) < 0.01):
			return false
	return v.length() > 0.01


## Apuntar con el mouse (solo jugador 1, que usa teclado + mouse). Gana el último que se usó: mouse o teclas.
##  - flecha del mouse visible (cámaras de transmisión): hacia el punto del piso bajo el puntero,
##  - mouse atrapado (3ª/1ª persona): hacia donde mira la cámara.
func _mouse_aim_dir(p: Node3D, cam: Camera3D, keys: Vector2) -> Vector3:
	if p == null:
		return Vector3.ZERO
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var mp := get_viewport().get_mouse_position()
	var fwd := -cam.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	if captured:
		if _last_cam_fwd != Vector3.ZERO and fwd.angle_to(_last_cam_fwd) > 0.003:
			_mouse_aim = true
	elif _last_mouse != Vector2.INF and mp.distance_to(_last_mouse) > 2.0:
		_mouse_aim = true
	_last_mouse = mp
	_last_cam_fwd = fwd
	if keys.length() > 0.3:
		_mouse_aim = false
	if not _mouse_aim:
		return Vector3.ZERO
	if captured:
		return fwd
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	if dir.y > -0.01:
		return Vector3.ZERO
	var hit := from + dir * ((0.05 - from.y) / dir.y)
	var to := hit - p.global_position
	to.y = 0
	return to if to.length() > 0.4 else Vector3.ZERO
