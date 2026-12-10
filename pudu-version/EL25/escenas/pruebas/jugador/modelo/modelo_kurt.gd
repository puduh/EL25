# modelo_kurt.gd — (rama mixto) El jugador con los PERSONAJES y ANIMACIONES de Kurt: solo se ve, no choca con nada.
# LARGO (~200 líneas): se acepta porque es solo visual. En la versión base: separar la elección del personaje de las animaciones.
# Va en el mismo nodo Modelo que modelo_persona.gd (lo extiende, así que tiene las mismas casillas de apariencia y el
# menú puede "vestirlo" igual), pero en vez del muñeco Quaternius carga uno de los 6 de Kurt (Nico, Tomi, Benja, Coke,
# Feña, Pato: kurt/assets/characters/players/) con sus animaciones de captura de movimiento:
#   · moverse: quieto (RESPIRACIÓN armada aquí, cada uno a su ritmo; el idle de Kurt se estiraba), trote, carrera y sprint (según la rapidez y si está corriendo) · en el aire: pose de patear.
#   · golpes (señal golpeo de jugador.gd): pase, tiro, volea, cabezazo, taco (skill), saque y quemar (lanzar).
#   · arquero: esperando, con la pelota en las manos, atajando y TIRARSE a un lado (cuando empieza la estirada).
#   · lesión (chilena fallida): golpe. La dominada con el pie y la chilena no las tiene Kurt: se usan las de Mixamo de
#     Pudú pasadas al esqueleto de Kurt (mixamo/animaciones_mixamo_kurt.res, con mixamo/convertir_mixamo_kurt.gd).
# Cada golpe empieza en el cuadro de contacto que usaba Kurt (el golpe ya pasó cuando avisa jugador.gd).
# Qué personaje: "personaje_kurt" (Inspector). "auto" = uno distinto para cada jugador de la partida (por orden).
# Apagando "usar_personajes_kurt" vuelve al muñeco de Pudú (modelo_persona.gd), con su custom completa.
# Depende de: jugador.gd (señal golpeo, estados del arquero), Golpes/Chilena (señal empezo), la pelota (señal golpeada),
#   kurt/ (modelos de Kurt) y StreetLook (materiales de piel y pelo de Kurt). No emite señales.
extends "res://escenas/pruebas/jugador/modelo/modelo_persona.gd"

const KURT := "res://kurt/assets/characters/players/"
const PERSONAJES_KURT := ["nico", "tomi", "benja", "coke", "fena", "pato"]
const MIXAMO_KURT := preload("res://escenas/pruebas/jugador/modelo/mixamo/animaciones_mixamo_kurt.res")
const STREET_LOOK := preload("res://kurt/scripts/visual/street_look.gd")
const KIT_TENIDO := preload("res://kurt/assets/shaders/kit_tenido.gdshader")
const PELO_TENIDO := preload("res://kurt/assets/shaders/pelo_tenido.gdshader")
## [mixto-kurt] Colores con que vienen las texturas de cada personaje (sRGB, medidos de sus texturas):
## polera, short, piel y el brillo promedio del pelo. Sirven para cambiarles el color sin perder sombras ni detalles.
const ORIGINALES := {
	"nico": [Color(0.708, 0.075, 0.084), Color(0.029, 0.029, 0.034), Color(0.696, 0.474, 0.321), 0.086],
	"tomi": [Color(0.084, 0.141, 0.342), Color(0.885, 0.885, 0.865), Color(0.784, 0.526, 0.358), 0.033],
	"benja": [Color(0.06, 0.06, 0.069), Color(0.222, 0.231, 0.25), Color(0.402, 0.238, 0.16), 0.007],
	"coke": [Color(0.873, 0.863, 0.824), Color(0.15, 0.255, 0.521), Color(0.926, 0.677, 0.522), 0.061],
	"fena": [Color(0.902, 0.797, 0.15), Color(0.082, 0.325, 0.625), Color(0.413, 0.223, 0.15), 0.07],
	"pato": [Color(0.893, 0.421, 0.104), Color(0.069, 0.069, 0.078), Color(0.803, 0.597, 0.454), 0.062],
}
## Animaciones de Kurt que se repiten solas.
## Huesos que se mueven al respirar y cuánto (1 = la amplitud entera).
const RESPIRAN := {"mixamorig_Spine1": 0.6, "mixamorig_Spine2": 1.0, "mixamorig_Neck": -0.6, "mixamorig_LeftShoulder": 0.5, "mixamorig_RightShoulder": 0.5}
const EN_BUCLE := ["idle", "jog", "run", "sprint", "keeper_idle", "keeper_hold"]
## Cuadro (a 30 por segundo) en que cada animación de Kurt toca la pelota: se empieza ahí.
const CONTACTO := {"shoot": 8, "volley": 7, "skill": 4, "pass": 5, "header": 4, "throw": 6, "keeper_dive_l": 2,
		"keeper_dive_r": 2, "hit": 1, "keeper_catch": 2}

@export_group("Personajes de Kurt")
## Apagado = el muñeco de Pudú (Quaternius) con toda su apariencia.
@export var usar_personajes_kurt: bool = true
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
@export_group("Colores sobre el personaje de Kurt")
## [mixto-kurt] Los pone "Crea tu jugador" (GameManager.vestir). Alfa 0 = como viene el personaje.
@export var kurt_polera: Color = Color(0, 0, 0, 0)
@export var kurt_short: Color = Color(0, 0, 0, 0)
@export var kurt_pelo: Color = Color(0, 0, 0, 0)
@export var kurt_piel: Color = Color(0, 0, 0, 0)

