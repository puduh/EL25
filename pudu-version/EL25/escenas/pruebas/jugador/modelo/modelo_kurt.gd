# modelo_kurt.gd — (rama mixto) El jugador con los PERSONAJES y ANIMACIONES de Kurt: solo se ve, no choca con nada.
# LARGO (~200 líneas): se acepta porque es solo visual. En la versión base: separar la elección del personaje de las animaciones.
# Va en el nodo Modelo de jugador.tscn. [mixto 2026-12-13] El muñeco Quaternius de Pudú (modelo_persona.gd) se borró:
# este script ya no lo extiende. Carga uno de los 6 de Kurt (Nico, Tomi, Benja, Coke,
# Feña, Pato: kurt/assets/characters/players/) con sus animaciones de captura de movimiento:
#   · moverse: quieto (RESPIRACIÓN armada aquí, cada uno a su ritmo; el idle de Kurt se estiraba), trote, carrera y sprint (según la rapidez y si está corriendo) · en el aire: pose de patear.
#   · golpes (señal golpeo de jugador.gd): pase, tiro, volea, cabezazo, taco (skill), saque y quemar (lanzar).
#   · arquero: esperando, con la pelota en las manos (quieto, o trotando: brazos de keeper_hold + piernas del trote),
#     atajando y TIRARSE a un lado (cuando empieza la estirada).
#   · lesión (chilena fallida): golpe. La dominada con el pie y la chilena no las tiene Kurt: se usan las de Mixamo de
#     Pudú pasadas al esqueleto de Kurt (mixamo/animaciones_mixamo_kurt.res, con mixamo/convertir_mixamo_kurt.gd).
# Cada golpe empieza en el cuadro de contacto que usaba Kurt (el golpe ya pasó cuando avisa jugador.gd).
# Qué personaje: "personaje_kurt" (Inspector). "auto" = uno distinto para cada jugador de la partida (por orden).
# Depende de: jugador.gd (señal golpeo, estados del arquero), Golpes/Chilena (señal empezo), la pelota (señal golpeada),
#   kurt/ (modelos de Kurt) y StreetLook (materiales de piel y pelo de Kurt). No emite señales.
extends Node3D

const KURT := "res://kurt/assets/characters/players/"
const PERSONAJES_KURT := ["nico", "tomi", "benja", "coke", "fena", "pato"]
const MIXAMO_KURT := preload("res://escenas/pruebas/jugador/modelo/mixamo/animaciones_mixamo_kurt.res")
const STREET_LOOK := preload("res://kurt/scripts/visual/street_look.gd")
const KIT_TENIDO := preload("res://kurt/assets/shaders/kit_tenido.gdshader")
const PELO_TENIDO := preload("res://kurt/assets/shaders/pelo_tenido.gdshader")
const ROPERO := preload("res://kurt/scripts/visual/ropero_kurt.gd")
## [mixto-kurt] Color de la barba si no se eligió color de pelo (el tono del pelo de cada uno, de tools/hero/squad.json).
const BARBA_BASE := {"nico": Color(0.23, 0.19, 0.15), "tomi": Color(0.17, 0.13, 0.11), "benja": Color(0.19, 0.17, 0.15),
		"coke": Color(0.47, 0.3, 0.18), "fena": Color(0.18, 0.15, 0.14), "pato": Color(0.18, 0.15, 0.14)}
## [mixto-kurt] Colores con que vienen las texturas de cada personaje (sRGB, medidos de sus texturas):
## polera, short, piel, el brillo promedio del pelo y las medias. Sirven para cambiarles el color sin perder sombras ni detalles.
const ORIGINALES := {
	"nico": [Color(0.708, 0.075, 0.084), Color(0.029, 0.029, 0.034), Color(0.696, 0.474, 0.321), 0.086, Color(0.62, 0.047, 0.059)],
	"tomi": [Color(0.084, 0.141, 0.342), Color(0.885, 0.885, 0.865), Color(0.784, 0.526, 0.358), 0.033, Color(0.086, 0.149, 0.357)],
	"benja": [Color(0.06, 0.06, 0.069), Color(0.222, 0.231, 0.25), Color(0.402, 0.238, 0.16), 0.007, Color(0.067, 0.067, 0.078)],
	"coke": [Color(0.873, 0.863, 0.824), Color(0.15, 0.255, 0.521), Color(0.926, 0.677, 0.522), 0.061, Color(0.898, 0.886, 0.847)],
	"fena": [Color(0.902, 0.797, 0.15), Color(0.082, 0.325, 0.625), Color(0.413, 0.223, 0.15), 0.07, Color(0.949, 0.839, 0.157)],
	"pato": [Color(0.893, 0.421, 0.104), Color(0.069, 0.069, 0.078), Color(0.803, 0.597, 0.454), 0.062, Color(0.078, 0.078, 0.086)],
}
## Animaciones de Kurt que se repiten solas.
## Huesos que se mueven al respirar y cuánto (1 = la amplitud entera).
const RESPIRAN := {"mixamorig_Spine1": 0.6, "mixamorig_Spine2": 1.0, "mixamorig_Neck": -0.6, "mixamorig_LeftShoulder": 0.5, "mixamorig_RightShoulder": 0.5}
## [mixto] Idle: huesos que se inclinan al pasar el peso de un pie al otro (la columna compensa al revés) y los que
## miran a los lados (1 = el ángulo entero).
const BALANCEAN := {"mixamorig_Hips": 1.0, "mixamorig_Spine": -0.6, "mixamorig_Spine1": -0.3}
const MIRAN := {"mixamorig_Head": 1.0, "mixamorig_Neck": 0.4}
## Huesos "de arriba" (por parte del nombre): en el arquero que trota con la pelota salen de "keeper_hold".
const ARRIBA := ["Spine", "Neck", "Head", "Shoulder", "Arm", "Hand"]
const EN_BUCLE :=["idle", "jog", "run", "sprint", "keeper_idle", "keeper_hold"]
## Cuadro (a 30 por segundo) en que cada animación de Kurt toca la pelota: se empieza ahí.
const CONTACTO := {"shoot": 8, "volley": 7, "skill": 4, "pass": 5, "header": 4, "throw": 6, "keeper_dive_l": 2,
		"keeper_dive_r": 2, "hit": 1, "keeper_catch": 2}

