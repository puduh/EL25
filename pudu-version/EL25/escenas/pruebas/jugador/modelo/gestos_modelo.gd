# gestos_modelo.gd — Gestos "hechos a mano" (procedurales) encima de la animación del modelo:
# patadas (dominar, pase, remate, volea, taco, chilena, patadón del minijuego), rodilla, cabezazo y pecho.
# No hay animaciones gratis de patear, así que se giran los huesos de la pierna, la espalda y los brazos
# un rato corto después de cada golpe. Solo es visual: la física de los golpes no cambia.
# Lo crea y lo maneja modelo_persona.gd (va como hijo del Skeleton3D). No emite señales.
extends SkeletonModifier3D

@export_group("Patadas (grados que sube el muslo)")
## Dominada con el pie.
@export var muslo_dominar: float = 30.0
## Pase con el pie.
@export var muslo_pase: float = 60.0
## Remate sin carga; con carga máxima suma "muslo_remate_carga".
@export var muslo_remate: float = 55.0
@export var muslo_remate_carga: float = 35.0
## Volea (la pelota en el aire, a media altura).
@export var muslo_volea: float = 90.0
## Rodilla: el muslo sube y la pierna de abajo cuelga.
@export var muslo_rodilla: float = 75.0
## Taco: el muslo va hacia atrás.
@export var muslo_taco: float = 35.0
## Cuánto se dobla la rodilla en el taco y en la rodilla (grados).
@export var doblar_rodilla: float = 80.0
## Chilena: la pierna sube por encima de la cabeza (el cuerpo ya va de espaldas).
@export var muslo_chilena: float = 150.0

@export_group("Patadón (minijuego de patadas)")
## Grados que la pierna va hacia ATRÁS para tomar impulso, y hacia ADELANTE en el golpe (con fuerza máxima).
@export var muslo_patadon_atras: float = 50.0
@export var muslo_patadon: float = 115.0
## Segundos que dura todo el patadón. El golpe (pierna arriba) llega a la mitad.
@export var duracion_patadon: float = 0.6

@export_group("Cabeza y pecho (grados)")
## Cabezazo de frente: la espalda y el cuello se tiran hacia adelante.
@export var cabezazo: float = 25.0
## Cabeza encima (dominada de cabeza): la cabeza se tira hacia atrás y empuja arriba.
@export var cabeza_arriba: float = 18.0
## Pecho: la espalda se va hacia atrás para amortiguar.
@export var pecho_atras: float = 15.0

@export_group("Tiempos")
## Segundos que dura un gesto de pierna o de cabeza.
@export var duracion: float = 0.4
## Parte del gesto (0 a 1) en que llega a su punto máximo; después vuelve.
@export_range(0.05, 0.95) var punto_maximo: float = 0.3

# Ejes en el espacio del esqueleto: los calcula modelo_persona (dependen de cómo viene el modelo).
var _eje_adelante: Vector3 = Vector3.FORWARD  # girar un hueso que cuelga hacia abajo con este eje lo lleva adelante
var _arriba: Vector3 = Vector3.UP

var _gesto: String = ""
var _derecha: bool = true
var _fuerza: float = 0.0
var _inicio_ms: int = -100000


## Le dice al gesto hacia dónde mira el modelo (adelante y arriba en el espacio del esqueleto).
func preparar(adelante: Vector3, arriba: Vector3) -> void:
	_arriba = arriba.normalized()
	_eje_adelante = (-_arriba).cross(adelante.normalized()).normalized()


## Empieza un gesto: "dominar", "pase", "remate", "volea", "rodilla", "taco", "chilena", "patadon", "frente", "cabeza" o "pecho".
## derecha = con qué pierna; fuerza = carga del golpe (0 a 1).
func hacer(gesto: String, derecha: bool = true, fuerza: float = 0.0) -> void:
	_gesto = gesto
	_derecha = derecha
	_fuerza = clampf(fuerza, 0.0, 1.0)
	_inicio_ms = Time.get_ticks_msec()


