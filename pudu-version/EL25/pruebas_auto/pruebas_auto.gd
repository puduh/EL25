# pruebas_auto.gd — PRUEBAS AUTOMÁTICAS: arma la escena de juego (Testing3d), juega sola unos segundos y
# LARGO (~500 líneas): se acepta porque son pruebas (no son parte del juego) y cada una es corta e independiente. Si crece mucho: separar en un archivo por tema dentro de pruebas_auto/.
# revisa que lo importante siga funcionando (levantar, buffer, doble toque, puntos, quemar, saque).
# Cómo usarla: abrir pruebas_auto/pruebas_auto.tscn y apretar F6. El resultado sale en pantalla y en Salida.
# Sin pantalla (Claude, antes de cada commit): Godot --headless res://pruebas_auto/pruebas_auto.tscn
#   (en dos mitades a la vez, más rápido: agregar  -- --parte=1  en una ventana y  -- --parte=2  en otra)
#   → al terminar cierra Godot; el código de salida es la cantidad de pruebas que fallaron (0 = todo bien).
# No es parte del juego: no la usa ninguna otra escena. Cuando una regla cambia A PROPÓSITO, se cambia aquí.
# AISLADA: para quitarlas basta borrar la carpeta pruebas_auto/ (desde Godot) y el párrafo "Pruebas automáticas"
# de CLAUDE.md. Nada del juego depende de ellas.
extends Node

const ESCENA := preload("res://Testing3d.tscn")

## Altura de la cabeza del jugador (m desde los pies): levantar en el punto dulce debe pasarla.
@export var altura_cabeza: float = 1.70
## Altura del pecho (m desde los pies): levantar siempre debe llegar aquí.
@export var altura_pecho: float = 1.30

var _nivel: Node
var _pj: CharacterBody3D
var _arquero: CharacterBody3D
var _pelota: RigidBody3D
var _arbitro: Node
var _puntos: Node
var _fallas: int = 0
var _piso: float = 0.0  # altura de los pies del jugador parado (se mide al empezar)
var _texto: Label


func _ready() -> void:
	_texto = Label.new()
	_texto.position = Vector2(20, 20)
	_texto.add_theme_font_size_override("font_size", 22)
	var capa := CanvasLayer.new()
	capa.layer = 10
	capa.add_child(_texto)
	add_child(capa)
	_nivel = ESCENA.instantiate()
	_nivel.get_node("pj4").free()  # las pruebas de siempre son con 3 jugadores (P4 se cruzaría en los pases de prueba)
	_nivel.get_node("PantallaFinal").activa = false  # que llegar a 25 en una prueba no congele el juego
	for nombre in ["pj", "pj2", "pj3"]:  # las pruebas de siempre son sin IA; las de IA la prenden ellas
		_nivel.get_node(nombre + "/IA").activa = false
	add_child(_nivel)
	_pj = _nivel.get_node("pj")
	_arquero = _nivel.get_node("pj3")
	_arbitro = _nivel.get_node("Arbitro")
	_puntos = _nivel.get_node("Puntos")
	_arbitro.reiniciar_en_falta = false  # para que una falta no mueva a los jugadores entre pruebas
	_correr.call_deferred()


func _correr() -> void:
	await _esperar(40)
	_pelota = get_tree().get_first_node_in_group("pelota")
	_arquero.soltar_pelota()  # el juego empieza con la pelota en las manos del arquero; las pruebas la quieren suelta
	_piso = _pj.global_position.y - _pj.media_altura
	_anotar("PRUEBAS AUTOMÁTICAS")
	var args := OS.get_cmdline_user_args()
	if not "--parte=2" in args:
		await _parte_1()
	if not "--parte=1" in args:
		await _parte_2()
	_anotar("\nRESULTADO: %s" % ("TODO BIEN ✔" if _fallas == 0 else "%d FALLARON ✘" % _fallas))
	if DisplayServer.get_name() == "headless":
		get_tree().quit(_fallas)


func _parte_1() -> void:
	await _limpiar()
	_revisar("Levantar en el punto dulce pasa sobre la cabeza", await _levantar(Vector3(0, 0, -0.45)) >= altura_cabeza)
	await _limpiar()
	_revisar("Levantar de costado llega al menos al pecho", await _levantar(Vector3(0.58, 0, -0.16)) >= altura_pecho)
	await _limpiar()
	_revisar("Buffer: K apretado antes de tiempo sale solo", await _buffer())
	await _limpiar()
	_revisar("Doble toque (toque, piso, toque) es falta", await _doble_toque())
	await _limpiar()
	_revisar("Gol de cabeza suma 10; normal y volea, 5 (es el mismo gol)", _goles(0, ["remate frente", "remate pies", "remate volea"]) == [10, 5, 5])
	await _limpiar()
	_revisar("Del 20 en adelante: normal 1, cabeza y taco 2, la chilena gana; cualquier gol puede llegar a 25", _goles(20, ["remate pies"]) == [1] and _goles(20, ["remate volea"]) == [1] and _goles(20, ["remate frente"]) == [2] and _goles(20, ["taco"]) == [2] and _goles(20, ["remate chilena"]) == [5] and _goles(22, ["remate chilena"]) == [3] and _goles(23, ["taco"]) == [2] and _goles(24, ["taco"]) == [1] and _goles(24, ["remate pies"]) == [1] and _goles(24, ["remate chilena"]) == [1])
	await _limpiar()
	_revisar("Antes del 20, solo la chilena pasa de 20: en 15, cualquier gol vale 5 y la chilena llega a 25", _goles(15, ["remate frente"]) == [5] and _goles(15, ["taco"]) == [5] and _goles(15, ["remate pies"]) == [5] and _goles(18, ["remate pies"]) == [2] and _goles(15, ["remate chilena"]) == [10] and _goles(5, ["remate chilena"]) == [15])
	await _limpiar()
	_revisar("El autor del gol es el de ESTE gol (no el del anterior)", _autor_del_gol())
	await _limpiar()
	_revisar("Entre jugadas (después de un gol) el arquero no toma la pelota: no se le devuelve al lanzarla", await _manos_cerradas())
	await _limpiar()
	_revisar("Falta: el juego se congela un momento y sigue solo, con el culpable al arco", await _pausa_de_falta())
	await _limpiar()
	_revisar("Quemar solo del 15 al 24", await _quemar())
	await _limpiar()
	_revisar("Arquero con la pelota: pase = saque", await _saque())
	await _limpiar()
	_revisar("Saque con Atajar apretado: la pelota no vuelve a sus manos", await _saque_sin_volver())
	await _limpiar()
	_revisar("El arquero no hace faltas (sin aviso ni reinicio)", await _arquero_sin_faltas())
	await _limpiar()
	_revisar("El arquero la toma (después de picar): cadena en 0 y último toque nulo", _atajada_reinicia_cadena())
	await _limpiar()
	var volea := [await _volea(0.95), await _volea(1.1), await _volea(1.25)]
	_anotar("   (volea a 0,95 / 1,1 / 1,25 m: calidad %d / %d / %d %%)" % [volea[0] * 100, volea[1] * 100, volea[2] * 100])
	await _limpiar()
	_revisar("Volea en el medio de la zona rosada sale casi perfecta", volea[1] >= 0.9)
	await _limpiar()
	_revisar("Saltando: remate de cabeza (frente) en el aire", await _cabezazo_saltando("Remate"))
	await _limpiar()
	_revisar("Saltando: pase de cabeza (frente) en el aire", await _cabezazo_saltando("Pase"))
	await _limpiar()
	_revisar("Chilena: saltar en el aire ya no es chilena; mantener remate + saltar sí (sin pelota: queda tirado y se puede lesionar, cruz roja)", await _chilena_fallida())
	await _limpiar()
	_revisar("Chilena con las 3 cargas, de espaldas al arco: sale fuerte hacia la espalda, con fulgor, y es gol de chilena", await _chilena_gol(true))
	await _limpiar()
	_revisar("Chilena SIN las cargas: con la pelota sobre la cabeza igual no le pega y se cae", await _chilena_gol(false))
	await _limpiar()
	_revisar("Chilena asistida: pelota 1 m más lejos y pateando tarde (fuera de la zona y ventana antiguas) igual conecta hacia la espalda (ya no es gol seguro: menos asistencia)", await _chilena_gol(true, true))
	await _limpiar()
	_revisar("Cargas: 3 dominadas seguidas = chilena lista; si la pelota toca el piso se pierden", await _cargas())
	await _limpiar()
	_revisar("Remate con las cargas: sale más fuerte y con fulgor; sin cargas, sin fulgor", await _remate_cargas())
	await _limpiar()
	_revisar("Globo: mantener pase + apretar dominar = pase alto (pasa sobre la cabeza), y uno solo", await _globo())
	await _limpiar()
	_revisar("Toque perfecto destella y toque malo no", await _destello())


