# pruebas_auto.gd — PRUEBAS AUTOMÁTICAS: arma la escena de juego (Testing3d), juega sola unos segundos y
# LARGO (~290 líneas): se acepta porque son pruebas (no son parte del juego) y cada una es corta e independiente. Si crece mucho: separar en un archivo por tema dentro de pruebas_auto/.
# revisa que lo importante siga funcionando (levantar, buffer, doble toque, puntos, quemar, saque).
# Cómo usarla: abrir pruebas_auto/pruebas_auto.tscn y apretar F6. El resultado sale en pantalla y en Salida.
# Sin pantalla (Claude, antes de cada commit): Godot --headless res://pruebas_auto/pruebas_auto.tscn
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
	_piso = _pj.global_position.y - _pj.media_altura
	_anotar("PRUEBAS AUTOMÁTICAS")
	_revisar("Levantar en el punto dulce pasa sobre la cabeza", await _levantar(Vector3(0, 0, -0.45)) >= altura_cabeza)
	_revisar("Levantar de costado llega al menos al pecho", await _levantar(Vector3(0.58, 0, -0.16)) >= altura_pecho)
	_revisar("Buffer: K apretado antes de tiempo sale solo", await _buffer())
	_revisar("Doble toque (toque, piso, toque) es falta", await _doble_toque())
	_revisar("Gol de cabeza suma 10 y gol normal 1", _goles(0, ["remate frente", "remate pies"]) == [10, 1])
	_revisar("Del 20 en adelante: normal 0, especial 1", _goles(20, ["remate pies", "remate frente"]) == [0, 1])
	_revisar("Quemar solo del 20 al 24", await _quemar())
	_revisar("Arquero con la pelota: pase = saque", await _saque())
	var volea := [await _volea(0.95), await _volea(1.1), await _volea(1.25)]
	_anotar("   (volea a 0,95 / 1,1 / 1,25 m: calidad %d / %d / %d %%)" % [volea[0] * 100, volea[1] * 100, volea[2] * 100])
	_revisar("Volea en el medio de la zona rosada sale casi perfecta", volea[1] >= 0.9)
	_revisar("Saltando: remate de cabeza (frente) en el aire", await _cabezazo_saltando("Remate"))
	_revisar("Saltando: pase de cabeza (frente) en el aire", await _cabezazo_saltando("Pase"))
	_revisar("Segundo salto en el aire no vuelve a saltar (espacio de la chilena)", await _segundo_salto())
	_revisar("Globo: mantener pase + apretar dominar = pase alto, y uno solo", await _globo())
	_revisar("Toque perfecto destella y toque malo no", await _destello())
	_anotar("\nRESULTADO: %s" % ("TODO BIEN ✔" if _fallas == 0 else "%d FALLARON ✘" % _fallas))
	if DisplayServer.get_name() == "headless":
		get_tree().quit(_fallas)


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
	var anotar := func(_golpe): salio[0] = true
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
	var antes_de_20: bool = _arquero.puede_quemar
	_puntos.puntos = 21
	await _esperar(2)
	var en_21: bool = _arquero.puede_quemar
	_puntos.puntos = 0
	return not antes_de_20 and en_21


func _saque() -> bool:
	_pelota.reiniciar()
	_arquero.dar_pelota(_pelota)
	await _esperar(10)
	var la_tenia: bool = _arquero.tiene_pelota_en_manos()
	_arquero.intentar_golpe("Pase")
	await _esperar(10)
	return la_tenia and not _arquero.tiene_pelota_en_manos() and _arbitro.ultimo_golpe == "saque manos"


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


func _segundo_salto() -> bool:
	await _esperar_reloj(0.4)
	_preparar(Vector3(0, 0, -4.0))
	await _esperar(5)
	_pj.saltar()
	await _esperar(3)
	while _pj.velocity.y > 0.0:
		await get_tree().physics_frame
	_pj.saltar()  # segundo salto en lo más alto
	await _esperar(3)
	var no_salto := _pj.velocity.y <= 0.0
	await _esperar(60)
	return no_salto


## Mantiene pase (L), y sin soltarlo aprieta dominar (K) con la pelota en el punto dulce.
func _globo() -> bool:
	await _esperar_reloj(0.5)
	_preparar(Vector3(0, 0, -0.5))
	await _esperar(5)
	var golpes := [0]
	var anotar := func(_golpe): golpes[0] += 1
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
	_pj.golpeo.disconnect(anotar)
	_anotar("   (globo: sale a %d° hacia arriba, golpes: %d, texto: %s)" % [angulo, golpes[0], _pj.get_node("Golpes/Pase").variante])
	return angulo > 35.0 and golpes[0] == 1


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


# ---------------------------------------------------------------- Ayudantes


## Jugador quieto mirando a −Z en un lugar libre y la pelota en "lugar" (respecto a él), en el piso.
func _preparar(lugar: Vector3, velocidad := Vector3.ZERO) -> void:
	_pelota.reiniciar()
	_pj.colocar(Vector3(5, _pj.global_position.y, 5))
	_pj.mirar_hacia(Vector3.FORWARD)
	var pies: float = _pj.global_position.y - _pj.media_altura
	_pelota.colocar(_pj.global_position + Vector3(lugar.x, 0, lugar.z) + Vector3(0, pies - _pj.global_position.y + _pelota.radio(), 0), velocidad)


func _distancia() -> float:
	var d := _pelota.global_position - _pj.global_position
	return Vector2(d.x, d.z).length()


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