## Camisetas de equipos (solo colores, sin escudos): polera, borde, short y medias. Las usa Crea tu jugador.
const EQUIPOS := {
	"U": [Color(0.04, 0.13, 0.5), Color(0.8, 0.08, 0.1), Color(0.04, 0.13, 0.5), Color(0.04, 0.13, 0.5)],
	"Colo": [Color(0.95, 0.95, 0.95), Color(0.05, 0.05, 0.05), Color(0.05, 0.05, 0.05), Color(0.95, 0.95, 0.95)],
	"Cobreloa": [Color(1.0, 0.42, 0.02), Color(0.95, 0.95, 0.95), Color(0.95, 0.95, 0.95), Color(1.0, 0.42, 0.02)],
}

## El personaje que lo lleva: de él se lee la velocidad para elegir la animación. Vacío = solo se ve (Crea tu jugador).
@export var cuerpo: CharacterBody3D
## Alto de la persona (m). El modelo se escala a este alto.
@export var altura: float = 1.70

@export_group("Animación")
## Desde esta rapidez (m/s) trota; más lento, se queda quieto.
@export var rapidez_para_trotar: float = 0.3
## Rapidez (m/s) a la que el trote se ve a velocidad normal: más rápido = piernas más rápidas.
@export var rapidez_del_trote: float = 3.0
## Segundos que tarda en pasar de una animación a otra.
@export var mezcla: float = 0.2

@export_group("Animaciones de Mixamo")
## Encendido = dominada con el pie y chilena con las animaciones de Mixamo. Apagado = las de Kurt (skill y bicycle).
@export var usar_mixamo: bool = true
## Encendido = el taco usa la patada hacia atrás armada en este script. Apagado = el "skill" de Kurt (se confundía con una pisada).
@export var animacion_propia_taco: bool = true
## Dominada: segundo de la animación desde el que empieza (el golpe ya pasó) y su velocidad (1 = normal).
@export var inicio_dominada: float = 0.12
@export var velocidad_dominada: float = 1.3

@export_group("Personajes de Kurt")
## Qué personaje de Kurt. "auto" = uno distinto para cada jugador, según su orden en la partida.
@export_enum("auto", "nico", "tomi", "benja", "coke", "fena", "pato") var personaje_kurt: String = "auto"
## Desde esta rapidez (m/s) corre en vez de trotar.
@export var rapidez_para_correr: float = 4.0
## Rapidez (m/s) a la que la carrera y el sprint se ven a velocidad normal.
@export var rapidez_de_la_carrera: float = 6.0
## Atropellado: cae con la estirada del arquero (desde este segundo de la animación) y se para con el final de la
## chilena de Mixamo (desde "levantada_desde" s, acostado, hasta el final: "segundos_levantarse" s de animación).
@export var inicio_caida: float = 0.2
@export var levantada_desde: float = 1.8
@export var segundos_levantarse: float = 0.95
@export var mezcla_levantada: float = 0.3
@export_group("Quieto (idle sutil)")
## [mixto] Segundos de cada respiración y cuánto se mueve el pecho (grados).
@export var idle_respiro_segundos: float = 3.6
@export var idle_respiro_grados: float = 1.6
## Grados que se ladea la cadera al pasar el peso de un pie al otro (0 = nada). Más de ~2 se ve que patina.
@export var idle_balanceo_grados: float = 0.8
## Grados que la cabeza mira a los lados (0 = siempre al frente).
@export var idle_mirar_grados: float = 4.0
@export_group("Inclinarse al correr (solo se ve)")
## [mixto-kurt] Como en la versión de Kurt (player_visual.gd): al correr el cuerpo se inclina hacia la curva y hacia
## adelante al acelerar (atrás al frenar). Gira desde los pies; no cambia el choque ni las zonas de toque.
@export var inclinarse_al_correr: bool = true
## Grados máximos hacia el lado al doblar y hacia adelante o atrás al acelerar o frenar.
@export var inclinacion_max_curva: float = 12.0
@export var inclinacion_max_acelerar: float = 7.0
## Qué tan rápido llega a la inclinación (más = más rápido).
@export var rapidez_inclinacion: float = 6.0
@export_group("Remate intenso (solo se ve)")
## [2026-12-14] Mientras MANTIENES Remate, el personaje se queda en la PREPARACIÓN de la patada (pierna atrás, cuadro
## "cuadro_preparacion" del "shoot" de Kurt) y se echa hacia atrás según la carga; al soltar patea más rápido y se tira
## hacia adelante con todo (latigazo). Apagado = el remate de siempre.
@export var remate_intenso: bool = true
@export var cuadro_preparacion: int = 7
## Grados hacia atrás con la carga máxima, y grados hacia adelante del latigazo al patear.
@export var echarse_atras: float = 8.0
@export var latigazo: float = 22.0
## Rapidez de la patada al soltar (1 = la de Kurt).
@export var rapidez_patada: float = 1.4

