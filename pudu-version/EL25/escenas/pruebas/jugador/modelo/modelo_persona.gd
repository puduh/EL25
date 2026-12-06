# modelo_persona.gd — Modelo 3D de persona (Quaternius, CC0): solo se ve, no choca con nada.
# Carga el cuerpo (hombre o mujer), le pone pelo o barba, pinta polera y zapatillas (polera.gdshader)
# y elige la animación (quieto, trotar, en el aire) según la velocidad de "cuerpo".
# El nodo se pone a la altura de los PIES del personaje, mirando hacia −Z (su "adelante").
extends Node3D

const RUTA := "res://escenas/pruebas/jugador/modelo/"
const ANIMACIONES := preload(RUTA + "animaciones_UAL1.glb")
const POLERA := preload(RUTA + "polera.gdshader")
const PELOS := {"pelado": "", "corto": "Hair_Buzzed", "moño": "Hair_Buns"}
const HUESOS_POLERA := ["spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r"]
const HUESOS_ZAPATILLAS := ["foot_l", "foot_r", "ball_l", "ball_r"]

## El personaje que lo lleva: de él se lee la velocidad para elegir la animación.
@export var cuerpo: CharacterBody3D

@export_group("Apariencia")
@export var mujer: bool = false
@export_enum("pelado", "corto", "moño") var pelo: String = "pelado"
@export var barba: bool = false
## Color del pelo y la barba (tiñe la textura gris del modelo).
@export var color_pelo: Color = Color(0.25, 0.15, 0.08)
## Apagado = sin polera (torso desnudo).
@export var con_polera: bool = true
@export var color_polera: Color = Color(0.1, 0.3, 0.9)
@export var color_zapatillas: Color = Color(0.08, 0.08, 0.08)
## Alto de la persona (m). El modelo se escala a este alto.
@export var altura: float = 1.70

@export_group("Animación")
## Desde esta rapidez (m/s) trota; más lento, se queda quieto.
@export var rapidez_para_trotar: float = 0.3
## Rapidez (m/s) a la que el trote se ve a velocidad normal: más rápido = piernas más rápidas.
@export var rapidez_del_trote: float = 3.0
## Segundos que tarda en pasar de una animación a otra.
@export var mezcla: float = 0.2

var _animador: AnimationPlayer


func _ready() -> void:
	var modelo: Node3D = load(RUTA + ("Superhero_Female_FullBody.gltf" if mujer else "Superhero_Male_FullBody.gltf")).instantiate()
	modelo.rotation.y = PI  # el modelo mira hacia +Z; el juego usa −Z como adelante
	add_child(modelo)
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var malla := _malla_del_cuerpo(modelo)
	modelo.scale = Vector3.ONE * altura / malla.get_aabb().size.y
	if PELOS[pelo] != "":
		_pegar_a_la_cabeza(modelo, esqueleto, PELOS[pelo])
	if barba:
		_pegar_a_la_cabeza(modelo, esqueleto, "Hair_Beard")
	_pintar(malla)
	_animador = AnimationPlayer.new()
	modelo.add_child(_animador)
	_animador.add_animation_library("", ANIMACIONES.instantiate().find_child("AnimationPlayer", true, false).get_animation_library(""))
	for nombre in ["Idle", "Jog_Fwd", "Jump"]:
		_animador.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	_animador.play("Idle")


func _process(_delta: float) -> void:
	if cuerpo == null:
		return
	var rapidez := Vector2(cuerpo.velocity.x, cuerpo.velocity.z).length()
	var animacion := "Idle"
	var velocidad_animacion := 1.0
	if not cuerpo.is_on_floor() and absf(cuerpo.velocity.y) > 0.1:
		animacion = "Jump"
	elif rapidez > rapidez_para_trotar:
		animacion = "Jog_Fwd"
		velocidad_animacion = rapidez / rapidez_del_trote
	if _animador.current_animation != animacion:
		_animador.play(animacion, mezcla)
	_animador.speed_scale = velocidad_animacion


## La malla de la piel (la más grande; las otras son ojos y cejas).
func _malla_del_cuerpo(modelo: Node) -> MeshInstance3D:
	var mayor: MeshInstance3D = null
	for malla: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		if malla.skin != null and (mayor == null or malla.get_aabb().size.y > mayor.get_aabb().size.y):
			mayor = malla
	return mayor


## Pelo y barba vienen ubicados a la altura de la cabeza en pose de reposo: se pegan al hueso "Head".
func _pegar_a_la_cabeza(modelo: Node3D, esqueleto: Skeleton3D, archivo: String) -> void:
	var enganche := BoneAttachment3D.new()
	enganche.bone_name = "Head"
	esqueleto.add_child(enganche)
	var pieza: Node3D = load(RUTA + archivo + ".gltf").instantiate()
	var esqueleto_en_modelo := modelo.global_transform.affine_inverse() * esqueleto.global_transform
	pieza.transform = (esqueleto_en_modelo * esqueleto.get_bone_global_rest(esqueleto.find_bone("Head"))).affine_inverse()
	enganche.add_child(pieza)
	for malla: MeshInstance3D in pieza.find_children("*", "MeshInstance3D", true, false):
		var material := malla.get_active_material(0).duplicate() as StandardMaterial3D
		material.albedo_color = color_pelo
		malla.material_override = material


## Polera y zapatillas: una capa encima de la piel que solo pinta las partes que mueven esos huesos.
func _pintar(malla: MeshInstance3D) -> void:
	var capa := ShaderMaterial.new()
	capa.shader = POLERA
	capa.set_shader_parameter("color_polera", color_polera)
	capa.set_shader_parameter("color_zapatillas", color_zapatillas)
	capa.set_shader_parameter("con_polera", con_polera)
	capa.set_shader_parameter("huesos_polera", _indices(malla.skin, HUESOS_POLERA, 8))
	capa.set_shader_parameter("huesos_zapatillas", _indices(malla.skin, HUESOS_ZAPATILLAS, 4))
	malla.material_overlay = capa


## Posición de cada hueso en la "skin" de la malla (lo que el shader recibe como BONE_INDICES).
func _indices(skin: Skin, nombres: Array, largo: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	indices.resize(largo)
	indices.fill(-1)
	var n := 0
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)) in nombres and n < largo:
			indices[n] = i
			n += 1
	return indices
