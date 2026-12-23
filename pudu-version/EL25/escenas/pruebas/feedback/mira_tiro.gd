# mira_tiro.gd — MIRA: flecha en el piso que sale de los pies mientras mantienes PASE o REMATE.
# Apunta hacia donde saldría el golpe (golpe_dirigido.direccion_de_tiro: hacia donde miras, a tu espalda si la
# pelota está en el taco, y en el pase ya corregida hacia el compañero si la ayuda a apuntar actúa).
# MORADA y hacia atrás = si sueltas ahora, sale TACO (2026-12-23).
# Se alarga con la carga (más carga = más fuerza). No muestra el error al azar: el punto dulce sigue importando.
# Es parte del juego (no ayuda visual): Retroceso no la apaga. Solo la tienen los jugadores con Control
# (teclado o mando): escucha su señal carga_cambio. Va en jugador.tscn como hijo del jugador.
extends MeshInstance3D

## El jugador, el Control que avisa la carga y el nodo Golpes (de ahí saca Pase y Remate).
@export var jugador: CharacterBody3D
@export var control: Node
@export var golpes: Node

@export_group("Tamaño")
## Largo de la flecha (m) sin carga y con carga máxima.
@export var largo_sin_carga: float = 1.5
@export var largo_con_carga: float = 4.0
## Ancho del palo y de la punta (m), y largo de la punta (m).
@export var ancho: float = 0.2
@export var ancho_punta: float = 0.6
@export var largo_punta: float = 0.5
## Distancia desde el centro del jugador donde empieza la flecha (m): fuera del anillo de carga.
@export var separacion: float = 0.6
## Altura sobre los pies (m): un poco arriba para que no se pierda dentro del piso.
@export var altura_sobre_pies: float = 0.04

@export_group("Colores")
## Los mismos del anillo de carga, un poco transparentes.
@export var color_pase: Color = Color(0.25, 0.65, 1.0, 0.8)
@export var color_remate: Color = Color(1.0, 0.35, 0.1, 0.8)
@export var color_taco: Color = Color(0.75, 0.25, 1.0, 0.95)

var _dibujo := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _golpe: String = ""
var _carga: float = 0.0


func _ready() -> void:
	mesh = _dibujo
	top_level = true  # se dibuja con direcciones del mundo, sin importar cómo gira el jugador
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	if control != null:
		control.carga_cambio.connect(_al_cambiar_carga)


func _al_cambiar_carga(golpe: String, fraccion: float) -> void:
	_golpe = golpe if golpe in ["Pase", "Remate"] else ""
	_carga = fraccion
	visible = _golpe != "" and control.is_physics_processing()


func _process(_delta: float) -> void:
	if not visible or jugador == null or golpes == null:
		return
	var golpe := golpes.get_node_or_null(_golpe)
	if golpe == null:
		return
	var taco: Vector3 = control.taco_ahora()
	var hacia: Vector3 = taco if taco != Vector3.ZERO else golpe.direccion_de_tiro(jugador)
	hacia.y = 0.0
	if hacia.length() < 0.01:
		return
	global_position = jugador.global_position + Vector3.UP * (altura_sobre_pies - jugador.media_altura)
	_dibujar(hacia.normalized(), lerpf(largo_sin_carga, largo_con_carga, _carga),
			color_taco if taco != Vector3.ZERO else (color_pase if _golpe == "Pase" else color_remate))


## Flecha plana: palo (rectángulo) + punta (triángulo), desde "separacion" hasta "separacion + largo".
func _dibujar(hacia: Vector3, largo: float, color: Color) -> void:
	var lado := hacia.cross(Vector3.UP)
	var inicio := hacia * separacion
	var fin_palo := hacia * (separacion + maxf(largo - largo_punta, 0.0))
	var punta := hacia * (separacion + largo)
	_dibujo.clear_surfaces()
	_dibujo.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [inicio - lado * ancho / 2, inicio + lado * ancho / 2, fin_palo + lado * ancho / 2,
			inicio - lado * ancho / 2, fin_palo + lado * ancho / 2, fin_palo - lado * ancho / 2,
			fin_palo - lado * ancho_punta / 2, fin_palo + lado * ancho_punta / 2, punta]:
		_dibujo.surface_set_color(color)
		_dibujo.surface_add_vertex(v)
	_dibujo.surface_end()