var _kurt: AnimationPlayer
## [mixto-kurt] El personaje de Kurt que quedó puesto ("nico", "tomi"...). Lo lee la presentación previa al partido.
var personaje_puesto := ""
var _estirada_antes: bool = false
var _lesion_antes: bool = false
var _quieto := "idle"  # la animación de estar quieto (la respiración)
var _ritmo := 1.0
var _fase_atropello := 0  # 0 = nada · 1 = cayendo / en el suelo · 2 = levantándose
var _atropello_hasta := 0


func _ready() -> void:
	if not usar_personajes_kurt:
		super._ready()
		return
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
	_tenir_despues(modelo)
	_kurt = modelo.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_animador = _kurt  # para lo que use modelo_persona (_accion)
	for nombre in EN_BUCLE:
		if _kurt.has_animation(nombre):
			_kurt.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	_kurt.add_animation_library("mixamo", MIXAMO_KURT)
	_quieto = respiracion(_kurt)
	_ritmo = randf_range(0.85, 1.15)  # cada jugador respira a su ritmo (no van sincronizados)
	_quieto_ya()
	if cuerpo != null:
		cuerpo.golpeo.connect(_al_golpear)
		var chilena := cuerpo.get_node_or_null("Golpes/Chilena")
		if chilena != null:
			chilena.empezo.connect(_al_empezar_chilena)
		_conectar_pelota.call_deferred()


## Los colores se ponen un par de cuadros después de armar el modelo: compilar los shaders de color justo en el
## mismo cuadro que los del personaje recién cargado dejaba a Godot trabado (visto al probar con Vulkan por software).
func _tenir_despues(modelo: Node) -> void:
	if kurt_polera.a == 0.0 and kurt_short.a == 0.0 and kurt_pelo.a == 0.0 and kurt_piel.a == 0.0:
		return
	for _i in 2:
		await get_tree().process_frame
	if is_instance_valid(modelo):
		_tenir(modelo)


## [mixto-kurt] Le cambia el color a la polera, el short, el pelo y la piel (solo lo elegido en "Crea tu jugador").
func _tenir(modelo: Node) -> void:
	var original: Array = ORIGINALES.get(personaje_puesto, [])
	if original.is_empty() or (kurt_polera.a == 0.0 and kurt_short.a == 0.0 and kurt_pelo.a == 0.0 and kurt_piel.a == 0.0):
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
	if not usar_personajes_kurt:
		super._process(delta)
		return
	if cuerpo == null or _kurt == null:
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
	elif cuerpo.al_arco and cuerpo.esta_atajando():
		animacion = "keeper_side" if rapidez > rapidez_para_trotar else "keeper_catch"
	elif not cuerpo.is_on_floor() and absf(cuerpo.velocity.y) > 0.1:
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
	if not usar_personajes_kurt:
		super._al_golpear(golpe, calidad)
		return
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
			_hacer("skill")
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
		_hacer("shoot")  # remate y el patadón del minijuego


## Empezó la chilena: la de Mixamo de Pudú (sus tiempos están ajustados en golpe_chilena.gd) o la de Kurt.
func _al_empezar_chilena(desde: float, velocidad: float) -> void:
	if not usar_personajes_kurt:
		super._al_empezar_chilena(desde, velocidad)
	elif usar_mixamo:
		_accion("mixamo/chilena", desde, velocidad)
	else:
		_hacer("bicycle")


## Toques sin botón: el taco tiene animación.
func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if not usar_personajes_kurt:
		super._al_tocar_pelota(por, golpe)
	elif por == cuerpo and golpe == "taco":
		_hacer("skill")


## Una animación de Kurt de una vez, desde su cuadro de contacto.
func _hacer(nombre: String) -> void:
	if _kurt == null or not _kurt.has_animation(nombre):
		return
	_accion(nombre, CONTACTO.get(nombre, 0) / 30.0, 1.0)


# ---------------------------------------------------------------- quieto: respiración (en vez del "idle" de Kurt)
## El "idle" de Kurt (estirarse en bucle) se cambió por uno de RESPIRACIÓN armado aquí: la pose de quieto
## (primer cuadro del idle de Kurt) con el pecho y los hombros que suben y bajan un poco.
## Lo usa también el menú (ui/menu_kurt). Devuelve el nombre de la animación ("el25/respirar").
static func respiracion(animador: AnimationPlayer, periodo := 3.6, amplitud_grados := 1.6) -> String:
	if animador.has_animation("el25/respirar"):
		return "el25/respirar"
	var base := animador.get_animation("idle")
	var a := Animation.new()
	a.length = periodo
	a.loop_mode = Animation.LOOP_LINEAR
	var pasos := 8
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
				var peso := 0.0
				for hueso in RESPIRAN:
					if ruta.ends_with(":" + hueso):
						peso = RESPIRAN[hueso]
				if peso == 0.0:
					a.rotation_track_insert_key(n, 0.0, q)
					continue
				for i in pasos + 1:
					var k := float(i) / pasos
					var giro := deg_to_rad(amplitud_grados * peso) * (0.5 - 0.5 * cos(k * TAU))  # inhala y exhala
					a.rotation_track_insert_key(n, k * periodo, q * Quaternion(Vector3.RIGHT, -giro))
	var lib := AnimationLibrary.new()
	lib.add_animation("respirar", a)
	animador.add_animation_library("el25", lib)
	return "el25/respirar"
