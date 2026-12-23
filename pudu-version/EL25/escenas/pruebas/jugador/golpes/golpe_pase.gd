# golpe_pase.gd — Pase (botón L): de pie, rodilla, taco o cabeza. Punto dulce y zonas: golpe_dirigido.gd.
# GLOBO (variante "globo"): mantener Pase y apretar Dominar cerca de la pelota = pase alto: siempre sube sobre la
# cabeza de cualquiera (altura_globo) y la carga de Pase elige qué tan lejos cae. Lo arma el Control.
# ASISTENCIA (no automática): si apuntas cerca de un compañero de cancha (no al arquero), el pase se corrige un poco hacia él.
extends GolpeDirigido

@export_group("Salida")
## Rapidez de salida con calidad perfecta y carga máxima (m/s).
@export var rapidez_pase: float = 11.0
## Ángulo hacia arriba (grados). 0 = a ras de piso.
@export var angulo_pase: float = 12.0
## Pase de cabeza: rapidez (m/s) y ángulo (grados).
@export var rapidez_pase_cabeza: float = 9.5
@export var angulo_pase_cabeza: float = 15.0

@export_group("Globo")
## Cuánto sube el globo sobre el punto donde se le pega (m), con o sin carga. 3,3 = pasa bien alto sobre la cabeza
## de cualquier jugador (1,7–1,8 m): el que recibe tiene que acomodarse para dominar o cabecear.
@export var altura_globo: float = 3.3
## Dónde cae (m desde el que lo tira): sin carga y con carga máxima. La carga elige la distancia, no la altura.
@export var distancia_globo_corta: float = 3.0
@export var distancia_globo_larga: float = 9.0
## [Pudú++] GLOBO APUNTADO: encendido = el globo va justo a los pies del compañero al que apuntas (dentro de
## "angulo_globo"); si apuntas al arco, cae dentro del arco pasando sobre el arquero. Si no hay a quién, usa la carga.
## Apagado = el globo de siempre (Clásico).
@export var globo_apuntado: bool = false
@export_range(0.0, 90.0) var angulo_globo: float = 45.0
## Metros detrás de la línea del arco donde cae el globo al arco (dentro del arco, pasado el arquero).
@export var fondo_globo_arco: float = 0.6
## [Pudú++] GLOBO LISTO PARA PATEAR: al compañero, el globo baja a esta distancia DELANTE de él (m, del lado del que
## tira) y llega a esta altura (m sobre el piso): justo en su zona de volea para rematar o pasar. 0 y 0 = a sus pies.
@export var distancia_recepcion: float = 0.0
@export var altura_recepcion: float = 0.0

@export_group("Asistencia (no es automática)")
## Si un compañero de cancha (no el arquero) está a menos de estos grados de donde apuntas, el pase se corrige
## hacia él. Más allá no ayuda: tienes que mirar más o menos hacia él. 0 = sin ayuda.
@export_range(0.0, 90.0) var angulo_asistencia: float = 35.0
## Cuánto se corrige hacia el compañero: 0 = nada, 1 = justo a él. Lo que falla el punto dulce se suma igual.
@export_range(0.0, 1.0) var fuerza_asistencia: float = 0.85
## [+turbo] Pase ADELANTADO: 1 = apunta a donde va a estar el compañero cuando llegue la pelota; 0 = a donde está ahora.
@export_range(0.0, 1.0) var adelanto_asistencia: float = 0.0
## Lo más que se adelanta (segundos de carrera del compañero).
@export var adelanto_maximo: float = 0.6

var _distancia_globo: float = -1.0  # [Pudú++] distancia del globo apuntado (−1 = la elige la carga)
var _llegada_globo: float = 0.0  # [Pudú++] altura de llegada del globo apuntado respecto de donde se le pega (m)


func _salida(zona: String) -> Vector2:
	var salida := Vector2(rapidez_pase, angulo_pase)
	if zona == "frente":
		salida = Vector2(rapidez_pase_cabeza, angulo_pase_cabeza)
	if variante == "globo":
		# Subida fija (altura_globo) y la carga elige la distancia. golpe_dirigido después multiplica la
		# rapidez por la carga (fuerza_sin_carga…1): aquí se divide por lo mismo para que no cambie la altura.
		var la_pelota := get_tree().get_first_node_in_group("pelota") as RigidBody3D
		var g := gravedad_de(la_pelota)
		var subida := sqrt(2.0 * g * altura_globo)
		var distancia := _distancia_globo if _distancia_globo > 0.0 else lerpf(distancia_globo_corta, distancia_globo_larga, carga)
		# Tiempo de vuelo hasta llegar a la altura pedida (_llegada_globo; 0 = la misma de donde salió).
		var vuelo := (subida + sqrt(maxf(subida * subida - 2.0 * g * _llegada_globo, 0.0))) / g
		var avance := distancia / vuelo
		if _exacto() and la_pelota.linear_damp > 0.0:
			avance = _avance_con_freno(subida, g, la_pelota.linear_damp, distancia)  # apuntado: cuenta el freno del aire
		var compensar := lerpf(fuerza_sin_carga, 1.0, carga)
		if _exacto():
			compensar *= lerpf(1.0, fuerza_minima, 1.0 - calidad_ultimo_toque)  # apuntado: cae justo donde va
		salida = Vector2(Vector2(avance, subida).length() / compensar, rad_to_deg(atan2(subida, avance)))
	return salida


