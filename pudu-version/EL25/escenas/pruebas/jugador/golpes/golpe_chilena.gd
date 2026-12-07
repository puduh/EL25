# golpe_chilena.gd — CHILENA: saltar y, en el aire, saltar otra vez. El jugador se tira de espaldas y patea por
# encima de su cabeza: la pelota sale hacia su ESPALDA (al revés de donde mira). Va en jugador.tscn como Golpes/Chilena
# (jugador.saltar() la intenta con el segundo salto). Gol de chilena = "remate chilena" (puntos_25.gd: 15).
# CARGAS: solo le pega con 4 dominadas seguidas (nodo Cargas, jugador/cargas.gd); sin ellas, se cae. Al intentarla se gastan.
# PUNTO DULCE: la pelota un poco más arriba de la cabeza y apenas delante de la cara. La zona es generosa.
# ASISTENCIA AL ARCO (generosa): si la espalda apunta más o menos al arco, la chilena se corrige hacia el arco y falla menos.
# CAÍDA: siempre termina en el suelo, de espaldas (más rato si falló). La voltereta y la levantada las hace la animación
# de Mixamo (modelo_persona.gd); "inclinacion" en 0 = el código no tumba el cuerpo. Si NO le pegó (sin cargas o sin pelota) puede
# LESIONARSE: camina lento, no corre y no puede hacer chilenas por "segundos_lesion" (jugador.lesionar()).
# Depende de jugador.gd (tirar_al_suelo, lesionar, el nodo Cuerpo para inclinarlo). No emite señales propias:
# el jugador avisa golpeo("chilena") o sin_alcance.
extends GolpeBase

@export_group("Punto dulce (desde los pies del jugador)")
## Altura ideal del centro de la pelota (m). La cabeza llega a ~1,7: un poco más arriba.
@export var altura_ideal: float = 1.95
## Distancia ideal delante de la cara (m).
@export var distancia_ideal: float = 0.15
## Error de distancia y de altura con que el golpe vale 0 (m). Más grande = más fácil.
@export var tolerancia_distancia: float = 0.6
@export var tolerancia_altura: float = 0.6
## Alcance: la pelota tiene que estar a menos de esta distancia horizontal del punto ideal (m)...
@export var alcance: float = 0.9
## ...y entre estas alturas (m desde los pies). Fuera de esto, la patada no la toca.
@export var altura_minima: float = 1.25
@export var altura_maxima: float = 2.7

@export_group("Salida")
## Rapidez de la pelota con calidad perfecta (m/s).
@export var rapidez_chilena: float = 15.0
## Ángulo hacia arriba (grados).
@export var angulo_chilena: float = 4.0
## Con calidad 0, sale con esta parte de la fuerza.
@export_range(0.0, 1.0) var fuerza_minima: float = 0.7
## Con calidad 0, cuánto se puede desviar hacia un lado (grados, al azar).
@export var desvio_maximo: float = 35.0

@export_group("Asistencia al arco (generosa)")
## Si el arco está a menos de estos grados de hacia donde saldría la chilena, se corrige hacia el arco.
@export_range(0.0, 90.0) var angulo_asistencia: float = 60.0
## Cuánto se corrige hacia el arco (1 = justo al centro) y cuánto se achica el desvío por fallar.
@export_range(0.0, 1.0) var fuerza_asistencia: float = 0.85

@export_group("Caída y lesión")
## Grados que el código tira de espaldas el cuerpo entero (90 = acostado). 0 = no lo inclina: la animación de
## Mixamo (Cuerpo/Modelo → Usar Mixamo) ya hace la voltereta y la caída. Súbelo solo si apagas Usar Mixamo.
@export var inclinacion: float = 0.0
## Segundos que tarda en tirarse de espaldas.
@export var tiempo_tirarse: float = 0.2
## Cuánto baja el cuerpo al quedar acostado (m): el centro queda cerca del piso.
@export var bajada: float = 0.65
## Segundos en el suelo si le pegó y si no le pegó (no camina ni golpea). Con la animación de Mixamo, ~0,7 s
## es lo que tarda en rodar y pararse: menos = se mueve antes de terminar de pararse.
@export var segundos_en_el_suelo: float = 0.7
@export var segundos_en_el_suelo_fallo: float = 1.0
## Segundos que tarda en pararse.
@export var segundos_pararse: float = 0.4
## Probabilidad (0 a 1) de lesionarse si NO le pegó a la pelota.
@export_range(0.0, 1.0) var probabilidad_lesion: float = 0.5
## Segundos lesionado: camina lento, no corre y no puede hacer chilenas.
@export var segundos_lesion: float = 10.0
## Rapidez al caminar lesionado (0,6 = 60 % de lo normal).
@export_range(0.1, 1.0) var ritmo_lesionado: float = 0.6

var _jugador: CharacterBody3D
var _cuerpo: Node3D
var _en_chilena: bool = false
var _fallo: bool = false
var _desde_ms: int = 0