func _parte_2() -> void:
	await _limpiar()
	_revisar("Modos: +turbo corre más que Pudú++ y Pudú++ más que el Clásico, con 1 carga para la chilena en Pudú++ y ninguna en +turbo", _modos())
	await _limpiar()
	_revisar("+turbo: nadie le pega dos veces seguidas (en Clásico sí se puede); un roce no cuenta y si la toca otro, vale", _un_toque())
	await _limpiar()
	_revisar("+turbo: el timing manda (justo = 100 %, muy antes o muy después = 0); en Clásico no cambia nada", await _timing())
	await _limpiar()
	_revisar("+turbo: el pase va adelantado hacia donde corre el compañero", await _pase_adelantado())
	_revisar("Pelotas: la Clásica queda igual; la de playa bota más y pesa menos, con otra piel", _pelotas())
	await _limpiar()
	_revisar("La tocó un transeúnte o el perro: se corta la cadena y no hay doble toque", await _toque_de_la_calle())
	await _limpiar()
	_revisar("Flecha de la pelota: encima si se ve y en el borde de la pantalla si se sale", await _flecha_pelota())
	await _limpiar()
	_revisar("IA: levanta la pelota y le da un pase al compañero", await _ia_levanta_y_pasa())
	await _limpiar()
	_revisar("IA arquero: ataja un tiro recto y hace el saque", await _ia_arquero())
	await _limpiar()
	_revisar("Giro suave: media vuelta no es de golpe, pero termina en ~0,25 s", await _giro_suave())
	await _limpiar()
	_revisar("Fijar mirada (Atajar fuera del arco): camina hacia atrás sin girar", await _fijar_mirada())
	await _limpiar()
	_revisar("Arquero: salto + lado = se tira y la toma en el aire", await _estirada())
	await _limpiar()
	_revisar("Correr: Shift izquierdo = P1 corre (velocidad_correr) y P2 no", await _piquero())
	await _limpiar()
	_revisar("Estamina: después de ~1,3 s corriendo vuelve a caminar", await _estamina())
	await _limpiar()
	_revisar("Asistencia de pase: se corrige hacia un compañero, no hacia el arquero", await _asistencia())
	await _limpiar()
	_revisar("Asistencia de remate al arco: de frente un poco, de taco casi justo al arco", await _asistencia_remate())
	await _limpiar()
	_revisar("Taco al soltar: cargando se mueve y gira libre (también hacia atrás); soltar tirando hacia atrás = taco", await _taco_al_soltar())
	await _limpiar()
	_revisar("Taco corriendo con stick: pasa la pelota, tira atrás 0,2 s antes de soltar (ya girando) y sale taco", await _taco_corriendo(true))
	await _limpiar()
	_revisar("Taco corriendo con teclado (S): igual sale taco", await _taco_corriendo(false))
	await _limpiar()
	_revisar("Taco con dos botones: manteniendo Pase, Atajar = taco hacia la espalda (aunque la pelota esté adelante) y con fuerza", await _taco_dos_botones())
	await _limpiar()
	_revisar("Fuera más atrás: la zona se corre detrás de la línea lo que diga Retroceso Fuera", _fuera_atras())
	await _limpiar()
	_revisar("Giro fino con teclado: un toque corto gira un poco y se queda ahí (no solo 8 direcciones)", await _giro_fino())
	await _limpiar()
	_revisar("Mando: X del mando 1 = pase de P1; del mando 2 = pase de P2; gatillo RT = correr", await _mando())
	await _limpiar()
	_revisar("Cámaras: F2 y Select del mando pasan a la siguiente cámara", await _camaras())
	await _limpiar()
	_revisar("Ayudas: Retroceso apaga y prende el panel de texto y las zonas de colores", await _ayudas())
	await _limpiar()
	_revisar("Primera persona: el stick derecho del mando 1 gira la cámara 1A (y W sigue a la cámara)", await _primera_persona())
	await _limpiar()
	_revisar("Arquero: si la tira afuera no hace falta ni reinicia: el juego sigue", await _arquero_fuera())
	await _limpiar()
	_revisar("Mando: gatillo LT = atajar", _lt_atajar())
	await _limpiar()
	_revisar("Partida custom: las camisetas no se repiten, cada uno sale como lo armó y el que perdió las dominadas empieza al arco", await _partida_custom())


# ---------------------------------------------------------------- Pruebas

## Pone la pelota quieta en el piso en "lugar" (respecto al jugador, que mira a −Z), aprieta K
## y devuelve la altura máxima del centro de la pelota (desde los pies).
func _levantar(lugar: Vector3) -> float:
	_preparar(lugar)
	await _esperar(30)
	_pj.intentar_golpe("Dominar")
	var maxima := 0.0
	for i in 150:
		await get_tree().physics_frame
		maxima = maxf(maxima, _pj.altura_sobre_pies(_pelota))
	return maxima


func _buffer() -> bool:
	await _esperar_reloj(0.5)  # que termine el enfriamiento de K del golpe anterior
	_preparar(Vector3(0, 0, -3.0), Vector3(0, 0, 3.0))  # rueda hacia el jugador
	await _esperar(3)  # la pelota se mueve a su lugar en el ciclo siguiente
	while _distancia() > 1.3:
		await get_tree().physics_frame
	var salio := [false]
	var anotar := func(_golpe, _calidad): salio[0] = true
	_pj.golpeo.connect(anotar)
	Input.action_press("p1_dominar")
	await _esperar(3)
	Input.action_release("p1_dominar")
	await _esperar_reloj(0.6)  # el buffer se mide en segundos reales
	_pj.golpeo.disconnect(anotar)
	return salio[0]


func _doble_toque() -> bool:
	var hubo := [false]
	var anotar := func(_jugador, motivo): hubo[0] = hubo[0] or motivo == "la tocó dos veces"
	_arbitro.falta.connect(anotar)
	_preparar(Vector3(0, 0, -0.45))
	await _esperar(30)
	_pj.intentar_golpe("Dominar")
	for i in 400:  # espera que pique y que vuelva a estar al alcance
		await get_tree().physics_frame
		if _arbitro.pico_despues_del_toque and _pj.golpe_listo("Pase"):
			_pj.intentar_golpe("Pase")
			break
	await _esperar(5)
	_arbitro.falta.disconnect(anotar)
	return hubo[0]


## Simula goles desde un puntaje y devuelve cuánto sumó cada uno.
func _goles(desde: int, golpes: Array) -> Array:
	var sumas := []
	_puntos.puntos = desde
	for golpe in golpes:
		var antes: int = _puntos.puntos
		_arbitro.gol.emit(_pj, golpe)
		sumas.append(_puntos.puntos - antes)
	_puntos.puntos = 0
	return sumas


func _quemar() -> bool:
	_puntos.puntos = 10
	await _esperar(2)
	var en_10: bool = _arquero.puede_quemar
	_puntos.puntos = 15
	await _esperar(2)
	var en_15: bool = _arquero.puede_quemar
	_puntos.puntos = 0
	return not en_10 and en_15


## Dos goles seguidos de jugadores distintos: el marcador tiene que decir el autor de cada uno (señal puntos_cambiaron).
func _autor_del_gol() -> bool:
	var autores := []
	var anotar := func(_total, _suma, _tipo, por): autores.append(por)
	_puntos.puntos_cambiaron.connect(anotar)
	var otro: Node = _nivel.get_node("pj2")
	_arbitro.gol.emit(_pj, "remate pies")
	_arbitro.gol.emit(otro, "remate pies")
	_puntos.puntos_cambiaron.disconnect(anotar)
	_puntos.puntos = 0
	var fichas: Dictionary = _nivel.get_node("Marcador")._fichas
	return autores == [_pj, otro] and fichas[otro].goles_n >= 1 and fichas[_pj].goles_n >= 1


## Con un reinicio pendiente, tomar() no hace nada; cuando termina, sí.
func _manos_cerradas() -> bool:
	_arbitro._reiniciando = true
	await _esperar(2)
	_pelota.colocar(_arquero.global_position + _arquero.mirando * 0.4)
	await _esperar(3)
	_arquero.atajar()
	var tomo: bool = _arquero.tiene_pelota_en_manos()
	_arbitro._reiniciando = false
	await _esperar(2)
	_pelota.colocar(_arquero.global_position + _arquero.mirando * 0.4)
	await _esperar(3)
	_arquero.atajar()
	var despues: bool = _arquero.tiene_pelota_en_manos()
	_arquero.soltar_pelota()
	return not tomo and despues


