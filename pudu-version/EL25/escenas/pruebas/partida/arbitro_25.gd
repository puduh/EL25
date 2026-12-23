# arbitro_25.gd — El ÁRBITRO del 25: escucha a la pelota, el arco y los jugadores, lleva la cuenta y decide.
# LARGO (~200 líneas): se acepta porque todas las reglas del 25 tienen que leerse juntas para no contradecirse. En la versión base: separar faltas y reinicio del nivel.
# Reglas: cadena de toques, faltas (doble toque, fuera, directo al arquero, quemado), quién va al arco,
# quemar (del 15 al 24, ver puntos_25.gd) y reinicios. No dibuja nada: AVISA con señales y los demás escuchan
# (puntos_25.gd los goles; marcador_25.gd las faltas; panel_partida.gd todo, para depurar).
# Falta con "reiniciar_en_falta": todos a su lugar de inicio, el culpable va al arco con la pelota en las manos.
# Después de un gol o una salida, la pelota vuelve a las manos del arquero. Si el ARQUERO la tira fuera del arco
# (saque o quemar), no hay falta ni reinicio: el juego sigue con el rebote. [mixto] El arquero nunca hace faltas.
# FALTA = PAUSA CORTA (pedido de Pudú 2026-12-23): mientras se lee "PLAYER n AL ARCO" el juego queda congelado
# (pausa_falta segundos: nadie recibe botones, ni humanos ni IA) y sigue con todos ya en su lugar.
# ENTRE JUGADAS (gol, salida, falta) nadie puede tomar la pelota con las manos: antes el arquero la tomaba, la lanzaba
# y el reinicio pendiente se la devolvía a las manos.
# UN TOQUE (modo +turbo, 2026-12-23): con toque_unico, NADIE le pega dos veces seguidas (ni dominar y después rematar): tiene
# que tocarla otro antes. Los roces sin botón no cuentan como golpe; la regla de siempre (toque, piso, toque) también vale.
# [mixto] Sin nadie al arco, uno pasa al arco solo (_arquero_seguro): el juego nunca se cae por eso.
extends Node

const MODO := preload("res://escenas/pruebas/modos/modo_pudu_mas_mas.gd")  # valores del modo (+turbo: toque_unico)

## Un jugador tocó la pelota ("remate pies", "pecho", "saque manos"...).
signal toque(por: Node, golpe: String)
## Falta de un jugador (el motivo: "la tocó dos veces", "tiró fuera"...). Ese jugador va al arco.
signal falta(jugador: Node, motivo: String)
## Gol: quién la tocó último y con qué golpe (de ahí sale el tipo de gol).
signal gol(por: Node, golpe: String)
## Algo que vale la pena anotar (para el panel de depuración).
signal evento(texto: String)

## Lleva los puntos (y desde cuándo se puede quemar).
@export var puntos: Node
## Segundos que espera antes de reiniciar la pelota después de un gol o una salida.
@export var espera_reinicio: float = 1.5
## Segundos que el juego queda CONGELADO en una falta (lo que dura el aviso "AL ARCO"), antes de reiniciar.
@export var pausa_falta: float = 1.2
## Apagado = en la falta solo se espera, sin congelar (lo apaga el partido de fondo del menú: congelaría los botones).
@export var congelar_en_falta: bool = true
## Si la pelota pasa más allá de esta distancia del centro (en X o Z), salió de la cancha.
@export var limite_cancha: float = 16.0
## Si la pelota sube por encima de esta altura, salió por arriba.
@export var altura_maxima: float = 12.0
## Encendido: la falta reinicia el nivel y el que la hizo va al arco. Apagado: solo se avisa y la pelota
## sigue en juego (para probar muchos toques).
@export var reiniciar_en_falta: bool = true
## [mixto] Si en algún momento no hay nadie al arco, uno va al arco y se para a estos metros delante de la línea.
@export var distancia_arquero_respaldo: float = 1.0

## [+turbo] Encendido: nadie le pega dos veces seguidas, haya picado o no. Apagado: solo toque, piso, toque (Clásico).
@export var toque_unico: bool = false

# Cadena de toques (el panel las lee): quién tocó último, con qué, cuántos seguidos y si picó después.
var ultimo_toque: Node = null
var fue_golpe: bool = false  # el último que la tocó le PEGÓ (con botón), no fue solo un roce
var ultimo_golpe: String = ""
var toques_en_cadena: int = 0
var pico_despues_del_toque: bool = false

var _pelota: RigidBody3D
var _reiniciando: bool = false
# Lugar de inicio de cada jugador. El lugar del arco pasa al que hace falta.
var _inicio: Dictionary = {}
# El arquero que acaba de quemar (hasta que la pelota pique o toque a alguien).
var _quemando_por: Node = null


