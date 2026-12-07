# golpe_pase.gd — Pase (botón L): de pie, rodilla, taco o cabeza. Punto dulce y zonas: golpe_dirigido.gd.
# GLOBO (variante "globo"): mantener Pase y apretar Dominar cerca de la pelota = pase alto, con la fuerza
# cargada en Pase. Lo arma el Control; aquí solo cambia el ángulo de salida.
# ASISTENCIA (no automática): si apuntas cerca de un compañero de cancha (no al arquero), el pase se corrige un poco hacia él.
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

@export_group("Asistencia (no es automática)")
## Si un compañero de cancha (no el arquero) está a menos de estos grados de donde apuntas, el pase se corrige
## hacia él. Más allá no ayuda: tienes que mirar más o menos hacia él. 0 = sin ayuda.
@export_range(0.0, 90.0) var angulo_asistencia: float = 25.0
## Cuánto se corrige hacia el compañero: 0 = nada, 1 = justo a él. Lo que falla el punto dulce se suma igual.
@export_range(0.0, 1.0) var fuerza_asistencia: float = 0.7


func _salida(zona: String) -> Vector2:
	var salida := Vector2(rapidez_pase, angulo_pase)
	if zona == "frente":
		salida = Vector2(rapidez_pase_cabeza, angulo_pase_cabeza)
	if variante == "globo":
		salida.y = angulo_globo
	return salida


## ASISTENCIA: busca el compañero de cancha (grupo "jugadores", no el arquero) más cerca de donde apuntas,
## dentro de angulo_asistencia, y gira el pase una parte (fuerza_asistencia) hacia él.
func _asistir(jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	if angulo_asistencia <= 0.0 or fuerza_asistencia <= 0.0:
		return hacia
	var mejor_angulo := deg_to_rad(angulo_asistencia)
	var corregido := hacia
	for otro in jugador.get_tree().get_nodes_in_group("jugadores"):
		if otro == jugador or otro.al_arco:
			continue
		var a_el: Vector3 = otro.global_position - jugador.global_position
		a_el.y = 0.0
		if a_el.length() < 1.0:
			continue
		var angulo := hacia.signed_angle_to(a_el.normalized(), Vector3.UP)
		if absf(angulo) < mejor_angulo:
			mejor_angulo = absf(angulo)
			corregido = hacia.rotated(Vector3.UP, angulo * fuerza_asistencia)
	return corregido
