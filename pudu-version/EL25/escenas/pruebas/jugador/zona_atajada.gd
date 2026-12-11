# zona_atajada.gd — Las MANOS del que está AL ARCO (esfera alrededor del torso). Solo funcionan si "activa".
# Botón atajar (mantener) con la pelota dentro de la zona → la TOMA y la lleva en las manos.
# CHILENA (pelota.ultimo_golpe == "remate chilena"): solo la toma si está en la parte central (alcance_chilena).
# Con la pelota en las manos: lanzar(false) = saque suave; lanzar(true) = QUEMAR (fuerte y recto). Después de lanzar,
# "gracia_tras_lanzar" segundos sin poder volver a tomarla.
# Sin el botón, la pelota solo rebota en el cuerpo (rechazo). La enciende jugador.gd (poner_al_arco).
extends Area3D

## La tomó con las manos.
signal atajada(pelota: Node3D)

## Encendida = puede tomar la pelota. Solo mientras el jugador está al arco.
@export var activa: bool = false
## El jugador dueño de estas manos (de él se lee hacia dónde mira).
@export var jugador: CharacterBody3D
## CHILENA: las manos alcanzan solo esta parte de la zona (1 = igual que cualquier tiro; 0,5 = la mitad del radio).
## Más bajo = más difícil atajar una chilena (vale para arquero IA y humano). Pedido de Pudú 2026-12-09.
@export_range(0.1, 1.0) var alcance_chilena: float = 0.5

@export_group("En las manos")
## Dónde lleva la pelota: metros delante del centro del jugador y sobre el centro.
@export var distancia_manos: float = 0.4
@export var altura_manos: float = 0.25

@export_group("Saque (pase con la pelota en las manos)")
@export var rapidez_saque: float = 9.0
## Grados hacia arriba.
@export var angulo_saque: float = 25.0

@export_group("Quemar (remate con la pelota en las manos)")
@export var rapidez_quemar: float = 18.0
@export var angulo_quemar: float = 4.0

@export_group("Después de lanzar")
## [mixto] Segundos después de su saque o quemar en que el arquero NO puede volver a tomar la pelota. Al lanzar,
## la pelota sale desde dentro de sus manos: sin esto, a veces la volvía a agarrar (había que lanzarla 3 veces).
@export var gracia_tras_lanzar: float = 0.5

## La pelota que lleva en las manos (null = manos vacías).
var pelota_en_manos: RigidBody3D = null
var _lanzo_ms: int = -100000


## Intenta tomar la pelota (si está dentro de la zona). Devuelve true si la tomó.
func tomar() -> bool:
	if not activa or pelota_en_manos != null:
		return false
	if Time.get_ticks_msec() - _lanzo_ms < int(gracia_tras_lanzar * 1000.0):
		return false  # recién la lanzó: no la vuelve a agarrar
	for cuerpo in get_overlapping_bodies():
		if cuerpo.is_in_group("pelota"):
			if cuerpo.get("ultimo_golpe") == "remate chilena" and not _al_alcance(cuerpo, alcance_chilena):
				continue  # chilena: se escapa de las manos si no está bien al centro de la zona
			sostener(cuerpo)
			atajada.emit(cuerpo)
			return true
	return false


## La pelota está dentro de esta parte del radio de la zona (1 = toda la zona).
func _al_alcance(pelota: Node3D, parte: float) -> bool:
	var forma := ($CollisionShape3D as CollisionShape3D).shape as SphereShape3D
	var radio: float = forma.radius if forma != null else 0.9
	return pelota.global_position.distance_to(($CollisionShape3D as Node3D).global_position) <= radio * parte


## Pone la pelota en las manos (al tomarla o al empezar el nivel con ella).
func sostener(pelota: RigidBody3D) -> void:
	pelota_en_manos = pelota
	pelota.detener()


## Suelta la pelota sin lanzarla (al reiniciar).
func soltar() -> void:
	pelota_en_manos = null


## Lanza la pelota hacia donde mira el jugador: saque o quemar.
func lanzar(quemar: bool) -> void:
	if pelota_en_manos == null:
		return
	var pelota := pelota_en_manos
	soltar()
	_lanzo_ms = Time.get_ticks_msec()
	var angulo := deg_to_rad(angulo_quemar if quemar else angulo_saque)
	var rapidez := rapidez_quemar if quemar else rapidez_saque
	var velocidad: Vector3 = jugador.mirando * cos(angulo) * rapidez + Vector3.UP * sin(angulo) * rapidez
	pelota.golpear(velocidad, jugador, "quemar manos" if quemar else "saque manos")


func _physics_process(_delta: float) -> void:
	if pelota_en_manos != null:
		pelota_en_manos.colocar(jugador.global_position + jugador.mirando * distancia_manos + Vector3.UP * altura_manos)
