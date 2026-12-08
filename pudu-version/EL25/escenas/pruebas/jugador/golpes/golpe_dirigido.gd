# golpe_dirigido.gd — Lo común del pase y el remate (no va solo en un nodo).
# Zonas: PIES y RODILLA → hacia donde miras · TACO → hacia tu espalda · FRENTE → de cabeza.
# PUNTO DULCE: justo en el punto ideal de la zona = 100 %. Si fallas, sale desviada (y un poco más débil).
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


func intentar(jugador: CharacterBody3D) -> bool:
	var zona: String = jugador.zona_de_la_pelota()
	if not _acepta(zona):
		motivo_fallo = " (%s: ahí no se golpea)" % zona if zona != "" else ""
		return false
	var pelota: RigidBody3D = jugador.pelota_en_zona()
	var hacia: Vector3 = -jugador.mirando if zona == "taco" else jugador.mirando
	var ideal := _punto_ideal(zona)  # x = distancia, y = altura
	calidad_ultimo_toque = calidad_del_toque(jugador, pelota, jugador.global_position + hacia * ideal.x,
			ideal.y, tolerancia_distancia, tolerancia_altura)
	ultima_zona = zona
	hacia = direccion_de_tiro(jugador)  # la ayuda a apuntar va DESPUÉS de medir el punto dulce
	var falla := 1.0 - calidad_ultimo_toque
	var desvio := desvio_maximo * falla + error_carga * carga
	hacia = hacia.rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * desvio))
	var salida := _salida(zona)  # x = rapidez, y = ángulo
	var rapidez := salida.x * lerpf(fuerza_sin_carga, 1.0, carga) * lerpf(1.0, fuerza_minima, falla) * _fuerza_extra(jugador)
	pelota.golpear(velocidad_con_angulo(hacia, rapidez, salida.y), jugador, "%s %s" % [name.to_lower(), zona])
	return true


## Hacia dónde saldría el golpe ahora, antes del error al azar (punto dulce y carga): hacia donde miras,
## o a tu espalda si la pelota está en el taco, con la ayuda a apuntar del pase. La usa también la mira (MiraTiro).
func direccion_de_tiro(jugador: CharacterBody3D) -> Vector3:
	var hacia: Vector3 = -jugador.mirando if jugador.zona_de_la_pelota() == "taco" else jugador.mirando
	return _asistir(jugador, hacia)


func se_puede(jugador: CharacterBody3D) -> bool:
	return _acepta(jugador.zona_de_la_pelota())


## Multiplica la rapidez de salida. Aquí 1 (nada); el Remate lo reemplaza (más fuerza con las 4 cargas).
func _fuerza_extra(_jugador: CharacterBody3D) -> float:
	return 1.0


## Zonas desde donde se puede dar este golpe.
func _acepta(zona: String) -> bool:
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
	return Vector2(distancia_ideal, altura_ideal)


## Ayuda a apuntar (antes del error del punto dulce). Aquí no cambia nada; el Pase la reemplaza.
func _asistir(_jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	return hacia