func _pausa_de_falta() -> bool:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_nivel.process_mode = Node.PROCESS_MODE_PAUSABLE
	_arbitro.reiniciar_en_falta = true
	_arbitro._falta(_pj, "prueba")
	var congelado: bool = get_tree().paused
	await get_tree().create_timer(_arbitro.pausa_falta + 0.3, true).timeout
	var bien: bool = congelado and not get_tree().paused and _pj.al_arco and _pj.tiene_pelota_en_manos()
	# de vuelta: el arquero de siempre
	_arbitro._falta(_arquero, "prueba")
	await get_tree().create_timer(_arbitro.pausa_falta + 0.3, true).timeout
	_arbitro.reiniciar_en_falta = false
	_arquero.soltar_pelota()
	return bien and _arquero.al_arco and not _pj.al_arco

func _saque() -> bool:
	_pelota.reiniciar()
	_arquero.dar_pelota(_pelota)
	await _esperar(10)
	var la_tenia: bool = _arquero.tiene_pelota_en_manos()
	_arquero.intentar_golpe("Pase")
	await _esperar(10)
	return la_tenia and not _arquero.tiene_pelota_en_manos() and _arbitro.ultimo_golpe == "saque manos"


## [mixto] Saca y sigue apretando Atajar: antes la volvía a tomar al tiro (había que lanzarla 3 veces).
func _saque_sin_volver() -> bool:
	_pelota.reiniciar()
	_arquero.dar_pelota(_pelota)
	await _esperar(10)
	_arquero.intentar_golpe("Pase")
	for _i in 90:  # 1,5 s: más que la gracia tras lanzar
		_arquero.atajar()
		await _esperar(1)
	_anotar("   (saque: pelota a %.2f m del arquero, en sus manos %s)" % [_pelota.global_position.distance_to(_arquero.global_position), _arquero.tiene_pelota_en_manos()])
	return not _arquero.tiene_pelota_en_manos()


## [mixto] P1 la tiró, picó y el arquero la tomó: la cadena vuelve a 0 y nadie queda como último toque
## (antes quedaba P1 y, si después salía, le cobraban "fuera" a él).
func _atajada_reinicia_cadena() -> bool:
	_arbitro.ultimo_toque = _pj
	_arbitro.toques_en_cadena = 3
	_arbitro.pico_despues_del_toque = true
	_arbitro._al_atajar(_arquero)
	return _arbitro.ultimo_toque == null and _arbitro.toques_en_cadena == 0


## [mixto] Una falta del que está al arco no se cobra: no avisa (señal falta) ni reinicia.
func _arquero_sin_faltas() -> bool:
	var cobradas := [0]
	var contar := func(_j, _m): cobradas[0] += 1
	_arbitro.falta.connect(contar)
	_arbitro._falta(_arquero, "prueba")
	await _esperar(2)
	_arbitro.falta.disconnect(contar)
	return cobradas[0] == 0 and not _arbitro._reiniciando


## Pelota en el aire a "distancia" delante y a la altura ideal de la volea; remata y devuelve la calidad
## (0–1), o -1 si no fue volea.
func _volea(distancia: float) -> float:
	await _esperar_reloj(0.3)
	_preparar(Vector3(0, 0, -distancia))
	var remate := _pj.get_node("Golpes/Remate")
	var pies: float = _pj.global_position.y - _pj.media_altura
	_pelota.colocar(_pj.global_position + Vector3(0, pies - _pj.global_position.y + remate.altura_ideal_volea, -distancia))
	await _esperar(2)
	_pj.intentar_golpe("Remate")
	if remate.ultima_zona != "volea":
		return -1.0
	return remate.calidad_ultimo_toque


## Salta y, en lo más alto, pone la pelota delante de la cara (punto dulce de cabeza) y golpea.
func _cabezazo_saltando(golpe: String) -> bool:
	await _esperar_reloj(0.4)
	_preparar(Vector3(0, 0, -4.0))  # pelota lejos mientras salta
	await _esperar(5)
	_pj.saltar()
	await _esperar(3)
	while _pj.velocity.y > 0.0:
		await get_tree().physics_frame
	var nodo := _pj.get_node("Golpes/" + golpe)
	var pies: float = _pj.global_position.y - _pj.media_altura
	var altura_salto: float = pies - _piso
	_pelota.colocar(_pj.global_position + _pj.mirando * nodo.distancia_ideal_cabeza
			+ Vector3(0, pies - _pj.global_position.y + nodo.altura_ideal_cabeza, 0))
	await _esperar(3)
	var en_el_aire := not _pj.is_on_floor()
	var salio: bool = _pj.intentar_golpe(golpe)
	_anotar("   (%s saltando: pies a %.2f m del piso, zona %s, calidad %d %%)" % [golpe.to_lower(), altura_salto,
			nodo.ultima_zona, nodo.calidad_ultimo_toque * 100])
	await _esperar(60)  # que aterrice
	return salio and en_el_aire and altura_salto > 0.5 and nodo.ultima_zona == "frente"


## Chilena SIN pelota cerca. Saltar en el aire ya NO es chilena. Mantener Remate (J) + apretar Saltar (Espacio) en el piso
## sí la empieza (sin soltar un remate); como no hay pelota, cae, queda tirado y (con probabilidad 1) se lesiona.
func _chilena_fallida() -> bool:
	var chilena := _pj.get_node("Golpes/Chilena")
	var probabilidad: float = chilena.probabilidad_lesion
	chilena.probabilidad_lesion = 1.0
	await _esperar_reloj(0.4)
	_preparar(Vector3(0, 0, -4.0))
	await _esperar(5)
	_pj.saltar()
	await _esperar(3)
	while _pj.velocity.y > 0.0:
		await get_tree().physics_frame
	_pj.saltar()  # segundo salto en lo más alto: no hace nada
	await _esperar(3)
	var sin_doble_salto: bool = _pj.velocity.y <= 0.0 and not chilena.en_chilena()
	while not _pj.is_on_floor():
		await get_tree().physics_frame
	await _esperar(5)
	var remates := [0]
	var anotar := func(golpe, _calidad): remates[0] += 1 if golpe == "remate" else 0
	_pj.golpeo.connect(anotar)
	Input.action_press("p1_rematar")
	await _esperar_reloj(0.2)
	Input.action_press("p1_saltar")
	await _esperar(2)
	Input.action_release("p1_saltar")
	var empezo: bool = chilena.en_chilena()
	await _esperar_reloj(0.2)
	Input.action_release("p1_rematar")  # soltar remate después: no remata
	await _esperar_reloj(1.0)  # pasa la ventana de la patada
	_pj.golpeo.disconnect(anotar)
	var tirado: bool = _pj.esta_en_el_suelo()
	var lesionado: bool = _pj.esta_lesionado() and _pj.segundos_lesion() <= 10
	await get_tree().process_frame
	var cruz: bool = _pj.get_node("IndicadorLesion")._cruz.visible
	chilena.probabilidad_lesion = probabilidad
	_sanar()
	await _esperar_reloj(2.0)  # que termine la chilena
	_sanar()
	_anotar("   (chilena fallida: sin doble salto %s, empezó con J + Espacio %s, remates %d, tirado %s, lesionado %s, cruz roja %s)" % [sin_doble_salto, empezo, remates[0], tirado, lesionado, cruz])
	return sin_doble_salto and empezo and remates[0] == 0 and tirado and lesionado and cruz


