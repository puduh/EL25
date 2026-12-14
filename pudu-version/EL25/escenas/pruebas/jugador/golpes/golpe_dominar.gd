# golpe_dominar.gd — Dominar (botón K). También LEVANTA la pelota del piso: generoso (fluidez), siempre al menos
#   al pecho; en el punto dulce o cargado sube a la altura ideal de cabeza.
# Zonas: PIES (en el piso la levanta; en el aire la domina), RODILLA y CABEZA (solo encima).
#   Pecho, frente y taco NO dominan.
# CARGA: K golpea al SOLTAR; mantenerlo sube más y más recta la dominada de pie o rodilla (llega a la cabeza).
# CONTROL: cada toque tiene una calidad según el punto ideal de su zona; los toques malos bajan el control
#   y con poco control la altura y el lugar de caída varían al azar. Levantarla del piso lo devuelve a 100 %.
# ANTI-SPAM: después de cada apretón (acierte o no) hay un enfriamiento.
extends GolpeBase

@export_group("Desde el piso")
## Cuenta como "en el piso" si el centro de la pelota está a esta altura o menos y casi no se mueve en vertical.
## Quieta en el piso, su centro está a 0,11 m (el radio).
@export var altura_maxima_piso: float = 0.18
## Lo MÍNIMO que sube al sacarla del piso (m): 1,3 = pecho. En el punto dulce (distancia_ideal) o con
## carga sube hasta "altura_ideal_cabeza" (sobre la cabeza).
@export var altura_desde_piso: float = 1.3
## Dónde cae al sacarla del piso (m delante del jugador).
@export var avance_desde_piso: float = 0.6

@export_group("Pies y rodilla")
## Cuánto sube cada dominada con control perfecto (m).
@export var altura_dominar: float = 1.0
## Dónde cae con control perfecto (m delante del jugador).
@export var avance_dominar: float = 0.5
## Lo más cerca que puede caer delante de ti (m), aunque falles: así no cae sobre tu cuerpo.
## Los pies llegan a 0,31 m del centro (contando el radio de la pelota).
@export var avance_minimo: float = 0.45

@export_group("Carga (mantener K y soltar)")
## Con carga máxima, cuánto sube (m). Desde la rodilla, 1,4 o más llega a la cabeza.
@export var altura_cargada: float = 1.3
## Con carga máxima, qué tan recta sube: 1 = cae donde la tocaste (te metes debajo); 0 = cae delante.
@export_range(0.0, 1.0) var rectitud_cargada: float = 1.0

@export_group("Cabeza")
## Cuánto sube cada dominada de cabeza con control perfecto (m).
@export var altura_dominar_cabeza: float = 0.5
## Dónde cae (m delante). Chico = vuelve a caer sobre la cabeza.
@export var avance_cabeza: float = 0.05

@export_group("En movimiento")
## 1 = la pelota cae delante de donde VAS a estar (avanza contigo). 0 = delante de donde estabas.
@export_range(0.0, 1.0) var herencia_movimiento: float = 1.0

@export_group("Anti-spam")
## Segundos después de apretar en que no se puede volver a golpear.
@export var enfriamiento: float = 0.28
## Encendido = apretar en falso (sin pelota en una zona válida) también activa el enfriamiento.
@export var castigar_apretar_en_falso: bool = false

@export_group("Levantar de cerca (modo Pudú++)")
## [Pudú++] Con la pelota en el piso a menos de estos metros (en cualquier lado), apretar la levanta aunque no esté
## en la zona de los pies. 0 = apagado (Clásico). La prende el modo Pudú++ (modo_pudu_mas_mas.gd).
@export var radio_levantar: float = 0.0

@export_group("Calidad del toque y control")
## Altura ideal del centro de la pelota (desde los pies) en cada zona (m).
@export var altura_ideal_pies: float = 0.2
@export var altura_ideal_rodilla: float = 0.55
@export var altura_ideal_cabeza: float = 1.95
## Error de altura con que el toque vale 0 (m).
@export var tolerancia_altura: float = 0.45
## Distancia ideal delante del jugador con pie o rodilla (m). En la cabeza es 0 (justo encima).
@export var distancia_ideal: float = 0.45
## Error de distancia con que el toque vale 0 (m).
@export var tolerancia_distancia: float = 0.6
## Cuánto pesa el último toque en el control (más alto = el control cambia más rápido).
@export_range(0.0, 1.0) var peso_ultimo_toque: float = 0.5
## Con control 0, cuánto varía la altura (0,5 = ±50 %).
@export_range(0.0, 1.0) var variacion_altura: float = 0.5
## Con control 0, cuánto se desvía el lugar de caída (m, hacia cualquier lado).
@export var desvio_maximo: float = 0.8

## Control actual (0 a 1). Baja con toques malos y sube con buenos.
var control: float = 1.0

var _ultimo_apreton_ms: int = -100000


