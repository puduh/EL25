# golpe_remate.gd — Remate (botón J): de pie, rodilla, taco, cabeza o VOLEA (pelota en el aire, más adelante
# del alcance normal: zona rosada). Punto dulce y zonas: golpe_dirigido.gd.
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
