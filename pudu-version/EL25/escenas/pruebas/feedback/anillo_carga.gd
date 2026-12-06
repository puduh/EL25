# anillo_carga.gd — Barra circular en los pies del jugador que muestra la carga del golpe que se mantiene.
# Solo aparece mientras se carga (después del toque corto) y brilla con el color del golpe; al soltar, se esconde.
# Escucha la señal carga_cambio del nodo Control (control_teclado_mando.gd). Dibuja con anillo_carga.gdshader.
extends MeshInstance3D

const SHADER := preload("anillo_carga.gdshader")

## El jugador (para ponerse en sus pies) y el Control que avisa la carga.
@export var jugador: CharacterBody3D
@export var control: Node
## Diámetro del anillo en el piso (m).
@export var diametro: float = 1.1
## Altura sobre los pies (m): un poco arriba para que no se pierda dentro del piso.
@export var altura_sobre_pies: float = 0.03

@export_group("Colores")
@export var color_dominar: Color = Color(0.3, 1.0, 0.45)
@export var color_pase: Color = Color(0.25, 0.65, 1.0)
@export var color_remate: Color = Color(1.0, 0.35, 0.1)

var _material := ShaderMaterial.new()


func _ready() -> void:
	var plano := PlaneMesh.new()
	plano.size = Vector2(diametro, diametro)
	mesh = plano
	_material.shader = SHADER
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	if jugador != null:
		position.y = -jugador.media_altura + altura_sobre_pies
	if control != null:
		control.carga_cambio.connect(_al_cambiar_carga)


func _al_cambiar_carga(golpe: String, fraccion: float) -> void:
	visible = golpe != ""
	if not visible:
		return
	var colores := {"Dominar": color_dominar, "Pase": color_pase, "Remate": color_remate}
	_material.set_shader_parameter("color", colores.get(golpe, Color.WHITE))
	_material.set_shader_parameter("progreso", fraccion)
