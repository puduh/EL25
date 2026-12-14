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

@export_group("Pelota en el aire (modo Pudú++)")
## [Pudú++] Remate a una pelota en el aire (levantada: su centro a más de "altura_en_el_aire" m de los pies): sale con
## esta fuerza extra (1,3 = 30 % más rápido). 1 = nada (Clásico). La pone el modo Pudú++ (modo_pudu_mas_mas.gd).
@export var fuerza_en_el_aire: float = 1.0
@export var altura_en_el_aire: float = 0.35

@export_group("Asistencia al arco")
## De frente (pie, rodilla, volea, cabeza): si el arco está a menos de estos grados de donde apuntas, se corrige
## "fuerza_asistencia_frente" hacia él (0 = nada, 1 = justo al centro). Leve: apuntar sigue importando.
@export_range(0.0, 90.0) var angulo_asistencia_frente: float = 25.0
@export_range(0.0, 1.0) var fuerza_asistencia_frente: float = 0.35
## De taco (de espaldas): mucho más ancho y fuerte, porque apuntar de espaldas es difícil.
@export_range(0.0, 180.0) var angulo_asistencia_taco: float = 75.0
@export_range(0.0, 1.0) var fuerza_asistencia_taco: float = 0.9
## [Pudú++] Hacia dónde del arco corrige la asistencia: 0 = al centro (Clásico); 1 = justo al palo. Va a la ESQUINA
## del lado al que apuntas; si apuntas al centro, a la que deja libre el arquero.
@export_range(0.0, 1.0) var hacia_la_esquina: float = 0.0
## [Pudú++] Si el arquero está corrido más de esto (m) hacia un lado, la asistencia va SIEMPRE a la otra esquina
## (nunca directo al arquero), aunque apuntes a su lado.
@export var lado_arquero: float = 0.3


func _asistir(jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	var control := jugador.get_node_or_null("Control")
	if control == null or not control.is_physics_processing():
		return hacia  # la IA apunta sola (al palo libre)
	var arco := jugador.get_tree().get_first_node_in_group("arco") as Node3D
	if arco == null:
		return hacia
	var al_arco: Vector3 = _mira_en_el_arco(jugador, arco, hacia) - jugador.global_position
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
	var extra := fuerza_con_cargas if cargas != null and cargas.tiene_4_cargas else 1.0
	var pelota: RigidBody3D = jugador.pelota()
	if pelota != null and jugador.altura_sobre_pies(pelota) > altura_en_el_aire:
		extra *= fuerza_en_el_aire  # [Pudú++] remate levantado: más rápido
	return extra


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


## [Pudú++] Punto del arco al que ayuda la asistencia: el centro, o hacia la esquina (hacia_la_esquina) del lado al que
## apuntas; si el arquero está corrido a un lado, SIEMPRE la otra esquina. El arco mira hacia +Z: su ancho va en X.
func _mira_en_el_arco(jugador: CharacterBody3D, arco: Node3D, hacia: Vector3) -> Vector3:
	var mira := arco.global_position
	if hacia_la_esquina <= 0.0:
		return mira
	var ancho: float = arco.get("ancho") if arco.get("ancho") != null else 3.0
	var lado := 0.0
	var dz: float = mira.z - jugador.global_position.z
	if absf(hacia.z) > 0.05 and signf(hacia.z) == signf(dz):
		var cruce: float = jugador.global_position.x + hacia.x * dz / hacia.z - mira.x  # dónde cruza la línea del arco
		if absf(cruce) > ancho * 0.1:
			lado = signf(cruce)
	var arquero := jugador.get_tree().get_first_node_in_group("arquero") as Node3D
	var del_arquero: float = arquero.global_position.x - mira.x if arquero != null and arquero != jugador else 0.0
	if absf(del_arquero) > lado_arquero:
		lado = -signf(del_arquero)  # NUNCA al arquero: a la esquina que deja libre (2026-12-14)
	elif lado == 0.0:
		lado = -1.0 if jugador.global_position.x < mira.x else 1.0  # sin azar: la mira no parpadea
	mira.x += lado * ancho * 0.5 * hacia_la_esquina
	return mira
