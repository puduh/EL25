# puntos_25.gd — Los PUNTOS del 25: escucha los goles del árbitro y suma según el tipo de gol.
# Cabeza 10, taco 10, normal 5 (pie, volea o rodilla: es el mismo gol), chilena 15.
# REGLA DE PUDÚ (2026-12-23): antes del 20, solo la CHILENA puede completar el marcador de una (ej.: 12 + chilena = 25);
# cualquier otro gol llega como máximo a 20. Del 20 al 24: normal 1, cabeza y taco 2, chilena 3,
# y el último punto SOLO lo hace una chilena: con otros goles el marcador se queda en 24 (casilla "Solo Chilena Termina").
# El arquero puede quemar desde los 15 (desde_quemar). Al llegar a 25 avisa y, después de "espera_reinicio", vuelve a 0.
# No dibuja nada: lo muestra marcador_25.gd.
extends Node

## Cambió el puntaje: puntos actuales, cuánto sumó este gol, su tipo ("cabeza", "normal"...) y quién lo hizo (null = nadie).
signal puntos_cambiaron(puntos: int, suma: int, tipo: String, por: Node)
## Se llegó a la meta (25).
signal llegaron_a_la_meta

## El árbitro que avisa los goles.
@export var arbitro: Node

@export_group("Puntos por gol")
@export var puntos_chilena: int = 15
@export var puntos_cabeza: int = 10
@export var puntos_taco: int = 10
## Gol normal: con el pie, de volea o de rodilla (desde 2026-12-07 son el mismo gol).
@export var puntos_normal: int = 5

@export_group("Reglas")
## Puntaje final del juego.
@export var meta: int = 25
## Desde aquí valen los puntos del tramo final (los tres de abajo). Antes de aquí, ningún gol pasa de este número, salvo la chilena.
@export var inicio_tramo_final: int = 20
## Del 20 al 24: gol normal, gol de cabeza o taco, y chilena.
@export var puntos_tramo_final: int = 1
@export var puntos_lujo_tramo_final: int = 2
@export var puntos_chilena_tramo_final: int = 3
## Encendido = SOLO una chilena puede hacer el último punto (los demás goles se quedan en 24). Apagado = desde el 20, cualquier gol puede terminar.
@export var solo_chilena_termina: bool = true
## Desde este puntaje (y hasta la meta) el arquero puede quemar.
@export var desde_quemar: int = 15
## Segundos que se ve "¡25!" antes de volver a 0.
@export var espera_reinicio: float = 4.0

var puntos: int = 0


func _ready() -> void:
	if arbitro != null:
		arbitro.gol.connect(_al_gol)


## Del 20 al 24: los goles valen 1, 2 o 3.
func en_tramo_final() -> bool:
	return puntos >= inicio_tramo_final and puntos < meta


## Del 15 al 24: el arquero puede quemar.
func se_puede_quemar() -> bool:
	return puntos >= desde_quemar and puntos < meta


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


func _al_gol(por: Node, golpe: String) -> void:
	if puntos >= meta:
		return  # ya se terminó; está por volver a 0
	var tipo := tipo_de_gol(golpe)
	var tope := meta  # hasta dónde puede llegar el marcador con este gol
	if tipo != "chilena":
		if puntos < inicio_tramo_final:
			tope = inicio_tramo_final
		elif solo_chilena_termina:
			tope = meta - 1
	var suma := mini(puntos + _puntos_de(tipo), tope) - puntos
	puntos += suma
	puntos_cambiaron.emit(puntos, suma, tipo, por)
	if puntos >= meta:
		llegaron_a_la_meta.emit()
		await get_tree().create_timer(espera_reinicio).timeout
		puntos = 0
		puntos_cambiaron.emit(puntos, 0, "", null)


func _puntos_de(tipo: String) -> int:
	if en_tramo_final():
		match tipo:
			"chilena":
				return puntos_chilena_tramo_final
			"cabeza", "taco":
				return puntos_lujo_tramo_final
		return puntos_tramo_final
	match tipo:
		"chilena":
			return puntos_chilena
		"cabeza":
			return puntos_cabeza
		"taco":
			return puntos_taco
	return puntos_normal
