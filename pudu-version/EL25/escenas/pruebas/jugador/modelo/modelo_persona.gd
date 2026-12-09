# modelo_persona.gd — Modelo 3D de persona (Quaternius "Regular", CC0): solo se ve, no choca con nada.
# LARGO (~250 líneas): se acepta porque es solo visual (apariencia + animaciones). En la versión base: separar la apariencia (pelo, polera) de la elección de animaciones y gestos.
# Carga el cuerpo (hombre o mujer), le pone pelo o barba, le pone el uniforme (uniforme.gd marca la malla,
# polera.gdshader pinta camiseta, short, medias y zapatillas)
# y elige la animación (quieto, trotar, en el aire) según la velocidad de "cuerpo".
# GESTOS: escucha los golpes de "cuerpo" (señal golpeo) y los toques de la pelota (señal golpeada):
#   patadas, rodilla, taco, cabezazo y pecho → gestos_modelo.gd (gira huesos, va dentro del Skeleton3D);
#   saque y quemar → animación OverhandThrow (librería 2). (Sin gesto de agarrar ni de rechazar la pelota: los sacó Pudú.)
# MIXAMO (mixamo/animaciones_mixamo.res, armada con mixamo/convertir_mixamo.gd): la dominada con el pie y la chilena
#   usan animaciones de Mixamo (con la pierna del lado de la pelota) en vez de los gestos. "usar_mixamo" las apaga.
#   La chilena entera (se agacha, se voltea, patea, cae, rueda y se para) parte con la señal "empezo" de Golpes/Chilena,
#   que dice desde qué segundo y a qué velocidad (sus valores están en golpe_chilena.gd, grupo Secuencia).
# El nodo se pone a la altura de los PIES del personaje, mirando hacia −Z (su "adelante").
extends Node3D

const RUTA := "res://escenas/pruebas/jugador/modelo/"
const ANIMACIONES := preload(RUTA + "animaciones_UAL1.glb")
const ANIMACIONES_2 := preload(RUTA + "animaciones_UAL2.glb")
const MIXAMO := preload(RUTA + "mixamo/animaciones_mixamo.res")
const GESTOS := preload(RUTA + "gestos_modelo.gd")
const UNIFORME := preload(RUTA + "uniforme.gd")
const POLERA := preload(RUTA + "polera.gdshader")
## Camisetas de equipos (solo colores, sin escudos): polera, borde (cuello y puños), short y medias.
const EQUIPOS := {
	"U": [Color(0.04, 0.13, 0.5), Color(0.8, 0.08, 0.1), Color(0.04, 0.13, 0.5), Color(0.04, 0.13, 0.5)],
	"Colo": [Color(0.95, 0.95, 0.95), Color(0.05, 0.05, 0.05), Color(0.05, 0.05, 0.05), Color(0.95, 0.95, 0.95)],
	"Cobreloa": [Color(1.0, 0.42, 0.02), Color(0.95, 0.95, 0.95), Color(0.95, 0.95, 0.95), Color(1.0, 0.42, 0.02)],
}
## Peinados: "corto" y "moño" vienen sueltos (se pegan a la cabeza); los demás vienen con esqueleto (se pegan al del cuerpo).
const PELOS := {"pelado": "", "corto": "Hair_Buzzed", "moño": "Hair_Buns", "calvo de arriba": "Hair_Balding",
		"rastas": "Hair_Dreads", "mohicano": "Hair_Mohawk", "cola": "Hair_Ponytail", "partido": "Hair_SimpleParted",
		"engominado": "Hair_SlickBack"}

## El personaje que lo lleva: de él se lee la velocidad para elegir la animación.
@export var cuerpo: CharacterBody3D

