# golpe_remate.gd — Remate (botón J): de pie, rodilla, taco, cabeza o VOLEA (pelota en el aire, más adelante
# del alcance normal: zona rosada). Punto dulce y zonas: golpe_dirigido.gd.
# Con las 4 CARGAS (nodo Cargas del jugador) sale más fuerte ("fuerza_con_cargas"); el fulgor de la pelota lo muestra.
# ASISTENCIA AL ARCO (solo jugadores con teclado o mando, no la IA): si el arco está cerca de donde apuntas, el remate
# se corrige hacia el centro del arco. De frente, poco; de TACO, mucho (pedido de Pudú 2026-12-08). El punto dulce se suma igual.
extends GolpeDirigido

@export_group("Salida")
## Rapidez de salida con calidad perfecta y carga máxima (m/s).
@export var rapidez_remate: float = 21.0
## Ángulo hacia arriba (grados).
@export var angulo_remate: float = 8.0
## Cabezazo: rapidez (m/s) y ángulo (grados; negativo = hacia el piso).
@export var rapidez_cabezazo: float = 12.5
@export var angulo_cabezazo: float = 0.0

@export_group("Volea")
## Rapidez (m/s) y ángulo (grados) de la volea.
@export var rapidez_volea: float = 22.0
@export var angulo_volea: float = 6.0
## Punto dulce de la volea: distancia delante y altura (m). La distancia va en el medio de la zona rosada (alcance 0,9 – alcance_volea 1,3).
@export var distancia_ideal_volea: float = 1.1
@export var altura_ideal_volea: float = 0.5

@export_group("Con las 4 cargas")
## Con las 4 cargas (4 dominadas seguidas), el remate sale con esta fuerza extra (1,25 = 25 % más rápido) y con fulgor.
@export var fuerza_con_cargas: float = 1.25

@export_group("Asistencia al arco")
## De frente (pie, rodilla, volea, cabeza): si el arco está a menos de estos grados de donde apuntas, se corrige
## "fuerza_asistencia_frente" hacia él (0 = nada, 1 = justo al centro). Leve: apuntar sigue importando.
@export_range(0.0, 90.0) var angulo_asistencia_frente: float = 25.0
@export_range(0.0, 1.0) var fuerza_asistencia_frente: float = 0.35
## De taco (de espaldas): mucho más ancho y fuerte, porque apuntar de espaldas es difícil.
@export_range(0.0, 180.0) var angulo_asistencia_taco: float = 75.0
@export_range(0.0, 1.0) var fuerza_asistencia_taco: float = 0.9


func _asistir(jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	var control := jugador.get_node_or_null("Control")
	if control == null or not control.is_physics_processing():
		return hacia  # la IA apunta sola (al palo libre)
	var arco := jugador.get_tree().get_first_node_in_group("arco") as Node3D
	if arco == null:
		return hacia
	var al_arco: Vector3 = arco.global_position - jugador.global_position
	al_arco.y = 0.0
	if al_arco.length() < 0.5:
		return hacia
	var de_taco: bool = _zona_para(jugador) == "taco"
	var maximo := angulo_asistencia_taco if de_taco else angulo_asistencia_frente
	var fuerza := fuerza_asistencia_taco if de_taco else fuerza_asistencia_frente
	var angulo := hacia.signed_angle_to(al_arco.normalized(), Vector3.UP)
	if absf(angulo) > deg_to_rad(maximo):
		return hacia
	return hacia.rotated(Vector3.UP, angulo * fuerza)


func _fuerza_extra(jugador: CharacterBody3D) -> float:
	var cargas := jugador.get_node_or_null("Cargas")
	return fuerza_con_cargas if cargas != null and cargas.tiene_4_cargas else 1.0


func _acepta(zona: String) -> bool:
	return super(zona) or (zona == "volea" and variante != "taco")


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