## ASISTENCIA: busca el compañero de cancha (grupo "jugadores", no el arquero) más cerca de donde apuntas,
## dentro de angulo_asistencia, y gira el pase una parte (fuerza_asistencia) hacia él.
func _asistir(jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	_distancia_globo = -1.0
	_llegada_globo = 0.0
	if variante == "globo" and globo_apuntado:
		return _apuntar_globo(jugador, hacia)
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
		if adelanto_asistencia > 0.0:
			var viaje := minf(a_el.length() / maxf(rapidez_pase, 1.0), adelanto_maximo)
			a_el += Vector3(otro.velocity.x, 0.0, otro.velocity.z) * viaje * adelanto_asistencia
		var angulo := hacia.signed_angle_to(a_el.normalized(), Vector3.UP)
		if absf(angulo) < mejor_angulo:
			mejor_angulo = absf(angulo)
			corregido = hacia.rotated(Vector3.UP, angulo * fuerza_asistencia)
	return corregido


## [Pudú++] GLOBO APUNTADO: el compañero de cancha más cerca de donde apuntas (dentro de angulo_globo) → justo a él;
## si no hay y apuntas al arco → dentro del arco, sobre el arquero. Anota la distancia (_distancia_globo).
func _apuntar_globo(jugador: CharacterBody3D, hacia: Vector3) -> Vector3:
	var mejor_angulo := deg_to_rad(angulo_globo)
	var destino := Vector3.INF
	for otro in jugador.get_tree().get_nodes_in_group("jugadores"):
		if otro == jugador or otro.al_arco:
			continue
		var a_el: Vector3 = otro.global_position - jugador.global_position
		a_el.y = 0.0
		if a_el.length() > 1.5 and absf(hacia.signed_angle_to(a_el, Vector3.UP)) < mejor_angulo:
			mejor_angulo = absf(hacia.signed_angle_to(a_el, Vector3.UP))
			var al_que_tira: Vector3 = -a_el.normalized()
			destino = otro.global_position + al_que_tira * distancia_recepcion
			var pelota: RigidBody3D = jugador.pelota()
			if altura_recepcion > 0.0 and pelota != null:
				_llegada_globo = altura_recepcion - jugador.altura_sobre_pies(pelota)
	if destino == Vector3.INF:
		var arco := jugador.get_tree().get_first_node_in_group("arco") as Node3D
		if arco != null:
			var al_arco: Vector3 = arco.global_position - jugador.global_position
			al_arco.y = 0.0
			if al_arco.length() > 1.5 and absf(hacia.signed_angle_to(al_arco, Vector3.UP)) < deg_to_rad(angulo_globo):
				destino = arco.global_position + al_arco.normalized() * fondo_globo_arco
				_llegada_globo = 0.0
	if destino == Vector3.INF:
		return hacia
	var desde: Vector3 = jugador.pelota().global_position if jugador.pelota() != null else jugador.global_position
	var plano := destino - desde
	plano.y = 0.0
	_distancia_globo = plano.length()
	return plano.normalized()


## [Pudú++] El globo apuntado sale exacto: sin desvío al azar y a la distancia justa.
func _exacto() -> bool:
	return variante == "globo" and _distancia_globo > 0.0


## [Pudú++] Rapidez horizontal para que el globo, frenado por el aire (linear_damp de la pelota: la velocidad se achica
## como e^(−k·t)), llegue a "distancia" justo cuando baja a la altura pedida (_llegada_globo). Se simula el vuelo.
func _avance_con_freno(subida: float, g: float, k: float, distancia: float) -> float:
	var paso := 1.0 / 120.0
	var t := 0.0
	var y := 0.0
	var vy := subida
	while t < 10.0:
		vy = (vy - g * paso) * (1.0 - k * paso)
		y += vy * paso
		t += paso
		if vy < 0.0 and y <= _llegada_globo:
			break
	return distancia * k / (1.0 - exp(-k * t))