## Chilena de espaldas al arco: la empieza en el piso y, cuando llega la patada, la pelota está sobre su cabeza:
## sale FUERTE hacia su espalda, baja (dentro del arco) y es gol de chilena.
## con_cargas: antes se le dan las cargas (3 dominadas seguidas). Sin ellas, no le pega y se cae.
## asistida: la pelota llega 1 m más lejos del punto ideal y tarde (segundo 1,1 de la animación): fuera de la zona
## (0,9 m) y la ventana (0,78–1,0) que había antes de asistir la chilena.
func _chilena_gol(con_cargas: bool, asistida: bool = false) -> bool:
	var goles := []
	var anotar := func(_por, golpe): goles.append(golpe)
	_arbitro.gol.connect(anotar)
	await _esperar_reloj(0.4)
	_pelota.reiniciar()
	_pj.colocar(Vector3(1.5, _pj.global_position.y, 1.0))
	_pj.mirar_hacia(Vector3.BACK, true)  # de espaldas al arco
	_pelota.colocar(Vector3(0, 0.4, 6))
	await _esperar(10)
	if con_cargas:
		for i in _pj.get_node("Cargas").maximo:
			_pj.golpeo.emit("dominar", 1.0)  # como si hubiera dominado esas veces seguidas
	var lista: bool = _pj.get_node("Cargas").tiene_4_cargas
	var chilena := _pj.get_node("Golpes/Chilena")
	_pj.chilena()
	var llega: float = 1.1 if asistida else chilena.patada_desde
	var espera: float = (llega - chilena.inicio_animacion) / chilena.velocidad_animacion
	await _esperar_reloj(espera - 0.05)
	var pies: float = _pj.global_position.y - _pj.media_altura
	var lejos: float = 1.0 if asistida else 0.0
	_pelota.colocar(Vector3(_pj.global_position.x, pies + chilena.altura_ideal, _pj.global_position.z) + _pj.mirando * (chilena.distancia_ideal + lejos))
	var velocidad := Vector3.ZERO
	for i in 40:
		await get_tree().physics_frame
		if _pelota.linear_velocity.length() > 5.0:
			velocidad = _pelota.linear_velocity
			break
	var hacia_la_espalda: bool = velocidad.normalized().dot(-_pj.mirando) > 0.8
	var le_pego: bool = velocidad.length() > 5.0
	var fuerte: bool = velocidad.length() >= 14.0
	var fulgor: bool = _pelota.get_node("Fulgor")._halo.visible or _pelota.get_node("Fulgor")._hasta_ms > 0
	var en_el_suelo := false
	var altura_en_el_arco := -1.0
	for i in 150:
		await get_tree().physics_frame
		en_el_suelo = en_el_suelo or _pj.esta_en_el_suelo()
		if altura_en_el_arco < 0.0 and _pelota.global_position.z < -6.5:
			altura_en_el_arco = _pelota.global_position.y - pies
	await _esperar(150)
	_arbitro.gol.disconnect(anotar)
	await _esperar_reloj(_arbitro.espera_reinicio + 0.3)  # después del gol la pelota vuelve a las manos del arquero
	_arquero.soltar_pelota()
	_sanar()
	_anotar("   (chilena %s cargas%s: lista %s, le pegó %s (%.1f m/s), hacia la espalda %s, llega al arco a %.1f m, fulgor %s, en el suelo %s, goles %s)" % ["con" if con_cargas else "sin", " (asistida)" if asistida else "", lista, le_pego, velocidad.length(), hacia_la_espalda, altura_en_el_arco, fulgor, en_el_suelo, goles])
	if not con_cargas:
		return not lista and not le_pego and en_el_suelo and goles.is_empty()
	if asistida:
		return lista and le_pego and hacia_la_espalda  # conecta; gol o no depende del desvío y del arquero (asistencia reducida)
	return lista and hacia_la_espalda and fuerte and fulgor and goles == ["remate chilena"]


## Levanta la pelota y domina hasta tener todas las cargas (sin que toque el piso); después la deja caer al piso.
func _cargas() -> bool:
	var cargas := _pj.get_node("Cargas")
	cargas.perder()
	await _esperar_reloj(0.5)
	_preparar(Vector3(0, 0, -0.45))
	await _esperar(10)
	var maximo := 0
	for i in 600:  # domina cada vez que puede (pies o rodilla), hasta juntar todas
		await get_tree().physics_frame
		maximo = maxi(maximo, cargas.cargas)
		if cargas.tiene_4_cargas:
			break
		if _pj.golpe_listo("Dominar") and _pelota.linear_velocity.y <= 0.0:
			_pj.intentar_golpe("Dominar")
	var lista: bool = cargas.tiene_4_cargas
	var luces: bool = _pj.get_node("IndicadorCargas")._aro.visible
	for i in 300:  # ahora la deja caer
		await get_tree().physics_frame
		if cargas.cargas == 0:
			break
	_anotar("   (cargas: llegó a %d, lista %s, aro dorado %s, al tocar el piso quedan %d)" % [maximo, lista, luces, cargas.cargas])
	return lista and luces and cargas.cargas == 0


## Remata dos veces igual (pelota en el punto dulce, carga máxima): sin cargas y con las 4. Con cargas sale más rápido y brilla.
func _remate_cargas() -> bool:
	var resultado := []
	for con_cargas in [false, true]:
		var cargas := _pj.get_node("Cargas")
		cargas.perder()
		await _esperar_reloj(0.5)
		_preparar(Vector3(0, 0, -0.5))
		await _esperar(5)
		if con_cargas:
			for i in 4:
				_pj.golpeo.emit("dominar", 1.0)
		_pj.intentar_golpe("Remate", 1.0)
		await _esperar(1)
		var fulgor: bool = _pelota.get_node("Fulgor")._hasta_ms > 0
		resultado.append([Vector2(_pelota.linear_velocity.x, _pelota.linear_velocity.z).length(), fulgor])
	_anotar("   (remate sin cargas: %.1f m/s, fulgor %s · con cargas: %.1f m/s, fulgor %s)" % [resultado[0][0], resultado[0][1], resultado[1][0], resultado[1][1]])
	return not resultado[0][1] and resultado[1][1] and resultado[1][0] > resultado[0][0] * 1.15


## Levanta a P1 del suelo y lo sana (para que las pruebas que siguen no lo encuentren tirado o lesionado).
func _sanar() -> void:
	_pj.colocar(_pj.global_position)
	_pj.tirar_al_suelo(0.0)
	_pj.lesionar(0.0, 1.0)


## Mantiene pase (L), y sin soltarlo aprieta dominar (K) con la pelota en el punto dulce.
func _globo() -> bool:
	await _esperar_reloj(0.5)
	_preparar(Vector3(0, 0, -0.5))
	await _esperar(5)
	var golpes := [0]
	var anotar := func(_golpe, _calidad): golpes[0] += 1
	_pj.golpeo.connect(anotar)
	Input.action_press("p1_pasar")
	await _esperar_reloj(0.3)
	Input.action_press("p1_dominar")
	await _esperar(3)
	var v := _pelota.linear_velocity
	var angulo := rad_to_deg(atan2(v.y, Vector2(v.x, v.z).length()))
	Input.action_release("p1_dominar")
	await _esperar(3)
	Input.action_release("p1_pasar")
	await _esperar(5)
	var cima := 0.0
	for i in 150:
		await get_tree().physics_frame
		cima = maxf(cima, _pj.altura_sobre_pies(_pelota))
	_pj.golpeo.disconnect(anotar)
	_anotar("   (globo: sale a %d° hacia arriba, sube a %.1f m, golpes: %d, texto: %s)" % [angulo, cima, golpes[0], _pj.get_node("Golpes/Pase").variante])
	return angulo > 35.0 and golpes[0] == 1 and cima >= altura_cabeza + 0.5


func _destello() -> bool:
	var destello := _pj.get_node("Destello")
	await _esperar_reloj(0.5)
	_preparar(Vector3(0, 0, -0.5))
	await _esperar(5)
	_pj.intentar_golpe("Pase")
	await _esperar(2)
	var bueno: bool = _pj.get_node("Golpes/Pase").calidad_ultimo_toque >= destello.desde_calidad and destello.get_child_count() > 0
	await _esperar_reloj(0.5)
	_preparar(Vector3(0, 0, -0.85))  # borde de la zona: toque malo
	await _esperar(5)
	_pj.intentar_golpe("Pase")
	await _esperar(2)
	var malo: bool = _pj.get_node("Golpes/Pase").calidad_ultimo_toque < destello.desde_calidad and destello.get_child_count() == 0
	return bueno and malo


## P2 con IA "bueno", lejos del arco, con la pelota quieta cerca; P1 (sin IA) quieto como compañero.
func _ia_levanta_y_pasa() -> bool:
	seed(3)
	var ia := _nivel.get_node("pj2/IA")
	var p2: CharacterBody3D = _nivel.get_node("pj2")
	ia.perfil = load("res://escenas/pruebas/ia/perfiles/bueno.tres")
	await _esperar_reloj(0.5)
	_pelota.reiniciar()
	await _esperar(2)
	_pj.colocar(Vector3(-2, _pj.global_position.y, 0))
	p2.colocar(Vector3(3, p2.global_position.y, 5))
	_pelota.colocar(p2.global_position + Vector3(0, _pelota.radio() - p2.media_altura, -1.5))
	await _esperar(3)
	var golpes := []
	var anotar := func(g, _calidad): golpes.append(g)
	p2.golpeo.connect(anotar)
	ia.activar(true)
	var hasta := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < hasta and not "pase" in golpes:
		await get_tree().physics_frame
	ia.activar(false)
	p2.golpeo.disconnect(anotar)
	_anotar("   (IA P2: %s)" % ", ".join(golpes))
	return "dominar" in golpes and "pase" in golpes


