# auto.gd — (rama mixto) EL AUTO de la cancha "Calle": cada cierto rato cruza un auto por la calle del pasaje.
# Receta de Kurt (kurt-version scripts/gameplay/traffic.gd), rehecha para el juego de Pudú:
#   1) AVISO: suena la bocina y en su pista laten unas FLECHAS en el piso hacia donde va (2026-12-23: más sutil; antes franjas
#      y un "¡AUTOOO!" gigante: casilla aviso_sutil apagada). El auto viene de lejos
#      (se ve venir): quedan ~"segundos_aviso" para salirse.
#   2) PASA: el auto cruza a "rapidez". Tiene CHOQUE DE VERDAD (AnimatableBody3D, capa mundo): la pelota rebota en él.
#      Los jugadores no lo chocan con física (los arrastraría a través de los muros): al que sigue en la calle LO ATROPELLA: el impacto lo LANZA AL COSTADO (fuera de la calle, sin arrastrarlo), cae con la estirada del arquero y queda en el suelo (tirar_al_suelo + metas "tumbado_*", que lee modelo_kurt.gd), se para y recién ahí queda LESIONADO
#      (lesionar: cojea, con la cruz roja de indicador_lesion), lo mismo que la chilena fallida.
# La IA se sale sola (control_ia.gd le pregunta a salida_para()); a veces alguno "no escucha" (probabilidad_despistado).
# Se arma solo, por código, con los 4 autos de Kurt (kurt/assets/environments/calle/autos.glb).
# Dónde va: la calle es el eje Z LOCAL de este nodo (x = 0 es el centro de la calle). cancha_kurt.gd lo pone en la Calle.
# LARGO (~200 líneas): auto + aviso + atropello juntos en el prototipo. En la versión base: aviso (franjas y texto) aparte.
# [mixto-kurt] DOS SENTIDOS: cancha_kurt.gd pone dos de estos nodos en el centro de la calle, uno girado 180°; cada uno
#   anda por su pista (carril_x, a la derecha como en Chile) con su propio reloj, así que a veces se cruzan, y con
#   probabilidad_dos_a_la_vez el otro sale casi al mismo tiempo. La IA le pregunta a UNO (el primero del grupo) y
#   salida_para / cruzaria_la_calle responden por TODOS los autos del grupo.
# Grupo "auto". Depende de: jugadores en el grupo "jugadores" con tirar_al_suelo() y lesionar() (jugador.gd). No emite señales.
extends Node3D

const AUTOS := "res://kurt/assets/environments/calle/autos.glb"
const TIPOS := ["Car_Sedan", "Car_Hatch", "Car_Colectivo", "Car_Furgon"]
const PINTURAS := [Color(0.62, 0.05, 0.05), Color(0.85, 0.85, 0.82), Color(0.12, 0.2, 0.45), Color(0.45, 0.47, 0.5),
		Color(0.08, 0.08, 0.09), Color(0.2, 0.36, 0.25), Color(0.55, 0.45, 0.3), Color(0.25, 0.55, 0.7)]
## [mixto-kurt] El modelo trae todas las piezas en gris: cada material (por nombre) toma su color. "Car_Paint" no va aquí:
## es la pintura al azar de cada pasada (PINTURAS). Car_Paint_Black + Car_Paint_Yellow = el colectivo (negro con techo amarillo).
const COLORES_PIEZAS := {"Car_Black": Color(0.05, 0.05, 0.055), "Car_Glass": Color(0.1, 0.13, 0.17), "Car_Light_F": Color(1, 0.95, 0.8),
		"Car_Light_R": Color(0.75, 0.05, 0.05), "Car_Paint_Black": Color(0.06, 0.06, 0.07), "Car_Paint_Yellow": Color(0.95, 0.75, 0.05),
		"Car_Plate": Color(0.92, 0.92, 0.88), "Car_Rim": Color(0.62, 0.63, 0.65), "Car_Signs": Color(0.95, 0.75, 0.05), "Car_Tire": Color(0.03, 0.03, 0.03)}

