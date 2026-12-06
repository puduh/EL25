# zonas_toque.gd — Zonas del cuerpo donde se puede tocar la pelota, y su dibujo en pantalla.
# LARGO (~180 líneas): se acepta porque la mitad es el DIBUJO de las zonas (ayuda visual). En la versión base: el dibujo va en su propio script.
# Zonas (alturas desde los pies al CENTRO de la pelota):
#   PIES, RODILLA, PECHO: delante del jugador. TACO: a la altura de los pies, DETRÁS.
#   CABEZA: justo encima de la cabeza (dominar). FRENTE: delante de la cara (pase y remate de cabeza).
#   VOLEA: más adelante que el alcance normal, a media altura (solo remate).
# Lo que se dibuja sale de los mismos números: lo que ves es lo que vale. La zona con la pelota se resalta.
# Va dentro de Cuerpo (gira con el jugador). Depende de: jugador (media_altura, altura_sobre_pies) y grupo "pelota".
extends Node3D

const PIES := "pies"
const RODILLA := "rodilla"
const PECHO := "pecho"
const CABEZA := "cabeza"
const FRENTE := "frente"
const TACO := "taco"
const VOLEA := "volea"

## El jugador dueño de estas zonas (jugador → Cuerpo → Zonas).
@export var jugador: CharacterBody3D

@export_group("Alcance")
## Distancia horizontal máxima entre el centro del jugador y la pelota (m), para pies, rodilla, pecho y taco.
@export var alcance: float = 1.2
## Ángulo hacia cada lado (grados): de donde mira (pies, rodilla, pecho, frente) y de su espalda (taco).
@export_range(10.0, 90.0) var angulo_zona: float = 80.0
## Distancia máxima delante de la cara para el cabezazo (m).
@export var alcance_frente: float = 0.6
## La VOLEA llega hasta esta distancia (m), más allá del alcance normal.
@export var alcance_volea: float = 1.3

@export_group("Alturas (desde los pies al centro de la pelota)")
## Hasta aquí es PIES (y TACO detrás). Es también donde empieza la rodilla.
@export var altura_max_pies: float = 0.35
@export var altura_max_rodilla: float = 0.75
## Hasta aquí es PECHO: solo recibe y amortigua, no golpea.
@export var altura_max_pecho: float = 1.45
## CABEZA (encima) desde esta altura. La cabeza del jugador llega a 1,70.
@export var altura_min_cabeza: float = 1.6
## Techo de CABEZA y de FRENTE.
@export var altura_max_cabeza: float = 2.3
## Qué tan "justo encima" tiene que estar la pelota para CABEZA (m).
@export var radio_cabeza: float = 0.3
## Alto de la zona de VOLEA (m).
@export var altura_min_volea: float = 0.2
@export var altura_max_volea: float = 0.9

@export_group("Ayudas visuales")
@export var mostrar_zonas: bool = true
@export_range(0.0, 1.0) var opacidad: float = 0.18
## Transparencia de la zona donde está la pelota ahora.
@export_range(0.0, 1.0) var opacidad_activa: float = 0.5
@export var color_pies: Color = Color(0.2, 0.5, 1.0)
@export var color_rodilla: Color = Color(0.3, 1.0, 0.9)
@export var color_pecho: Color = Color(1.0, 0.15, 0.15)
@export var color_cabeza: Color = Color(1.0, 0.85, 0.2)
@export var color_frente: Color = Color(1.0, 0.5, 0.1)
@export var color_taco: Color = Color(0.7, 0.3, 1.0)
@export var color_volea: Color = Color(1.0, 0.4, 0.8)

## Zona donde está la pelota ahora ("" si ninguna).
var zona_actual: String = ""

var _materiales: Dictionary = {}


func _ready() -> void:
	# AYUDA VISUAL (debug): las zonas de colores se prenden y apagan con la casilla "Mostrar Ayudas" o F1.
	add_to_group("ayudas_visuales")
	if mostrar_zonas:
		_dibujar_zonas()


func _physics_process(_delta: float) -> void:
	var pelota := get_tree().get_first_node_in_group("pelota") as Node3D
	zona_actual = zona_de(pelota) if pelota != null else ""
	if mostrar_zonas:
		for nombre in _materiales:
			_materiales[nombre].albedo_color.a = opacidad_activa if nombre == zona_actual else opacidad


