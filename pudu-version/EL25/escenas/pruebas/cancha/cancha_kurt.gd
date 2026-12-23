# cancha_kurt.gd — Raíz de una cancha de Kurt (rama mixto): lo VISUAL y el ARCO son de Kurt, la jugabilidad es la de Pudú.
# Las 4 escenas (cancha_barrio, cancha_sintetico, cancha_calle, cancha_valparaiso) usan este script; solo cambia court_id.
# Cómo se arma (todo al empezar, por código):
#   · VisualKurt: el modelo de Kurt (kurt/scripts/gameplay/court.gd) GIRADO 90°: su arco, que en su juego está en la
#     punta (+X), queda mirando a la cancha de Pudú (se ataca hacia −Z). Su línea de gol queda en z = linea_de_gol_z.
#   · ArcoKurt: los postes, el travesaño y la red de Kurt (kurt/scripts/gameplay/goal.gd), que sí chocan con la pelota.
#   · LuzKurt: cielo, sol y efectos de Kurt (street_lighting.gd). Apaga la luz y el ambiente que traiga la partida.
#   · Piso y Muros: los choques, en los muros de Kurt (costados, atrás del arco y el otro extremo: cancha entera de
#     20 m). Con cancha_completa apagada, el lado lejano es una pared invisible (media cancha, como en Pudú).
#   · EfectosKurt: polvo al correr, estela de la pelota y la red que se infla (kurt/scripts/visual/street_vfx.gd).
#   · AmbienteKurt: el sonido de fondo de la cancha (mar, gaviotas, ascensores, grillos...; ambiente_cancha.gd).
#   · AUTOS: en la Calle ("traffic" en court.gd) cruza un auto cada cierto rato (escenas/pruebas/auto/auto.tscn).
#     [mixto-kurt] Con autos_en_ambos_sentidos: dos, uno por pista y en sentidos contrarios, cada uno con su reloj.
#   · [mixto-kurt] PEATONES: en la Calle, gente del barrio (escenas/pruebas/peatones/peatones.gd).
#   · [mixto-kurt] MurosTransparentes: el muro del lado de la cámara se vuelve transparente donde tapa la pelota
#     (kurt/scripts/visual/muros_transparentes.gd).
#   · Al Arbitro de la partida le agranda su "limite_cancha" para que la cancha larga no cuente como salida.
#   · El nodo Arco de la partida (grupo "arco", arco.gd de Pudú) se acomoda al arco de Kurt: mismo ancho y alto, su área
#     de gol justo detrás de la línea de gol, y sus palos blancos se esconden. Así el árbitro, la IA y los remates de
#     Pudú siguen recibiendo "gol" y "fuera" igual que antes (fuera = cruza la línea de fondo por el lado del arco).
# MÚSICA: la canción de esta cancha va en "musica" (GameManager la busca por el grupo "cancha"). Vacía = la de siempre.
# Depende de: kurt/ (modelos, texturas y scripts de Kurt), Forward+, y un nodo en el grupo "arco" con arco.gd. No emite señales.
extends Node3D

const COURT := preload("res://kurt/scripts/gameplay/court.gd")
const GOAL := preload("res://kurt/scripts/gameplay/goal.gd")
const LUZ := preload("res://kurt/scripts/visual/street_lighting.gd")
const VFX := preload("res://kurt/scripts/visual/street_vfx.gd")  # polvo, estela y red (de Kurt)
const AMBIENTE := preload("res://kurt/scripts/audio/ambiente_cancha.gd")  # sonido de fondo de cada cancha (de Kurt)
const AUTO := preload("res://escenas/pruebas/auto/auto.tscn")
const PEATONES := preload("res://escenas/pruebas/peatones/peatones.gd")  # [mixto-kurt]
const PERRO := preload("res://escenas/pruebas/peatones/perro.gd")
const MUROS_TRANSPARENTES := preload("res://kurt/scripts/visual/muros_transparentes.gd")  # [mixto-kurt]
## En el modelo de Kurt la línea de gol está en x = 9,6 (ver court.gd).
const LINEA_GOL_KURT := 9.6