@export_group("Cuándo pasa")
## Segundos hasta el primer auto (al azar entre x e y) y entre un auto y el siguiente.
@export var primer_auto: Vector2 = Vector2(12.0, 20.0)
@export var entre_autos: Vector2 = Vector2(18.0, 32.0)

@export_group("Cómo pasa")
## Rapidez del auto (m/s; 11 = unos 40 km/h).
@export var rapidez: float = 11.0
## Dónde aparece y dónde desaparece (z local, a lo largo de la calle). Más lejos = más tiempo de aviso.
@export var aparece_en: float = -47.0
@export var desaparece_en: float = 62.0
## Tramo de la calle que cruza la cancha (z local): ahí van las franjas y ahí atropella.
@export var tramo_cancha: Vector2 = Vector2(-7.6, 7.35)
## [mixto-kurt] Pista del auto: cuánto se corre del centro de la calle (m, x local; negativo = a su derecha).
## 0 = por el medio (como antes, con un solo auto).
@export var carril_x: float = 0.0
## [mixto-kurt] Probabilidad de que, al salir este auto, el de la otra pista salga también (0 a 1,5 s después).
@export_range(0.0, 1.0) var probabilidad_dos_a_la_vez: float = 0.25

## Aviso sutil: flechas tenues en el piso que corren en el sentido del auto. Apagado = franjas y "¡AUTOOO!" como antes.
@export var aviso_sutil: bool = true
@export_range(0.0, 1.0) var fuerza_flechas: float = 0.6

@export_group("Atropello")
## Mitad del ancho donde el auto te alcanza (m desde el centro de la calle) y dónde la IA ya está a salvo.
@export var alcance: float = 1.2
@export var a_salvo: float = 2.2
## Segundos que queda en el suelo (acostado, se ve caer), y la lesión (SIEMPRE, contada desde que se para; ritmo 0,6 = camina al 60 %).
@export var segundos_en_el_suelo: float = 2.4
@export var segundos_lesion: float = 10.0
@export_range(0.1, 1.0) var ritmo_lesionado: float = 0.6
## Impacto: cuánto lo lanza fuera del auto (m más allá de su costado) y en cuántos segundos.
@export var salida_impacto: float = 0.6
@export var segundos_impacto: float = 0.35
## Probabilidad de que un jugador de la IA no escuche el aviso (se sale tarde).
@export_range(0.0, 1.0) var probabilidad_despistado: float = 0.1

var _escena: PackedScene
var _autos := {}
var _auto: Node3D
var _cuerpo: AnimatableBody3D
var _choque: CollisionShape3D
var _pintura: StandardMaterial3D
var _piezas := {}  # nombre del material → su StandardMaterial3D (COLORES_PIEZAS)
var _franjas: MeshInstance3D
var _aviso: Label3D
var _bocina: AudioStreamPlayer3D
var _pasa: AudioStreamPlayer3D
var _falta := 0.0
var _z := 0.0
var _medio_largo := 2.2
var _viene := false
var _atropellados := {}
var _despistados := {}
var _de_pareja := false  # [mixto-kurt] lo hizo salir el otro auto: no vuelve a llamar a su pareja
var _tipo := 0  # [mixto-kurt] TIPOS y PINTURAS del auto que viene (para la foto online)
var _pintura_n := 0
var _copia := false  # [mixto-kurt] online, invitado: no decide nada, dibuja lo que manda el anfitrión (red_dibujar)
## Para las pruebas: cuántos autos pasaron y a cuántos atropelló.
var pasadas := 0
var atropellos := 0


func _ready() -> void:
	add_to_group("auto")
	add_to_group("red_extra")  # [mixto-kurt] online: va en la foto del anfitrión (red_partida.gd)
	_escena = load(AUTOS)
	_armar_autos()
	_armar_aviso()
	_falta = randf_range(primer_auto.x, primer_auto.y)


