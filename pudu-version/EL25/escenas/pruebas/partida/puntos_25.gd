# puntos_25.gd — Los PUNTOS del 25: escucha los goles del árbitro y suma según el tipo de gol.
# Cabeza 10, taco 5, normal 5 (pie, volea o rodilla: es el mismo gol), chilena 15. Del 20 al 25: normal 1 y gol de lujo 5
# (cabeza, taco o chilena: un gol de lujo en 20 gana el juego); antes de 20 un gol suma todo, aunque pase de 25 (gana). Al llegar a 25 avisa y, después de "espera_reinicio", vuelve a 0.
# No dibuja nada: lo muestra marcador_25.gd.
extends Node

## Cambió el puntaje: puntos actuales, cuánto sumó este gol y su tipo ("cabeza", "normal"...).
signal puntos_cambiaron(puntos: int, suma: int, tipo: String)
## Se llegó a la meta (25).
signal llegaron_a_la_meta

## El árbitro que avisa los goles.
@export var arbitro: Node

@export_group("Puntos por gol")
@export var puntos_chilena: int = 15
@export var puntos_cabeza: int = 10
@export var puntos_taco: int = 5
## Gol normal: con el pie, de volea o de rodilla (desde 2026-12-07 son el mismo gol).
@export var puntos_normal: int = 5

@export_group("Reglas")
## Puntaje final del juego.
@export var meta: int = 25
## Desde aquí: gol normal = "puntos_tramo_final" y gol de lujo = "puntos_lujo_tramo_final" (sin pasar de la meta). Antes de aquí, un gol suma todo lo suyo, aunque llegue a la meta o más.
@export var inicio_tramo_final: int = 20
@export var puntos_tramo_final: int = 1
@export var puntos_lujo_tramo_final: int = 5
## Segundos que se ve "¡25!" antes de volver a 0.
@export var espera_reinicio: float = 4.0

var puntos: int = 0


func _ready() -> void:
	if arbitro != null:
		arbitro.gol.connect(_al_gol)


## Del 20 al 24 (ahí el arquero puede quemar).
func en_tramo_final() -> bool:
	return puntos >= inicio_tramo_final and puntos < meta


## Tipo de gol según el golpe ("remate volea", "pase frente", "taco"...): la última palabra es la zona.
func tipo_de_gol(golpe: String) -> String:
	var zona := golpe.get_slice(" ", golpe.get_slice_count(" ") - 1)
	match zona:
		"chilena":
			return "chilena"
		"frente", "cabeza":
			return "cabeza"
		"taco":
			return "taco"
	return "normal"


func _al_gol(_por: Node, golpe: String) -> void:
	if puntos >= meta:
		return  # ya se terminó; está por volver a 0
	var tipo := tipo_de_gol(golpe)
	var suma := 0
	if puntos >= inicio_tramo_final:
		suma = mini(puntos + (puntos_lujo_tramo_final if tipo != "normal" else puntos_tramo_final), meta) - puntos
	else:
		suma = _puntos_de(tipo)  # antes del 20 suma todo, aunque llegue a 25 o más (gana)
	puntos += suma
	puntos_cambiaron.emit(puntos, suma, tipo)
	if puntos >= meta:
		llegaron_a_la_meta.emit()
		await get_tree().create_timer(espera_reinicio).timeout
		puntos = 0
		puntos_cambiaron.emit(puntos, 0, "")


func _puntos_de(tipo: String) -> int:
	match tipo:
		"chilena":
			return puntos_chilena
		"cabeza":
			return puntos_cabeza
		"taco":
			return puntos_taco
	return puntos_normal
