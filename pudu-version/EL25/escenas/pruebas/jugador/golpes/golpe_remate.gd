# golpe_remate.gd — Remate (botón J): de pie, rodilla, taco, cabeza o VOLEA (pelota en el aire, más adelante
# del alcance normal: zona rosada). Punto dulce y zonas: golpe_dirigido.gd.
# Con las 4 CARGAS (nodo Cargas del jugador) sale más fuerte ("fuerza_con_cargas"); el fulgor de la pelota lo muestra.
extends GolpeDirigido

@export_group("Salida")
## Rapidez de salida con calidad perfecta y carga máxima (m/s).
@export var rapidez_remate: float = 16.0
## Ángulo hacia arriba (grados).
@export var angulo_remate: float = 8.0
## Cabezazo: rapidez (m/s) y ángulo (grados; negativo = hacia el piso).
@export var rapidez_cabezazo: float = 9.0
@export var angulo_cabezazo: float = 0.0

@export_group("Volea")
## Rapidez (m/s) y ángulo (grados) de la volea.
@export var rapidez_volea: float = 17.0
@export var angulo_volea: float = 6.0
## Punto dulce de la volea: distancia delante y altura (m). La distancia va en el medio de la zona rosada (alcance 0,9 – alcance_volea 1,3).
@export var distancia_ideal_volea: float = 1.1
@export var altura_ideal_volea: float = 0.5

@export_group("Con las 4 cargas")
## Con las 4 cargas (4 dominadas seguidas), el remate sale con esta fuerza extra (1,25 = 25 % más rápido) y con fulgor.
@export var fuerza_con_cargas: float = 1.25


func _fuerza_extra(jugador: CharacterBody3D) -> float:
	var cargas := jugador.get_node_or_null("Cargas")
	return fuerza_con_cargas if cargas != null and cargas.tiene_4_cargas else 1.0


func _acepta(zona: String) -> bool:
	return super(zona) or zona == "volea"


func _salida(zona: String) -> Vector2:
	match zona:
		"frente":
			return Vector2(rapidez_cabezazo, angulo_cabezazo)
		"volea":
			return Vector2(rapidez_volea, angulo_volea)
	return Vector2(rapidez_remate, angulo_remate)


func _punto_ideal(zona: String) -> Vector2:
	if zona == "volea":
		return Vector2(distancia_ideal_volea, altura_ideal_volea)
	return super(zona)