@export_group("Colores sobre el personaje de Kurt")
## [mixto-kurt] Los pone "Crea tu jugador" (GameManager.vestir). Alfa 0 = como viene el personaje.
@export var kurt_polera: Color = Color(0, 0, 0, 0)
@export var kurt_short: Color = Color(0, 0, 0, 0)
@export var kurt_pelo: Color = Color(0, 0, 0, 0)
@export var kurt_piel: Color = Color(0, 0, 0, 0)
@export var kurt_medias: Color = Color(0, 0, 0, 0)
@export_group("Ropa del personaje de Kurt")
## [mixto-kurt] La pone "Crea tu jugador". Vacío = lo de siempre (camiseta y short de fútbol, zapatillas blancas).
## Valores: ver kurt/scripts/visual/ropero_kurt.gd (ej. polera "sin_polera", "terno"... zapatos "descalzo", "botines"...).
@export var kurt_ropa_polera: String = ""
@export var kurt_ropa_pantalon: String = ""
@export var kurt_ropa_zapatos: String = ""
@export var kurt_ropa_sombrero: String = ""
@export var kurt_ropa_barba: String = ""

var _kurt: AnimationPlayer
# Hasta cuándo (ms) se está haciendo una animación entera (golpe, dominada, chilena): mientras, no se cambia.
var _accion_hasta_ms: int = 0
## [mixto-kurt] El personaje de Kurt que quedó puesto ("nico", "tomi"...). Lo lee la presentación previa al partido.
var personaje_puesto := ""
var _estirada_antes: bool = false
var _lesion_antes: bool = false
var _quieto := "idle"  # la animación de estar quieto (la respiración)
var _con_pelota_trotando := ""  # arquero moviéndose con la pelota en las manos ("" = no se pudo armar)
var _ritmo := 1.0
var _inclinacion := Vector2.ZERO  # x = adelante/atrás, y = de lado (grados)
var _carga_remate: float = 0.0  # 0 = no está cargando Remate; si no, la carga (0 a 1)
var _extra_x: float = 0.0  # grados extra hacia atrás (+) o adelante (−) del remate intenso
var _giro_antes := 0.0
var _rapidez_antes := 0.0
var _fase_atropello := 0  # 0 = nada · 1 = cayendo / en el suelo · 2 = levantándose
var _atropello_hasta := 0


func _ready() -> void:
	_armar_kurt.call_deferred()  # espera a que el jugador entre al grupo "jugadores" (para elegir personaje)


func _armar_kurt() -> void:
	personaje_puesto = _elegir_personaje()
	var modelo: Node3D = load(KURT + personaje_puesto + ".glb").instantiate()
	modelo.rotation.y = PI  # el modelo mira hacia +Z; el juego usa −Z como adelante
	add_child(modelo)
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var cabeza := esqueleto.find_bone("mixamorig_Head")
	var alto_modelo := esqueleto.get_bone_global_rest(cabeza).origin.y + 0.12 if cabeza >= 0 else 1.8
	modelo.scale = Vector3.ONE * altura / alto_modelo
	STREET_LOOK.dress_character(modelo)
	ROPERO.vestir(modelo, personaje_puesto, {"polera": kurt_ropa_polera, "pantalon": kurt_ropa_pantalon,
			"zapatos": kurt_ropa_zapatos, "sombrero": kurt_ropa_sombrero, "barba": kurt_ropa_barba},
			kurt_pelo if kurt_pelo.a > 0.0 else BARBA_BASE.get(personaje_puesto, Color(0.2, 0.16, 0.13)))
	_tenir_despues(modelo)
	_kurt = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for nombre in EN_BUCLE:
		if _kurt.has_animation(nombre):
			_kurt.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	_kurt.add_animation_library("mixamo", MIXAMO_KURT)
	_quieto = respiracion(_kurt, idle_respiro_segundos, idle_respiro_grados, idle_balanceo_grados, idle_mirar_grados)
	_con_pelota_trotando = arquero_trotando_con_pelota(_kurt)
	animacion_taco(_kurt)
	gestos_sutiles(_kurt)  # [mixto] para los que esperan en las dominadas (los pide minijuego_dominadas.gd)
	_ritmo = randf_range(0.85, 1.15)  # cada jugador respira a su ritmo (no van sincronizados)
	_quieto_ya()
	if cuerpo != null:
		cuerpo.golpeo.connect(_al_golpear)
		var control := cuerpo.get_node_or_null("Control")
		if control != null and control.has_signal("carga_cambio"):
			control.carga_cambio.connect(func(golpe: String, fraccion: float): _carga_remate = fraccion if golpe == "Remate" else 0.0)
		var chilena := cuerpo.get_node_or_null("Golpes/Chilena")
		if chilena != null:
			chilena.empezo.connect(_al_empezar_chilena)
		_conectar_pelota.call_deferred()


## Los colores se ponen un par de cuadros después de armar el modelo: compilar los shaders de color justo en el
## mismo cuadro que los del personaje recién cargado dejaba a Godot trabado (visto al probar con Vulkan por software).
func _tenir_despues(modelo: Node) -> void:
	if kurt_polera.a == 0.0 and kurt_short.a == 0.0 and kurt_pelo.a == 0.0 and kurt_piel.a == 0.0 and kurt_medias.a == 0.0:
		return
	modelo.visible = false  # [mixto] sin esto se ve un cuadro con la polera original (flashazo en Crea tu jugador)
	for _i in 2:
		await get_tree().process_frame
	if is_instance_valid(modelo):
		_tenir(modelo)
		modelo.visible = true