## P3 al arco con IA "bueno": un tiro recto a la altura del pecho; la toma y después saca.
func _ia_arquero() -> bool:
	var ia := _nivel.get_node("pj3/IA")
	ia.perfil = load("res://escenas/pruebas/ia/perfiles/bueno.tres")
	ia.probabilidad_atajar = 1.0  # [2026-12-14] la IA ataja solo a veces; aquí se prueba que SABE atajar
	if not _arquero.al_arco:
		_arquero.poner_al_arco(true)
	_pj.colocar(Vector3(3, _pj.global_position.y, -4))  # alguien a quien sacarle
	ia.activar(true)
	await _esperar_reloj(1.0)  # que se ubique
	_arbitro.ultimo_toque = null  # un tiro "de nadie": no hay falta de directo al arquero
	var pies: float = _arquero.global_position.y - _arquero.media_altura
	_pelota.colocar(Vector3(_arquero.global_position.x, pies + 1.1, _arquero.global_position.z + 6.0), Vector3(0, 3.3, -9))
	var tomo := false
	for i in 240:
		await get_tree().physics_frame
		if _arquero.tiene_pelota_en_manos():
			tomo = true
			break
	var saco := false
	var hasta := Time.get_ticks_msec() + 3000
	while tomo and Time.get_ticks_msec() < hasta:
		await get_tree().physics_frame
		if not _arquero.tiene_pelota_en_manos():
			saco = true
			break
	ia.activar(false)
	_anotar("   (IA arquero: la tomó %s, sacó %s)" % [tomo, saco])
	return tomo and saco


## Media vuelta: a los 3 ciclos todavía va girando; a los 0,3 s ya mira hacia atrás.
func _giro_suave() -> bool:
	var control: Node = _pj.get_node("Control")
	control.set_physics_process(false)  # sin teclado: la prueba escribe la dirección
	_preparar(Vector3(3, 0, 3))
	_pj.direccion_deseada = Vector3.BACK * 0.1
	await _esperar(3)
	var a_medias: bool = _pj.mirando.dot(Vector3.BACK) < 0.9
	await _esperar(36)
	var termino: bool = _pj.mirando.dot(Vector3.BACK) > 0.99
	_pj.direccion_deseada = Vector3.ZERO
	control.set_physics_process(true)
	_anotar("   (giro: a medias %s, terminó %s)" % [a_medias, termino])
	return a_medias and termino


## Con fijar_mirada, caminar hacia atrás no lo gira (así se da la espalda a la pelota para el taco).
func _fijar_mirada() -> bool:
	var control: Node = _pj.get_node("Control")
	control.set_physics_process(false)
	_preparar(Vector3(3, 0, 3))
	_pj.fijar_mirada = true
	_pj.direccion_deseada = Vector3.BACK
	await _esperar(40)
	var bien: bool = _pj.mirando.dot(Vector3.FORWARD) > 0.99 and _pj.global_position.z > 5.5
	_pj.fijar_mirada = false
	_pj.direccion_deseada = Vector3.ZERO
	control.set_physics_process(true)
	return bien


## El arquero se tira a su derecha y toma una pelota que está 1,4 m a ese lado (palo de un arco de 3 m).
func _estirada() -> bool:
	var control: Node = _arquero.get_node("Control")
	control.set_physics_process(false)
	_pelota.reiniciar()
	_arquero.soltar_pelota()
	_arquero.colocar(Vector3(0, _arquero.global_position.y, -6))
	_arquero.mirar_hacia(Vector3.BACK, true)
	await _esperar(3)
	var derecha: Vector3 = _arquero.mirando.cross(Vector3.UP)
	var desde: Vector3 = _arquero.global_position
	_pelota.colocar(desde + derecha * 1.4 + Vector3.UP * 0.3, Vector3.UP * 1.5)
	await _esperar(3)
	_arquero.direccion_deseada = derecha
	_arquero.saltar()
	var tomo := false
	for i in 90:
		await get_tree().physics_frame
		tomo = tomo or _arquero.tiene_pelota_en_manos()
	var avance: float = (_arquero.global_position - desde).dot(derecha)
	_arquero.direccion_deseada = Vector3.ZERO
	_arquero.soltar_pelota()
	await _esperar_reloj(0.5)  # que se levante
	control.set_physics_process(true)
	_anotar("   (estirada: avanzó %.1f m, la tomó %s)" % [avance, tomo])
	return tomo and avance > 1.4 and avance < 2.3


## Aprieta Shift izquierdo de verdad (como el teclado): P1 corre a velocidad_correr; sin Shift, camina.
func _piquero() -> bool:
	_preparar(Vector3(3, 0, 3))
	_pelota.colocar(Vector3(-6, 0.5, 5.5))  # lejos, para que no estorbe
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	shift.location = KEY_LOCATION_LEFT
	shift.pressed = true
	Input.parse_input_event(shift)
	Input.flush_buffered_events()
	Input.action_press("p1_izquierda")
	await _esperar(30)
	var p2_corre: bool = Input.is_action_pressed("p2_correr")
	var corriendo := Vector2(_pj.velocity.x, _pj.velocity.z).length()
	var suelto := shift.duplicate()
	suelto.pressed = false
	Input.parse_input_event(suelto)
	Input.flush_buffered_events()
	await _esperar(30)
	var caminando := Vector2(_pj.velocity.x, _pj.velocity.z).length()
	Input.action_release("p1_izquierda")
	await _esperar(10)
	_anotar("   (correr: %.1f m/s, caminar: %.1f m/s, P2 corre: %s)" % [corriendo, caminando, p2_corre])
	return absf(corriendo - _pj.velocidad_correr) < 0.1 and absf(caminando - _pj.velocidad) < 0.1 and not p2_corre


## Corre sin parar: a los 1,0 s todavía corre; a los 1,7 s se le acabó la estamina y camina.
func _estamina() -> bool:
	var control: Node = _pj.get_node("Control")
	control.set_physics_process(false)
	_pelota.colocar(Vector3(-6, 0.5, 5.5))
	_pj.colocar(Vector3(6, _pj.global_position.y, 0))
	_pj.estamina = 1.0
	_pj.corriendo = true
	_pj.direccion_deseada = Vector3.LEFT  # 1,7 s hacia la izquierda: ~7 m, no llega al muro
	await _esperar(120)
	var a_los_3: float = Vector2(_pj.velocity.x, _pj.velocity.z).length()
	await _esperar(80)
	var a_los_4: float = Vector2(_pj.velocity.x, _pj.velocity.z).length()
	_pj.corriendo = false
	_pj.direccion_deseada = Vector3.ZERO
	_pj.estamina = 1.0
	control.set_physics_process(true)
	_anotar("   (estamina: a los 1,0 s %.1f m/s, a los 1,7 s %.1f m/s)" % [a_los_3, a_los_4])
	return absf(a_los_3 - _pj.velocidad_correr) < 0.1 and absf(a_los_4 - _pj.velocidad) < 0.1


## Pase apuntando 15° al lado de un compañero: se corrige hacia él. Con el ARQUERO ahí, no se corrige.
func _asistencia() -> bool:
	var otro: CharacterBody3D = _nivel.get_node("pj2")
	var adelante_15: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(15.0))
	var al_companero := await _pase_hacia(otro, adelante_15)
	_arquero.colocar(Vector3(0, _arquero.global_position.y, -6))
	otro.colocar(Vector3(-6, otro.global_position.y, 5))
	var con_arquero := await _pase_hacia(_arquero, adelante_15)
	_anotar("   (asistencia: hacia el compañero quedó a %.0f°; hacia el arquero se corrigió %.0f°)" % [al_companero, con_arquero])
	return al_companero < 6.0 and con_arquero < 2.0


## Remate de P1 desde (5, 5), con el arco a ~23° de donde apunta: de frente se corrige un poco hacia el arco;
## de taco (de espaldas al arco), casi justo al arco. Mide la dirección de tiro (antes del error al azar).
func _asistencia_remate() -> bool:
	var remate: Node = _pj.get_node("Golpes/Remate")
	var arco := get_tree().get_first_node_in_group("arco") as Node3D
	_preparar(Vector3(0, 0, -0.5))
	await _esperar(3)
	var al_arco: Vector3 = arco.global_position - _pj.global_position
	al_arco.y = 0.0
	var sin_ayuda := rad_to_deg(Vector3.FORWARD.angle_to(al_arco))
	var de_frente := rad_to_deg(remate.direccion_de_tiro(_pj).angle_to(al_arco))
	var zona_frente: String = _pj.zona_de_la_pelota()
	_pj.mirar_hacia(Vector3.BACK, true)  # de espaldas al arco: la pelota queda en el taco
	await _esperar(3)
	var zona_taco: String = _pj.zona_de_la_pelota()
	var de_taco := rad_to_deg(remate.direccion_de_tiro(_pj).angle_to(al_arco))
	_anotar("   (remate: sin ayuda a %.0f° del arco; de frente (%s) a %.0f°; de taco (%s) a %.0f°)" % [sin_ayuda, zona_frente, de_frente, zona_taco, de_taco])
	return zona_frente == "pies" and zona_taco == "taco" and de_frente < sin_ayuda - 4.0 and de_frente > 5.0 and de_taco < 4.0


