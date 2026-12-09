# golpe_base.gd — Lo común de todos los golpes (no va solo en un nodo): cuentas de la pelota y calidad del toque.
# Cada golpe escribe su intentar(): devuelve true si le pegó.
class_name GolpeBase
extends Node


## Si intentar() devuelve false, el golpe puede explicar por qué aquí (por ejemplo " (muy seguido)").
## El jugador lo agrega al aviso sin_alcance.
var motivo_fallo: String = ""
## Cuánto se cargó el golpe (0 = sin carga, 1 = carga máxima). Lo pone el jugador antes de intentar().
var carga: float = 0.0
## Variante del golpe ("" = normal, "globo" = pase alto, "taco" = soltado tirando hacia atrás). La pone el jugador antes de intentar().
var variante: String = ""
## Dirección horizontal que pidió el Control (taco: hacia donde tiraste el stick). ZERO = la de siempre. La pone el jugador.
var direccion_pedida: Vector3 = Vector3.ZERO
## Calidad del último toque (0 = malo, 1 = punto dulce) y zona con que se dio. Los muestra el Feedback.
var calidad_ultimo_toque: float = 1.0
var ultima_zona: String = ""


## Cada golpe la reemplaza. Devuelve true si le pegó a la pelota, false si no pudo (fuera de alcance, etc.).
func intentar(_jugador: CharacterBody3D) -> bool:
	return false


## ¿Saldría el golpe si se intenta ahora? (sin efectos). La usa el buffer del Control. Cada golpe la reemplaza.
func se_puede(_jugador: CharacterBody3D) -> bool:
	return false


## Gravedad que siente la pelota (m/s²).
func gravedad_de(pelota: RigidBody3D) -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity")) * pelota.gravity_scale


## Velocidad para que la pelota suba "altura" metros y caiga en "destino" (solo se mira la parte horizontal).
## Fórmulas: subida v = √(2·g·h); tiempo en el aire t = 2·v / g.
func velocidad_hacia_arriba(pelota: RigidBody3D, altura: float, destino: Vector3) -> Vector3:
	var subida := sqrt(2.0 * gravedad_de(pelota) * altura)
	var hacia := destino - pelota.global_position
	hacia.y = 0.0
	var t := tiempo_en_el_aire(pelota, altura)
	# El roce del aire (linear_damp de la pelota) la frena un poco en el vuelo. Se compensa para que
	# caiga justo en el destino: sin esto, caminando, el jugador la alcanza y la choca con el cuerpo.
	# Fórmula: con frenado k, la distancia recorrida es v·(1 − e^(−k·t)) / k.
	var k := pelota.linear_damp
	var compensacion := 1.0 if k < 0.001 else k * t / (1.0 - exp(-k * t))
	return hacia / t * compensacion + Vector3.UP * subida


## Segundos que la pelota pasa en el aire si sube "altura" metros y vuelve a la misma altura.
func tiempo_en_el_aire(pelota: RigidBody3D, altura: float) -> float:
	var g := gravedad_de(pelota)
	return 2.0 * sqrt(2.0 * g * altura) / g


## Calidad del toque (0 a 1): qué tan cerca estaba la pelota del punto ideal (solo horizontal) y de la
## altura ideal (desde los pies). Con cada error igual a su tolerancia, vale 0.
func calidad_del_toque(jugador: CharacterBody3D, pelota: RigidBody3D, punto_ideal: Vector3, altura_ideal: float,
		tolerancia_distancia: float, tolerancia_altura: float) -> float:
	var diferencia := pelota.global_position - punto_ideal
	diferencia.y = 0.0
	var error_distancia := diferencia.length() / tolerancia_distancia
	var error_altura: float = (jugador.altura_sobre_pies(pelota) - altura_ideal) / tolerancia_altura
	return clampf(1.0 - sqrt(error_distancia * error_distancia + error_altura * error_altura), 0.0, 1.0)


## Velocidad de salida con una rapidez y un ángulo hacia arriba (grados), en una dirección horizontal.
func velocidad_con_angulo(direccion: Vector3, rapidez: float, angulo_grados: float) -> Vector3:
	direccion.y = 0.0
	var angulo := deg_to_rad(angulo_grados)
	return direccion.normalized() * rapidez * cos(angulo) + Vector3.UP * rapidez * sin(angulo)