## [mixto-kurt] Le cambia el color a la polera, el short, las medias, el pelo y la piel (solo lo elegido en "Crea tu jugador").
func _tenir(modelo: Node) -> void:
	var original: Array = ORIGINALES.get(personaje_puesto, [])
	if original.is_empty() or (kurt_polera.a == 0.0 and kurt_short.a == 0.0 and kurt_pelo.a == 0.0 and kurt_piel.a == 0.0 and kurt_medias.a == 0.0):
		return
	for n in modelo.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i) as BaseMaterial3D
			if m == null:
				continue
			var nombre := m.resource_name.to_lower()
			if "kit" in nombre and (kurt_polera.a > 0.0 or kurt_short.a > 0.0):
				var kit := ShaderMaterial.new()
				kit.shader = KIT_TENIDO
				kit.set_shader_parameter("textura", m.albedo_texture)
				kit.set_shader_parameter("con_normal", m.normal_enabled and m.normal_texture != null)
				kit.set_shader_parameter("textura_normal", m.normal_texture)
				kit.set_shader_parameter("fuerza_normal", m.normal_scale)
				kit.set_shader_parameter("rugosidad", m.roughness)
				kit.set_shader_parameter("polera_original", _rgb(original[0]))
				kit.set_shader_parameter("polera_nueva", kurt_polera)
				kit.set_shader_parameter("short_original", _rgb(original[1]))
				kit.set_shader_parameter("short_nuevo", kurt_short)
				mi.set_surface_override_material(i, kit)
			elif "sock" in nombre and kurt_medias.a > 0.0 and original.size() > 4:
				var medias := ShaderMaterial.new()  # el mismo shader de la camiseta, con el mismo color arriba y abajo
				medias.shader = KIT_TENIDO
				medias.set_shader_parameter("textura", m.albedo_texture)
				medias.set_shader_parameter("con_normal", m.normal_enabled and m.normal_texture != null)
				medias.set_shader_parameter("textura_normal", m.normal_texture)
				medias.set_shader_parameter("fuerza_normal", m.normal_scale)
				medias.set_shader_parameter("rugosidad", m.roughness)
				for parte in [["polera_original", "polera_nueva"], ["short_original", "short_nuevo"]]:
					medias.set_shader_parameter(parte[0], _rgb(original[4]))
					medias.set_shader_parameter(parte[1], kurt_medias)
				mi.set_surface_override_material(i, medias)
			elif ("hair" in nombre or "eyebrow" in nombre) and kurt_pelo.a > 0.0:
				var pelo := ShaderMaterial.new()
				pelo.shader = PELO_TENIDO
				pelo.set_shader_parameter("textura", m.albedo_texture)
				pelo.set_shader_parameter("color_nuevo", _rgb(kurt_pelo))
				var ceja := "eyebrow" in nombre
				pelo.set_shader_parameter("brillo_medio", 0.03 if ceja else original[3])
				pelo.set_shader_parameter("oscurecer", 0.7 if ceja else 1.0)
				pelo.set_shader_parameter("rugosidad", m.roughness)
				mi.set_surface_override_material(i, pelo)
			elif "skin" in nombre and kurt_piel.a > 0.0:
				var base: Color = original[2]  # la piel solo se multiplica: así sigue con su translucidez (SSS)
				m.albedo_color = Color(kurt_piel.r / base.r, kurt_piel.g / base.g, kurt_piel.b / base.b)


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## El personaje del Inspector, o uno distinto por jugador según su orden en el grupo "jugadores".
func _elegir_personaje() -> String:
	if personaje_kurt != "auto" and personaje_kurt != "":
		return personaje_kurt
	var orden := 0
	if cuerpo != null and cuerpo.is_inside_tree():
		orden = maxi(cuerpo.get_tree().get_nodes_in_group("jugadores").find(cuerpo), 0)
	return PERSONAJES_KURT[orden % PERSONAJES_KURT.size()]


func _process(delta: float) -> void:
	if cuerpo == null or _kurt == null:
		return
	_inclinarse(delta)
	if _preparar_remate(delta):
		return
	if _acostarse():
		_lesion_antes = cuerpo.esta_lesionado()
		return
	# Tirarse (estirada del arquero) y lesión: empiezan una animación entera aunque haya otra.
	var estirada: bool = cuerpo.al_arco and cuerpo.esta_en_estirada()
	if estirada and not _estirada_antes:
		var derecha: Vector3 = cuerpo.mirando.cross(Vector3.UP)
		_hacer("keeper_dive_r" if cuerpo.velocity.dot(derecha) >= 0.0 else "keeper_dive_l")
	_estirada_antes = estirada
	var lesion: bool = cuerpo.esta_lesionado()
	if lesion and not _lesion_antes:
		_hacer("hit")
	_lesion_antes = lesion
	if Time.get_ticks_msec() < _accion_hasta_ms:
		return  # en una animación entera: se deja terminar
	var rapidez := Vector2(cuerpo.velocity.x, cuerpo.velocity.z).length()
	var animacion := _quieto
	var velocidad := _ritmo
	if cuerpo.al_arco and cuerpo.tiene_pelota_en_manos():
		animacion = "keeper_hold"
		if rapidez > rapidez_para_trotar and _con_pelota_trotando != "":
			animacion = _con_pelota_trotando  # brazos con la pelota + piernas trotando
			velocidad = rapidez / rapidez_del_trote
	elif cuerpo.al_arco and cuerpo.esta_atajando():
		animacion = "keeper_side" if rapidez > rapidez_para_trotar else "keeper_catch"
	elif not cuerpo.en_piso() and absf(cuerpo.velocity.y) > 0.1:
		animacion = "pose_kick"
	elif rapidez > rapidez_para_trotar:
		if cuerpo.esta_corriendo():
			animacion = "sprint"
			velocidad = rapidez / rapidez_de_la_carrera
		elif rapidez > rapidez_para_correr:
			animacion = "run"
			velocidad = rapidez / rapidez_de_la_carrera
		else:
			animacion = "jog"
			velocidad = rapidez / rapidez_del_trote
	elif cuerpo.al_arco:
		animacion = "keeper_idle"
	if _kurt.current_animation != animacion:
		if animacion == _quieto:
			_quieto_ya()
		else:
			_kurt.play(animacion, mezcla)
	_kurt.speed_scale = clampf(velocidad, 0.5, 1.6)


