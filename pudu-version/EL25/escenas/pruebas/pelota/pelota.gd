# pelota.gd — Pelota de prueba (greybox).
# Qué hace: avisa cuando toca el piso u otro cuerpo y cuando alguien la golpea,
#           frena al rodar por el piso y vuelve a su posición inicial con la tecla R
#           o si cae fuera del mapa. Otros nodos la golpean con golpear(), la frenan con detener()
#           o la ponen en un punto con colocar() (escenas de prueba).
#           Tamaño real: 0,22 m de diámetro. El radio se cambia SOLO en la forma de choque
#           (CollisionShape3D) y en la malla; los demás scripts lo leen con radio().
# Depende de: que los pisos estén en el grupo "piso" (pestaña Nodo → Grupos).
#             Los pies de los jugadores en el grupo "pies" (capa 5): su empujón cuenta como toque.
# Señales que emite: toco_piso, toco_cuerpo(cuerpo), golpeada(por, golpe), reiniciada.
#   La pelota NO sabe de reglas: solo avisa. Las faltas las decide partida_prueba.gd.
extends RigidBody3D

## Avisa cada vez que la pelota toca un piso (base de la regla del doble toque).
signal toco_piso
## Avisa cuando la pelota toca algo que no es piso (muro, bloque, arquero...).
signal toco_cuerpo(cuerpo: Node)
## Avisa cuando alguien toca la pelota (quién y con qué golpe). También cuando los pies
## de un jugador la empujan al caminar: en ese caso el golpe es "pies".
signal golpeada(por: Node, golpe: String)
## Avisa cuando la pelota vuelve a su posición inicial (con R, al caer del mapa o porque la partida la reinicia).
signal reiniciada

## Cuánto frena la pelota al rodar por el piso (m/s por segundo). Más alto = rueda menos.
@export var frenado_rodando: float = 1.0
## Si está encendido, la tecla R devuelve la pelota a su posición inicial.
@export var reinicio_con_r: bool = true
## Si la pelota cae por debajo de esta altura (se salió del mapa), se reinicia sola.
@export var altura_caida_reinicio: float = -5.0
## Segundos después de un toque en que NO se avisa "toco_piso" aunque la pelota siga en el piso.
## Es el tiempo que tarda en despegar del piso tras el golpe. Más alto = más permisivo con el doble toque.
@export var gracia_piso_tras_toque: float = 0.15

var _transform_inicial: Transform3D
var _pedir_reinicio: bool = false
var _pedir_velocidad: bool = false
var _velocidad_pedida: Vector3 = Vector3.ZERO
var _posicion_pedida: Vector3 = Vector3.ZERO
# Segundos desde el último toque, y si ya se avisó que la pelota tocó el piso después de ese toque.
var _tiempo_desde_toque: float = 0.0
var _piso_avisado: bool = true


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
		_avisar_piso()
	elif cuerpo.is_in_group("pies"):
		# Los pies de un jugador la empujaron: cuenta como toque de ese jugador.
		# El dueño (owner) del nodo Pies es la raíz de la escena del jugador.
		_anotar_toque()
		golpeada.emit(cuerpo.owner, "pies")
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