## Cargando Pase gira libre al LADO (D) y también hacia ATRÁS (S: se da vuelta, no camina de espaldas). Con la pelota
## detrás, cargando y SOLTANDO en el mismo instante en que tira hacia atrás (S), sale taco hacia atrás.
func _taco_al_soltar() -> bool:
	var control: Node = _pj.get_node("Control")
	control.mover_segun_camara = false  # S = +Z (atrás), D = +X (lado), sin depender de la cámara
	await _esperar_reloj(0.5)
	_preparar(Vector3(0, 0, -6.0))  # pelota lejos: no estorba
	await _esperar(5)
	Input.action_press("p1_pasar")
	Input.action_press("p1_derecha")
	await _esperar(40)  # física a 120 ciclos por segundo: 1/3 s
	var gira_libre: bool = not _pj.fijar_mirada and _pj.mirando.dot(Vector3.RIGHT) > 0.9
	var se_mueve: bool = _pj.velocity.length() > 1.0
	Input.action_release("p1_derecha")
	Input.action_release("p1_pasar")
	await _esperar_reloj(0.6)  # que se olvide el buffer de ese pase
	_preparar(Vector3(0, 0, -6.0))
	await _esperar(5)
	Input.action_press("p1_pasar")
	Input.action_press("p1_atras")
	await _esperar(80)  # 2/3 s: media vuelta a 360°/s
	var se_da_vuelta: bool = not _pj.fijar_mirada and _pj.mirando.dot(Vector3.BACK) > 0.9
	Input.action_release("p1_atras")
	Input.action_release("p1_pasar")
	await _esperar_reloj(0.6)
	_preparar(Vector3(0, 0, 0.8))  # pelota en el taco
	await _esperar(5)
	Input.action_press("p1_pasar")
	await _esperar(10)
	Input.action_press("p1_atras")  # tira hacia atrás y suelta en el mismo instante
	Input.action_release("p1_pasar")
	await _esperar(4)
	Input.action_release("p1_atras")
	var golpe: String = _pelota.ultimo_golpe
	var hacia_atras: bool = _pelota.linear_velocity.z > 1.0
	control.mover_segun_camara = true
	await _esperar_reloj(0.5)
	_anotar("   (taco: cargando gira libre %s, se mueve %s y se da vuelta hacia atrás %s; al soltar tirando atrás: golpe '%s', sale hacia atrás %s)" % [gira_libre, se_mueve, se_da_vuelta, golpe, hacia_atras])
	return gira_libre and se_mueve and se_da_vuelta and golpe == "pase taco" and hacia_atras


## Pelota ADELANTE, mirando a −Z: Pase apretado + Atajar = sale hacia la espalda (+Z), sin chocar con sus pies.
func _taco_dos_botones() -> bool:
	await _esperar_reloj(0.6)
	_preparar(Vector3(0, 0, -0.45))
	await _esperar(5)
	Input.action_press("p1_pasar")
	await _esperar(20)
	var flecha_normal: bool = _pj.get_node("Control").taco_ahora() == Vector3.ZERO
	Input.action_press("p1_atajar")
	await _esperar(12)
	Input.action_release("p1_atajar")
	Input.action_release("p1_pasar")
	await _esperar(6)
	var golpe: String = _pelota.ultimo_golpe
	var rapidez: float = _pelota.linear_velocity.z
	_anotar("   (taco con dos botones: golpe '%s', %.1f m/s hacia atrás, quedó %.1f m detrás)" % [golpe, rapidez, _pelota.global_position.z - _pj.global_position.z])
	return flecha_normal and golpe == "pase taco" and rapidez > 3.0 and _pelota.global_position.z > _pj.global_position.z


func _fuera_atras() -> bool:
	var arco: Node = get_tree().get_first_node_in_group("arco")
	var forma: CollisionShape3D = arco.get_node("AreaFuera/CollisionShape3D")
	var antes: float = arco.retroceso_fuera
	arco.retroceso_fuera = 0.0
	arco._ajustar_medidas()
	var z := forma.position.z
	arco.retroceso_fuera = 0.5
	arco._ajustar_medidas()
	var movida := z - forma.position.z
	arco.retroceso_fuera = antes
	arco._ajustar_medidas()
	return is_equal_approx(movida, 0.5)


## EL CASO DE PUDÚ: corre cargando Pase hacia una pelota que está adelante (un poco al lado), la pasa, tira hacia
## ATRÁS ~0,2 s ANTES de soltar (el jugador ya se está dando vuelta) y suelta: tiene que salir taco hacia atrás.
## "analogico" = stick (giro a 720°/s); si no, teclado (W y S, giro a 360°/s).
func _taco_corriendo(analogico: bool) -> bool:
	var control: Node = _pj.get_node("Control")
	control.mover_segun_camara = false  # W = −Z (adelante), S = +Z (atrás)
	var fuerza := 0.9 if analogico else 1.0  # 0,9 = stick casi a fondo (no es una de las 8 direcciones del teclado)
	await _esperar_reloj(0.6)
	_preparar(Vector3(0.45, 0, -1.5))  # adelante y un poco al lado: la pasa sin pisarla
	await _esperar(5)
	Input.action_press("p1_pasar")
	Input.action_press("p1_adelante", fuerza)
	var pasada := false
	for i in 120:  # hasta que la pelota quede ~0,4 m detrás
		await get_tree().physics_frame
		if _pelota.global_position.z - _pj.global_position.z > 0.4:
			pasada = true
			break
	Input.action_release("p1_adelante")
	Input.action_press("p1_atras", fuerza)
	await _esperar(24)  # 0,2 s tirando atrás ANTES de soltar
	var giro_antes := rad_to_deg(_pj.mirando.angle_to(Vector3.FORWARD))
	Input.action_release("p1_pasar")
	await _esperar(4)
	Input.action_release("p1_atras")
	var golpe: String = _pelota.ultimo_golpe
	var hacia_atras: bool = _pelota.linear_velocity.z > 1.0
	control.mover_segun_camara = true
	await _esperar_reloj(0.5)
	_anotar("   (taco corriendo con %s: la pasó %s, ya había girado %.0f° al soltar; golpe '%s', sale hacia atrás %s)" % ["stick" if analogico else "teclado", pasada, giro_antes, golpe, hacia_atras])
	return pasada and golpe.ends_with("taco") and hacia_atras


## Teclado: un toque corto de D gira un poco (no los 90°) y al soltar se queda en ese ángulo (apuntar fino).
func _giro_fino() -> bool:
	var control: Node = _pj.get_node("Control")
	control.mover_segun_camara = false
	_preparar(Vector3(0, 0, -6.0))
	await _esperar(5)
	Input.action_press("p1_derecha")
	await _esperar(12)  # 0,1 s
	Input.action_release("p1_derecha")
	await _esperar(20)
	var angulo := rad_to_deg(_pj.mirando.angle_to(Vector3.FORWARD))
	control.mover_segun_camara = true
	_anotar("   (giro fino: un toque de 0,1 s giró %.0f° y se quedó ahí)" % angulo)
	return angulo > 10.0 and angulo < 60.0


## Pone a "quien" 6 m en "direccion" desde P1, da un pase sin carga en el punto dulce mirando a −Z y
## devuelve: si quien es de cancha, los grados entre la pelota y él; si es el arquero, cuánto se desvió de −Z.
func _pase_hacia(quien: CharacterBody3D, direccion: Vector3) -> float:
	_preparar(Vector3(0, 0, -0.5))
	var lugar: Vector3 = _pj.global_position + direccion * 6.0
	quien.colocar(Vector3(lugar.x, quien.global_position.y, lugar.z))
	await _esperar_reloj(0.45)
	await _esperar(3)
	var desde: Vector3 = _pelota.global_position
	_pj.intentar_golpe("Pase", 0.0)
	await _esperar(30)
	var v := _pelota.global_position - desde
	v.y = 0.0
	v = v.normalized()
	if quien.al_arco:
		return rad_to_deg(v.angle_to(Vector3.FORWARD))
	return rad_to_deg(v.angle_to(direccion))