func intentar(jugador: CharacterBody3D) -> bool:
	if _en_chilena or jugador.esta_en_el_suelo():
		return false
	if jugador.esta_lesionado():
		motivo_fallo = " (lesionado: no puede)"
		return false
	_jugador = jugador
	_cuerpo = jugador.get_node("Cuerpo")
	_en_chilena = true
	_desde_ms = Time.get_ticks_msec()
	var pelota: RigidBody3D = jugador.pelota()
	# CARGAS (jugador/Cargas): sin las 4 dominadas seguidas, la chilena no le pega y se cae. Al intentarla, se gastan.
	var cargas := jugador.get_node_or_null("Cargas")
	var con_cargas: bool = cargas == null or cargas.tiene_4_cargas
	if cargas != null:
		cargas.gastar()
	_fallo = not con_cargas or not _al_alcance(jugador, pelota)
	if _fallo:
		motivo_fallo = " (sin las 4 cargas: se cae)" if not con_cargas else " (no había pelota)"
		return false
	var ideal: Vector3 = jugador.global_position + jugador.mirando * distancia_ideal
	calidad_ultimo_toque = calidad_del_toque(jugador, pelota, ideal, altura_ideal, tolerancia_distancia, tolerancia_altura)
	ultima_zona = "chilena"
	var hacia: Vector3 = -jugador.mirando  # sale hacia la espalda
	var ayuda := _ayuda_al_arco(jugador, hacia)
	hacia = ayuda.direccion
	var falla := 1.0 - calidad_ultimo_toque
	var desvio: float = desvio_maximo * falla * (1.0 - ayuda.fuerza)
	hacia = hacia.rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * desvio))
	var rapidez := rapidez_chilena * lerpf(1.0, fuerza_minima, falla)
	pelota.golpear(velocidad_con_angulo(hacia, rapidez, angulo_chilena), jugador, "remate chilena")
	return true


func se_puede(jugador: CharacterBody3D) -> bool:
	return not _en_chilena and not jugador.esta_lesionado() and _al_alcance(jugador, jugador.pelota())


## La pelota está donde llega la patada (arriba de la cabeza, cerca de la cara).
func _al_alcance(jugador: CharacterBody3D, pelota: RigidBody3D) -> bool:
	if pelota == null:
		return false
	var altura: float = jugador.altura_sobre_pies(pelota)
	var diferencia: Vector3 = pelota.global_position - (jugador.global_position + jugador.mirando * distancia_ideal)
	diferencia.y = 0.0
	return diferencia.length() <= alcance and altura >= altura_minima and altura <= altura_maxima


## Si el arco queda más o menos hacia donde sale la chilena, la gira hacia el centro del arco.
## Devuelve la dirección y cuánto se ayudó (0 = nada).
func _ayuda_al_arco(jugador: CharacterBody3D, hacia: Vector3) -> Dictionary:
	var arco := jugador.get_tree().get_first_node_in_group("arco") as Node3D
	if arco == null or fuerza_asistencia <= 0.0:
		return {"direccion": hacia, "fuerza": 0.0}
	var al_arco := arco.global_position - jugador.global_position
	al_arco.y = 0.0
	var angulo := hacia.signed_angle_to(al_arco.normalized(), Vector3.UP)
	if absf(angulo) > deg_to_rad(angulo_asistencia):
		return {"direccion": hacia, "fuerza": 0.0}
	return {"direccion": hacia.rotated(Vector3.UP, angulo * fuerza_asistencia), "fuerza": fuerza_asistencia}


func _physics_process(delta: float) -> void:
	if _cuerpo == null:
		return
	var ahora := Time.get_ticks_msec()
	if _en_chilena:
		# En el aire: se tira de espaldas. Al tocar el piso queda acostado (y quizás lesionado).
		_inclinar(move_toward(_cuerpo.rotation.x, deg_to_rad(inclinacion), deg_to_rad(inclinacion) / maxf(tiempo_tirarse, 0.05) * delta))
		if _jugador.is_on_floor() and ahora - _desde_ms > 150:
			_en_chilena = false
			var segundos := segundos_en_el_suelo_fallo if _fallo else segundos_en_el_suelo
			_jugador.tirar_al_suelo(segundos)
			if _fallo and randf() < probabilidad_lesion:
				_jugador.lesionar(segundos_lesion, ritmo_lesionado)
	elif _cuerpo.rotation.x > 0.0 and not _jugador.esta_en_el_suelo():
		# Ya no está tirado (pasó el tiempo, o lo colocaron en su lugar): se para de a poco.
		_inclinar(move_toward(_cuerpo.rotation.x, 0.0, deg_to_rad(inclinacion) / maxf(segundos_pararse, 0.05) * delta))


## Inclina el cuerpo hacia atrás (radianes) y lo baja en la misma proporción (acostado = "bajada" más abajo).
func _inclinar(angulo: float) -> void:
	_cuerpo.rotation.x = angulo
	var parte := clampf(angulo / deg_to_rad(inclinacion), 0.0, 1.0) if inclinacion > 0.0 else 0.0
	_cuerpo.position.y = -bajada * parte