@export_group("Apariencia")
@export var mujer: bool = false
@export_enum("pelado", "corto", "moño", "calvo de arriba", "rastas", "mohicano", "cola", "partido", "engominado") var pelo: String = "pelado"
@export var barba: bool = false
## Color del pelo y la barba (tiñe la textura gris del modelo).
@export var color_pelo: Color = Color(0.25, 0.15, 0.08)
## Tinte de la piel: blanco = como viene el modelo; más oscuro = piel más morena.
@export var color_piel: Color = Color(1, 1, 1)
## Apagado = sin polera (torso desnudo).
@export var con_polera: bool = true
## Camiseta de un equipo (cambia polera, borde, short y medias; solo colores, sin escudos).
## "propia" = usa los colores de abajo. "a wata pela" = sin polera y con guata (si "guata" está en 0, la pone en 1).
@export_enum("propia", "U", "Colo", "Cobreloa", "a wata pela") var camiseta: String = "propia"
## Guata: 0 = plano, 1 = guatón. Sirve con o sin polera.
@export_range(0.0, 1.0) var guata: float = 0.0
@export var color_polera: Color = Color(0.1, 0.3, 0.9)
## Medias: transparente (alfa 0) = del mismo color de la polera.
@export var color_medias: Color = Color(0, 0, 0, 0)
@export var color_short: Color = Color(0.95, 0.95, 0.95)
## Cuello, puños y franja de las medias.
@export var color_borde: Color = Color(0.95, 0.95, 0.95)
@export var color_zapatillas: Color = Color(0.08, 0.08, 0.08)
## Alto de la persona (m). El modelo se escala a este alto.
@export var altura: float = 1.70

@export_group("Uniforme (largos, de 0 a 1)")
## Largo de la manga: 0 = sin manga, 1 = hasta el codo.
@export_range(0.0, 1.0) var largo_manga: float = 0.45
## Largo del short: 0 = cadera, 1 = hasta la rodilla.
@export_range(0.0, 1.0) var largo_short: float = 0.55
## Dónde empiezan las medias: 0 = en la rodilla, 1 = en el tobillo.
@export_range(0.0, 1.0) var inicio_medias: float = 0.25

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

@export_group("Animaciones de Mixamo")
## Encendido = dominada con el pie y chilena con las animaciones de Mixamo. Apagado = los gestos de antes (sin animación de chilena).
@export var usar_mixamo: bool = true
## Dominada: segundo de la animación desde el que empieza (el golpe ya pasó) y su velocidad (1 = normal).
@export var inicio_dominada: float = 0.12
@export var velocidad_dominada: float = 1.3

var _animador: AnimationPlayer
var _gestos: SkeletonModifier3D
# Hasta cuándo (ms) se está haciendo una animación entera (lanzar, dominada, chilena): mientras, no se cambia.
var _accion_hasta_ms: int = 0


func _ready() -> void:
	var modelo: Node3D = load(RUTA + ("Regular_Female_FullBody.gltf" if mujer else "Regular_Male_FullBody.gltf")).instantiate()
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
	_tenir_piel(malla)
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
		var chilena := cuerpo.get_node_or_null("Golpes/Chilena")
		if chilena != null:
			chilena.empezo.connect(_al_empezar_chilena)
		_conectar_pelota.call_deferred()


func _process(_delta: float) -> void:
	if cuerpo == null:
		return
	if Time.get_ticks_msec() < _accion_hasta_ms:
		return  # en una animación entera: se deja terminar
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
func _al_golpear(golpe: String, calidad: float) -> void:
	if golpe == "saque" or golpe == "quemar":
		_accion("ual2/OverhandThrow", inicio_lanzar, velocidad_lanzar)
		return
	var nodo := cuerpo.get_node_or_null("Golpes/" + golpe.capitalize())
	var zona: String = nodo.ultima_zona if nodo != null else ""
	var carga: float = nodo.carga if nodo != null else maxf(calidad, 0.0)  # sin nodo (ej. "patadon" del minijuego): la calidad es la fuerza
	if golpe == "chilena":
		return  # la animación ya va desde que empezó (_al_empezar_chilena)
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


