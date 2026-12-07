# fulgor_pelota.gd — FULGOR de la pelota en los tiros CON LAS 4 CARGAS: un REMATE (pie, volea, cabeza, taco) con las
# 4 cargas del que tira (nodo Cargas) o una CHILENA (solo le pega con las 4) hacen brillar la pelota y dejar una estela
# por "duracion" segundos. La chilena brilla con su propio color. Sin las 4 cargas, el remate no brilla.
# Es parte del juego (no ayuda visual). Va en pelota.tscn como hijo de la pelota y escucha su señal golpeada.
# Si otro la toca antes de que se apague, el fulgor se corta.
extends Node3D

@export_group("Cuándo")
## Segundos que dura el fulgor después del tiro.
@export var duracion: float = 0.9

@export_group("Cómo se ve")
## Color del remate y de la chilena.
@export var color_remate: Color = Color(1.0, 0.55, 0.1)
@export var color_chilena: Color = Color(1.0, 0.2, 0.9)
## Tamaño del brillo alrededor de la pelota (m de diámetro; la pelota mide 0,22).
@export var tamano: float = 0.45
## Cuántas chispas deja la estela por segundo, aproximadamente.
@export var chispas: int = 60

var _pelota: RigidBody3D
var _halo: MeshInstance3D
var _material: StandardMaterial3D
var _estela: CPUParticles3D
var _hasta_ms: int = 0
var _color: Color = Color.WHITE


func _ready() -> void:
	_pelota = get_parent() as RigidBody3D
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var esfera := SphereMesh.new()
	esfera.radius = tamano * 0.5
	esfera.height = tamano
	_halo = MeshInstance3D.new()
	_halo.mesh = esfera
	_halo.material_override = _material
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.visible = false
	add_child(_halo)
	_estela = _crear_estela()
	add_child(_estela)
	if _pelota != null:
		_pelota.golpeada.connect(_al_golpear)


func _al_golpear(por: Node, golpe: String) -> void:
	if golpe.begins_with("remate") and (golpe.ends_with("chilena") or _con_cargas(por)):
		_color = color_chilena if golpe.ends_with("chilena") else color_remate
		_hasta_ms = Time.get_ticks_msec() + int(duracion * 1000.0)
		_estela.color = _color
		_estela.emitting = true
	elif _hasta_ms > 0:
		_apagar()  # la tocó otro (o él mismo de nuevo): se corta


## ¿El que tiró tiene las 4 cargas? (el remate avisa a la pelota antes de que se gasten)
func _con_cargas(por: Node) -> bool:
	var cargas: Node = por.get_node_or_null("Cargas") if por != null else null
	return cargas != null and cargas.tiene_4_cargas


func _process(_delta: float) -> void:
	if _hasta_ms == 0:
		return
	var queda := float(_hasta_ms - Time.get_ticks_msec()) / (duracion * 1000.0)
	if queda <= 0.0:
		_apagar()
		return
	_halo.visible = true
	_material.albedo_color = Color(_color, 0.35 + 0.5 * queda)
	_halo.scale = Vector3.ONE * (0.8 + 0.2 * sin(Time.get_ticks_msec() / 40.0))  # titila


func _apagar() -> void:
	_hasta_ms = 0
	_halo.visible = false
	_estela.emitting = false


## Chispas que quedan atrás de la pelota (en el mundo, no pegadas a ella) y se apagan solas.
func _crear_estela() -> CPUParticles3D:
	var estela := CPUParticles3D.new()
	estela.emitting = false
	estela.amount = maxi(int(chispas * 0.4), 4)
	estela.lifetime = 0.4
	estela.local_coords = false
	estela.gravity = Vector3.ZERO
	estela.initial_velocity_min = 0.0
	estela.initial_velocity_max = 0.3
	estela.scale_amount_min = 0.6
	estela.scale_amount_max = 1.0
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	estela.scale_amount_curve = curva  # las chispas se achican hasta desaparecer
	var chispa := SphereMesh.new()
	chispa.radius = 0.06
	chispa.height = 0.12
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true  # toma el color de la estela
	chispa.material = material
	estela.mesh = chispa
	return estela