## [mixto-kurt] Inclinación al correr (de player_visual.gd de Kurt): de lado según cuánto dobla a esa rapidez, y hacia
## adelante al acelerar (atrás al frenar). Solo trotando o corriendo y sin una animación entera; si no, vuelve a 0.
func _inclinarse(delta: float) -> void:
	var giro_nodo := get_parent() as Node3D  # "Cuerpo": el que gira hacia donde mira el jugador
	if delta <= 0.0 or giro_nodo == null:
		return
	var rapidez := Vector2(cuerpo.velocity.x, cuerpo.velocity.z).length()
	var giro := wrapf(giro_nodo.rotation.y - _giro_antes, -PI, PI) / delta
	var acelera := (rapidez - _rapidez_antes) / delta
	_giro_antes = giro_nodo.rotation.y
	_rapidez_antes = rapidez
	var meta := Vector2.ZERO
	var corriendo := _kurt.current_animation in ["jog", "run", "sprint"]
	if inclinarse_al_correr and corriendo and Time.get_ticks_msec() >= _accion_hasta_ms and cuerpo.en_piso():
		meta.x = -clampf(acelera * 0.9 + rapidez * 0.55, -inclinacion_max_acelerar, inclinacion_max_acelerar)
		meta.y = clampf(rad_to_deg(giro * rapidez / 9.8) * 0.35, -inclinacion_max_curva, inclinacion_max_curva)
	_inclinacion = _inclinacion.lerp(meta, 1.0 - exp(-rapidez_inclinacion * delta))
	rotation_degrees.x = _inclinacion.x
	rotation_degrees.z = _inclinacion.y
	rotation_degrees.x += _extra_x


## Atropellado por el auto (metas que pone auto.gd: "tumbado_hasta_ms" y "tumbado_hacia", hacia dónde iba el auto):
##   1. cae de costado con la ESTIRADA DEL ARQUERO (keeper_dive_l/_r, hacia donde lo empuja el auto) y queda en el suelo,
##   2. en los últimos "segundos_levantarse" se para con el FINAL DE LA CHILENA (mixamo/chilena desde "levantada_desde").
## Mientras tanto no corre ninguna otra animación. Después cojea: la lesión cuenta desde que se para (auto.gd).
func _acostarse() -> bool:
	var hasta: int = cuerpo.get_meta(&"tumbado_hasta_ms", 0)
	var ahora := Time.get_ticks_msec()
	if ahora >= hasta:
		_fase_atropello = 0
		return false
	var levantarse_en := hasta - int(segundos_levantarse * 1000.0)
	if _fase_atropello == 0 or hasta != _atropello_hasta:  # recién atropellado
		_atropello_hasta = hasta
		_fase_atropello = 1
		var hacia: Vector3 = cuerpo.get_meta(&"tumbado_hacia", Vector3.RIGHT)
		var derecha: Vector3 = cuerpo.mirando.cross(Vector3.UP)
		_kurt.speed_scale = 1.0
		_kurt.play("keeper_dive_r" if hacia.dot(derecha) >= 0.0 else "keeper_dive_l", 0.05)
		_kurt.seek(inicio_caida, true)
	elif _fase_atropello == 1 and ahora >= levantarse_en:
		_fase_atropello = 2
		_kurt.speed_scale = 1.0
		_kurt.play("mixamo/chilena", mezcla_levantada)
		_kurt.seek(levantada_desde, true)
	_accion_hasta_ms = hasta  # que nada lo interrumpa (ni el "hit" de la lesión)
	return true


## Vuelve a respirar desde un punto al azar del ciclo (así los jugadores no respiran juntos).
func _quieto_ya() -> void:
	_kurt.play(_quieto, mezcla)
	_kurt.seek(randf() * _kurt.current_animation_length, true)


## Golpe con botón: la animación de Kurt que corresponde al golpe y a la zona donde estaba la pelota.
func _al_golpear(golpe: String, calidad: float) -> void:
	if golpe == "saque" or golpe == "quemar":
		_hacer("throw")
		return
	if golpe == "chilena":
		return  # la animación ya va desde que empezó (_al_empezar_chilena)
	var nodo := cuerpo.get_node_or_null("Golpes/" + golpe.capitalize())
	var zona: String = nodo.ultima_zona if nodo != null else ""
	match zona:
		"cabeza", "frente":
			_hacer("header")
			return
		"taco":
			_taco()
			return
		"rodilla", "volea", "pecho":
			if golpe != "dominar":
				_hacer("volley")
				return
	if golpe == "dominar":
		if usar_mixamo:
			_accion("mixamo/dominada_der" if _pelota_a_la_derecha() else "mixamo/dominada_izq", inicio_dominada, velocidad_dominada)
		else:
			_hacer("skill")
	elif golpe == "pase":
		_hacer("pass")
	else:
		_hacer("shoot", rapidez_patada if remate_intenso else 1.0)  # remate y el patadón del minijuego
		if remate_intenso:
			_latigazo()


## Empezó la chilena: la de Mixamo de Pudú (sus tiempos están ajustados en golpe_chilena.gd) o la de Kurt.
func _al_empezar_chilena(desde: float, velocidad: float) -> void:
	if usar_mixamo:
		_accion("mixamo/chilena", desde, velocidad)
	else:
		_hacer("bicycle")


## Toques sin botón: el taco tiene animación.
func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if por == cuerpo and golpe == "taco":
		_taco()


## TACO (2026-12-23): la patada hacia atrás armada aquí (animacion_taco), con la pierna del lado de la pelota.
func _taco() -> void:
	if animacion_propia_taco:
		_accion("el25/taco_der" if _pelota_a_la_derecha() else "el25/taco_izq", 0.08, 1.0)
	else:
		_hacer("skill")


## [mixto] Para los minijuegos: una animación de Kurt de una vez ("hit", "celebrate"…).
func gesto(nombre: String, velocidad := 1.0) -> void:
	_hacer(nombre, velocidad)


