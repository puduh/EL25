# golpe_pase.gd — Pase (botón L): de pie, rodilla, taco o cabeza. Punto dulce y zonas: golpe_dirigido.gd.
# GLOBO (variante "globo"): mantener Pase y apretar Dominar cerca de la pelota = pase alto, con la fuerza
# cargada en Pase. Lo arma el Control; aquí solo cambia el ángulo de salida.
extends GolpeDirigido

@export_group("Salida")
## Rapidez de salida con calidad perfecta y carga máxima (m/s).
@export var rapidez_pase: float = 11.0
## Ángulo hacia arriba (grados). 0 = a ras de piso.
@export var angulo_pase: float = 15.0
## Pase de cabeza: rapidez (m/s) y ángulo (grados).
@export var rapidez_pase_cabeza: float = 7.0
@export var angulo_pase_cabeza: float = 15.0

@export_group("Globo")
## Ángulo hacia arriba del globo (grados). Más alto = sube más y llega más corto.
@export var angulo_globo: float = 45.0


func _salida(zona: String) -> Vector2:
	var salida := Vector2(rapidez_pase, angulo_pase)
	if zona == "frente":
		salida = Vector2(rapidez_pase_cabeza, angulo_pase_cabeza)
	if variante == "globo":
		salida.y = angulo_globo
	return salida
