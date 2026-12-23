# golpe_chilena.gd — CHILENA: desde el piso, MANTENER REMATE + APRETAR SALTAR (control_teclado_mando.gd → jugador.chilena()).
# LARGO (~200 líneas): secuencia + salida asistida de la chilena. En la versión base: la salida asistida (_velocidad_de_salida) en su propio script.
# El jugador se da vuelta en el aire y patea por encima de su cabeza: la pelota sale FUERTE hacia su ESPALDA.
# Va en jugador.tscn como Golpes/Chilena. Gol de chilena = "remate chilena" (puntos_25.gd: 15).
# SECUENCIA (la marca la animación de Mixamo "chilena", que se pide con la señal "empezo"):
#   empezar() → se agacha → despega (la animación sube el cuerpo) → PATADA (ventana: la pelota que entre al
#   alcance en esos instantes sale) → cae de espaldas al piso → rueda y se para. Mientras, no camina ni golpea.
# CARGAS: solo le pega con 3 dominadas seguidas (nodo Cargas, jugador/cargas.gd, "maximo"); sin ellas, se cae. Al empezar se gastan.
# PUNTO DULCE: la pelota donde llega el pie en la patada (sobre la cabeza, un poco delante).
# ZONA Y VENTANA ASISTIDAS (2026-12-08): la zona de patada (alcance, alturas) y la ventana de tiempo (patada_desde/hasta)
# son más grandes que el pie real, para que sea fácil conectarla. Para hacerla más difícil, achicar esos valores.
# ASISTENCIA (generosa): sale fuerte hacia la espalda; si el arco está más o menos detrás, apunta DENTRO del arco, a la
# ESQUINA ALTA que deja libre el arquero (2026-12-08: antes iba a media altura y cerca del centro, y el arquero IA las atajaba casi todas).
# Mientras dura, la pelota NO choca con el cuerpo físico del jugador (si no, rebotaba en su cabeza y salía hacia arriba).
# Si NO le pegó (sin cargas o sin pelota) puede LESIONARSE: camina lento, no corre y no puede hacer chilenas
# por "segundos_lesion" (jugador.lesionar()).
# Depende de jugador.gd (tirar_al_suelo, lesionar, intentar_golpe). Señal propia: empezo (la escucha modelo_kurt.gd).
# El jugador avisa golpeo("chilena") al patear o sin_alcance si no le pegó.
extends GolpeBase

@export_group("Punto dulce (desde los pies del jugador)")
## Altura ideal del centro de la pelota (m): donde llega el pie en la patada (sobre la cabeza).
@export var altura_ideal: float = 1.8
## Distancia ideal delante del jugador (m).
@export var distancia_ideal: float = 0.1
## Error de distancia y de altura con que el golpe vale 0 (m). Más grande = más fácil.
@export var tolerancia_distancia: float = 0.6
@export var tolerancia_altura: float = 0.6
## Alcance: la pelota tiene que estar a menos de esta distancia horizontal del punto ideal (m)...
@export var alcance: float = 1.3
## ...y entre estas alturas (m desde los pies). Fuera de esto, la patada no la toca.
@export var altura_minima: float = 0.9
@export var altura_maxima: float = 3.0

@export_group("Salida")
## Rapidez de la pelota con calidad perfecta (m/s).
@export var rapidez_chilena: float = 17.0
## Ángulo hacia arriba (grados) cuando NO va asistida al arco. 0 = recta hacia la espalda.
@export var angulo_chilena: float = 0.0
## Con calidad 0, sale con esta parte de la fuerza.
@export_range(0.0, 1.0) var fuerza_minima: float = 0.7
## Con calidad 0, cuánto se puede desviar hacia un lado (grados, al azar).
@export var desvio_maximo: float = 32.0

@export_group("Asistencia al arco (generosa)")
## Si el arco está a menos de estos grados de la espalda del jugador, la chilena apunta DENTRO del arco.
@export_range(0.0, 90.0) var angulo_asistencia: float = 40.0
## Cuánto se corrige hacia el arco (1 = justo al punto de mira) y cuánto se achica el desvío por fallar.
@export_range(0.0, 1.0) var fuerza_asistencia: float = 0.6
## Altura a la que apunta dentro del arco (0 = piso, 1 = travesaño).
@export_range(0.0, 1.0) var altura_en_el_arco: float = 0.8
## Cuánto se abre hacia la ESQUINA que deja libre el arquero: 0 = al centro; 1 = justo al palo.
@export_range(0.0, 1.0) var hacia_el_palo: float = 0.9