## [mixto] Para los minijuegos: cambia la animación de "quieto" por otra de Kurt en bucle (ej. "lament", el que
## perdió y espera las patadas). "" = vuelve a la respiración de siempre.
func quieto_con(nombre: String) -> void:
	if _kurt == null:
		return
	if nombre == "":
		_quieto = respiracion(_kurt)
	elif _kurt.has_animation(nombre):
		_kurt.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
		_quieto = nombre
	_quieto_ya()


## Una animación de Kurt de una vez, desde su cuadro de contacto.
func _hacer(nombre: String, velocidad := 1.0) -> void:
	if _kurt == null or not _kurt.has_animation(nombre):
		return
	_accion(nombre, CONTACTO.get(nombre, 0) / 30.0, velocidad)


## Una animación entera (golpe, dominada, chilena), empezando en "desde" segundos.
func _accion(nombre: String, desde: float, velocidad: float) -> void:
	_kurt.speed_scale = 1.0
	_kurt.play(nombre, 0.08, velocidad)
	if desde > 0.0:
		_kurt.seek(desde, true)
	_accion_hasta_ms = Time.get_ticks_msec() + int((_kurt.current_animation_length - desde) / velocidad * 1000.0)


func _conectar_pelota() -> void:
	var pelota: RigidBody3D = cuerpo.pelota()
	if pelota != null:
		pelota.golpeada.connect(_al_tocar_pelota)


## La pelota está a la derecha del jugador (patea con la pierna derecha).
func _pelota_a_la_derecha() -> bool:
	var pelota: RigidBody3D = cuerpo.pelota()
	if pelota == null:
		return true
	return (pelota.global_position - cuerpo.global_position).dot(cuerpo.mirando.cross(Vector3.UP)) >= 0.0


# ---------------------------------------------------------------- quieto: respiración (en vez del "idle" de Kurt)
## El "idle" de Kurt (estirarse en bucle) se cambió por uno de RESPIRACIÓN armado aquí: la pose de quieto
## (primer cuadro del idle de Kurt) con el pecho y los hombros que suben y bajan un poco.
## [mixto] IDLE SUTIL (pedido de Pudú 2026-12-10: ni el bailecito de Kurt ni una estatua): además de respirar,
## cada "respiros_por_vuelta" respiraciones el peso pasa de un pie al otro (cadera de lado, el pecho compensa) y la
## cabeza mira un poco a los lados, a otro ritmo (no se ve repetido). Cada jugador parte en un punto distinto.
## Lo usa también el menú (ui/menu_kurt). Devuelve el nombre de la animación ("el25/respirar").
static func respiracion(animador: AnimationPlayer, periodo := 3.6, amplitud_grados := 1.6, balanceo_grados := 0.8,
		mirar_grados := 4.0, respiros_por_vuelta := 4) -> String:
	if animador.has_animation("el25/respirar"):
		return "el25/respirar"
	var base := animador.get_animation("idle")
	var a := Animation.new()
	a.length = periodo * respiros_por_vuelta
	a.loop_mode = Animation.LOOP_LINEAR
	var pasos := 12 * respiros_por_vuelta  # llaves en toda la vuelta (12 por respiración: suave)
	for t in base.get_track_count():
		var tipo := base.track_get_type(t)
		if tipo not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var ruta := String(base.track_get_path(t))
		var n := a.add_track(tipo)
		a.track_set_path(n, base.track_get_path(t))
		match tipo:
			Animation.TYPE_POSITION_3D:
				a.position_track_insert_key(n, 0.0, base.position_track_interpolate(t, 0.0))
			Animation.TYPE_SCALE_3D:
				a.scale_track_insert_key(n, 0.0, base.scale_track_interpolate(t, 0.0))
			Animation.TYPE_ROTATION_3D:
				var q := base.rotation_track_interpolate(t, 0.0)
				var hueso := ruta.get_slice(":", ruta.get_slice_count(":") - 1)
				var peso: float = RESPIRAN.get(hueso, 0.0)
				var lado: float = BALANCEAN.get(hueso, 0.0)
				var mira: float = MIRAN.get(hueso, 0.0)
				if peso == 0.0 and lado == 0.0 and mira == 0.0:
					a.rotation_track_insert_key(n, 0.0, q)
					continue
				for i in pasos + 1:
					var k := float(i) / pasos  # 0 a 1: una vuelta entera
					var respiro := deg_to_rad(amplitud_grados * peso) * (0.5 - 0.5 * cos(k * respiros_por_vuelta * TAU))  # inhala y exhala
					var peso_pie := deg_to_rad(balanceo_grados * lado) * sin(k * TAU)  # de un pie al otro, una vez por vuelta
					var mirada := deg_to_rad(mirar_grados * mira) * (0.6 * sin(k * 2.0 * TAU) + 0.4 * sin(k * 3.0 * TAU + 1.0))
					var giro := Quaternion(Vector3.RIGHT, -respiro) * Quaternion(Vector3.BACK, peso_pie) * Quaternion(Vector3.UP, mirada)
					a.rotation_track_insert_key(n, k * a.length, q * giro)
	_libreria_el25(animador).add_animation("respirar", a)
	return "el25/respirar"


