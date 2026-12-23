# cargas.gd — CARGAS de la chilena: cada dominada seguida del jugador suma una carga, hasta 3 ("maximo").
# Con todas (3), "tiene_4_cargas" se enciende (el nombre viene de cuando eran 4; ahora manda "maximo") y la chilena (golpes/golpe_chilena.gd) puede pegarle a la pelota;
# sin ellas, la chilena falla y el jugador se cae.
# Las cargas se PIERDEN si la pelota toca el piso, si se reinicia, si la toca otro jugador o si él da otro golpe
# (pase, remate). La chilena las gasta (gastar()). Va en jugador.tscn como nodo "Cargas".
# Emite cargas_cambiaron (la escucha feedback/indicador_cargas.gd: luces sobre la cabeza y sonido).
extends Node

## Cambiaron las cargas (0 a "maximo"). "lista" = llegó al máximo: ya puede hacer chilena.
signal cargas_cambiaron(cargas: int, lista: bool)

## El jugador que domina (normalmente el nodo padre).
@export var jugador: CharacterBody3D
## Dominadas seguidas que hacen falta para la chilena.
## 0 = ninguna (+turbo: nadie toca dos veces seguidas, así que la chilena va directo con el pase de otro).
@export var maximo: int = 3

## Cargas actuales (0 a "maximo").
var cargas: int = 0
## Encendido = tiene todas las cargas: la chilena puede salir.
var tiene_4_cargas: bool = false


func _ready() -> void:
	if jugador != null:
		jugador.golpeo.connect(_al_golpear)
	# La pelota entra a su grupo en su propio _ready, que puede correr después de este.
	_conectar_pelota.call_deferred()


func _conectar_pelota() -> void:
	var pelota: RigidBody3D = jugador.pelota()
	if pelota == null:
		return
	pelota.toco_piso.connect(perder)
	pelota.reiniciada.connect(perder)
	pelota.golpeada.connect(func(por, _golpe): if por != jugador and por != null: perder())


func _al_golpear(golpe: String, _calidad: float) -> void:
	if golpe == "dominar":
		_poner(mini(cargas + 1, maximo))
	elif golpe != "chilena":
		perder()  # pase, remate, saque: la serie se corta (la chilena las gasta ella misma)


## Se pierden todas (piso, reinicio, toque de otro, otro golpe).
func perder() -> void:
	_poner(0)


## La chilena las gasta al intentarla.
func gastar() -> void:
	_poner(0)


func _poner(nuevas: int) -> void:
	if nuevas == cargas:
		return
	cargas = nuevas
	tiene_4_cargas = cargas >= maximo
	cargas_cambiaron.emit(cargas, tiene_4_cargas)