@export_group("Secuencia (segundos de la animación de Mixamo)")
## Segundo de la animación desde el que empieza (se agacha para saltar) y su velocidad (1 = normal; menos = más lento).
@export var inicio_animacion: float = 0.3
@export var velocidad_animacion: float = 1.0
## Segundo de la animación en que despega del piso.
@export var momento_despegue: float = 0.56
## Saltito extra del cuerpo físico al despegar (m/s hacia arriba). 0 = no salta: la animación ya sube y baja el
## cuerpo hasta el piso (si se sube, el modelo cae "en el aire" porque la animación llega al piso antes).
@export var salto_chilena: float = 0.0
## Ventana de la patada (segundos de la animación): la pelota que esté al alcance en ese rato, sale.
## Asistida: el pie real pasa entre 0,78 y 1,0; se abrió a 0,66–1,2 para que el timing perdone más.
@export var patada_desde: float = 0.66
@export var patada_hasta: float = 1.2
## Segundo de la animación en que ya está de pie y puede moverse otra vez.
@export var momento_de_pie: float = 2.55
## Si falló (no le pegó), queda estos segundos más en el suelo.
@export var segundos_extra_fallo: float = 0.4

@export_group("Lesión")
## Probabilidad (0 a 1) de lesionarse si NO le pegó a la pelota.
@export_range(0.0, 1.0) var probabilidad_lesion: float = 0.5
## Segundos lesionado: camina lento, no corre y no puede hacer chilenas.
@export var segundos_lesion: float = 10.0
## Rapidez al caminar lesionado (0,6 = 60 % de lo normal).
@export_range(0.1, 1.0) var ritmo_lesionado: float = 0.6

## Empezó una chilena: la animación debe partir en "desde" segundos con esta "velocidad".
signal empezo(desde: float, velocidad: float)

var _jugador: CharacterBody3D
var _en_chilena: bool = false
var _con_cargas: bool = false
var _pateo: bool = false  # ya le pegó (o ya pasó la ventana)
var _despego: bool = false
var _desde_ms: int = 0


## Mantener Remate + Saltar (jugador.chilena()). Empieza la secuencia si está en el piso y puede.
## Devuelve true si empezó.
func empezar(jugador: CharacterBody3D) -> bool:
	if _en_chilena or not jugador.is_on_floor() or jugador.esta_en_el_suelo() or jugador.esta_lesionado():
		return false
	_jugador = jugador
	_en_chilena = true
	_pateo = false
	_despego = false
	_desde_ms = Time.get_ticks_msec()
	# CARGAS (jugador/Cargas): sin las 3 dominadas seguidas, la chilena no le pega y se cae. Al empezarla, se gastan.
	var cargas := jugador.get_node_or_null("Cargas")
	_con_cargas = cargas == null or cargas.maximo <= 0 or cargas.tiene_4_cargas  # maximo 0 (+turbo): no pide dominadas
	if cargas != null:
		cargas.gastar()
	jugador.tirar_al_suelo(_segundos_hasta(momento_de_pie))  # quieto hasta pararse
	_chocar_con_la_pelota(false)
	empezo.emit(inicio_animacion, velocidad_animacion)
	return true


## La patada: la llama jugador.intentar_golpe("Chilena") desde la ventana de patada. True = le pegó.
func intentar(jugador: CharacterBody3D) -> bool:
	if not _en_chilena or _pateo:
		return false
	var pelota: RigidBody3D = jugador.pelota()
	if not _con_cargas:
		motivo_fallo = " (sin las cargas: se cae)"
		return false
	if not _al_alcance(jugador, pelota):
		motivo_fallo = " (no había pelota)"
		return false
	_pateo = true
	var ideal: Vector3 = jugador.global_position + jugador.mirando * distancia_ideal
	calidad_ultimo_toque = calidad_del_toque(jugador, pelota, ideal, altura_ideal, tolerancia_distancia, tolerancia_altura)
	ultima_zona = "chilena"
	var falla := 1.0 - calidad_ultimo_toque
	var rapidez := rapidez_chilena * lerpf(1.0, fuerza_minima, falla)
	pelota.golpear(_velocidad_de_salida(jugador, pelota, rapidez, falla), jugador, "remate chilena")
	return true


func se_puede(jugador: CharacterBody3D) -> bool:
	return _en_chilena and not _pateo and _con_cargas and _al_alcance(jugador, jugador.pelota())


## Está haciendo la chilena (desde que aprieta hasta que se para).
func en_chilena() -> bool:
	return _en_chilena


## Segundos reales desde que empieza hasta ese segundo de la animación.
func _segundos_hasta(segundo_animacion: float) -> float:
	return maxf(segundo_animacion - inicio_animacion, 0.0) / maxf(velocidad_animacion, 0.05)