## Hacia dónde salirse de la calle (dirección en el mundo, con rapidez 1) o ZERO si no hay peligro. Lo usa la IA.
## [mixto-kurt] Responde por todos los autos: si lo amenaza uno, se aleja de su pista; si lo amenazan los dos a la
## vez, corre hacia la orilla de la calle más cercana (así no queda yendo y viniendo entre las dos pistas).
func salida_para(jugador: Node3D) -> Vector3:
	if not is_inside_tree():  # [mixto-kurt] cancha que se está cambiando en el menú: ya no está en la escena
		return Vector3.ZERO
	var amenazas: Array = []
	for a in get_tree().get_nodes_in_group("auto"):
		if a.has_method("_salida_propia") and a._salida_propia(jugador) != Vector3.ZERO:
			amenazas.append(a)
	if amenazas.is_empty():
		return Vector3.ZERO
	if amenazas.size() == 1:
		return amenazas[0]._salida_propia(jugador)
	var a0: Node3D = amenazas[0]
	var x := a0.to_local(jugador.global_position).x  # respecto del centro de la calle
	var salida := a0.global_basis.x * (signf(x) if absf(x) > 0.05 else 1.0)
	salida.y = 0.0
	return salida.normalized()


func _salida_propia(jugador: Node3D) -> Vector3:
	if not _peligro_para(jugador):
		return Vector3.ZERO
	var lugar := to_local(jugador.global_position)
	var desde_pista := lugar.x - carril_x
	if absf(desde_pista) >= a_salvo:
		return Vector3.ZERO
	var lado := signf(desde_pista) if absf(desde_pista) > 0.05 else 1.0
	var salida := global_basis.x * lado
	salida.y = 0.0
	return salida.normalized()


## ¿Ir desde donde está el jugador hasta "destino" lo metería en la calle mientras viene el auto? Lo usa la IA para
## quedarse QUIETA en la orilla (con su animación de quieto) en vez de caminar contra el aviso sin avanzar.
## Si ya está en la calle responde false: de eso se encarga salida_para (salirse corriendo).
func cruzaria_la_calle(jugador: Node3D, destino: Vector3) -> bool:
	if not is_inside_tree():  # [mixto-kurt] igual que en salida_para
		return false
	for a in get_tree().get_nodes_in_group("auto"):  # [mixto-kurt] cualquiera de los dos autos
		if a.has_method("_cruzaria_propia") and a._cruzaria_propia(jugador, destino):
			return true
	return false


func _cruzaria_propia(jugador: Node3D, destino: Vector3) -> bool:
	if not _peligro_para(jugador):
		return false
	var desde := to_local(jugador.global_position).x - carril_x
	var hasta := to_local(destino).x - carril_x
	if absf(desde) < a_salvo:
		return false
	return absf(hasta) < a_salvo or signf(hasta) != signf(desde)


## Viene un auto, el jugador lo escuchó (no está despistado) y el auto todavía no pasa por donde está él.
func _peligro_para(jugador: Node3D) -> bool:
	if not _viene or _despistados.get(jugador, 0) > Time.get_ticks_msec():
		return false
	var lugar := to_local(jugador.global_position)
	return not (lugar.z < _z - _medio_largo - 0.6 or _z - _medio_largo > tramo_cancha.y + 0.5)


## Que pase un auto ya (pruebas).
func pasar_ahora() -> void:
	_falta = 0.0


## [mixto-kurt] Lo llama el auto de la otra pista: salir dentro de "segundos" (si no viene ya uno).
func pasar_pronto(segundos: float) -> void:
	if not _viene:
		_falta = segundos
		_de_pareja = true


func _physics_process(delta: float) -> void:
	if _copia:
		return  # online, invitado: lo mueve red_dibujar()
	if not _viene:
		_falta -= delta
		if _falta <= 0.0:
			_empezar()
		return
	_z += rapidez * delta
	_cuerpo.position = Vector3(carril_x, 0.0, _z)
	_atropellar()
	var franjas := _z - _medio_largo < tramo_cancha.y
	_franjas.visible = franjas
	_aviso.visible = franjas and not aviso_sutil and not _otro_avisa()
	_latir_flechas()
	if _z - _medio_largo > desaparece_en:
		_terminar()


