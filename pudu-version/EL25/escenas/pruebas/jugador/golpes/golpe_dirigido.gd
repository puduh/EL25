# golpe_dirigido.gd — Lo común del pase y el remate (no va solo en un nodo).
# Zonas: PIES y RODILLA → hacia donde miras · TACO → hacia tu espalda · FRENTE → de cabeza.
# TACO AL SOLTAR (variante "taco" + direccion_pedida): el Control lo pide al soltar tirando hacia atrás; sale hacia donde
# tiras, con la pelota cerca detrás o al lado (alcance_taco), aunque el jugador ya se esté dando vuelta.
# MEJORAS DEL TACO (2026-12-23): sale siempre decente (calidad_minima_taco), aunque la pelota esté al lado o adelante (le pasa
# entre las piernas: un instante no choca con el que la taconeó) y deja una estela morada.
# PUNTO DULCE: justo en el punto ideal de la zona = 100 %. Si fallas, sale desviada (y un poco más débil).
# TIMING (modo +turbo, 2026-12-23; apagado en los demás): con peso_timing, la calidad la da el MOMENTO: soltar el botón justo
# cuando la pelota llega a tu alcance = 100 %; muy antes (lo espera el buffer) o muy después = sale floja y chueca.
# CARGA: mantener L / J = más fuerza y más error (desvío al azar).
class_name GolpeDirigido
extends GolpeBase

@export_group("Punto dulce")
## Distancia ideal entre el centro del jugador y la pelota (m), delante o detrás (taco). Los pies llegan a 0,31.
@export var distancia_ideal: float = 0.5
## Altura ideal del centro de la pelota con el pie (m). 0,11 = apoyada en el piso.
@export var altura_ideal: float = 0.11
## Altura ideal con la rodilla (m).
@export var altura_ideal_rodilla: float = 0.55
## Punto dulce de la cabeza: distancia delante de la cara y altura (m).
@export var distancia_ideal_cabeza: float = 0.3
@export var altura_ideal_cabeza: float = 1.7
## Error de distancia y de altura con que el golpe vale 0 (m). Más chico = punto dulce más chico.
@export var tolerancia_distancia: float = 0.25
@export var tolerancia_altura: float = 0.35

@export_group("Carga (mantener y soltar)")
## Toque corto (sin carga): sale con esta parte de la rapidez (0,65 = 65 %). Carga máxima = 100 %.
@export_range(0.0, 1.0) var fuerza_sin_carga: float = 0.65
## Con carga máxima, desvío extra al azar hacia un lado (grados): más fuerza = más error.
@export var error_carga: float = 12.0

@export_group("Si fallas el punto dulce")
## Con calidad 0, la pelota sale con esta parte de la fuerza (0,75 = 75 %). El castigo fuerte es la dirección.
@export_range(0.0, 1.0) var fuerza_minima: float = 0.75
## Con calidad 0, cuánto se puede desviar hacia un lado (grados, al azar).
@export var desvio_maximo: float = 40.0


@export_group("Timing (modo +turbo)")
## Cuánto manda el momento en la calidad: 0 = nada, solo el punto dulce (Clásico y Pudú++); 1 = solo el momento.
@export_range(0.0, 1.0) var peso_timing: float = 0.0
## Segundos de error (antes o después de que llegue la pelota) que todavía cuentan como perfecto.
@export var timing_perfecto: float = 0.08
## Segundos de error con que el toque vale 0.
@export var timing_maximo: float = 0.35
## Con la pelota más lenta que esto (m/s) no hay timing: manda el punto dulce, como siempre.
@export var rapidez_minima_timing: float = 3.0

@export_group("Taco al soltar (stick hacia atrás)")
## Al soltar tirando hacia atrás, la pelota cuenta para el taco hasta esta distancia del centro del jugador (m),
## detrás o al lado (más generoso que la zona del taco, 1,2 m).
@export var alcance_taco: float = 1.4
## Hasta esta altura del centro de la pelota desde los pies (m).
@export var altura_max_taco: float = 0.6
## La pelota tiene que estar a menos de estos grados de hacia donde tiras (180 = cualquier lado; 135 = detrás, al lado
## y un poco adelante: al tirar atrás el jugador vuelve sobre la pelota y puede quedar a su lado o algo pasada).
@export_range(0.0, 180.0) var angulo_lado_taco: float = 180.0
## Un taco pedido con botones vale al menos esta calidad (0 a 1): sale con fuerza y casi derecho aunque falles el punto dulce.
@export_range(0.0, 1.0) var calidad_minima_taco: float = 0.7
## Segundos en que la pelota no choca con el que le pegó de taco (así puede pasarle entre las piernas).
@export var paso_libre_taco: float = 0.25

