# arco.gd — Arco de prueba pegado al muro del arco (greybox).
# Qué hace: detecta si la pelota llega al muro DENTRO del arco (gol)
#           o por los lados / por arriba del arco (fuera), y lo avisa.
# Depende de: que la pelota esté en el grupo "pelota" (lo hace pelota.gd).
#             El nodo raíz va justo en la cara del muro, a ras de piso, mirando hacia la cancha (+Z local).
# Señales que emite: gol(pelota), fuera(pelota).
# Nodos: AreaGol (rectángulo del arco), AreaFuera (todo el muro), Palos (solo se ven, no chocan).
extends Node3D

## La pelota llegó al muro dentro del arco.
signal gol(pelota: Node3D)
## La pelota llegó al muro por los lados o por arriba del arco.
signal fuera(pelota: Node3D)

## Ancho del arco en metros (de palo a palo).
@export var ancho: float = 3.0
## Alto del arco en metros (del piso al travesaño).
@export var alto: float = 2.0
## Cuánto sobresalen las áreas desde el muro hacia la cancha (m). Debe ser mayor que el diámetro
## de la pelota (0,22) más lo que avanza en un ciclo de física (un remate de 16 m/s avanza 0,27 m a 60 ciclos).
@export var profundidad: float = 0.6
## Grosor de los palos dibujados (solo visual).
@export var grosor_palos: float = 0.12

@onready var _area_gol: Area3D = $AreaGol
@onready var _forma_gol: CollisionShape3D = $AreaGol/CollisionShape3D
@onready var _area_fuera: Area3D = $AreaFuera
@onready var _palo_izquierdo: MeshInstance3D = $Palos/PaloIzquierdo
@onready var _palo_derecho: MeshInstance3D = $Palos/PaloDerecho
@onready var _travesano: MeshInstance3D = $Palos/Travesano


func _ready() -> void:
	add_to_group("arco")
	_ajustar_medidas()
	_area_gol.body_entered.connect(_al_entrar_gol)
	_area_fuera.body_entered.connect(_al_entrar_fuera)


## Acomoda el área de gol y los palos según ancho, alto y profundidad del Inspector.
func _ajustar_medidas() -> void:
	var forma := BoxShape3D.new()
	forma.size = Vector3(ancho, alto, profundidad)
	_forma_gol.shape = forma
	_forma_gol.position = Vector3(0.0, alto * 0.5, profundidad * 0.5)
	var medio := grosor_palos * 0.5
	_palo_izquierdo.scale = Vector3(grosor_palos, alto, grosor_palos)
	_palo_izquierdo.position = Vector3(-ancho * 0.5 - medio, alto * 0.5, medio)
	_palo_derecho.scale = Vector3(grosor_palos, alto, grosor_palos)
	_palo_derecho.position = Vector3(ancho * 0.5 + medio, alto * 0.5, medio)
	_travesano.scale = Vector3(ancho + grosor_palos * 2.0, grosor_palos, grosor_palos)
	_travesano.position = Vector3(0.0, alto + medio, medio)


## Punto al que se apunta para rematar: el centro del arco, un poco delante del muro.
func centro_del_arco() -> Vector3:
	return to_global(Vector3(0.0, alto * 0.5, 0.5))


func _al_entrar_gol(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group("pelota"):
		gol.emit(cuerpo)


func _al_entrar_fuera(cuerpo: Node3D) -> void:
	if not cuerpo.is_in_group("pelota"):
		return
	# AreaFuera cubre todo el muro: si la pelota está dentro del arco, eso lo avisa AreaGol.
	if _esta_dentro_del_arco(cuerpo.global_position):
		return
	fuera.emit(cuerpo)


func _esta_dentro_del_arco(posicion_global: Vector3) -> bool:
	var local := to_local(posicion_global)
	return abs(local.x) <= ancho * 0.5 and local.y <= alto