## Qué cancha de Kurt: "barrio", "sintetico", "calle" o "valparaiso".
@export var court_id: String = "valparaiso"
## Canción que suena en esta cancha durante la partida (en vez de musika25/gameplay.mp3).
@export var musica: AudioStream
## true = apaga el sol (DirectionalLight3D) y el WorldEnvironment de la partida, porque esta cancha trae los de Kurt.
@export var apagar_luz_de_la_partida: bool = true

@export_group("Medidas")
## Dónde queda la línea de gol (z). La partida de Pudú tiene su arco en z = −7.
@export var linea_de_gol_z: float = -7.0
## Altura del piso (y). El de Pudú está en 0,25.
@export var altura_piso: float = 0.25
## true = se juega en la cancha entera de Kurt (20 m de largo: el límite lejano es su muro del otro extremo).
## false = media cancha, como en las canchas de Pudú (pared invisible en limite_lejos_z).
@export var cancha_completa: bool = true
## Pared invisible del lado lejano (z), solo si cancha_completa está apagada. 7 = media cancha.
@export var limite_lejos_z: float = 7.0
## Con la cancha entera, cuánto se alejan las cámaras fijas de la partida (1 = igual que en media cancha).
@export var brazo_camaras: float = 1.35
## [2026-12-23] La zona de "fuera" empieza a estos metros DETRÁS de la línea de gol: una pelota que apenas pasa por el
## lado del arco sigue en juego. Entre la línea y el muro del fondo hay 1 m (Calle) o 1,25 m (las demás). 0 = en la línea.
@export_range(0.0, 0.7) var fuera_mas_atras: float = 0.5
## Alto de los muros invisibles (m).
@export var alto_muros: float = 10.0

@export_group("Autos")
## En la Calle (la cancha de Kurt que tiene "traffic"): true = cada cierto rato cruza un auto (escenas/pruebas/auto/).
@export var con_autos: bool = true
## Dónde cruza la calle, en las medidas de Kurt (su x; ver traffic.gd de Kurt: LANE_X = −3).
@export var calle_x_kurt: float = -3.0
## [mixto-kurt] true = pasan autos por las dos pistas, en sentidos contrarios (cada uno con su reloj; a veces juntos).
@export var autos_en_ambos_sentidos: bool = true
## [mixto-kurt] Cuánto se corre cada pista del centro de la calle (m). La calle mide 7 m de ancho.
@export var carril_autos: float = 1.6
## [mixto-kurt] En la Calle: gente que camina, espera micro y cruza el pasaje (la pelota rebota en ellos).
@export var con_peatones: bool = true
## En la Calle: cada tanto llega un perro que juega con la pelota o se la lleva un ratito.
@export var con_perro: bool = true

@export_group("Vista")
## [mixto-kurt] true = el muro del lado de la cámara (y el techo de enfrente en la Calle) se vuelve transparente donde
## tapa la pelota. Las perillas (cuánto, qué tan rápido) están en el nodo MurosTransparentes, que se crea al jugar.
@export var muros_transparentes: bool = true

## Rectángulo donde se juega, visto desde arriba (x = ancho, y = z de la partida). Se llena al armar los muros.
## Lo leen las IA (control_ia.gd) para ubicarse sin medidas fijas. Vacío = todavía no se arma.
var area_de_juego: Rect2 = Rect2()

var _goal: Node3D


func _enter_tree() -> void:
	add_to_group("cancha")