func _empezar() -> void:
	var tipo: String = TIPOS.pick_random()
	if _autos.get(tipo) == null:
		_falta = 5.0
		return
	_mostrar(tipo, randi() % PINTURAS.size())
	_z = aparece_en
	_cuerpo.position = Vector3(carril_x, 0.0, _z)
	# [mixto-kurt] a veces sale también el de la otra pista (dos a la vez)
	if not _de_pareja and randf() < probabilidad_dos_a_la_vez:
		for a in get_tree().get_nodes_in_group("auto"):
			if a != self and a.has_method("pasar_pronto"):
				a.pasar_pronto(randf_range(0.0, 1.5))
	_de_pareja = false
	_atropellados.clear()
	# Los jugadores no chocan "físicamente" con el auto (los arrastraría a través de los muros): los atropella
	# _atropellar(). La pelota sí choca de verdad.
	for j in get_tree().get_nodes_in_group("jugadores"):
		if j is PhysicsBody3D:
			_cuerpo.add_collision_exception_with(j)
	_despistados.clear()
	for j in get_tree().get_nodes_in_group("jugadores"):
		var ia := j.get_node_or_null("IA")
		if ia != null and ia.get("activa") and randf() < probabilidad_despistado:
			_despistados[j] = Time.get_ticks_msec() + int(randf_range(2.8, 4.2) * 1000.0)
	_viene = true
	_bocina.play()
	_pasa.play()


## [mixto-kurt] Pone a la vista el auto de ese tipo y color (lo usan el anfitrión y la copia del invitado).
func _mostrar(tipo: String, pintura: int) -> void:
	_auto = _autos.get(tipo)
	_tipo = TIPOS.find(tipo)
	_pintura_n = pintura
	_pintura.albedo_color = PINTURAS[pintura]
	_auto.visible = true
	_medio_largo = 2.5 if tipo == "Car_Furgon" else (1.95 if tipo == "Car_Hatch" else 2.25)
	(_choque.shape as BoxShape3D).size = Vector3(1.9, 1.6, _medio_largo * 2.0)
	_choque.position = Vector3(0.0, 0.8, 0.0)


## [mixto-kurt] Si vienen los dos autos, un solo "¡AUTOOO!" (el que lo mostró primero): si no, se montan.
func _otro_avisa() -> bool:
	for a in get_tree().get_nodes_in_group("auto"):
		if a != self and a._aviso != null and a._aviso.visible:
			return true
	return false


# ---------------------------------------------------------------- [mixto-kurt] online (red_partida.gd)
## Anfitrión: el estado del auto para la foto: [viene, tipo, color, z].
func red_foto() -> Array:
	return [1.0 if _viene else 0.0, _tipo, _pintura_n, _z]


## Invitado: deja de sacar autos y de atropellar solo; desde ahora lo mueve el anfitrión.
func red_copiar() -> void:
	_copia = true
	if _viene:
		_terminar()


## Invitado: dibuja el auto entre dos fotos (a y b, t de 0 a 1).
func red_dibujar(a: PackedFloat32Array, b: PackedFloat32Array, t: float) -> void:
	var viene := b[0] > 0.5
	if viene and not _viene:
		_mostrar(TIPOS[clampi(int(b[1]), 0, TIPOS.size() - 1)], clampi(int(b[2]), 0, PINTURAS.size() - 1))
		_viene = true
		_bocina.play()
		_pasa.play()
	elif not viene and _viene:
		_terminar()
		return
	if not viene:
		return
	_z = lerpf(a[3], b[3], t) if a[0] > 0.5 else b[3]
	_cuerpo.position = Vector3(carril_x, 0.0, _z)
	var franjas := _z - _medio_largo < tramo_cancha.y
	_franjas.visible = franjas
	_aviso.visible = franjas and not aviso_sutil and not _otro_avisa()
	_latir_flechas()