func _ready() -> void:
	MODO.aplicar(self, MODO.ARBITRO)
	# Espera un ciclo: la pelota y los jugadores entran a sus grupos en su propio _ready.
	await get_tree().process_frame
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D
	if _pelota != null:
		_pelota.golpeada.connect(_al_tocar_pelota)
		_pelota.toco_piso.connect(_al_picar)
		_pelota.reiniciada.connect(_reiniciar_cadena)
	var arco := get_tree().get_first_node_in_group("arco")
	if arco != null:
		arco.gol.connect(func(_p): _al_gol())
		arco.fuera.connect(func(_p): _al_salir_fuera())
	for jugador in get_tree().get_nodes_in_group("jugadores"):
		_inicio[jugador] = jugador.global_position
		jugador.sin_alcance.connect(func(golpe): _anotar("Sin alcance para " + golpe))
		jugador.atajada.connect(func(_p): _al_atajar(jugador))
	var arquero := _arquero_seguro()
	if arquero != null:
		arquero.dar_pelota(_pelota)  # el juego empieza con la pelota en las manos del arquero


func _physics_process(_delta: float) -> void:
	# Del 15 al 24 el que está al arco puede quemar.
	var quemar: bool = puntos != null and puntos.se_puede_quemar()
	for jugador in _inicio:
		jugador.puede_quemar = quemar
		jugador.manos_cerradas = _reiniciando
	if _pelota == null or _reiniciando:
		return
	var p := _pelota.global_position
	if abs(p.x) > limite_cancha or abs(p.z) > limite_cancha or p.y > altura_maxima:
		_anotar("Salió de la cancha: reinicio", true)


## Nombre para mostrar de un jugador ("PLAYER 1").
func nombre(jugador: Node) -> String:
	var texto = jugador.get("nombre_jugador")
	return texto if texto is String else str(jugador.name)


# ---------------------------------------------------------------- Cadena de toques

func _al_tocar_pelota(por: Node, golpe: String) -> void:
	if por == null and golpe.begins_with("calle") and not _reiniciando:
		_reiniciar_cadena()  # la tocó un transeúnte o el perro: nadie hace doble toque por eso
		return
	if por == null or _reiniciando:
		return
	if _quemando_por != null and por != _quemando_por:
		_quemando_por = null
		if not " " in golpe:  # le pegó en el cuerpo ("pies", "pecho"...), no fue un golpe suyo: quemado
			_falta(por, "lo quemaron")
			return
	if golpe.ends_with(" manos"):
		# Saque o quemar: el lanzamiento del arquero reinicia la cadena de toques.
		_reiniciar_cadena()
		_quemando_por = por if golpe.begins_with("quemar") else null
	elif por == ultimo_toque and not por.al_arco and (pico_despues_del_toque or (toque_unico and fue_golpe and " " in golpe)):
		_falta(por, "la tocó dos veces")
		if reiniciar_en_falta:
			return
		toques_en_cadena = 0  # sin reinicio: este toque empieza una cadena nueva
	if por != ultimo_toque:
		toques_en_cadena = 0
		fue_golpe = false
	fue_golpe = fue_golpe or " " in golpe
	ultimo_toque = por
	ultimo_golpe = golpe
	pico_despues_del_toque = false
	toques_en_cadena += 1
	toque.emit(por, golpe)
	_anotar("Toque de %s: %s" % [nombre(por), golpe])


## ¿Sería falta si "jugador" le pega ahora? (lo muestra el aro rojo). El que está al arco nunca hace falta.
func no_puede_tocar(jugador: Node) -> bool:
	return jugador != null and jugador == ultimo_toque and not jugador.al_arco and (pico_despues_del_toque or (toque_unico and fue_golpe))


func _al_picar() -> void:
	_quemando_por = null  # quemar que pica en el piso: no pasa nada
	if ultimo_toque != null:
		pico_despues_del_toque = true


func _reiniciar_cadena() -> void:
	ultimo_toque = null
	ultimo_golpe = ""
	fue_golpe = false
	pico_despues_del_toque = false
	toques_en_cadena = 0


# ---------------------------------------------------------------- Gol, faltas y reinicios

func _al_gol() -> void:
	if _reiniciando:
		return
	if ultimo_toque != null:  # si nadie la tocó (cayó sola al reiniciar), no cuenta
		gol.emit(ultimo_toque, ultimo_golpe)
	_anotar("¡GOL!", true)


## Fuera: falta del último que la tocó. Si la tiró el arquero (saque o quemar fallido), no pasa nada: sigue el juego.
func _al_salir_fuera() -> void:
	if _reiniciando:
		return
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null and arquero.tiene_pelota_en_manos():
		_anotar("Fuera con la pelota en las manos del arquero: sigue el juego")  # [mixto] no es falta de nadie
		return
	if _quemando_por != null or (ultimo_toque != null and ultimo_toque.al_arco):
		_quemando_por = null
		_anotar("Fuera del arquero: sigue el juego")  # sin reinicio
	elif ultimo_toque != null:
		_falta(ultimo_toque, "la tiró afuera")
	else:
		_anotar("FUERA (lado o arriba del arco)", true)