func intentar(jugador: CharacterBody3D) -> bool:
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo_apreton_ms < int(enfriamiento * 1000.0):
		motivo_fallo = " (muy seguido)"
		return false
	var zona: String = jugador.zona_de_la_pelota()
	var de_cerca := _levanta_de_cerca(jugador, zona)
	if de_cerca:
		zona = "pies"
	if zona != "pies" and zona != "rodilla" and zona != "cabeza":
		motivo_fallo = " (%s: ahí no se domina)" % zona if zona != "" else ""
		if castigar_apretar_en_falso:
			_ultimo_apreton_ms = ahora
		return false
	_ultimo_apreton_ms = ahora
	var pelota: RigidBody3D = jugador.pelota() if de_cerca else jugador.pelota_en_zona()

	var en_el_piso: bool = de_cerca or (zona == "pies" and jugador.altura_sobre_pies(pelota) <= altura_maxima_piso \
			and absf(pelota.linear_velocity.y) < 1.5)
	var altura := altura_desde_piso
	var avance := avance_desde_piso
	var desvio := Vector3.ZERO
	if en_el_piso:
		ultima_zona = "piso"
		calidad_ultimo_toque = _calidad(jugador, pelota, "piso")
		var hasta_cabeza: float = altura_ideal_cabeza - jugador.altura_sobre_pies(pelota)
		altura = lerpf(altura_desde_piso, hasta_cabeza, maxf(calidad_ultimo_toque, carga))
		control = 1.0
	else:
		ultima_zona = zona
		calidad_ultimo_toque = _calidad(jugador, pelota, zona)
		control = lerp(control, calidad_ultimo_toque, peso_ultimo_toque)
		var falta_control := 1.0 - control
		var altura_base := altura_dominar_cabeza if zona == "cabeza" else lerpf(altura_dominar, altura_cargada, carga)
		altura = altura_base * (1.0 + randf_range(-1.0, 1.0) * variacion_altura * falta_control)
		avance = avance_cabeza if zona == "cabeza" else avance_dominar
		var angulo := randf() * TAU  # punto al azar en un círculo que crece con la falta de control
		desvio = Vector3(cos(angulo), 0.0, sin(angulo)) * sqrt(randf()) * desvio_maximo * falta_control

	# Si el jugador camina, la pelota cae delante de donde va a estar cuando baje.
	var avance_del_jugador: Vector3 = Vector3(jugador.velocity.x, 0.0, jugador.velocity.z) \
			* tiempo_en_el_aire(pelota, altura) * herencia_movimiento
	var destino: Vector3 = jugador.global_position + avance_del_jugador + jugador.mirando * avance + desvio
	if not en_el_piso and zona != "cabeza" and carga > 0.0:
		var recta := Vector3(pelota.global_position.x, 0.0, pelota.global_position.z) + avance_del_jugador + desvio
		destino = destino.lerp(Vector3(recta.x, destino.y, recta.z), carga * rectitud_cargada)
	if zona != "cabeza":
		var adelante: float = (destino - jugador.global_position - avance_del_jugador).dot(jugador.mirando)
		if adelante < avance_minimo:
			destino += jugador.mirando * (avance_minimo - adelante)
	pelota.golpear(velocidad_hacia_arriba(pelota, altura, destino), jugador, "dominar " + ultima_zona)
	return true


## Para el buffer del Control: ¿saldría ahora? (sin enfriamiento y con la pelota en una zona de dominar).
func se_puede(jugador: CharacterBody3D) -> bool:
	var zona: String = jugador.zona_de_la_pelota()
	return Time.get_ticks_msec() - _ultimo_apreton_ms >= int(enfriamiento * 1000.0) \
			and (zona in ["pies", "rodilla", "cabeza"] or _levanta_de_cerca(jugador, zona))


## [Pudú++] La pelota está en el piso, quieta en vertical, a menos de "radio_levantar" m y fuera de las zonas de dominar.
func _levanta_de_cerca(jugador: CharacterBody3D, zona: String) -> bool:
	if radio_levantar <= 0.0 or zona in ["pies", "rodilla", "cabeza"]:
		return false
	var pelota: RigidBody3D = jugador.pelota()
	if pelota == null or jugador.altura_sobre_pies(pelota) > altura_maxima_piso or absf(pelota.linear_velocity.y) >= 1.5:
		return false
	var lejos := pelota.global_position - jugador.global_position
	lejos.y = 0.0
	return lejos.length() <= radio_levantar


func _calidad(jugador: CharacterBody3D, pelota: RigidBody3D, zona: String) -> float:
	var altura_ideal := altura_ideal_pies
	var distancia := distancia_ideal
	if zona == "piso":
		altura_ideal = jugador.altura_sobre_pies(pelota)  # en el piso solo cuenta la distancia
	elif zona == "rodilla":
		altura_ideal = altura_ideal_rodilla
	elif zona == "cabeza":
		altura_ideal = altura_ideal_cabeza
		distancia = 0.0
	return calidad_del_toque(jugador, pelota, jugador.global_position + jugador.mirando * distancia,
			altura_ideal, tolerancia_distancia, tolerancia_altura)