## Las flechas corren hacia donde va el auto y se prenden y apagan despacio.
func _latir_flechas() -> void:
	if not aviso_sutil or not _franjas.visible:
		return
	var m := (_franjas.mesh as PlaneMesh).material as StandardMaterial3D
	var t := Time.get_ticks_msec() / 1000.0
	m.uv1_offset.y = -fposmod(t * 1.2, 1.0)
	m.albedo_color.a = fuerza_flechas * (0.65 + 0.35 * sin(t * 6.0))


func _terminar() -> void:
	_viene = false
	pasadas += 1
	_auto.visible = false
	_franjas.visible = false
	_aviso.visible = false
	_cuerpo.position = Vector3(0.0, -6.0, 0.0)
	_falta = randf_range(entre_autos.x, entre_autos.y)


## Al que está en la calle, a la altura del auto y con los pies en el piso, lo atropella (una vez por auto).
func _atropellar() -> void:
	for j in get_tree().get_nodes_in_group("jugadores"):
		if _atropellados.has(j) or not j.has_method("tirar_al_suelo"):
			continue
		var lugar := to_local(j.global_position)
		lugar.x -= carril_x  # [mixto-kurt] medido desde su pista
		if absf(lugar.x) < alcance and absf(lugar.z - _z) < _medio_largo + 0.3 and lugar.y < 2.0:
			_atropellados[j] = true
			atropellos += 1
			j.velocity = Vector3.ZERO
			var lado := signf(lugar.x) if absf(lugar.x) > 0.05 else 1.0
			var costado := (global_basis.x * lado).normalized()
			j.tirar_al_suelo(segundos_en_el_suelo)
			j.set_meta(&"tumbado_hacia", costado)  # cae de costado, hacia afuera de la calle
			_empujar(j, costado * maxf(alcance + salida_impacto - absf(lugar.x), 0.0))
			j.set_meta(&"tumbado_hasta_ms", Time.get_ticks_msec() + int(segundos_en_el_suelo * 1000.0))  # modelo_kurt: cae y se para
			# la lesión cuenta DESDE QUE SE PARA: suelo + segundos_lesion
			j.lesionar(segundos_en_el_suelo + segundos_lesion, ritmo_lesionado)


# ---------------------------------------------------------------- se arma (por código)
## Los 4 autos de Kurt, una vez, colgando del mismo cuerpo con choque (se muestra el que pasa).
func _armar_autos() -> void:
	_cuerpo = AnimatableBody3D.new()
	_cuerpo.name = "Auto"
	_cuerpo.collision_layer = 1  # mundo: la pelota choca con él
	_cuerpo.collision_mask = 0
	_cuerpo.position = Vector3(0.0, -6.0, 0.0)
	add_child(_cuerpo)
	_choque = CollisionShape3D.new()
	_choque.shape = BoxShape3D.new()
	_cuerpo.add_child(_choque)
	_pintura = StandardMaterial3D.new()
	_pintura.metallic = 0.35
	_pintura.roughness = 0.32
	_pintura.clearcoat_enabled = true  # [mixto-kurt] barniz: la pintura refleja el cielo como un auto de verdad
	_pintura.clearcoat = 0.8
	_pintura.clearcoat_roughness = 0.12
	var todos := _escena.instantiate()
	for tipo in TIPOS:
		var auto := todos.get_node_or_null(tipo) as Node3D
		if auto == null:
			continue
		for hijo in auto.find_children("*", "", true, false):
			hijo.owner = auto  # sin esto Godot avisa "owner 'autos' inconsistent" al moverlo
		auto.owner = null
		todos.remove_child(auto)
		_cuerpo.add_child(auto)
		auto.position = Vector3.ZERO
		auto.visible = false
		for n in auto.find_children("*", "MeshInstance3D", true, false):
			var malla := n as MeshInstance3D
			for i in malla.mesh.get_surface_count():
				var m := malla.mesh.surface_get_material(i)
				if m != null and m.resource_name == "Car_Paint":
					malla.set_surface_override_material(i, _pintura)
				elif m != null and COLORES_PIEZAS.has(m.resource_name):
					malla.set_surface_override_material(i, _pieza(m.resource_name))
		_autos[tipo] = auto
	todos.queue_free()
	_bocina = _sonido("res://kurt/assets/audio/bocina.wav")
	_pasa = _sonido("res://kurt/assets/audio/auto_pasa.wav")


