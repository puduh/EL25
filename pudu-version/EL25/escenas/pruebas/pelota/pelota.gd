# pelota.gd — Pelota (0,22 m). Solo avisa (piso, toques, reinicio); las reglas las decide el árbitro (partida/arbitro_25.gd).
# LARGO (~210 líneas): se acepta porque la física de la pelota (amortiguar roces, frenar al rodar, avisar eventos) tiene que estar en un solo lugar. En la versión base: separar el registro de eventos.
# Si choca sin botón con Pies o CuerpoFisico (grupo "partes_jugador"), cuenta como toque y se AMORTIGUA;
# el pecho amortigua más. Los pisos deben estar en el grupo "piso". R = reiniciar. Sensación: MECANICAS_A_CONSEGUIR.md §7.
extends RigidBody3D

const MODO := preload("res://escenas/pruebas/modos/modo_pudu_mas_mas.gd")  # [Pudú++] valores del modo
const TIPOS := preload("res://escenas/pruebas/pelota/tipos_pelota.gd")  # la pelota elegida (física y piel)

## Avisa cada vez que la pelota toca un piso (base de la regla del doble toque).
signal toco_piso
## Avisa cuando la pelota toca algo que no es piso (muro, bloque, arquero...).
signal toco_cuerpo(cuerpo: Node)
## Alguien la tocó: con un golpe ("dominar", "pase"...) o sin botón ("taco", "pies", "pecho", "cuerpo").
signal golpeada(por: Node, golpe: String)
## Avisa cuando la pelota vuelve a su posición inicial (con R, al caer del mapa o porque la partida la reinicia).
signal reiniciada

## Cuánto frena la pelota al rodar por el piso (m/s por segundo). Más alto = rueda menos.
@export var frenado_rodando: float = 1.0
## Si está encendido, la tecla R devuelve la pelota a su posición inicial.
@export var reinicio_con_r: bool = true
## Si la pelota cae por debajo de esta altura (se salió del mapa), se reinicia sola.
@export var altura_caida_reinicio: float = -5.0
## Segundos tras un toque en que el piso todavía no cuenta (lo que tarda en despegar). Más alto = más permisivo.
@export var gracia_piso_tras_toque: float = 0.15

@export_group("Toque con el cuerpo de un jugador")
## Rapidez horizontal máxima (m/s) tras chocar SIN botón con pies o cuerpo. Más bajo = amortigua más.
@export var rapidez_maxima_toque_cuerpo: float = 1.2
## Cuánto rebota hacia arriba al chocar con un jugador (0 = nada, cae muerta; 1 = rebota entera).
@export_range(0.0, 1.0) var rebote_toque_cuerpo: float = 0.3
## Segundos tras un golpe con botón en que no se amortigua (así un pase pegado al pie sale entero).
@export var gracia_tras_golpe: float = 0.06

@export_group("Toque con el pecho")
## Rapidez (m/s) con que el pecho la deja caer hacia afuera. Más alto = cae más lejos.
@export var rapidez_salida_pecho: float = 0.7
## Cuánto rebota hacia arriba al chocar con el pecho (0 = cae muerta). Un poco de rebote da tiempo para dominar.
@export_range(0.0, 1.0) var rebote_toque_pecho: float = 0.2

var _transform_inicial: Transform3D
var _pedir_reinicio: bool = false
var _pedir_velocidad: bool = false
var _velocidad_pedida: Vector3 = Vector3.ZERO
var _posicion_pedida: Vector3 = Vector3.ZERO
# Segundos desde el último toque, y si ya se avisó que la pelota tocó el piso después de ese toque.
var _tiempo_desde_toque: float = 0.0
var _piso_avisado: bool = true
# Segundos desde el último golpe con botón (golpear()).
var _tiempo_desde_golpe: float = 10.0
## Último golpe que la tocó ("remate chilena", "pase", "cuerpo"...). Se borra al tocar el piso o al reiniciar.
## Lo leen las manos del arquero (zona_atajada.gd): una chilena es más difícil de tomar.
var ultimo_golpe: String = ""


func _ready() -> void:
	add_to_group("pelota")
	MODO.aplicar(self, MODO.PELOTA)  # [Pudú++] valores del modo, solo si es el elegido
	TIPOS.aplicar(self)  # la elegida en el menú; la Clásica no cambia nada
	# Detección continua: evita que una pelota rápida atraviese paredes delgadas.
	continuous_cd = true
	# Aviso de contactos: sin esto, la señal body_entered nunca se dispara.
	contact_monitor = true
	max_contacts_reported = 4
	_transform_inicial = global_transform
	body_entered.connect(_al_tocar)


func _al_tocar(cuerpo: Node) -> void:
	if cuerpo.is_in_group("piso"):
		_avisar_piso()
	elif cuerpo.is_in_group("partes_jugador"):
		# Pies o cuerpo de un jugador: cuenta como toque suyo (owner = raíz de la escena del jugador).
		_anotar_toque()
		ultimo_golpe = _tipo_de_toque(cuerpo)
		golpeada.emit(cuerpo.owner, ultimo_golpe)
	else:
		toco_cuerpo.emit(cuerpo)


func _physics_process(delta: float) -> void:
	_tiempo_desde_toque += delta
	if global_position.y < altura_caida_reinicio:
		reiniciar()
	if _esta_en_el_piso():
		_frenar_al_rodar(delta)
		# Si la pelota rueda sin despegarse, Godot no vuelve a avisar el choque con el piso;
		# por eso se revisa aquí si ya tocó el piso después del último toque.
		if not _piso_avisado and _tiempo_desde_toque > gracia_piso_tras_toque:
			_avisar_piso()


