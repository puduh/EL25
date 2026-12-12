# ropero_kurt.gd — (mixto-kurt) Viste a un personaje de Kurt con la ropa elegida en "Crea tu jugador": polera, pantalón,
# zapatos, sombrero y barba. Solo se ve; no cambia el juego (los choques y zonas de toque son los mismos).
# Cómo funciona:
#   · Cada personaje tiene su ropero en kurt/assets/characters/ropa/<personaje>_ropa.glb (lo arma la herramienta
#     tools/hero/ropero_hero.py en Blender con prendas CC0 de MakeHuman, ajustadas a SU cuerpo y a SU esqueleto).
#     Trae el cuerpo completo ("Ropa_cuerpo"), una malla por prenda ("Ropa_polera", "Ropa_jeans"...) y la camiseta de
#     fútbol del personaje partida en "Ropa_kit_polera" y "Ropa_kit_short" (para usar una sin la otra).
#   · Las prendas elegidas se cuelgan del esqueleto del personaje (se mueven con las mismas animaciones). Lo que trae el
#     personaje (camiseta y short de fútbol, medias, zapatillas) se muestra o se esconde según lo elegido.
#   · El color de cada vértice del cuerpo dice qué prendas lo tapan (un bit por prenda, en BITS); la piel tapada por lo
#     que se puso no se dibuja (alfa 0 + recorte). Así se puede andar sin polera o descalzo sin que la piel atraviese la ropa.
#   · Las texturas de las prendas están una sola vez en kurt/assets/characters/ropa/texturas/ (sirven para los 6).
# Lo usa modelo_kurt.gd (vestir()). Sin ropa elegida no hace nada (el personaje queda como siempre).
extends RefCounted

const CARPETA := "res://kurt/assets/characters/ropa/"
## Mismo orden que BITS en tools/hero/ropero_hero.py (un bit por prenda que tapa piel).
const BITS := ["kit_polera", "kit_short", "medias", "zapatillas_blancas",
		"tenida_mezclilla", "polera_manga_larga", "camisa_rayas", "polera", "chaqueta", "chaqueta_terno", "overol",
		"jeans", "pantalon_terno", "short_mezclilla", "calzas", "falda",
		"zapatos_cafe", "zapatillas_gastadas", "botas_trabajo", "zapatos_terno", "zapatillas_azules"]
## Prenda -> archivo de MakeHuman (sus texturas: <archivo>_diffuse.png y, si hay, _normal.png).
const ASSET := {
	"tenida_mezclilla": "male_casualsuit01", "polera_manga_larga": "male_casualsuit02", "camisa_rayas": "male_casualsuit03",
	"polera": "male_casualsuit04", "jeans": "male_casualsuit04", "chaqueta": "male_casualsuit05",
	"chaqueta_terno": "male_elegantsuit01", "pantalon_terno": "male_elegantsuit01", "overol": "male_worksuit01",
	"short_mezclilla": "female_casualsuit02", "calzas": "female_sportsuit01", "falda": "female_elegantsuit01",
	"zapatos_cafe": "shoes01", "zapatillas_gastadas": "shoes02", "botas_trabajo": "shoes03", "zapatos_terno": "shoes04",
	"zapatillas_azules": "shoes06", "sombrero": "fedora01", "sombrero_ladeado": "fedora_cocked",
	"barba_fauno": "culturalibre_faun_beard", "barba_vikinga": "rehmanpolanski_beard_viking",
	"bigote_vikingo": "rehmanpolanski_moustache_viking"}
## Lo que tapa de arriba a abajo (con estas, el pantalón elegido no se usa).
const COMPLETAS := ["overol", "tenida_mezclilla"]
const BARBAS := ["barba_fauno", "barba_vikinga", "bigote_vikingo"]
## Zapatos que ya trae el personaje (la misma malla; los botines son otra textura).
const ZAPATOS_PROPIOS := ["zapatillas_blancas", "botines"]
const BOTINES := "res://kurt/assets/characters/ropa/texturas/botines_diffuse.png"

static var _bits_cache := {}  # personaje -> PackedInt32Array (bits de cada vértice del cuerpo)
static var _materiales := {}  # prenda -> StandardMaterial3D (compartidos entre los jugadores)