func _process_modification() -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	var t := (Time.get_ticks_msec() - _inicio_ms) / 1000.0 / (duracion_patadon if _gesto == "patadon" else duracion)
	if _gesto == "" or t >= 1.0:
		return
	# Sube rápido hasta el punto máximo y después baja suave.
	var w := sin(PI * 0.5 * t / punto_maximo) if t < punto_maximo \
			else cos(PI * 0.5 * (t - punto_maximo) / (1.0 - punto_maximo))
	var lado := "_r" if _derecha else "_l"
	match _gesto:
		"dominar":
			_pierna(esqueleto, lado, muslo_dominar * w, -20.0 * w)
		"pase":
			_pierna(esqueleto, lado, muslo_pase * w, -25.0 * w)
		"remate":
			_pierna(esqueleto, lado, (muslo_remate + muslo_remate_carga * _fuerza) * w, -15.0 * w)
			_espalda(esqueleto, -8.0 * w, 0.0)
		"volea":
			_pierna(esqueleto, lado, muslo_volea * w, -10.0 * w)
			_espalda(esqueleto, -15.0 * w, 0.0)
		"rodilla":
			_pierna(esqueleto, lado, muslo_rodilla * w, -doblar_rodilla * w)
		"taco":
			_pierna(esqueleto, lado, -muslo_taco * w, -doblar_rodilla * w)
		"chilena":
			_pierna(esqueleto, lado, muslo_chilena * w, -10.0 * w)
		"patadon":
			_patadon(esqueleto, lado, t)
		"frente":
			_espalda(esqueleto, cabezazo * 0.5 * w, cabezazo * 0.6 * w)
		"cabeza":
			_espalda(esqueleto, 0.0, -cabeza_arriba * w)
		"pecho":
			_espalda(esqueleto, -pecho_atras * w, 0.0)


## Patadón en 3 partes: la pierna va atrás con la rodilla doblada (impulso), sale disparada hacia adelante y
## arriba con la espalda tirada atrás (golpe, a la mitad), y vuelve suave. Más fuerza = la pierna sube más.
func _patadon(esqueleto: Skeleton3D, lado: String, t: float) -> void:
	var arriba := muslo_patadon * (0.6 + 0.4 * _fuerza)
	var muslo: float
	var rodilla: float
	var espalda: float
	if t < 0.35:  # impulso
		var k := smoothstep(0.0, 0.35, t)
		muslo = -muslo_patadon_atras * k
		rodilla = -doblar_rodilla * k
		espalda = 10.0 * k
	elif t < 0.5:  # golpe (rápido)
		var k := ease((t - 0.35) / 0.15, 0.4)
		muslo = lerpf(-muslo_patadon_atras, arriba, k)
		rodilla = lerpf(-doblar_rodilla, -5.0, k)
		espalda = lerpf(10.0, -20.0, k)
	else:  # vuelve
		var k := smoothstep(0.5, 1.0, t)
		muslo = lerpf(arriba, 0.0, k)
		rodilla = lerpf(-5.0, 0.0, k)
		espalda = lerpf(-20.0, 0.0, k)
	_pierna(esqueleto, lado, muslo, rodilla)
	_espalda(esqueleto, espalda, 0.0)


## Muslo hacia adelante (grados, negativo = atrás) y rodilla doblada (negativo = la pierna de abajo va atrás).
func _pierna(esqueleto: Skeleton3D, lado: String, muslo: float, rodilla: float) -> void:
	_girar(esqueleto, esqueleto.find_bone("thigh" + lado), _eje_adelante, deg_to_rad(muslo))
	_girar(esqueleto, esqueleto.find_bone("calf" + lado), _eje_adelante, deg_to_rad(rodilla))


## Espalda y cuello hacia adelante (grados, negativo = atrás).
func _espalda(esqueleto: Skeleton3D, espalda: float, cuello: float) -> void:
	# Con la cabeza arriba, "adelante" es al revés que con una pierna que cuelga.
	_girar(esqueleto, esqueleto.find_bone("spine_03"), -_eje_adelante, deg_to_rad(espalda))
	_girar(esqueleto, esqueleto.find_bone("neck_01"), -_eje_adelante, deg_to_rad(cuello))


## Gira un hueso alrededor de un eje del esqueleto (no del hueso), encima de lo que puso la animación.
func _girar(esqueleto: Skeleton3D, hueso: int, eje: Vector3, angulo: float) -> void:
	if hueso < 0 or is_zero_approx(angulo):
		return
	var padre := esqueleto.get_bone_parent(hueso)
	var base_padre := esqueleto.get_bone_global_pose(padre).basis.orthonormalized() if padre >= 0 else Basis()
	var base := esqueleto.get_bone_global_pose(hueso).basis.orthonormalized()
	var nueva := Basis(eje, angulo) * base
	esqueleto.set_bone_pose_rotation(hueso, (base_padre.inverse() * nueva).get_rotation_quaternion())