## En qué zona está la pelota ("" si en ninguna).
func zona_de(pelota: Node3D) -> String:
	if jugador == null or pelota == null:
		return ""
	var altura: float = jugador.altura_sobre_pies(pelota)
	var local := to_local(pelota.global_position)  # adelante es −Z
	var horizontal := Vector3(local.x, 0.0, local.z)
	var distancia := horizontal.length()
	var angulo := rad_to_deg(Vector3.FORWARD.angle_to(horizontal)) if distancia > 0.01 else 0.0
	var delante := angulo <= angulo_zona
	var detras := angulo >= 180.0 - angulo_zona
	if altura >= altura_min_cabeza and altura <= altura_max_cabeza and distancia <= radio_cabeza:
		return CABEZA
	if altura > altura_max_pecho and altura <= altura_max_cabeza:
		return FRENTE if delante and distancia <= alcance_frente else ""
	if delante and distancia > alcance and distancia <= alcance_volea \
			and altura >= altura_min_volea and altura <= altura_max_volea:
		return VOLEA
	if distancia > alcance or altura < -0.1 or altura > altura_max_pecho:
		return ""
	if detras and altura <= altura_max_pies:
		return TACO
	if not delante:
		return ""
	if altura <= altura_max_pies:
		return PIES
	return RODILLA if altura <= altura_max_rodilla else PECHO


# ---------------------------------------------------------------- Dibujo

func _dibujar_zonas() -> void:
	var pies_y: float = -jugador.media_altura  # los pies, vistos desde el centro del jugador
	_agregar(PIES, _abanico(pies_y - 0.1, pies_y + altura_max_pies, alcance), color_pies)
	_agregar(RODILLA, _abanico(pies_y + altura_max_pies, pies_y + altura_max_rodilla, alcance), color_rodilla)
	_agregar(PECHO, _abanico(pies_y + altura_max_rodilla, pies_y + altura_max_pecho, alcance), color_pecho)
	_agregar(FRENTE, _abanico(pies_y + altura_max_pecho, pies_y + altura_max_cabeza, alcance_frente), color_frente)
	_agregar(VOLEA, _abanico(pies_y + altura_min_volea, pies_y + altura_max_volea, alcance_volea, alcance), color_volea)
	var taco := _agregar(TACO, _abanico(pies_y - 0.1, pies_y + altura_max_pies, alcance), color_taco)
	taco.rotation.y = PI  # el mismo abanico, pero hacia la espalda
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = radio_cabeza
	cilindro.bottom_radius = radio_cabeza
	cilindro.height = altura_max_cabeza - altura_min_cabeza
	var cabeza := _agregar(CABEZA, cilindro, color_cabeza)
	cabeza.position.y = pies_y + (altura_min_cabeza + altura_max_cabeza) / 2.0


func _agregar(nombre: String, malla_forma: Mesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color, opacidad)
	_materiales[nombre] = material
	var malla := MeshInstance3D.new()
	malla.name = "Zona" + nombre.capitalize()
	malla.mesh = malla_forma
	malla.material_override = material
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malla.layers = 4
	add_child(malla)
	return malla


## "Trozo de torta" delante del jugador, de y_abajo a y_arriba, con el ángulo de la zona.
## Con radio_interior > 0 es un anillo (la volea empieza donde termina el alcance normal).
func _abanico(y_abajo: float, y_arriba: float, radio: float, radio_interior: float = 0.0) -> ArrayMesh:
	var herramienta := SurfaceTool.new()
	herramienta.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pasos := 16
	var ang := deg_to_rad(angulo_zona)
	var abajo := Vector3(0, y_abajo, 0)
	var arriba := Vector3(0, y_arriba, 0)
	for i in pasos:
		var a1 := -ang + 2.0 * ang * i / pasos
		var a2 := -ang + 2.0 * ang * (i + 1) / pasos
		var e1 := _borde(a1, radio)
		var e2 := _borde(a2, radio)
		var i1 := _borde(a1, radio_interior)
		var i2 := _borde(a2, radio_interior)
		_cara(herramienta, i1 + abajo, e1 + abajo, e2 + abajo, i2 + abajo)  # piso
		_cara(herramienta, i1 + arriba, e1 + arriba, e2 + arriba, i2 + arriba)  # techo
		_cara(herramienta, e1 + abajo, e2 + abajo, e2 + arriba, e1 + arriba)  # pared de afuera
		if radio_interior > 0.0:
			_cara(herramienta, i1 + abajo, i2 + abajo, i2 + arriba, i1 + arriba)  # pared de adentro
	for a in [-ang, ang]:  # paredes de los costados
		_cara(herramienta, _borde(a, radio_interior) + abajo, _borde(a, radio) + abajo,
				_borde(a, radio) + arriba, _borde(a, radio_interior) + arriba)
	return herramienta.commit()


func _cara(herramienta: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		herramienta.add_vertex(v)


func _borde(angulo: float, radio: float) -> Vector3:
	return Vector3(sin(angulo), 0, -cos(angulo)) * radio