## [mixto] GESTOS SUTILES de espera (pedido de Pudú 2026-12-11: "más tranquilo, sutiles, bien espaciados"). Kurt no
## trae gestos de espera (su "idle" es un estirón muy notorio), así que se arman aquí sobre la pose de quieto: unos
## pocos huesos giran unos grados, se quedan ahí un rato y vuelven. Parten y terminan en la pose de quieto (entran y
## salen sin salto). Grados por hueso: x = cabecear (adelante/atrás), y = girar (mirar a un lado), z = ladear.
const GESTOS_SUTILES := {
	"mirar_izquierda": [4.0, {"mixamorig_Head": Vector3(0, 22, 0), "mixamorig_Neck": Vector3(0, 10, 0), "mixamorig_Spine2": Vector3(0, 4, 0)}],
	"mirar_derecha": [4.0, {"mixamorig_Head": Vector3(0, -22, 0), "mixamorig_Neck": Vector3(0, -10, 0), "mixamorig_Spine2": Vector3(0, -4, 0)}],
	"mirar_suelo": [3.5, {"mixamorig_Head": Vector3(14, 0, 0), "mixamorig_Neck": Vector3(8, 0, 0)}],
	"ladear_cabeza": [3.5, {"mixamorig_Head": Vector3(0, 6, 10), "mixamorig_Neck": Vector3(0, 0, 4)}],
	"cambiar_peso": [5.0, {"mixamorig_Hips": Vector3(0, 0, 3), "mixamorig_Spine": Vector3(0, 0, -2), "mixamorig_Spine1": Vector3(0, 0, -1)}],
}


## Arma los GESTOS_SUTILES en la librería "el25" ("el25/mirar_izquierda", …). Devuelve sus nombres.
static func gestos_sutiles(animador: AnimationPlayer) -> PackedStringArray:
	var nombres := PackedStringArray()
	var base := animador.get_animation("idle")
	var lib := _libreria_el25(animador)
	for gesto_nombre: String in GESTOS_SUTILES:
		nombres.append("el25/" + gesto_nombre)
		if lib.has_animation(gesto_nombre):
			continue
		var dura: float = GESTOS_SUTILES[gesto_nombre][0]
		var huesos: Dictionary = GESTOS_SUTILES[gesto_nombre][1]
		var a := Animation.new()
		a.length = dura
		for t in base.get_track_count():
			var tipo := base.track_get_type(t)
			if tipo not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			var ruta := String(base.track_get_path(t))
			var n := a.add_track(tipo)
			a.track_set_path(n, base.track_get_path(t))
			match tipo:
				Animation.TYPE_POSITION_3D:
					a.position_track_insert_key(n, 0.0, base.position_track_interpolate(t, 0.0))
				Animation.TYPE_SCALE_3D:
					a.scale_track_insert_key(n, 0.0, base.scale_track_interpolate(t, 0.0))
				Animation.TYPE_ROTATION_3D:
					var q := base.rotation_track_interpolate(t, 0.0)
					var hueso := ruta.get_slice(":", ruta.get_slice_count(":") - 1)
					if not huesos.has(hueso):
						a.rotation_track_insert_key(n, 0.0, q)
						continue
					var grados: Vector3 = huesos[hueso]
					for i in 21:
						var k := float(i) / 20.0
						# sube suave hasta el 35 %, se queda, y vuelve suave desde el 65 %
						var e := smoothstep(0.0, 0.35, k) * (1.0 - smoothstep(0.65, 1.0, k))
						var giro := Quaternion(Vector3.RIGHT, deg_to_rad(grados.x) * e) * Quaternion(Vector3.UP, deg_to_rad(grados.y) * e) \
								* Quaternion(Vector3.BACK, deg_to_rad(grados.z) * e)
						a.rotation_track_insert_key(n, k * dura, q * giro)
		lib.add_animation(gesto_nombre, a)
	return nombres


## TACO: grados por hueso en cada momento [segundo, Vector3 (x = adelante/atrás, y = girar, z = ladear)], sobre la pose de
## quieto. Es para la pierna derecha; la izquierda es el espejo. "_" = hueso del lado que patea, "-" = el otro lado.
const TACO_HUESOS := {
	"_UpLeg": [[0.0, Vector3(25, 0, 0)], [0.1, Vector3(-32, 0, 0)], [0.24, Vector3(-40, 0, 0)], [0.42, Vector3(-10, 0, 0)], [0.6, Vector3.ZERO]],
	"_Leg": [[0.0, Vector3(-15, 0, 0)], [0.1, Vector3(-70, 0, 0)], [0.24, Vector3(-95, 0, 0)], [0.42, Vector3(-40, 0, 0)], [0.6, Vector3.ZERO]],
	"-Leg": [[0.0, Vector3(-8, 0, 0)], [0.1, Vector3(-16, 0, 0)], [0.3, Vector3(-14, 0, 0)], [0.6, Vector3.ZERO]],
	"-UpLeg": [[0.0, Vector3(5, 0, 0)], [0.1, Vector3(10, 0, 0)], [0.3, Vector3(9, 0, 0)], [0.6, Vector3.ZERO]],
	"Spine": [[0.0, Vector3.ZERO], [0.1, Vector3(14, 0, 0)], [0.3, Vector3(16, 0, 0)], [0.6, Vector3.ZERO]],
	"Spine2": [[0.0, Vector3.ZERO], [0.1, Vector3(8, -14, 0)], [0.3, Vector3(8, -16, 0)], [0.6, Vector3.ZERO]],
	"Head": [[0.0, Vector3.ZERO], [0.1, Vector3(4, -34, 0)], [0.32, Vector3(4, -38, 0)], [0.6, Vector3.ZERO]],
	"_Arm": [[0.0, Vector3.ZERO], [0.1, Vector3(-30, 0, 0)], [0.3, Vector3(-32, 0, 0)], [0.6, Vector3.ZERO]],
	"-Arm": [[0.0, Vector3.ZERO], [0.1, Vector3(-38, 0, 0)], [0.3, Vector3(-40, 0, 0)], [0.6, Vector3.ZERO]],
}


