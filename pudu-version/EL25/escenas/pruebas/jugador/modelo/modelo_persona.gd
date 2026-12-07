# modelo_persona.gd — Modelo 3D de persona (Quaternius, CC0): solo se ve, no choca con nada.
# LARGO (~250 líneas): se acepta porque es solo visual (apariencia + animaciones). En la versión base: separar la apariencia (pelo, polera) de la elección de animaciones y gestos.
# Carga el cuerpo (hombre o mujer), le pone pelo o barba, pinta polera y zapatillas (polera.gdshader)
# y elige la animación (quieto, trotar, en el aire) según la velocidad de "cuerpo".
# GESTOS: escucha los golpes de "cuerpo" (señal golpeo) y los toques de la pelota (señal golpeada):
#   patadas, rodilla, taco, cabezazo y pecho → gestos_modelo.gd (gira huesos, va dentro del Skeleton3D);
#   saque y quemar → animación OverhandThrow (librería 2); pelota en el cuerpo del arquero → Punch_Jab (rechazo);
#   pelota en las manos o atajando → brazos adelante.
# MIXAMO (mixamo/animaciones_mixamo.res, armada con mixamo/convertir_mixamo.gd): la dominada con el pie y la chilena
#   usan animaciones de Mixamo (con la pierna del lado de la pelota) en vez de los gestos. "usar_mixamo" las apaga.
#   Una chilena fallida (sin alcance) también se tira con la animación.
# El nodo se pone a la altura de los PIES del personaje, mirando hacia −Z (su "adelante").
extends Node3D

const RUTA := "res://escenas/pruebas/jugador/modelo/"
const ANIMACIONES := preload(RUTA + "animaciones_UAL1.glb")
const ANIMACIONES_2 := preload(RUTA + "animaciones_UAL2.glb")
const MIXAMO := preload(RUTA + "mixamo/animaciones_mixamo.res")
const GESTOS := preload(RUTA + "gestos_modelo.gd")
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

@export_group("Gestos")
## Velocidad del lanzamiento con la mano (saque y quemar). 1 = normal.
@export var velocidad_lanzar: float = 1.6
## Segundo de la animación de lanzar desde el que se empieza (se salta la preparación lenta).
@export var inicio_lanzar: float = 0.22
## Velocidad del manotazo (rechazo del arquero). 1 = normal.
@export var velocidad_rechazo: float = 1.3
## Qué tan rápido suben y bajan los brazos al tomar la pelota (más alto = más rápido).
@export var rapidez_brazos: float = 6.0

@export_group("Animaciones de Mixamo")
## Encendido = dominada con el pie y chilena con las animaciones de Mixamo. Apagado = los gestos de antes.
@export var usar_mixamo: bool = true
## Dominada: segundo de la animación desde el que empieza (el golpe ya pasó) y su velocidad (1 = normal).
@export var inicio_dominada: float = 0.12
@export var velocidad_dominada: float = 1.3
## Chilena: segundo desde el que empieza (ya volteándose; la patada está cerca del 1,0) y su velocidad.
## Cae de espaldas cerca del 1,2, rueda y se para al 2,7: más velocidad = se levanta antes.
@export var inicio_chilena: float = 0.85
@export var velocidad_chilena: float = 1.8

var _animador: AnimationPlayer
var _gestos: SkeletonModifier3D
# Hasta cuándo (ms) se está haciendo una animación entera (lanzar, rechazo): mientras, no se cambia.
var _accion_hasta_ms: int = 0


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
	_animador.add_animation_library("ual2", ANIMACIONES_2.instantiate().find_child("AnimationPlayer", true, false).get_animation_library(""))
	_animador.add_animation_library("mixamo", MIXAMO)
	_animador.play("Idle")
	_crear_gestos(modelo, esqueleto)
	if cuerpo != null:
		cuerpo.golpeo.connect(_al_golpear)
		cuerpo.sin_alcance.connect(_al_fallar)
		_conectar_pelota.call_deferred()