## Material de una pieza del auto (uno por nombre, compartido por los 4 autos).
func _pieza(nombre: String) -> StandardMaterial3D:
	if not _piezas.has(nombre):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = COLORES_PIEZAS[nombre]
		mat.roughness = 0.15 if nombre in ["Car_Glass", "Car_Paint_Black", "Car_Paint_Yellow"] else 0.6
		if nombre.begins_with("Car_Light"):  # las luces brillan un poco
			mat.emission_enabled = true
			mat.emission = COLORES_PIEZAS[nombre]
			mat.emission_energy_multiplier = 0.6
		_piezas[nombre] = mat
	return _piezas[nombre]


func _sonido(ruta: String) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.stream = load(ruta)
	s.unit_size = 12.0
	s.bus = &"Efectos" if AudioServer.get_bus_index(&"Efectos") >= 0 else &"Master"
	_cuerpo.add_child(s)
	return s


## Franjas amarillas y rojas en la calle y el texto "¡AUTOOO!" mientras viene el auto.
func _armar_aviso() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			if aviso_sutil:  # flecha (V) que apunta hacia +z, el sentido del auto
				var v := y - (46.0 - absf(x - 31.5) * 0.8)
				img.set_pixel(x, y, Color(1.0, 0.85, 0.25, 1.0 if absf(v) < 5.0 and absf(x - 31.5) < 22.0 else 0.0))
				continue
			img.set_pixel(x, y, Color(1.0, 0.82, 0.1, 0.55) if int(floor((x + y) / 16.0)) % 2 == 0 else Color(0.85, 0.08, 0.05, 0.55))
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(img)
	material.uv1_scale = Vector3(1.0, 6.0, 1.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var plano := PlaneMesh.new()
	plano.size = Vector2(1.6 if aviso_sutil else alcance * 2.0 + 0.6, tramo_cancha.y - tramo_cancha.x)
	plano.material = material
	_franjas = MeshInstance3D.new()
	_franjas.mesh = plano
	_franjas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_franjas.position = Vector3(carril_x, 0.03, (tramo_cancha.x + tramo_cancha.y) * 0.5)
	_franjas.visible = false
	add_child(_franjas)
	_aviso = Label3D.new()
	_aviso.text = "¡AUTOOO!"
	_aviso.font_size = 160
	_aviso.outline_size = 40
	_aviso.modulate = Color(1.0, 0.82, 0.1)
	_aviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_aviso.no_depth_test = true
	_aviso.position = Vector3(carril_x, 3.2, 0.0)
	_aviso.visible = false
	add_child(_aviso)


## El impacto lo lanza hacia el costado (fuera de la calle) mientras cae: un deslizamiento corto, sin arrastrarlo con
## el auto. No lo saca del área de juego de la cancha (grupo "cancha", area_de_juego).
func _empujar(j: Node3D, desplazamiento: Vector3) -> void:
	var destino := j.global_position + desplazamiento
	var cancha := get_tree().get_first_node_in_group("cancha")
	if cancha != null and cancha.get("area_de_juego") is Rect2 and (cancha.area_de_juego as Rect2).has_area():
		var r: Rect2 = cancha.area_de_juego
		destino.x = clampf(destino.x, r.position.x + 0.4, r.end.x - 0.4)
		destino.z = clampf(destino.z, r.position.y + 0.4, r.end.y - 0.4)
	var t := j.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(j, "global_position", destino, segundos_impacto).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
