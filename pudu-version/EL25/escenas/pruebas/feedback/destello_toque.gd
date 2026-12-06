# destello_toque.gd — DESTELLO en la pelota cuando un golpe sale casi perfecto (punto dulce).
# Escucha la señal golpeo del jugador y lee la calidad del golpe en Golpes/<golpe>. Saque y quemar no tienen
# calidad: no destellan. Es parte del juego (no es ayuda visual): F1 no lo apaga.
# Va en jugador.tscn como hijo del jugador. La vibración del mando se agrega al final (fase 10).
extends Node3D

## El jugador que golpea (normalmente el nodo padre).
@export var jugador: CharacterBody3D

@export_group("Cuándo")
## Calidad mínima del toque para destellar (0,9 = 90 %).
@export_range(0.0, 1.0) var desde_calidad: float = 0.9

@export_group("Cómo se ve")
@export var color: Color = Color(1.0, 0.95, 0.6)
## Tamaño final del destello (m de diámetro).
@export var tamano: float = 0.8
## Segundos que dura.
@export var duracion: float = 0.25


func _ready() -> void:
	if jugador != null:
		jugador.golpeo.connect(_al_golpear)


func _al_golpear(golpe: String) -> void:
	var nodo := jugador.get_node_or_null("Golpes/" + golpe.capitalize())
	var pelota := get_tree().get_first_node_in_group("pelota") as Node3D
	if nodo == null or pelota == null or nodo.calidad_ultimo_toque < desde_calidad:
		return
	destellar(pelota.global_position)


## Una esfera brillante que crece y se desvanece en "lugar".
func destellar(lugar: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	var esfera := SphereMesh.new()
	esfera.radius = 0.5
	esfera.height = 1.0
	var malla := MeshInstance3D.new()
	malla.mesh = esfera
	malla.material_override = material
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malla.top_level = true  # no gira ni se mueve con el jugador
	add_child(malla)
	malla.global_position = lugar
	malla.scale = Vector3.ONE * tamano * 0.3
	var animacion := create_tween().set_parallel()
	animacion.tween_property(malla, "scale", Vector3.ONE * tamano, duracion)
	animacion.tween_property(material, "albedo_color:a", 0.0, duracion)
	animacion.chain().tween_callback(malla.queue_free)