## Lo elegido, con lo de siempre si viene vacío: {"polera": "kit", "pantalon": "kit_short", "zapatos": "zapatillas_blancas"}.
static func con_lo_de_siempre(ropa: Dictionary) -> Dictionary:
	return {"polera": ropa.get("polera", "") if ropa.get("polera", "") != "" else "kit",
			"pantalon": ropa.get("pantalon", "") if ropa.get("pantalon", "") != "" else "kit_short",
			"zapatos": ropa.get("zapatos", "") if ropa.get("zapatos", "") != "" else "zapatillas_blancas",
			"sombrero": ropa.get("sombrero", ""), "barba": ropa.get("barba", "")}


## Viste el modelo (la escena del GLB del personaje ya puesta) con la ropa elegida.
static func vestir(modelo: Node3D, personaje: String, ropa: Dictionary, color_barba: Color) -> void:
	var r := con_lo_de_siempre(ropa)
	var completa: bool = r.polera in COMPLETAS
	var kit_arriba: bool = r.polera == "kit"
	var kit_abajo: bool = r.pantalon == "kit_short" and not completa
	var propias: bool = r.zapatos in ZAPATOS_PROPIOS
	var medias: bool = kit_abajo and propias
	var de_siempre: bool = kit_arriba and kit_abajo and r.zapatos == "zapatillas_blancas" and r.sombrero == "" and r.barba == ""
	var ruta := CARPETA + personaje + "_ropa.glb"
	if de_siempre or not ResourceLoader.exists(ruta):
		return
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var cuerpo_viejo := modelo.find_child("Hero_Body", true, false) as MeshInstance3D
	if esqueleto == null or cuerpo_viejo == null:
		return
	# prendas a ponerse: la camiseta de fútbol del personaje viene en dos piezas en su ropero (polera y short)
	var nuevas: Array = []
	if kit_arriba:
		nuevas.append("kit_polera")
	if kit_abajo:
		nuevas.append("kit_short")
	if not r.polera in ["kit", "sin_polera"]:
		nuevas.append(r.polera)
	if not completa and r.pantalon != "kit_short":
		nuevas.append(r.pantalon)
	if not propias and r.zapatos != "descalzo":
		nuevas.append(r.zapatos)
	for extra in [r.sombrero, r.barba]:
		if extra != "":
			nuevas.append(extra)
	# lo que ya trae el personaje
	var kit_viejo := modelo.find_child("Hero_Kit", true, false) as MeshInstance3D
	_ver(modelo, "Hero_Kit", false)
	_ver(modelo, "Hero_Socks", medias)
	_ver(modelo, "Hero_shoes05", propias)
	if r.sombrero != "":  # el pelo es más grande que el sombrero y lo atravesaría: con sombrero no se ve
		for n in modelo.find_children("Hero_*", "MeshInstance3D", true, false):
			var m := _material_de(n as MeshInstance3D)
			if m != null and "hair" in m.resource_name.to_lower():
				(n as MeshInstance3D).visible = false
	if r.zapatos == "botines":
		var zapatillas := modelo.find_child("Hero_shoes05", true, false) as MeshInstance3D
		if zapatillas != null:
			for i in zapatillas.mesh.get_surface_count():
				var m := zapatillas.get_surface_override_material(i) as BaseMaterial3D
				if m == null:
					m = zapatillas.mesh.surface_get_material(i) as BaseMaterial3D
				if m != null:
					m = m.duplicate()
					m.albedo_texture = load(BOTINES)
					zapatillas.set_surface_override_material(i, m)
	# piel tapada por lo puesto
	var tapa := 0
	for prenda in nuevas:
		var b := BITS.find(prenda)
		if b >= 0:
			tapa |= 1 << b
	for propia in [["medias", medias], ["zapatillas_blancas", propias]]:
		if propia[1]:
			tapa |= 1 << BITS.find(propia[0])
	# colgar el cuerpo completo y las prendas del esqueleto del personaje
	var ropero: Node = load(ruta).instantiate()
	for n in ropero.find_children("Ropa_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var prenda := String(mi.name).trim_prefix("Ropa_")
		if prenda != "cuerpo" and not prenda in nuevas:
			continue
		var transformada := mi.transform
		mi.get_parent().remove_child(mi)
		esqueleto.add_child(mi)
		mi.transform = transformada
		mi.skeleton = NodePath("..")
		mi.owner = null
		if prenda == "cuerpo":
			_piel(mi, cuerpo_viejo, personaje, tapa)
		elif prenda.begins_with("kit_") and kit_viejo != null:  # con el material de su camiseta (modelo_kurt.gd le pone el color)
			mi.set_surface_override_material(0, _material_de(kit_viejo))
		else:
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, _material(prenda, color_barba))
	ropero.free()
	cuerpo_viejo.visible = false