## Arma "el25/taco_der" y "el25/taco_izq" con la tabla TACO_HUESOS.
static func animacion_taco(animador: AnimationPlayer) -> void:
	var base := animador.get_animation("idle")
	var lib := _libreria_el25(animador)
	for lado: String in ["Right", "Left"]:
		var nombre := "taco_der" if lado == "Right" else "taco_izq"
		if lib.has_animation(nombre):
			continue
		var otro := "Left" if lado == "Right" else "Right"
		var espejo := 1.0 if lado == "Right" else -1.0
		var a := Animation.new()
		a.length = 0.6
		for t in base.get_track_count():
			var tipo := base.track_get_type(t)
			if tipo not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				continue
			var ruta := String(base.track_get_path(t))
			var n := a.add_track(tipo)
			a.track_set_path(n, base.track_get_path(t))
			if tipo == Animation.TYPE_POSITION_3D:
				a.position_track_insert_key(n, 0.0, base.position_track_interpolate(t, 0.0))
				continue
			if tipo == Animation.TYPE_SCALE_3D:
				a.scale_track_insert_key(n, 0.0, base.scale_track_interpolate(t, 0.0))
				continue
			var q := base.rotation_track_interpolate(t, 0.0)
			var hueso := ruta.get_slice(":", ruta.get_slice_count(":") - 1).trim_prefix("mixamorig_")
			var clave := hueso.replace(lado, "_").replace(otro, "-")
			if not TACO_HUESOS.has(clave):
				a.rotation_track_insert_key(n, 0.0, q)
				continue
			for llave: Array in TACO_HUESOS[clave]:
				var g: Vector3 = llave[1]
				var giro := Quaternion(Vector3.UP, deg_to_rad(g.y * espejo)) * Quaternion(Vector3.RIGHT, deg_to_rad(g.x)) \
						* Quaternion(Vector3.BACK, deg_to_rad(g.z * espejo))
				a.rotation_track_insert_key(n, llave[0], q * giro)
		lib.add_animation(nombre, a)


## La librería "el25" del animador (las animaciones armadas aquí); la crea si no está.
static func _libreria_el25(animador: AnimationPlayer) -> AnimationLibrary:
	if animador.has_animation_library("el25"):
		return animador.get_animation_library("el25")
	var lib := AnimationLibrary.new()
	animador.add_animation_library("el25", lib)
	return lib


# ---------------------------------------------------------------- arquero que se mueve con la pelota en las manos
## [mixto] Kurt no tiene "caminar con la pelota en las manos": se arma aquí mezclando dos suyas, por huesos.
## Piernas y cadera = el trote ("jog"); brazos, pecho y cabeza (los huesos de ARRIBA) = "keeper_hold" (la pelota en
## las manos). Devuelve "el25/arquero_trota_con_pelota", o "" si al personaje le falta alguna de las dos.
static func arquero_trotando_con_pelota(animador: AnimationPlayer, pose_brazos := 0.0) -> String:
	if animador.has_animation("el25/arquero_trota_con_pelota"):
		return "el25/arquero_trota_con_pelota"
	if not animador.has_animation("jog") or not animador.has_animation("keeper_hold"):
		return ""
	var brazos := animador.get_animation("keeper_hold")
	var a := animador.get_animation("jog").duplicate(true) as Animation
	a.loop_mode = Animation.LOOP_LINEAR
	for t in a.get_track_count():
		var tipo := a.track_get_type(t)
		var hueso := String(a.track_get_path(t)).get_slice(":", 1)  # "Skeleton3D:mixamorig_LeftArm" → el hueso
		var b := brazos.find_track(a.track_get_path(t), tipo)
		if b < 0 or not ARRIBA.any(func(parte: String) -> bool: return parte in hueso):
			continue
		if tipo not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		while a.track_get_key_count(t) > 0:
			a.track_remove_key(t, 0)
		# La pose de "keeper_hold" en el segundo "pose_brazos", fija: keeper_hold dura más que un paso del trote y
		# repetir solo un pedazo hacía saltar los brazos en cada vuelta. El trote (cadera) ya mece el cuerpo.
		var pose := minf(pose_brazos, brazos.length)
		match tipo:
			Animation.TYPE_POSITION_3D:
				a.position_track_insert_key(t, 0.0, brazos.position_track_interpolate(b, pose))
			Animation.TYPE_ROTATION_3D:
				a.rotation_track_insert_key(t, 0.0, brazos.rotation_track_interpolate(b, pose))
			Animation.TYPE_SCALE_3D:
				a.scale_track_insert_key(t, 0.0, brazos.scale_track_interpolate(b, pose))
	_libreria_el25(animador).add_animation("arquero_trota_con_pelota", a)
	return "el25/arquero_trota_con_pelota"


## [2026-12-14] REMATE INTENSO, mientras se carga: pierna atrás (preparación del "shoot") y echado hacia atrás según
## la carga. Devuelve true si está en esa pose (entonces no se elige otra animación este cuadro).
func _preparar_remate(delta: float) -> bool:
	if not remate_intenso or _carga_remate <= 0.0 or cuerpo == null or Time.get_ticks_msec() < _accion_hasta_ms:
		if _carga_remate <= 0.0 and _extra_x > 0.0:
			_extra_x = move_toward(_extra_x, 0.0, delta * 60.0)  # soltó sin patear: se endereza
		return false
	if _kurt.current_animation != "shoot":
		_kurt.play("shoot", 0.12)
	_kurt.speed_scale = 1.0  # (con 0 la mezcla no avanza); se vuelve a poner el cuadro cada vez: queda quieto ahí
	_kurt.seek(lerpf(cuadro_preparacion - 3, cuadro_preparacion, _carga_remate) / 30.0, true)
	_extra_x = echarse_atras * _carga_remate
	return true


## Latigazo al patear: del echado hacia atrás a tirarse hacia adelante con todo, y vuelve.
func _latigazo() -> void:
	var desde := _extra_x
	var t := create_tween()
	t.tween_method(func(v: float): _extra_x = v, desde, -latigazo, 0.12).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v: float): _extra_x = v, -latigazo, 0.0, 0.45).set_trans(Tween.TRANS_SINE)