## El arquero saca y la pelota pega en el muro fuera del arco: no hay falta ni reinicio (no vuelve a sus manos).
func _arquero_fuera() -> bool:
	var faltas := []
	var anotar := func(jugador, _motivo): faltas.append(jugador)
	_arbitro.falta.connect(anotar)
	if not _arquero.al_arco:
		_arquero.poner_al_arco(true)
	_arquero.soltar_pelota()
	var reinicios := [0]
	var contar := func(): reinicios[0] += 1
	_pelota.reiniciada.connect(contar)
	_arbitro.ultimo_toque = _arquero
	_arbitro.ultimo_golpe = "saque manos"
	get_tree().get_first_node_in_group("arco").fuera.emit(_pelota)
	await _esperar_reloj(_arbitro.espera_reinicio + 0.3)
	var en_manos: bool = _arquero.get_node("ZonaAtajada").pelota_en_manos == _pelota
	_arbitro.falta.disconnect(anotar)
	_pelota.reiniciada.disconnect(contar)
	_arquero.soltar_pelota()
	_anotar("   (arquero: faltas %d, reinicios %d, la tiene en las manos: %s)" % [faltas.size(), reinicios[0], en_manos])
	return faltas.is_empty() and reinicios[0] == 0 and not en_manos


## El gatillo izquierdo (LT) del mando 1 aprieta Atajar de P1 (LB está malo en el mando de Pudú).
func _lt_atajar() -> bool:
	var lt := InputEventJoypadMotion.new()
	lt.device = 0
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	Input.parse_input_event(lt)
	Input.flush_buffered_events()
	var apretado := Input.is_action_pressed("p1_atajar") and not Input.is_action_pressed("p2_atajar")
	var suelto := lt.duplicate()
	suelto.axis_value = 0.0
	Input.parse_input_event(suelto)
	Input.flush_buffered_events()
	return apretado and not Input.is_action_pressed("p1_atajar")


## Con la cámara 1A activa, el stick derecho del mando 1 a la derecha la gira hacia la derecha; después, W lleva a P1
## hacia donde mira la cámara. Deja todo como estaba.
func _primera_persona() -> bool:
	var antes := get_viewport().get_camera_3d()
	var camara: Camera3D = _pj.get_node("Camara1a")
	var giro_inicial := camara.rotation.y
	camara.current = true
	var stick := InputEventJoypadMotion.new()
	stick.device = 0
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 1.0
	Input.parse_input_event(stick)
	await _esperar(30)
	var suelto := stick.duplicate()
	suelto.axis_value = 0.0
	Input.parse_input_event(suelto)
	await _esperar(2)
	var giro: float = rad_to_deg(giro_inicial - camara.rotation.y)  # positivo = giró a la derecha
	var frente := -camara.global_basis.z
	frente.y = 0.0
	Input.action_press("p1_adelante")
	await _esperar(20)
	var hacia := Vector3(_pj.velocity.x, 0.0, _pj.velocity.z)
	Input.action_release("p1_adelante")
	await _esperar(10)
	var angulo: float = rad_to_deg(hacia.angle_to(frente.normalized())) if hacia.length() > 0.1 else 180.0
	_anotar("   (primera persona: el stick giró la cámara %.0f°; W va a %.0f° de donde mira)" % [giro, angulo])
	camara.rotation.y = giro_inicial
	antes.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return giro > 20.0 and angulo < 5.0


## Retroceso (la tecla de borrar) apaga todas las ayudas visuales y, apretado otra vez, las vuelve a prender.
func _ayudas() -> bool:
	var ayudas := get_tree().get_nodes_in_group("ayudas_visuales")
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_BACKSPACE
	tecla.pressed = true
	Input.parse_input_event(tecla)
	await _esperar_cuadros(3)
	var apagadas := ayudas.all(func(a): return not a.visible)
	Input.parse_input_event(tecla.duplicate())
	await _esperar_cuadros(3)
	var prendidas := ayudas.all(func(a): return a.visible)
	_anotar("   (ayudas: %d nodos; con Retroceso se apagaron %s y volvieron %s)" % [ayudas.size(), apagadas, prendidas])
	return ayudas.size() >= 2 and apagadas and prendidas


## F2 cambia de cámara, y el Select (Back) de cualquier mando también; vuelve a dejar la cámara del comienzo.
func _camaras() -> bool:
	var inicial := get_viewport().get_camera_3d()
	var f2 := InputEventKey.new()
	f2.keycode = KEY_F2
	f2.pressed = true
	Input.parse_input_event(f2)
	await _esperar_cuadros(3)
	var tras_f2 := get_viewport().get_camera_3d()
	var select := InputEventJoypadButton.new()
	select.device = 1
	select.button_index = JOY_BUTTON_BACK
	select.pressed = true
	Input.parse_input_event(select)
	await _esperar_cuadros(3)
	var tras_select := get_viewport().get_camera_3d()
	_anotar("   (cámaras: %s → %s → %s)" % [inicial.get_parent().get_parent().name, tras_f2.get_parent().get_parent().name,
			tras_select.get_parent().get_parent().name])
	inicial.current = true
	return tras_f2 != inicial and tras_select != tras_f2 and tras_select != inicial


## Aprieta botones de mando "de verdad" y revisa a qué acción y a qué jugador llegan.
func _mando() -> bool:
	var x0 := InputEventJoypadButton.new()
	x0.device = 0
	x0.button_index = JOY_BUTTON_X
	x0.pressed = true
	Input.parse_input_event(x0)
	var rt1 := InputEventJoypadMotion.new()
	rt1.device = 1
	rt1.axis = JOY_AXIS_TRIGGER_RIGHT
	rt1.axis_value = 1.0
	Input.parse_input_event(rt1)
	Input.flush_buffered_events()
	var bien: bool = Input.is_action_pressed("p1_pasar") and not Input.is_action_pressed("p2_pasar") \
			and Input.is_action_pressed("p2_correr") and not Input.is_action_pressed("p1_correr")
	x0.pressed = false
	Input.parse_input_event(x0)
	rt1.axis_value = 0.0
	Input.parse_input_event(rt1)
	Input.flush_buffered_events()
	await _esperar(2)
	return bien


# ---------------------------------------------------------------- Ayudantes


## Jugador quieto mirando a −Z en un lugar libre y la pelota en "lugar" (respecto a él), en el piso.
## Partida custom: la pantalla de personajes no deja repetir camiseta; la partida armada viste a cada uno y pone al arco al elegido.
func _partida_custom() -> bool:
	GameManager.humanos = [{"prefijo": "p1_", "mando": -1}, {"prefijo": "p2_", "mando": -1}]  # juegan 2: la fila Jugador pasa por 2
	var pantalla: Control = load(GameManager.PERSONAJES_CUSTOM).instantiate()
	add_child(pantalla)
	pantalla._siguiente_jugador()  # "Siguiente": se arma el puesto 2
	for i in 15:
		pantalla._cambiar("Camiseta", 1)  # recorre colores y equipos: nunca cae en una tomada
	var distintos := true
	for a in GameManager.PUESTOS:
		for b in GameManager.PUESTOS:
			distintos = distintos and (a == b or pantalla.camiseta_de(a) != pantalla.camiseta_de(b))
	pantalla.free()
	GameManager.partida_lista = true
	GameManager.modo_custom = true
	GameManager.humanos = [{"prefijo": "p1_", "mando": -1}]
	GameManager.apariencias = [{"kurt_polera": Color.RED}, {"personaje_kurt": "coke", "kurt_polera": Color.YELLOW},  # [mixto] personajes de Kurt
			{"kurt_polera": Color.GREEN}, {"kurt_polera": Color.BLUE}]
	GameManager.empieza_al_arco = 1  # puesto 2 = pj2 (en la custom no se sortean)
	var nivel := ESCENA.instantiate()
	nivel.get_node("PantallaFinal").activa = false
	var lugar_arco: Vector3 = nivel.get_node("pj3").position
	add_child(nivel)
	var pj2: Node3D = nivel.get_node("pj2")
	var modelo: Node = pj2.get_node("Cuerpo/Modelo")
	var bien: bool = distintos and pj2.al_arco and not nivel.get_node("pj3").al_arco and pj2.position.is_equal_approx(lugar_arco) \
			and modelo.kurt_polera == Color.YELLOW and modelo.personaje_kurt == "coke" and pj2.get_meta("puesto") == 1 \
			and GameManager.participantes.size() == 4 and GameManager.participantes[1].apariencia.kurt_polera == Color.YELLOW
	if not bien:
		_anotar("   (custom: distintos %s, pj2 al arco %s en su lugar %s, color %s)" % [distintos, pj2.al_arco, pj2.position, modelo.kurt_polera])
	nivel.free()
	GameManager.limpiar_partida()
	GameManager.humanos = []
	return bien


