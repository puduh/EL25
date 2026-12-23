# fluidez_ia.gd — MEDIDOR DE FLUIDEZ: las 3 IA juegan solas "segundos" y se mide qué tan fluido fue.
# Cómo usarlo: abrir pruebas_auto/fluidez_ia.tscn y F6 (el resultado sale en Salida), o sin pantalla:
#   Godot --headless res://pruebas_auto/fluidez_ia.tscn   (variable SEMILLA = sorteo; varía bastante: medir varios; MODO = modo de juego)
# Mide: golpes por minuto, pases, roces sin querer (riesgo de doble toque), faltas, goles, el hueco más largo
# sin golpes y cuánto rato estuvo la pelota quieta en el piso. No es parte del juego: se puede borrar.
extends Node

## Segundos que juegan las IA.
@export var segundos: float = 60.0

var _golpes: int = 0
var _pases: int = 0
var _roces: Dictionary = {}
var _faltas: int = 0
var _goles: int = 0
var _momentos: Array = []
var _quieta: float = 0.0
var _inicio_ms: int = 0


func _ready() -> void:
	if OS.get_environment("SEMILLA") != "":
		seed(int(OS.get_environment("SEMILLA")))
	if OS.get_environment("MODO") != "":
		GameManager.modo = OS.get_environment("MODO")
	var nivel: Node = load("res://Testing3d.tscn").instantiate()
	nivel.get_node("pj/IA").activa = true  # P2 y P3 ya vienen con IA
	add_child(nivel)
	var arbitro := nivel.get_node("Arbitro")
	arbitro.falta.connect(func(_j, _m): _faltas += 1)
	arbitro.gol.connect(func(_j, _g): _goles += 1)
	await get_tree().process_frame
	await get_tree().process_frame
	var pelota: RigidBody3D = get_tree().get_first_node_in_group("pelota")
	pelota.golpeada.connect(_al_tocar)
	_inicio_ms = Time.get_ticks_msec()
	while _segundo() < segundos:
		await get_tree().physics_frame
		if pelota.linear_velocity.length() < 0.3 and not _en_las_manos():
			_quieta += get_physics_process_delta_time()
	_informar()
	if DisplayServer.get_name() == "headless":
		get_tree().quit()


func _al_tocar(por: Node, golpe: String) -> void:
	if " " in golpe:  # golpe con botón ("pase pies", "saque manos"); sin espacio = roce ("pies", "cuerpo")
		_golpes += 1
		_momentos.append(_segundo())
		if golpe.begins_with("pase") or golpe.begins_with("saque"):
			_pases += 1
	else:
		var clave: String = golpe + (" (arquero)" if por.al_arco else "")
		_roces[clave] = _roces.get(clave, 0) + 1


func _informar() -> void:
	var hueco_max := 0.0
	var anterior := 0.0
	for momento in _momentos + [segundos]:
		hueco_max = maxf(hueco_max, momento - anterior)
		anterior = momento
	var roces := 0
	for clave in _roces:
		roces += _roces[clave]
	print("FLUIDEZ golpes/min=%.0f pases=%d roces=%d faltas=%d goles=%d hueco_max=%.1fs quieta=%.0fs roces:%s" % [
			_golpes * 60.0 / segundos, _pases, roces, _faltas, _goles, hueco_max, _quieta, _roces])


func _en_las_manos() -> bool:
	for arquero in get_tree().get_nodes_in_group("arquero"):
		if arquero.tiene_pelota_en_manos():
			return true
	return false


func _segundo() -> float:
	return (Time.get_ticks_msec() - _inicio_ms) / 1000.0