@export_group("En el aire (modo Pudú++)")
## Encendido = también se le pega a la pelota a la altura del PECHO y de VOLEA (más lejos, a media altura): más fácil
## golpear la pelota en el aire. Apagado = solo pies, taco, rodilla y cabeza (Clásico; el Remate igual acepta volea).
@export var acepta_en_el_aire: bool = false
## Punto dulce en el aire: altura del pecho (m desde los pies) y distancia de la volea (m delante).
@export var altura_ideal_pecho: float = 1.1
@export var distancia_ideal_aire: float = 1.1
@export var altura_ideal_aire: float = 0.5

var _al_alcance_desde_ms: int = -1  # [+turbo] desde cuándo la pelota está al alcance (−1 = no está)


## [+turbo] Anota cuándo llegó la pelota al alcance (para el timing). "owner" = el jugador (raíz de jugador.tscn).
func _physics_process(_delta: float) -> void:
	if peso_timing <= 0.0 or owner == null:
		return
	if not owner.zona_de_la_pelota() in ["pies", "taco", "rodilla", "frente", "pecho", "volea"]:
		_al_alcance_desde_ms = -1
	elif _al_alcance_desde_ms < 0:
		_al_alcance_desde_ms = Time.get_ticks_msec()


## [+turbo] Mezcla la calidad del punto dulce con la del momento (peso_timing).
func _con_timing(jugador: CharacterBody3D, pelota: RigidBody3D, calidad: float) -> float:
	if peso_timing <= 0.0 or pelota.linear_velocity.length() < rapidez_minima_timing:
		return calidad
	var error: float = jugador.anticipo_golpe
	if error < 0.0:  # no esperó en el buffer: cuánto llevaba la pelota al alcance
		error = 0.0 if _al_alcance_desde_ms < 0 else (Time.get_ticks_msec() - _al_alcance_desde_ms) / 1000.0
	var momento := 1.0 - clampf((error - timing_perfecto) / maxf(timing_maximo - timing_perfecto, 0.01), 0.0, 1.0)
	return lerpf(calidad, momento, peso_timing)


func intentar(jugador: CharacterBody3D) -> bool:
	var zona: String = _zona_para(jugador)
	if not _acepta(zona):
		motivo_fallo = " (%s: ahí no se golpea)" % zona if zona != "" else ""
		return false
	var pelota: RigidBody3D = jugador.pelota()
	var hacia: Vector3 = _hacia_base(jugador, zona)
	var ideal := _punto_ideal(zona)  # x = distancia, y = altura
	calidad_ultimo_toque = calidad_del_toque(jugador, pelota, jugador.global_position + hacia * ideal.x,
			ideal.y, tolerancia_distancia, tolerancia_altura)
	calidad_ultimo_toque = _con_timing(jugador, pelota, calidad_ultimo_toque)
	if zona == "taco" and _taco_pedido():
		calidad_ultimo_toque = maxf(calidad_ultimo_toque, calidad_minima_taco)
		_dejar_pasar(jugador, pelota)
	ultima_zona = zona
	hacia = direccion_de_tiro(jugador)  # la ayuda a apuntar va DESPUÉS de medir el punto dulce
	var falla := 1.0 - calidad_ultimo_toque
	var desvio := 0.0 if _exacto() else desvio_maximo * falla + error_carga * carga
	hacia = hacia.rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * desvio))
	var salida := _salida(zona)  # x = rapidez, y = ángulo
	var rapidez := salida.x * lerpf(fuerza_sin_carga, 1.0, carga) * lerpf(1.0, fuerza_minima, falla) * _fuerza_extra(jugador)
	pelota.golpear(velocidad_con_angulo(hacia, rapidez, salida.y), jugador, "%s %s" % [name.to_lower(), zona])
	return true


