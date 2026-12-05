# pelota.gd — Pelota de prueba (greybox).
# Qué hace: avisa cuando toca el piso u otro cuerpo y cuando alguien la golpea,
#           frena al rodar por el piso y vuelve a su posición inicial con la tecla R
#           o si cae fuera del mapa. Otros nodos la golpean con golpear() o la frenan con detener().
# Depende de: que los pisos estén en el grupo "piso" (pestaña Nodo → Grupos).
# Señales que emite: toco_piso, toco_cuerpo(cuerpo), golpeada(por, golpe).
extends RigidBody3D

## Avisa cada vez que la pelota toca un piso (base de la regla del doble toque).
signal toco_piso
## Avisa cuando la pelota toca algo que no es piso (muro, bloque, arquero...).
signal toco_cuerpo(cuerpo: Node)
## Avisa cuando alguien golpea la pelota (quién y con qué golpe).
signal golpeada(por: Node, golpe: String)

## Cuánto frena la pelota al rodar por el piso (m/s por segundo). Más alto = rueda menos.
@export var frenado_rodando: float = 1.0
## Si está encendido, la tecla R devuelve la pelota a su posición inicial.
@export var reinicio_con_r: bool = true
## Si la pelota cae por debajo de esta altura (se salió del mapa), se reinicia sola.
@export var altura_caida_reinicio: float = -5.0

var _transform_inicial: Transform3D
var _pedir_reinicio: bool = false
var _pedir_velocidad: bool = false
var _velocidad_pedida: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group("pelota")
	# Detección continua: evita que una pelota rápida atraviese paredes delgadas.
	continuous_cd = true
	# Aviso de contactos: sin esto, la señal body_entered nunca se dispara.
	contact_monitor = true
	max_contacts_reported = 4
	_transform_inicial = global_transform
	body_entered.connect(_al_tocar)


func _al_tocar(cuerpo: Node) -> void:
	if cuerpo.is_in_group("piso"):
		toco_piso.emit()
	else:
		toco_cuerpo.emit(cuerpo)


func _physics_process(delta: float) -> void:
	if global_position.y < altura_caida_reinicio:
		reiniciar()
	if _esta_en_el_piso():
		_frenar_al_rodar(delta)


## Devuelve la pelota a su posición inicial, quieta.
func reiniciar() -> void:
	_pedir_reinicio = true
	sleeping = false  # despierta la pelota: si "duerme", Godot no aplica el cambio


## Le da a la pelota una velocidad nueva (un golpe). "por" y "golpe" solo sirven para avisar.
func golpear(nueva_velocidad: Vector3, por: Node = null, golpe: String = "") -> void:
	_velocidad_pedida = nueva_velocidad
	_pedir_velocidad = true
	sleeping = false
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
		estado.transform = _transform_inicial
		estado.linear_velocity = Vector3.ZERO
		estado.angular_velocity = Vector3.ZERO
	elif _pedir_velocidad:
		_pedir_velocidad = false
		estado.linear_velocity = _velocidad_pedida
		estado.angular_velocity = Vector3.ZERO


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
