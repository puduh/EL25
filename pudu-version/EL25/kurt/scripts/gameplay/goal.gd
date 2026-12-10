class_name Goal
extends Node3D
## El arco: crea sus colisiones (postes, travesaño, red) y responde
## "¿esto es gol?" y "¿esto salió afuera?".
## El nodo debe ubicarse en el CENTRO DE LA LÍNEA DE GOL, con la cancha hacia -X.
## [mixto] En el proyecto de Pudú lo crea cancha_kurt.gd; el gol y el fuera los avisa el Arco de Pudú (arco.gd).

@export var half_width := 1.5  ## mitad del ancho (arco de 3 m)
@export var height := 2.0
@export var depth := 1.0
@export var post_radius := 0.05
## [mixto] Radio de la pelota de Pudú (0,22 m de diámetro). En el juego de Kurt salía de su clase Ball.
const BALL_RADIUS := 0.11

var line_x: float:
	get:
		return global_position.x


func center() -> Vector3:
	return Vector3(global_position.x, 0.0, global_position.z)


func _ready() -> void:
	var posts := StaticBody3D.new()
	posts.name = "Postes"
	posts.collision_layer = 1
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.7  # los postes rebotan fuerte
	pm.friction = 0.3
	posts.physics_material_override = pm
	add_child(posts)
	for z in [-half_width, half_width]:
		var c := CylinderShape3D.new()
		c.radius = post_radius
		c.height = height
		_shape(posts, c, Vector3(0, height / 2, z), Vector3.ZERO)
	var bar := CylinderShape3D.new()
	bar.radius = post_radius
	bar.height = half_width * 2
	_shape(posts, bar, Vector3(0, height, 0), Vector3(90, 0, 0))

	var net := StaticBody3D.new()
	net.name = "Red"
	var nm := PhysicsMaterial.new()
	nm.bounce = 0.05  # la red "se traga" la pelota
	nm.friction = 1.0
	net.physics_material_override = nm
	add_child(net)
	_shape(net, _box(Vector3(0.06, height, half_width * 2)), Vector3(depth, height / 2, 0), Vector3.ZERO)
	_shape(net, _box(Vector3(depth, 0.06, half_width * 2)), Vector3(depth / 2, height * 0.88, 0), Vector3(0, 0, -16))
	for z in [-half_width - 0.03, half_width + 0.03]:
		_shape(net, _box(Vector3(depth, height, 0.06)), Vector3(depth / 2, height / 2, z), Vector3.ZERO)


func _box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b


func _shape(body: StaticBody3D, shape: Shape3D, pos: Vector3, rot_deg: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


## La pelota cruzó ENTERA la línea, entre los postes y bajo el travesaño.
func is_goal(p: Vector3) -> bool:
	return p.x > line_x + BALL_RADIUS and absf(p.z - global_position.z) < half_width - post_radius \
		and p.y < height - post_radius


## La pelota cruzó la línea de fondo por fuera del arco.
func is_out(p: Vector3) -> bool:
	return p.x > line_x + BALL_RADIUS and not is_goal(p)