func _process(delta: float) -> void:
	if cuerpo == null:
		return
	var con_brazos: bool = cuerpo.has_method("tiene_pelota_en_manos") \
			and (cuerpo.tiene_pelota_en_manos() or cuerpo.esta_atajando())
	_gestos.peso_brazos = move_toward(_gestos.peso_brazos, 1.0 if con_brazos else 0.0, rapidez_brazos * delta)
	if Time.get_ticks_msec() < _accion_hasta_ms:
		return  # lanzando o rechazando: se deja terminar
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


# ---------------------------------------------------------------- Gestos

## Crea gestos_modelo.gd dentro del esqueleto y le dice dónde es adelante y arriba para ese esqueleto.
func _crear_gestos(modelo: Node3D, esqueleto: Skeleton3D) -> void:
	_gestos = GESTOS.new()
	esqueleto.add_child(_gestos)
	var base := (modelo.global_transform.affine_inverse() * esqueleto.global_transform).basis.inverse()
	_gestos.preparar(base * Vector3.BACK, base * Vector3.UP)  # el modelo, sin girar, mira hacia +Z


func _conectar_pelota() -> void:
	var pelota: RigidBody3D = cuerpo.pelota()
	if pelota != null:
		pelota.golpeada.connect(_al_tocar_pelota)


## Golpe con botón: el gesto depende del golpe y de la zona donde estaba la pelota.
func _al_golpear(golpe: String, _calidad: float) -> void:
	if golpe == "saque" or golpe == "quemar":
		_accion("ual2/OverhandThrow", inicio_lanzar, velocidad_lanzar)
		return
	var nodo := cuerpo.get_node_or_null("Golpes/" + golpe.capitalize())
	var zona: String = nodo.ultima_zona if nodo != null else ""
	var carga: float = nodo.carga if nodo != null else 0.0
	if usar_mixamo and golpe == "chilena":
		_accion("mixamo/chilena", inicio_chilena, velocidad_chilena)
		return
	if usar_mixamo and golpe == "dominar" and zona == "pies":
		_accion("mixamo/dominada_der" if _pelota_a_la_derecha() else "mixamo/dominada_izq", inicio_dominada, velocidad_dominada)
		return
	var gesto := golpe  # "dominar", "pase" o "remate" con el pie
	match zona:
		"frente", "cabeza", "pecho", "taco", "volea":
			gesto = zona
		"rodilla":
			gesto = "rodilla" if golpe == "dominar" else "volea"
	_gestos.hacer(gesto, _pelota_a_la_derecha(), carga)


## Golpe que no salió: una chilena fallida (sin pelota o sin las cargas) igual se tira con la animación.
func _al_fallar(golpe: String) -> void:
	if usar_mixamo and golpe.begins_with("chilena") and (golpe.contains("se cae") or golpe.contains("no había pelota")):
		_accion("mixamo/chilena", inicio_chilena, velocidad_chilena)


## Toques sin botón (la pelota chocó con el cuerpo): pecho y taco tienen gesto;
## al arco, en el pecho o el cuerpo = manotazo (rechazo con la mano).
func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if por != cuerpo:
		return
	if cuerpo.al_arco and (golpe == "pecho" or golpe == "cuerpo"):
		_accion("Punch_Jab", 0.0, velocidad_rechazo)
	elif golpe == "pecho" or golpe == "taco":
		_gestos.hacer(golpe, _pelota_a_la_derecha())


## Una animación entera (lanzar, rechazo), empezando en "desde" segundos.
func _accion(nombre: String, desde: float, velocidad: float) -> void:
	_animador.speed_scale = 1.0
	_animador.play(nombre, 0.08, velocidad)
	if desde > 0.0:
		_animador.seek(desde, true)
	_accion_hasta_ms = Time.get_ticks_msec() + int((_animador.current_animation_length - desde) / velocidad * 1000.0)


## La pelota está a la derecha del jugador (patea con la pierna derecha).
func _pelota_a_la_derecha() -> bool:
	var pelota: RigidBody3D = cuerpo.pelota()
	if pelota == null:
		return true
	return (pelota.global_position - cuerpo.global_position).dot(cuerpo.mirando.cross(Vector3.UP)) >= 0.0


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
