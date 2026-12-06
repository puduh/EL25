# golpe_pase.gd — Pase (botón L): de pie, rodilla, taco o cabeza. Punto dulce y zonas: golpe_dirigido.gd.
extends GolpeDirigido

@export_group("Salida")
## Rapidez de salida con calidad perfecta y carga máxima (m/s).
@export var rapidez_pase: float = 11.0
## Ángulo hacia arriba (grados). 0 = a ras de piso, 45 = globo.
@export var angulo_pase: float = 15.0
## Pase de cabeza: rapidez (m/s) y ángulo (grados).
@export var rapidez_pase_cabeza: float = 7.0
@export var angulo_pase_cabeza: float = 15.0


func _salida(zona: String) -> Vector2:
	if zona == "frente":
		return Vector2(rapidez_pase_cabeza, angulo_pase_cabeza)
	return Vector2(rapidez_pase, angulo_pase)