## Empezó la chilena (Golpes/Chilena → empezo): la animación entera, desde "desde" segundos, a esa velocidad.
func _al_empezar_chilena(desde: float, velocidad: float) -> void:
	if usar_mixamo:
		_accion("mixamo/chilena", desde, velocidad)


## Toques sin botón (la pelota chocó con el cuerpo): pecho y taco tienen gesto.
func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if por != cuerpo:
		return
	if golpe == "pecho" or golpe == "taco":
		_gestos.hacer(golpe, _pelota_a_la_derecha())


## Una animación entera (lanzar, dominada, chilena), empezando en "desde" segundos.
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


## Tiñe la piel (la textura del cuerpo se multiplica por color_piel).
func _tenir_piel(malla: MeshInstance3D) -> void:
	if color_piel == Color(1, 1, 1):
		return
	for i in malla.mesh.get_surface_count():
		var material := malla.get_active_material(i).duplicate() as StandardMaterial3D
		if material != null:
			material.albedo_color = color_piel
			malla.set_surface_override_material(i, material)


## Pelo y barba vienen ubicados a la altura de la cabeza en pose de reposo: se pegan al hueso "Head".
func _pegar_a_la_cabeza(modelo: Node3D, esqueleto: Skeleton3D, archivo: String) -> void:
	var enganche := BoneAttachment3D.new()
	enganche.bone_name = "Head"
	esqueleto.add_child(enganche)
	var pieza: Node3D = load(RUTA + archivo + ".gltf").instantiate()
	if pieza.find_child("Skeleton3D", true, false) != null:
		enganche.queue_free()
		_pegar_al_esqueleto(esqueleto, pieza)
		return
	var esqueleto_en_modelo := modelo.global_transform.affine_inverse() * esqueleto.global_transform
	pieza.transform = (esqueleto_en_modelo * esqueleto.get_bone_global_rest(esqueleto.find_bone("Head"))).affine_inverse()
	enganche.add_child(pieza)
	for malla: MeshInstance3D in pieza.find_children("*", "MeshInstance3D", true, false):
		var material := malla.get_active_material(0).duplicate() as StandardMaterial3D
		material.albedo_color = color_pelo
		malla.material_override = material


## Peinado con esqueleto propio (el mismo del cuerpo): su malla se cambia al esqueleto del cuerpo y se mueve con él.
func _pegar_al_esqueleto(esqueleto: Skeleton3D, pieza: Node3D) -> void:
	for malla: MeshInstance3D in pieza.find_children("*", "MeshInstance3D", true, false):
		if malla.skin == null:
			continue
		var transformacion := malla.transform
		malla.get_parent().remove_child(malla)
		malla.owner = null
		esqueleto.add_child(malla)
		malla.transform = transformacion
		malla.skeleton = malla.get_path_to(esqueleto)
		var material := malla.get_active_material(0).duplicate() as StandardMaterial3D
		material.albedo_color = color_pelo
		malla.material_override = material
	pieza.free()


## Uniforme: marca la malla (uniforme.gd, que también hace la guata) y le pone encima una capa que pinta cada prenda (polera.gdshader).
func _pintar(malla: MeshInstance3D) -> void:
	var a_wata_pela := camiseta == "a wata pela"
	UNIFORME.marcar(malla, largo_manga, largo_short, inicio_medias, 1.0 if a_wata_pela and guata == 0.0 else guata)
	var colores: Array = EQUIPOS.get(camiseta, [color_polera, color_borde, color_short,
			color_polera if color_medias.a == 0.0 else color_medias])
	var capa := ShaderMaterial.new()
	capa.shader = POLERA
	capa.set_shader_parameter("color_polera", colores[0])
	capa.set_shader_parameter("color_borde", colores[1])
	capa.set_shader_parameter("color_short", colores[2])
	capa.set_shader_parameter("color_medias", colores[3])
	capa.set_shader_parameter("color_zapatillas", color_zapatillas)
	capa.set_shader_parameter("con_polera", con_polera and not a_wata_pela)
	malla.material_overlay = capa
