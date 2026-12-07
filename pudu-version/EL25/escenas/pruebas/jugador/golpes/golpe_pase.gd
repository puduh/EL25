# golpe_pase.gd — Pase (botón L): de pie, rodilla, taco o cabeza. Punto dulce y zonas: golpe_dirigido.gd.
# GLOBO (variante "globo"): mantener Pase y apretar Dominar cerca de la pelota = pase alto: siempre sube sobre la
# cabeza de cualquiera (altura_globo) y la carga de Pase elige qué tan lejos cae. Lo arma el Control.
# ASISTENCIA (no automática): si apuntas cerca de un compañero de cancha (no al arquero), el pase se corrige un poco hacia él.
extends GolpeDirigido

@export_group("Salida")
## Rapidez de salida con calidad perfecta y carga máxima (m/s).
@export var rapidez_pase: float = 11.0
## Ángulo hacia arriba (grados). 0 = a ras de piso.
@export var angulo_pase: float = 15.0
## Pase de cabeza: rapidez (m/s) y ángulo (grados).
@export var rapidez_pase_cabeza: float = 8.0
@export var angulo_pase_cabeza: float = 15.0

@export_group("Globo")
## Cuánto sube el globo sobre el punto donde se le pega (m), con o sin carga. 3,3 = pasa bien alto sobre la cabeza
## de cualquier jugador (1,7–1,8 m): el que recibe tiene que acomodarse para dominar o cabecear.
@export var altura_globo: float = 3.3
## Dónde cae (m desde el que lo tira): sin carga y con carga máxima. La carga elige la distancia, no la altura.
@export var distancia_globo_corta: float = 3.0
@export var distancia_globo_larga: float = 9.0

@export_group("Asistencia (no es automática)")
## Si un compañero de cancha (no el arquero) está a menos de estos grados de donde apuntas, el pase se corrige
## hacia él. Más allá no ayuda: tienes que mirar más o menos hacia él. 0 = sin ayuda.
@export_range(0.0, 90.0) var angulo_asistencia: float = 35.0
## Cuánto se corrige hacia el compañero: 0 = nada, 1 = justo a él. Lo que falla el punto dulce se suma igual.
@export_range(0.0, 1.0) var fuerza_asistencia: float = 0.85


func _salida(zona: String) -> Vector2:
	var salida := Vector2(rapidez_pase, angulo_pase)
	if zona == "frente":
		salida = Vector2(rapidez_pase_cabeza, angulo_pase_cabeza)
	if variante == "globo":
		# Subida fija (altura_globo) y la carga elige la distancia. golpe_dirigido después multiplica la
		# rapidez por la carga (fuerza_sin_carga…1): aquí se divide por lo mismo para que no cambie la altura.
		var g := gravedad_de(get_tree().get_first_node_in_group("pelota") as RigidBody3D)
		var subida := sqrt(2.0 * g * altura_globo)
		var avance := lerpf(distancia_globo_corta, distancia_globo_larga, carga) / (2.0 * subida / g)
		salida = Vector2(Vector2(avance, subida).length() / lerpf(fuerza_sin_carga, 1.0, carga), rad_to_deg(atan2(subida, avance)))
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