func _modos() -> bool:
	var correr := []
	var cargas := []
	for modo in GameManager.MODOS:
		GameManager.modo = modo
		var j: Node = load("res://escenas/pruebas/jugador/jugador.tscn").instantiate()
		j.MODO.aplicar(j, j.MODO.JUGADOR)
		correr.append(j.velocidad_correr)
		cargas.append(j.get_node("Cargas").maximo)
		j.free()
	GameManager.modo = "Clásico"
	return correr[0] < correr[1] and correr[1] < correr[2] and cargas == [3, 1, 0]


## Toques simulados al árbitro: cada caso devuelve si hubo falta por tocarla dos veces.
func _un_toque() -> bool:
	var faltas := [0]
	var anotar := func(_j, motivo): faltas[0] += 1 if motivo == "la tocó dos veces" else 0
	_arbitro.falta.connect(anotar)
	var otro: Node = _nivel.get_node("pj2")
	var casos := []
	for caso in [[false, [_pj, "dominar pies", _pj, "remate pies"]], [true, [_pj, "dominar pies", _pj, "remate pies"]],
			[true, [_pj, "pecho", _pj, "remate pies"]], [true, [_pj, "pase pies", _pj, "cuerpo"]],
			[true, [_pj, "pase pies", otro, "remate pies", _pj, "pase pies"]]]:
		_arbitro.toque_unico = caso[0]
		_arbitro._reiniciar_cadena()
		faltas[0] = 0
		for i in range(0, caso[1].size(), 2):
			_arbitro._al_tocar_pelota(caso[1][i], caso[1][i + 1])
		casos.append(faltas[0])
	_arbitro.toque_unico = false
	_arbitro._reiniciar_cadena()
	_arbitro.falta.disconnect(anotar)
	return casos == [0, 1, 0, 0, 0]


## Con la pelota rápida: calidad según cuánto se adelantó o atrasó el botón.
func _timing() -> bool:
	var pase: Node = _pj.get_node("Golpes/Pase")
	_preparar(Vector3(0, 0, -3.0), Vector3(0, 0, 8.0))
	await _esperar(3)
	_pj.anticipo_golpe = 0.4
	var clasico: float = pase._con_timing(_pj, _pelota, 0.5)
	pase.peso_timing = 1.0
	var antes: float = pase._con_timing(_pj, _pelota, 0.5)
	_pj.anticipo_golpe = 0.05
	var justo: float = pase._con_timing(_pj, _pelota, 0.5)
	_pj.anticipo_golpe = -1.0
	pase._al_alcance_desde_ms = Time.get_ticks_msec() - 400
	var tarde: float = pase._con_timing(_pj, _pelota, 0.5)
	pase.peso_timing = 0.0
	pase._al_alcance_desde_ms = -1
	return is_equal_approx(clasico, 0.5) and antes == 0.0 and justo == 1.0 and tarde == 0.0


## El compañero corre hacia un lado: el pase apunta más hacia ese lado que sin adelanto.
func _pase_adelantado() -> bool:
	var pase: Node = _pj.get_node("Golpes/Pase")
	var otro: CharacterBody3D = _nivel.get_node("pj2")
	_preparar(Vector3(0, 0, -0.5))
	otro.colocar(Vector3(5, otro.global_position.y, -3))
	await _esperar(3)
	otro.velocity = Vector3(-5, 0, 0)
	var normal: Vector3 = pase._asistir(_pj, Vector3.FORWARD)
	pase.adelanto_asistencia = 1.0
	var adelantado: Vector3 = pase._asistir(_pj, Vector3.FORWARD)
	pase.adelanto_asistencia = 0.0
	otro.velocity = Vector3.ZERO
	return absf(normal.x) < 0.05 and adelantado.x < -0.2


func _pelotas() -> bool:
	var datos := {}
	for nombre in ["Clásica", "De playa"]:
		GameManager.pelota = nombre
		var p: RigidBody3D = load("res://escenas/pruebas/pelota/pelota.tscn").instantiate()
		var antes: Material = p.get_node("MeshInstance3D").material_override
		p.TIPOS.aplicar(p)
		datos[nombre] = [p.physics_material_override.bounce, p.gravity_scale, p.get_node("MeshInstance3D").material_override == antes]
		p.free()
	GameManager.pelota = "Clásica"
	var c: Array = datos["Clásica"]
	var d: Array = datos["De playa"]
	return is_equal_approx(c[0], 0.6) and is_equal_approx(c[1], 1.0) and c[2] and d[0] > c[0] and d[1] < c[1] and not d[2]


func _toque_de_la_calle() -> bool:
	var faltas := [0]
	var contar := func(_j, _m): faltas[0] += 1
	_arbitro.falta.connect(contar)
	_preparar(Vector3(0, 0, -3.0))
	_pelota.golpeada.emit(_pj, "pase pies")
	_arbitro.pico_despues_del_toque = true
	_pelota.golpeada.emit(null, "calle perro")
	var cortada: bool = _arbitro.ultimo_toque == null
	_pelota.golpeada.emit(_pj, "pase pies")
	await _esperar(3)
	_arbitro.falta.disconnect(contar)
	return cortada and faltas[0] == 0


func _flecha_pelota() -> bool:
	var marca: Node = null
	for hijo in _nivel.get_children():
		if hijo.get_script() == load("res://escenas/pruebas/feedback/marcador_pelota.gd"):
			marca = hijo
	if marca == null:
		return false
	var camara := get_viewport().get_camera_3d()
	var pantalla := get_viewport().get_visible_rect()
	_pelota.colocar(camara.global_position - camara.global_basis.z * 8.0)
	await _esperar(2)
	await _esperar_cuadros(1)
	var encima: bool = marca._flecha.rotation == 0.0 and pantalla.has_point(marca._flecha.position)
	_pelota.colocar(camara.global_position - camara.global_basis.z * 8.0 + camara.global_basis.x * 30.0)
	await _esperar(2)
	await _esperar_cuadros(1)
	var f: Node2D = marca._flecha
	var borde: bool = pantalla.has_point(f.position) and f.position.x > pantalla.size.x * 0.9 and absf(f.rotation + PI * 0.5) < 0.3
	return encima and borde


func _preparar(lugar: Vector3, velocidad := Vector3.ZERO) -> void:
	_pelota.reiniciar()
	_pj.colocar(Vector3(5, _pj.global_position.y, 5))
	_pj.mirar_hacia(Vector3.FORWARD, true)
	var pies: float = _pj.global_position.y - _pj.media_altura
	_pelota.colocar(_pj.global_position + Vector3(lugar.x, 0, lugar.z) + Vector3(0, pies - _pj.global_position.y + _pelota.radio(), 0), velocidad)


func _distancia() -> float:
	var d := _pelota.global_position - _pj.global_position
	return Vector2(d.x, d.z).length()


## Espera cuadros de dibujo (no de física): las teclas simuladas (parse_input_event) se entregan en el cuadro.
func _esperar_cuadros(cuadros: int) -> void:
	for i in cuadros:
		await get_tree().process_frame


func _esperar(ciclos: int) -> void:
	for i in ciclos:
		await get_tree().physics_frame


## Espera segundos del reloj real. Sin pantalla, Godot puede correr la física más rápido que el reloj, y el
## enfriamiento de K y el buffer se miden con el reloj.
func _esperar_reloj(segundos: float) -> void:
	var hasta := Time.get_ticks_msec() + int(segundos * 1000.0)
	while Time.get_ticks_msec() < hasta:
		await get_tree().physics_frame


func _revisar(nombre: String, bien: bool) -> void:
	if not bien:
		_fallas += 1
	_anotar(("✔ " if bien else "✘ ") + nombre)


func _anotar(linea: String) -> void:
	print(linea)
	_texto.text += linea + "\n"


## AISLAR CADA PRUEBA (antes de cada una): si una prueba anterior dejó un gol, un "fuera" o una falta, el árbitro
## espera "espera_reinicio" s y recién ahí le devuelve la pelota al arquero. Ese reinicio pendiente caía EN MEDIO
## de la prueba siguiente (le quitaba la pelota al que probaba y, mientras está pendiente, el árbitro no escucha
## eventos): por eso "toque perfecto destella" e "IA levanta y da el pase" fallaban a veces, más en PCs cargados.
## Aquí se espera a que el árbitro termine cualquier reinicio pendiente y se deja la pelota suelta, quieta y en su lugar.
func _limpiar() -> void:
	while _arbitro.get("_reiniciando"):
		await get_tree().physics_frame
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null and arquero.tiene_pelota_en_manos():
		arquero.soltar_pelota()
	_pelota.reiniciar()  # quieta en su lugar de partida (cada prueba la pone donde la necesita)
	await _esperar(2)