func _avisar_piso() -> void:
	if _tiempo_desde_toque <= gracia_piso_tras_toque:
		return  # todavía está despegando del golpe: no cuenta
	_piso_avisado = true
	ultimo_golpe = ""
	toco_piso.emit()


func _anotar_toque() -> void:
	_tiempo_desde_toque = 0.0
	_piso_avisado = false


## Radio de la pelota (m), leído de su forma de choque. Así nadie escribe el tamaño a mano.
func radio() -> float:
	var forma := $CollisionShape3D.shape as SphereShape3D
	if forma == null:
		push_warning("pelota.gd: la forma de choque no es una esfera; radio() devuelve 0.")
		return 0.0
	return forma.radius


## Devuelve la pelota a su posición inicial, quieta.
func reiniciar() -> void:
	colocar(_transform_inicial.origin)
	_piso_avisado = true
	ultimo_golpe = ""
	reiniciada.emit()


## Pone la pelota en un punto (coordenadas globales) con una velocidad de partida (por defecto, quieta).
## Lo usan las escenas de prueba para repetir siempre el mismo lanzamiento.
func colocar(posicion: Vector3, velocidad_inicial: Vector3 = Vector3.ZERO) -> void:
	_posicion_pedida = posicion
	_velocidad_pedida = velocidad_inicial
	_pedir_reinicio = true
	sleeping = false  # despierta la pelota: si "duerme", Godot no aplica el cambio


## Le da a la pelota una velocidad nueva (un golpe). "por" y "golpe" solo sirven para avisar.
func golpear(nueva_velocidad: Vector3, por: Node = null, golpe: String = "") -> void:
	_velocidad_pedida = nueva_velocidad
	_pedir_velocidad = true
	sleeping = false
	_anotar_toque()
	ultimo_golpe = golpe
	golpeada.emit(por, golpe)


## Deja la pelota quieta donde está (por ejemplo, cuando el arquero la ataja).
func detener() -> void:
	_velocidad_pedida = Vector3.ZERO
	_pedir_velocidad = true
	sleeping = false


func _integrate_forces(estado: PhysicsDirectBodyState3D) -> void:
	# Los cambios "a mano" se hacen aquí: es la forma segura de mover un RigidBody3D.
	if _pedir_reinicio:
		_pedir_reinicio = false
		_pedir_velocidad = false
		estado.transform = Transform3D(_transform_inicial.basis, _posicion_pedida)
		estado.linear_velocity = _velocidad_pedida
		estado.angular_velocity = Vector3.ZERO
	elif _pedir_velocidad:
		_pedir_velocidad = false
		_tiempo_desde_golpe = 0.0
		estado.linear_velocity = _velocidad_pedida
		estado.angular_velocity = Vector3.ZERO
	else:
		_tiempo_desde_golpe += estado.step
		var parte := _parte_de_jugador_tocada(estado) if _tiempo_desde_golpe > gracia_tras_golpe else null
		if parte == null:
			return
		var v := estado.linear_velocity
		if _tipo_de_toque(parte) == "pecho":
			# El pecho la deja caer hacia afuera (si no, cae sobre los propios pies y cuenta como otro toque).
			var afuera := estado.transform.origin - (parte as Node3D).global_position
			afuera.y = 0.0
			_amortiguar(estado, afuera.normalized() * rapidez_salida_pecho, rebote_toque_pecho)
		else:
			_amortiguar(estado, Vector3(v.x, 0.0, v.z).limit_length(rapidez_maxima_toque_cuerpo), rebote_toque_cuerpo)


## La parte de un jugador (grupo "partes_jugador") que la pelota está tocando ahora, o null.
func _parte_de_jugador_tocada(estado: PhysicsDirectBodyState3D) -> Node:
	for i in estado.get_contact_count():
		var otro := estado.get_contact_collider_object(i)
		if otro is Node and otro.is_in_group("partes_jugador"):
			return otro
	return null


## El cuerpo amortigua: la pelota sale con esta velocidad horizontal y casi no rebota.
## (Sin esto, el cuerpo es una pared que avanza con fuerza infinita y la lanza lejos.)
func _amortiguar(estado: PhysicsDirectBodyState3D, horizontal: Vector3, rebote: float) -> void:
	var vy := estado.linear_velocity.y
	estado.linear_velocity = horizontal + Vector3.UP * (vy * rebote if vy > 0.0 else vy)
	estado.angular_velocity *= 0.5


## Con qué parte del jugador chocó: "taco", "pies", "pecho" o "cuerpo" (lo decide el jugador).
func _tipo_de_toque(parte: Node) -> String:
	if parte.owner != null and parte.owner.has_method("tipo_de_toque"):
		return parte.owner.tipo_de_toque(parte, self)
	return "pies" if parte.name == "Pies" else "cuerpo"


func _unhandled_input(evento: InputEvent) -> void:
	if reinicio_con_r and evento is InputEventKey and evento.pressed and not evento.echo \
			and evento.keycode == KEY_R:
		reiniciar()


func _esta_en_el_piso() -> bool:
	for cuerpo in get_colliding_bodies():
		if cuerpo.is_in_group("piso"):
			return true
	return false


func _frenar_al_rodar(delta: float) -> void:
	var horizontal := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var rapidez := horizontal.length()
	if rapidez < 0.01:
		return
	# Le quita velocidad horizontal sin pasarse de cero (no la hace retroceder).
	var nueva_rapidez: float = max(rapidez - frenado_rodando * delta, 0.0)
	var cambio := horizontal.normalized() * (nueva_rapidez - rapidez)
	apply_central_impulse(cambio * mass)