func _ready() -> void:
	var visual := Node3D.new()
	visual.name = "VisualKurt"
	visual.set_script(COURT)
	visual.set("court_id", court_id)
	visual.set("crear_choques", false)
	visual.rotation_degrees.y = 90.0  # +X de Kurt (su arco) pasa a −Z (el arco de Pudú)
	visual.position = Vector3(0.0, altura_piso, linea_de_gol_z + LINEA_GOL_KURT)
	add_child(visual)
	_goal = Node3D.new()
	_goal.name = "ArcoKurt"
	_goal.set_script(GOAL)
	_goal.position = Vector3(LINEA_GOL_KURT, 0.0, 0.0)  # dentro del modelo girado: el arco de Kurt en su lugar
	visual.add_child(_goal)
	var luz := Node3D.new()
	luz.name = "LuzKurt"
	luz.set_script(LUZ)
	luz.set("court_id", court_id)
	# Girada y corrida igual que el modelo de Kurt: el sol entra por donde él lo puso (si no, Valparaíso quedaba a la
	# sombra del cerro, "de noche") y los focos y faroles caen en su lugar.
	luz.rotation_degrees.y = 90.0
	luz.position = Vector3(0.0, altura_piso, linea_de_gol_z + LINEA_GOL_KURT)
	add_child(luz)
	_crear_choques(visual)
	if muros_transparentes:  # [mixto-kurt] después de los choques: usa el área de juego
		var muros := Node3D.new()
		muros.name = "MurosTransparentes"
		muros.set_script(MUROS_TRANSPARENTES)
		muros.set("x_desde", area_de_juego.end.x - 0.25)
		muros.set("z_desde", area_de_juego.position.y - 3.0)
		muros.set("z_hasta", area_de_juego.end.y + 3.0)
		muros.set("y_piso", altura_piso)
		add_child(muros)
		muros.preparar(visual)
	var efectos := Node3D.new()
	efectos.name = "EfectosKurt"
	efectos.set_script(VFX)
	efectos.set("court_id", court_id)
	add_child(efectos)
	var ambiente := Node3D.new()
	ambiente.name = "AmbienteKurt"
	ambiente.set_script(AMBIENTE)
	ambiente.set("court_id", court_id)
	add_child(ambiente)
	if con_autos and COURT.info(court_id).get("traffic", false):
		var auto := AUTO.instantiate()
		auto.position = Vector3(calle_x_kurt, 0.0, 0.0)  # dentro del modelo girado: su calle
		if autos_en_ambos_sentidos:  # [mixto-kurt] cada uno por su pista (a la derecha, como en Chile)
			auto.set("carril_x", -carril_autos)
		visual.add_child(auto)
		if autos_en_ambos_sentidos:
			var otro := AUTO.instantiate()
			otro.name = "AutoVuelta"
			otro.position = Vector3(calle_x_kurt, 0.0, 0.0)
			otro.rotation.y = PI  # viene en el otro sentido
			otro.set("carril_x", -carril_autos)
			otro.set("tramo_cancha", Vector2(-7.35, 7.6))  # el mismo tramo, visto desde el otro lado
			otro.set("primer_auto", Vector2(16.0, 30.0))
			otro.set("entre_autos", Vector2(20.0, 38.0))
			visual.add_child(otro)
	if con_peatones and COURT.info(court_id).get("traffic", false):
		var gente := Node3D.new()
		gente.name = "Peatones"
		gente.set_script(PEATONES)
		visual.add_child(gente)
	if con_perro and con_autos and COURT.info(court_id).get("traffic", false):
		var perro := Node3D.new()
		perro.name = "Perro"
		perro.set_script(PERRO)
		visual.add_child(perro)
	if apagar_luz_de_la_partida:
		_apagar_luz_de_la_partida()
	_acomodar_arco.call_deferred()


