# anillo_carga.gd — Barra circular en los pies del jugador: la carga del golpe que se mantiene y, si no carga, la ESTAMINA.
# Carga: aparece después del toque corto con el color del golpe. Estamina: aparece solo si no está llena (correr la gasta).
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
## Estamina para correr (se ve cuando no está llena). Vacía = color_agotado.
@export var color_estamina: Color = Color(1.0, 0.95, 0.55)
@export var color_agotado: Color = Color(1.0, 0.2, 0.2)

var _material := ShaderMaterial.new()
var _cargando: bool = false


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
	_cargando = golpe != ""
	visible = _cargando
	if not visible:
		return
	var colores := {"Dominar": color_dominar, "Pase": color_pase, "Remate": color_remate}
	_material.set_shader_parameter("color", colores.get(golpe, Color.WHITE))
	_material.set_shader_parameter("progreso", fraccion)


## Sin carga: muestra la estamina mientras no esté llena (la carga manda si las dos están).
func _process(_delta: float) -> void:
	if _cargando or jugador == null:
		return
	var estamina: float = jugador.estamina
	visible = estamina < 0.999
	if visible:
		_material.set_shader_parameter("color", color_agotado.lerp(color_estamina, clampf(estamina * 3.0, 0.0, 1.0)))
		_material.set_shader_parameter("progreso", estamina)