## El arquero la tomó con las manos. Si venía directo del tiro de otro (sin picar): falta de ese.
## Si no (picó, o la tocó él mismo), se la queda en las manos y puede sacar o quemar.
func _al_atajar(arquero: Node) -> void:
	if _reiniciando:
		return
	if ultimo_toque != null and ultimo_toque != arquero and not pico_despues_del_toque:
		_falta(ultimo_toque, "se la tiró al arquero")
	else:
		# [mixto] La tomó: la cadena vuelve a cero y el último toque queda NULO (pedido de Pudú 2026-12-10). Antes
		# quedaba el que tiró, y si después la pelota salía, le cobraban "fuera" a él y se iba al arco.
		_reiniciar_cadena()
		_anotar("%s la tomó con las manos" % nombre(arquero))


func _falta(jugador: Node, motivo: String) -> void:
	# [mixto] EL ARQUERO NO HACE FALTAS (pedido de Pudú 2026-12-10): ni aviso, ni sonido, ni animación, ni reinicio.
	if jugador.get("al_arco"):
		_anotar("%s es el arquero: no hace faltas (%s)" % [nombre(jugador), motivo])
		return
	if puntos != null and puntos.puntos >= puntos.meta:
		return  # el juego ya terminó
	falta.emit(jugador, motivo)
	_anotar("FALTA: %s AL ARCO (%s)" % [nombre(jugador), motivo])
	if reiniciar_en_falta:
		_reiniciar_nivel(jugador)


## Todos vuelven a su lugar de inicio; el culpable cambia de lugar y de rol con el arquero y empieza con la
## pelota en las manos (saque; del 15 al 24 puede quemar). El marcador sigue.
func _reiniciar_nivel(culpable: Node) -> void:
	if _reiniciando:
		return
	_reiniciando = true
	await congelar()
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null and arquero != culpable and _inicio.has(culpable):
		var lugar_del_arco: Vector3 = _inicio[arquero]
		_inicio[arquero] = _inicio[culpable]
		_inicio[culpable] = lugar_del_arco
		arquero.poner_al_arco(false)
		culpable.poner_al_arco(true)
	for jugador in _inicio:
		jugador.soltar_pelota()
		jugador.colocar(_inicio[jugador])
		if jugador.has_node("Control"):
			jugador.get_node("Control").olvidar()  # los botones apretados antes de la pausa no cuentan
	_pelota.reiniciar()
	_quemando_por = null
	var nuevo_arquero := _arquero_seguro(culpable)
	if nuevo_arquero != null:
		nuevo_arquero.dar_pelota(_pelota)
	_reiniciando = false


## Congela el juego "pausa_falta" segundos (la pausa de una falta). Si ya estaba en pausa por otra cosa, solo espera.
## [online] En los invitados la llama red_partida.gd cuando le llega el aviso de falta.
func congelar() -> void:
	var mia := congelar_en_falta and not get_tree().paused
	if mia:
		get_tree().paused = true
	await get_tree().create_timer(pausa_falta, true).timeout
	if mia and is_inside_tree():
		get_tree().paused = false


## Anota un evento y, si se pide, después de "espera_reinicio" le da la pelota al arquero (los demás no se mueven).
func _anotar(texto: String, reiniciar_pelota: bool = false) -> void:
	evento.emit(texto)
	print("[evento] ", texto)
	if reiniciar_pelota and not _reiniciando:
		_reiniciando = true
		await get_tree().create_timer(espera_reinicio).timeout
		_pelota.reiniciar()  # corta la cadena de toques
		var arquero := _arquero_seguro()
		if arquero != null:
			arquero.dar_pelota(_pelota)  # la pelota vuelve a las manos del arquero, no al centro
		_quemando_por = null
		_reiniciando = false


## [mixto] Opción A de Pudú (2026-12-13): la cancha nunca queda sin arquero. Si no hay nadie al arco, va "preferido"
## (si no, el primer jugador) delante del arco y el juego sigue normal. Devuelve el arquero (null = no hay jugadores).
func _arquero_seguro(preferido: Node = null) -> Node:
	var arquero := get_tree().get_first_node_in_group("arquero")
	if arquero != null or _inicio.is_empty():
		return arquero
	arquero = preferido if _inicio.has(preferido) else _inicio.keys()[0]
	arquero.poner_al_arco(true)
	var arco := get_tree().get_first_node_in_group("arco") as Node3D
	if arco != null:
		var lugar := arco.global_position + arco.global_basis.z * distancia_arquero_respaldo
		lugar.y = arquero.global_position.y
		_inicio[arquero] = lugar
	arquero.colocar(_inicio[arquero])
	_anotar("No había nadie al arco: %s va al arco" % nombre(arquero))
	return arquero