## Piso y muros (BoxShape3D, capa mundo, chocan con jugador y pelota como los de cancha_baby).
func _crear_choques(visual: Node3D) -> void:
	var piso := StaticBody3D.new()
	piso.name = "Piso"
	piso.collision_mask = 5
	piso.add_to_group("piso")
	add_child(piso)
	_caja(piso, Vector3(60.0, 0.5, 60.0), Vector3(0.0, altura_piso - 0.25, 0.0))
	var muros := StaticBody3D.new()
	muros.name = "Muros"
	muros.collision_mask = 5
	add_child(muros)
	# Medidas de Kurt (en su modelo): muros largos en z = back_z y front_z, muro de atrás del arco en x = end_x.
	var izquierda: float = visual.get("back_z")   # su muro de grafitis → nuestro costado izquierdo (x)
	var derecha: float = visual.get("front_z")    # su muro bajo → nuestro costado derecho (x)
	var punta: float = float(COURT.info(court_id).get("end_x", visual.get("end_x")))
	var fondo: float = linea_de_gol_z - (punta - LINEA_GOL_KURT)
	# Lado lejano: el muro de Kurt del otro extremo (su x = −end_x) o la pared invisible de media cancha.
	var lejos: float = linea_de_gol_z + LINEA_GOL_KURT + punta if cancha_completa else limite_lejos_z
	var h := alto_muros
	var largo := lejos - fondo + 2.0
	var centro_z := (lejos + fondo) * 0.5
	var ancho := derecha - izquierda + 2.0
	area_de_juego = Rect2(izquierda, fondo, derecha - izquierda, lejos - fondo)
	_caja(muros, Vector3(ancho, h, 1.0), Vector3((izquierda + derecha) * 0.5, altura_piso + h * 0.5, fondo - 0.5))
	_caja(muros, Vector3(ancho, h, 1.0), Vector3((izquierda + derecha) * 0.5, altura_piso + h * 0.5, lejos + 0.5))
	_caja(muros, Vector3(1.0, h, largo), Vector3(izquierda - 0.5, altura_piso + h * 0.5, centro_z))
	_caja(muros, Vector3(1.0, h, largo), Vector3(derecha + 0.5, altura_piso + h * 0.5, centro_z))
	# El árbitro de Pudú reinicia si la pelota pasa |x| o |z| > limite_cancha: con la cancha larga hay que agrandarlo.
	var mayor: float = maxf(maxf(absf(fondo), absf(lejos)), maxf(absf(izquierda), absf(derecha)))
	if get_parent() != null:
		for hermano in get_parent().get_children():
			if "limite_cancha" in hermano:
				hermano.set("limite_cancha", maxf(float(hermano.get("limite_cancha")), mayor + 1.0))
	if cancha_completa:
		_acomodar_camaras((fondo + lejos) * 0.5)  # en media cancha las cámaras miraban a z = 0


## Cámaras fijas de la partida (Rig → Pivot → Camera3D, como CamaraLateralTV): con la cancha entera se corren hacia el
## centro de la cancha larga y se alejan (brazo_camaras) para que se vea completa. Las que cuelgan del jugador no se tocan.
func _acomodar_camaras(corrimiento_z: float) -> void:
	for hermano in get_parent().get_children():
		var pivote := hermano.get_node_or_null("Pivot") as Node3D if hermano is Node3D else null
		if pivote == null:
			continue
		(hermano as Node3D).position.z += corrimiento_z
		for camara in pivote.get_children():
			if camara is Camera3D:
				(camara as Camera3D).position *= brazo_camaras


func _caja(cuerpo: StaticBody3D, medidas: Vector3, lugar: Vector3) -> void:
	var forma := BoxShape3D.new()
	forma.size = medidas
	var choque := CollisionShape3D.new()
	choque.shape = forma
	choque.position = lugar
	cuerpo.add_child(choque)


func _apagar_luz_de_la_partida() -> void:
	if get_parent() == null:
		return
	for hermano in get_parent().get_children():
		if hermano is DirectionalLight3D:
			(hermano as DirectionalLight3D).visible = false
		elif hermano is WorldEnvironment:
			hermano.queue_free()


## El Arco de Pudú (solo detecta gol y fuera) toma las medidas del arco de Kurt y se esconde: la raíz queda detrás de
## la línea de gol (su área de gol, de "profundidad" metros, termina justo en la línea).
func _acomodar_arco() -> void:
	var arco := get_tree().get_first_node_in_group("arco") as Node3D
	if arco == null or _goal == null:
		return
	arco.set("ancho", float(_goal.get("half_width")) * 2.0)
	arco.set("alto", float(_goal.get("height")))
	arco.global_position = Vector3(0.0, altura_piso, linea_de_gol_z - float(arco.get("profundidad")))
	arco.global_rotation = Vector3.ZERO
	arco.set("retroceso_fuera", fuera_mas_atras)
	if arco.has_method("_ajustar_medidas"):
		arco.call("_ajustar_medidas")
	var palos := arco.get_node_or_null("Palos") as Node3D
	if palos:
		palos.visible = false