## Hacia dónde saldría el golpe ahora, antes del error al azar (punto dulce y carga): hacia donde miras,
## a tu espalda si la pelota está en el taco, o hacia donde tiraste el stick (taco al soltar), con la ayuda
## a apuntar. La usa también la mira (MiraTiro).
func direccion_de_tiro(jugador: CharacterBody3D) -> Vector3:
	return _asistir(jugador, _hacia_base(jugador, _zona_para(jugador)))


func se_puede(jugador: CharacterBody3D) -> bool:
	return _acepta(_zona_para(jugador))


## Zona con que se golpearía. Taco al soltar (variante "taco" con dirección pedida): "taco" si la pelota está al
## alcance del taco (alcance_taco, altura_max_taco, angulo_lado_taco), aunque el jugador ya se esté dando vuelta.
func _zona_para(jugador: CharacterBody3D) -> String:
	if not _taco_pedido():
		return jugador.zona_de_la_pelota()
	var pelota: RigidBody3D = jugador.pelota()
	if pelota == null:
		return ""
	var a_pelota: Vector3 = pelota.global_position - jugador.global_position
	a_pelota.y = 0.0
	var del_lado: bool = a_pelota.length() < 0.05 or rad_to_deg(a_pelota.angle_to(_hacia_base(jugador, ""))) <= angulo_lado_taco + 0.1
	var cerca: bool = a_pelota.length() <= alcance_taco and jugador.altura_sobre_pies(pelota) <= altura_max_taco
	return "taco" if cerca and del_lado else ""


## Dirección del golpe antes de la ayuda: la del stick (taco al soltar), la espalda (pelota en el taco) o donde miras.
func _hacia_base(jugador: CharacterBody3D, zona: String) -> Vector3:
	if _taco_pedido():
		return Vector3(direccion_pedida.x, 0.0, direccion_pedida.z).normalized()
	return -jugador.mirando if zona == "taco" else jugador.mirando


## El Control pidió taco con una dirección (soltar Pase o Remate tirando hacia atrás).
func _taco_pedido() -> bool:
	return variante == "taco" and Vector2(direccion_pedida.x, direccion_pedida.z).length() > 0.1


## La pelota atraviesa por un momento los pies y el cuerpo del que la taconeó (si estaba adelante, le pasa entre las piernas).
func _dejar_pasar(jugador: CharacterBody3D, pelota: RigidBody3D) -> void:
	var partes: Array = [jugador.get_node("Pies"), jugador.get_node("CuerpoFisico")]
	for parte in partes:
		pelota.add_collision_exception_with(parte)
	await get_tree().create_timer(paso_libre_taco, false).timeout
	for parte in partes:
		if is_instance_valid(parte) and is_instance_valid(pelota):
			pelota.remove_collision_exception_with(parte)


## Multiplica la rapidez de salida. Aquí 1 (nada); el Remate lo reemplaza (más fuerza con las 4 cargas).
func _fuerza_extra(_jugador: CharacterBody3D) -> float:
	return 1.0


## Zonas desde donde se puede dar este golpe. Variante "taco" (soltado tirando hacia atrás): solo "taco"
## (ver _zona_para); si la pelota todavía no llega, el buffer espera.
func _acepta(zona: String) -> bool:
	if variante == "taco":
		return zona == "taco"
	if acepta_en_el_aire and zona in ["pecho", "volea"]:
		return true  # [Pudú++] más fácil en el aire
	return zona in ["pies", "taco", "rodilla", "frente"]


## Rapidez (x, m/s) y ángulo (y, grados) con calidad perfecta y carga máxima. Cada golpe la reemplaza.
func _salida(_zona: String) -> Vector2:
	return Vector2.ZERO


## Punto dulce de la zona: distancia (x) y altura (y).
func _punto_ideal(zona: String) -> Vector2:
	match zona:
		"rodilla":
			return Vector2(distancia_ideal, altura_ideal_rodilla)
		"frente":
			return Vector2(distancia_ideal_cabeza, altura_ideal_cabeza)
		"pecho":
			return Vector2(distancia_ideal, altura_ideal_pecho)
		"volea":
			return Vector2(distancia_ideal_aire, altura_ideal_aire)
	return Vector2(distancia_ideal, altura_ideal)


## Ayuda a apuntar (antes del error del punto dulce). Aquí no cambia nada; el Pase la reemplaza.
func _asistir(_jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	return hacia


## Este golpe sale EXACTO (sin desvío al azar). Lo cambia golpe_pase.gd para el globo apuntado del Pudú++.
func _exacto() -> bool:
	return false
