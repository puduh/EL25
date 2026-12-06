# prueba_rebote.gd — Banco de pruebas de la pelota (para comparar 60 y 120 ciclos de física).
# Qué hace: con tres teclas lanza siempre la misma prueba y muestra los resultados en pantalla:
#           1 = soltar desde una altura y medir cada bote,
#           2 = hacerla rodar y medir cuántos metros recorre hasta pararse,
#           3 = dispararla contra un muro delgado y ver si lo atraviesa.
#           Arriba muestra los ciclos de física actuales (Ajustes del proyecto → Physics → Common →
#           Physics Ticks per Second). Para comparar: probar con 60, cambiar a 120 y probar de nuevo.
# Depende de: una pelota en el grupo "pelota" con colocar() y radio() (pelota.gd),
#             y de los nodos hijos MuroDelgado (StaticBody3D) y Texto (Label).
# Señales que emite: ninguna.
extends Node3D

@export_group("Prueba 1: botes")
## Altura desde la que se suelta la pelota, medida desde su parte de abajo hasta el piso (m).
@export var altura_soltar: float = 2.0
## Cuántos botes se anotan antes de dar la prueba por terminada.
@export var botes_a_medir: int = 5

@export_group("Prueba 2: rodar")
## Rapidez con que parte rodando la pelota por el piso (m/s).
@export var rapidez_rodar: float = 5.0
## Bajo esta rapidez (m/s) se considera que la pelota ya se paró.
@export var rapidez_parada: float = 0.05

@export_group("Prueba 3: muro")
## Rapidez del disparo contra el muro delgado (m/s). Un remate muy fuerte anda por 30 m/s.
@export var rapidez_disparo: float = 30.0
## Altura del disparo (centro de la pelota sobre el piso, m).
@export var altura_disparo: float = 0.5
## Segundos que se espera para revisar si la pelota atravesó el muro.
@export var espera_muro: float = 1.0

var _pelota: RigidBody3D
var _prueba: String = ""
var _tiempo: float = 0.0
var _resultado: String = "Aprieta 1, 2 o 3."
# Botes
var _botes: Array[float] = []
var _altura_maxima: float = 0.0
var _subiendo: bool = false
# Rodar
var _inicio_rodar: Vector3

@onready var _muro: StaticBody3D = $MuroDelgado
@onready var _texto: Label = $Texto


func _ready() -> void:
	_pelota = get_tree().get_first_node_in_group("pelota") as RigidBody3D


func _unhandled_input(evento: InputEvent) -> void:
	if not (evento is InputEventKey and evento.pressed and not evento.echo):
		return
	match evento.keycode:
		KEY_1: probar_botes()
		KEY_2: probar_rodar()
		KEY_3: probar_muro()


## Prueba 1: suelta la pelota quieta desde altura_soltar.
func probar_botes() -> void:
	_empezar("botes")
	_botes.clear()
	_altura_maxima = 0.0
	_subiendo = false
	_pelota.colocar(Vector3(0.0, altura_soltar + _pelota.radio(), 0.0))


## Prueba 2: la pelota parte rodando por el piso hacia +X (lejos del muro).
func probar_rodar() -> void:
	_empezar("rodar")
	_inicio_rodar = Vector3(0.0, _pelota.radio(), 0.0)
	_pelota.colocar(_inicio_rodar, Vector3(rapidez_rodar, 0.0, 0.0))


## Prueba 3: dispara la pelota hacia −X, contra el muro delgado.
func probar_muro() -> void:
	_empezar("muro")
	_pelota.colocar(Vector3(0.0, altura_disparo, 0.0), Vector3(-rapidez_disparo, 0.0, 0.0))


func _empezar(nombre: String) -> void:
	_prueba = nombre
	_tiempo = 0.0
	_resultado = "Midiendo..."


func _physics_process(delta: float) -> void:
	if _pelota == null or _prueba == "":
		return
	_tiempo += delta
	match _prueba:
		"botes": _medir_botes()
		"rodar": _medir_rodar()
		"muro": _medir_muro()


func _medir_botes() -> void:
	var altura: float = _pelota.global_position.y - _pelota.radio()
	var vy := _pelota.linear_velocity.y
	if vy > 0.0:
		_subiendo = true
		_altura_maxima = max(_altura_maxima, altura)
	elif _subiendo:
		# Pasó de subir a bajar: ese es el punto más alto del bote.
		_subiendo = false
		_botes.append(_altura_maxima)
		_altura_maxima = 0.0
	var lineas: Array[String] = []
	var anterior := altura_soltar
	for i in _botes.size():
		lineas.append("Bote %d: %.2f m (%d %% del anterior)" % [i + 1, _botes[i], roundi(_botes[i] / anterior * 100.0)])
		anterior = _botes[i]
	_resultado = "\n".join(lineas) if not lineas.is_empty() else "Cayendo..."
	if _botes.size() >= botes_a_medir:
		_prueba = ""


func _medir_rodar() -> void:
	var recorrido := _pelota.global_position - _inicio_rodar
	recorrido.y = 0.0
	_resultado = "Recorrido: %.2f m (%.1f s)" % [recorrido.length(), _tiempo]
	if _tiempo > 0.2 and _pelota.linear_velocity.length() < rapidez_parada:
		_resultado = "Rodó %.2f m y se paró en %.1f s" % [recorrido.length(), _tiempo]
		_prueba = ""


func _medir_muro() -> void:
	if _tiempo < espera_muro:
		return
	# El muro está en −X: si la pelota quedó más allá de su cara de atrás, lo atravesó.
	if _pelota.global_position.x < _muro.global_position.x:
		_resultado = "¡ATRAVESÓ el muro a %.0f m/s!" % rapidez_disparo
	else:
		_resultado = "Rebotó en el muro a %.0f m/s (no lo atravesó)" % rapidez_disparo
	_prueba = ""


func _process(_delta: float) -> void:
	_texto.text = "Ciclos de física: %d por segundo\n1 soltar · 2 rodar · 3 disparar al muro\n\n%s" % [
		Engine.physics_ticks_per_second, _resultado]