static func _material_de(mi: MeshInstance3D) -> Material:
	var m := mi.get_surface_override_material(0)
	return m if m != null else mi.mesh.surface_get_material(0)


static func _ver(modelo: Node, nombre: String, si: bool) -> void:
	var n := modelo.find_child(nombre, true, false) as Node3D
	if n != null:
		n.visible = si


## El cuerpo completo con la piel del personaje; lo tapado por "tapa" queda con alfa 0 y no se dibuja.
static func _piel(mi: MeshInstance3D, cuerpo_viejo: MeshInstance3D, personaje: String, tapa: int) -> void:
	var malla := mi.mesh as ArrayMesh
	var arreglos := malla.surface_get_arrays(0)
	var bits := _bits(personaje, arreglos)
	var colores := PackedColorArray()
	colores.resize(bits.size())
	for i in bits.size():
		colores[i] = Color(1, 1, 1, 0.0 if bits[i] & tapa else 1.0)
	arreglos[Mesh.ARRAY_COLOR] = colores
	var nueva := ArrayMesh.new()
	nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arreglos, [], {},
			malla.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mi.mesh = nueva
	var piel := cuerpo_viejo.get_surface_override_material(0) as BaseMaterial3D
	if piel == null:
		piel = cuerpo_viejo.mesh.surface_get_material(0) as BaseMaterial3D
	if piel != null:
		piel = piel.duplicate()  # mismo nombre ("Hero_Skin"): modelo_kurt.gd le pone el tono de piel elegido
		piel.vertex_color_use_as_albedo = true  # el color es blanco: solo se usa su alfa
		piel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		piel.alpha_scissor_threshold = 0.5
		mi.set_surface_override_material(0, piel)


## Bits de cada vértice del cuerpo (los guarda el color: R = bits 0-7, G = 8-15, B = 16-23). Se leen una vez por personaje.
static func _bits(personaje: String, arreglos: Array) -> PackedInt32Array:
	if _bits_cache.has(personaje):
		return _bits_cache[personaje]
	var colores: PackedColorArray = arreglos[Mesh.ARRAY_COLOR] if arreglos[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var bits := PackedInt32Array()
	bits.resize(colores.size())
	for i in colores.size():
		var c := colores[i]
		bits[i] = roundi(c.r * 255.0) | (roundi(c.g * 255.0) << 8) | (roundi(c.b * 255.0) << 16)
	_bits_cache[personaje] = bits
	return bits


## Material de una prenda con sus texturas (uno por prenda, compartido). Las barbas, del color del pelo.
static func _material(prenda: String, color_barba: Color) -> StandardMaterial3D:
	var es_barba: bool = prenda in BARBAS
	var clave := prenda + (color_barba.to_html() if es_barba else "")
	if _materiales.has(clave):
		return _materiales[clave]
	var m := StandardMaterial3D.new()
	m.resource_name = "Ropa_" + prenda
	var base: String = CARPETA + "texturas/" + ASSET.get(prenda, prenda)
	if ResourceLoader.exists(base + "_diffuse.png"):
		m.albedo_texture = load(base + "_diffuse.png")
	if ResourceLoader.exists(base + "_normal.png"):
		m.normal_enabled = true
		m.normal_texture = load(base + "_normal.png")
	m.roughness = 0.85
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	if es_barba:
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = color_barba
		m.roughness = 0.6
	_materiales[clave] = m
	return m
