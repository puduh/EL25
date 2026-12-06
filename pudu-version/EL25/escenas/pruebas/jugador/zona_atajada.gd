# zona_atajada.gd — Las MANOS del que está AL ARCO (esfera alrededor del torso). Solo funcionan si "activa".
# Botón atajar (mantener) con la pelota dentro de la zona → la TOMA y la lleva en las manos.
# Con la pelota en las manos: lanzar(false) = saque suave; lanzar(true) = QUEMAR (fuerte y recto).
# Sin el botón, la pelota solo rebota en el cuerpo (rechazo). La enciende jugador.gd (poner_al_arco).
extends Area3D

## La tomó con las manos.
signal atajada(pelota: Node3D)

## Encendida = puede tomar la pelota. Solo mientras el jugador está al arco.
@export var activa: bool = false
## El jugador dueño de estas manos (de él se lee hacia dónde mira).
@export var jugador: CharacterBody3D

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

## La pelota que lleva en las manos (null = manos vacías).
var pelota_en_manos: RigidBody3D = null


## Intenta tomar la pelota (si está dentro de la zona). Devuelve true si la tomó.
func tomar() -> bool:
	if not activa or pelota_en_manos != null:
		return false
	for cuerpo in get_overlapping_bodies():
		if cuerpo.is_in_group("pelota"):
			sostener(cuerpo)
			atajada.emit(cuerpo)
			return true
	return false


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
	var angulo := deg_to_rad(angulo_quemar if quemar else angulo_saque)
	var rapidez := rapidez_quemar if quemar else rapidez_saque
	var velocidad: Vector3 = jugador.mirando * cos(angulo) * rapidez + Vector3.UP * sin(angulo) * rapidez
	pelota.golpear(velocidad, jugador, "quemar manos" if quemar else "saque manos")


func _physics_process(_delta: float) -> void:
	if pelota_en_manos != null:
		pelota_en_manos.colocar(jugador.global_position + jugador.mirando * distancia_manos + Vector3.UP * altura_manos)