func _physics_process(_delta: float) -> void:
	if not _en_chilena:
		return
	var t := (Time.get_ticks_msec() - _desde_ms) / 1000.0
	if not _despego and t >= _segundos_hasta(momento_despegue):
		_despego = true
		if salto_chilena > 0.0:
			_jugador.velocity.y = salto_chilena
	if not _pateo and t >= _segundos_hasta(patada_desde):
		# Ventana de patada: le pega apenas la pelota entra al alcance. Al cerrarse, falló.
		if _con_cargas and _al_alcance(_jugador, _jugador.pelota()):
			_jugador.intentar_golpe("Chilena")
		elif t >= _segundos_hasta(patada_hasta):
			_jugador.intentar_golpe("Chilena")  # no le pega: avisa sin_alcance
			_pateo = true
			_jugador.tirar_al_suelo(_segundos_hasta(momento_de_pie) - t + segundos_extra_fallo)
			if randf() < probabilidad_lesion:
				_jugador.lesionar(segundos_lesion, ritmo_lesionado)
	if t >= _segundos_hasta(momento_de_pie):
		_en_chilena = false
		_chocar_con_la_pelota(true)


## Durante la chilena el cuerpo físico del jugador sigue parado (la voltereta es solo la animación): si la pelota
## chocara con él, la patada rebotaría en su cabeza y saldría hacia ARRIBA. Por eso, mientras dura, no chocan.
func _chocar_con_la_pelota(chocan: bool) -> void:
	var pelota: RigidBody3D = _jugador.pelota()
	if pelota == null:
		return
	for nombre in ["Pies", "CuerpoFisico"]:
		var parte := _jugador.get_node_or_null(nombre) as PhysicsBody3D
		if parte == null:
			continue
		if chocan:
			pelota.remove_collision_exception_with(parte)
		else:
			pelota.add_collision_exception_with(parte)


## La pelota está donde llega la patada (sobre la cabeza, un poco delante).
func _al_alcance(jugador: CharacterBody3D, pelota: RigidBody3D) -> bool:
	if pelota == null:
		return false
	var altura: float = jugador.altura_sobre_pies(pelota)
	var diferencia: Vector3 = pelota.global_position - (jugador.global_position + jugador.mirando * distancia_ideal)
	diferencia.y = 0.0
	return diferencia.length() <= alcance and altura >= altura_minima and altura <= altura_maxima


## Velocidad de salida: hacia la ESPALDA, fuerte y baja. Si el arco está más o menos detrás (angulo_asistencia),
## apunta a un punto DENTRO del arco (compensando la caída por la gravedad). "falla" (0 a 1) agrega desvío.
func _velocidad_de_salida(jugador: CharacterBody3D, pelota: RigidBody3D, rapidez: float, falla: float) -> Vector3:
	var espalda: Vector3 = -jugador.mirando
	var arco := jugador.get_tree().get_first_node_in_group("arco") as Node3D
	var ayuda := 0.0
	var mira := Vector3.ZERO
	if arco != null and fuerza_asistencia > 0.0:
		var ancho: float = arco.get("ancho") if arco.get("ancho") != null else 3.0
		var alto: float = arco.get("alto") if arco.get("alto") != null else 2.0
		mira = arco.global_position
		var lado := _lado_libre(jugador, mira.x)  # el arco mira hacia +Z: su ancho va en X
		mira.x += lado * ancho * 0.5 * hacia_el_palo
		mira.y += alto * altura_en_el_arco
		var al_arco := mira - jugador.global_position
		al_arco.y = 0.0
		if absf(espalda.signed_angle_to(al_arco.normalized(), Vector3.UP)) <= deg_to_rad(angulo_asistencia):
			ayuda = fuerza_asistencia
	var hacia := espalda
	var subida := tan(deg_to_rad(angulo_chilena))
	if ayuda > 0.0:
		var al_arco := mira - pelota.global_position
		var plano := Vector3(al_arco.x, 0.0, al_arco.z)
		hacia = espalda.slerp(plano.normalized(), ayuda).normalized()
		# Subida justa para llegar a la altura de mira: dy/d + g·d / (2·v²) (la pelota cae en el vuelo).
		var d := plano.length()
		subida = lerpf(subida, al_arco.y / d + gravedad_de(pelota) * d / (2.0 * rapidez * rapidez), ayuda)
	var desvio: float = desvio_maximo * falla * (1.0 - ayuda)
	hacia = hacia.rotated(Vector3.UP, deg_to_rad(randf_range(-1.0, 1.0) * desvio))
	return (hacia + Vector3.UP * subida).normalized() * rapidez


## Lado del arco al que va la chilena (+1 o −1 en X): el que deja libre el arquero (lejos de él).
## Si el arquero está justo al centro (o no hay), el lado donde está el jugador; si también está al centro, al azar.
func _lado_libre(jugador: CharacterBody3D, centro_x: float) -> float:
	var arquero := jugador.get_tree().get_first_node_in_group("arquero") as Node3D
	if arquero != null and arquero != jugador:
		var del_arquero := arquero.global_position.x - centro_x
		if absf(del_arquero) > 0.15:
			return -signf(del_arquero)
	var del_jugador := jugador.global_position.x - centro_x
	if absf(del_jugador) > 0.15:
		return signf(del_jugador)
	return 1.0 if randf() < 0.5 else -1.0
