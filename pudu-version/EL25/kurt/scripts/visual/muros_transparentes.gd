extends Node3D
## EL 25 — [mixto-kurt] Muros que se transparentan cuando tapan la pelota (solo se ve: no cambia choques ni reglas).
## Con la cámara normal (la lateral TV) el muro del lado de la cámara (y en la Calle, el techo de la casa de enfrente)
## tapaba la pelota cuando se acercaba a ese costado. Al empezar, este nodo corta ese costado del modelo de Kurt en
## trozos (TROZOS a lo largo de la cancha) y, en cada cuadro, el trozo que queda entre la cámara y la pelota se vuelve
## transparente poco a poco; cuando la pelota se va, vuelve a ser sólido. Solo esos trozos: el resto queda igual.
## Cómo corta: los modelos de Kurt vienen unidos por material (un muro y media ciudad son la misma malla), así que
## los triángulos del costado se pasan a mallas nuevas (una por trozo) y se sacan de la original (también de sus LOD).
## Lo crea cancha_kurt.gd después del VisualKurt. Depende de: la pelota (grupo "pelota") y la cámara que se esté viendo.

## Dónde empieza el costado (x del mundo: el muro de la cámara) y hasta dónde llega (hacia la cámara).
@export var x_desde: float = 7.1
@export var x_hasta: float = 22.0
## Largo de la cancha (z del mundo) que se corta, y alto del piso: lo que está más abajo (el piso) nunca se corta.
@export var z_desde: float = -14.0
@export var z_hasta: float = 14.0
@export var y_piso: float = 0.25
## Largo (m) de cada trozo a lo largo de la cancha: más corto = se transparenta un pedazo más justo alrededor de la pelota.
@export var largo_trozo: float = 2.5
## Holgura (m) alrededor de la línea cámara → pelota: cuánto "aire" se ve alrededor de la pelota.
@export var holgura: float = 0.6
## Transparencia del muro cuando tapa la pelota (0 = sólido · 1 = invisible).
@export_range(0.0, 1.0) var transparencia: float = 0.7
## Qué tan rápido se transparenta y vuelve (por segundo).
@export var rapidez: float = 4.0

var _trozos: Array = []  # [{nodo: MeshInstance3D, caja: AABB}]
var _pelota: Node3D


func preparar(visual: Node3D) -> void:
	var cantidad := int(ceil((z_hasta - z_desde) / largo_trozo))
	for n in visual.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var caja: AABB = mi.global_transform * mi.get_aabb()
		if caja.end.x < x_desde or caja.position.x > x_hasta or caja.end.y < y_piso + 0.1:
			continue
		_cortar(mi, cantidad)
	_pelota = get_tree().get_first_node_in_group("pelota") as Node3D


## Saca de "mi" los triángulos del costado y los pone en un MeshInstance3D por trozo.
func _cortar(mi: MeshInstance3D, cantidad: int) -> void:
	var t := mi.global_transform
	var original: Mesh = mi.mesh
	var resto := ArrayMesh.new()
	var por_trozo := {}  # trozo -> ArrayMesh
	var movio := false
	for s in original.get_surface_count():
		var arreglos := original.surface_get_arrays(s)
		var vertices: PackedVector3Array = arreglos[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arreglos[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(vertices.size()))
		var trozo_de := func(a: int, b: int, c: int) -> int:
			var centro: Vector3 = t * ((vertices[a] + vertices[b] + vertices[c]) / 3.0)
			if centro.x < x_desde or centro.x > x_hasta or centro.z < z_desde or centro.z > z_hasta:
				return -1
			if maxf(maxf((t * vertices[a]).y, (t * vertices[b]).y), (t * vertices[c]).y) < y_piso + 0.12:
				return -1  # el piso
			return clampi(int((centro.z - z_desde) / largo_trozo), 0, cantidad - 1)
		var quedan := PackedInt32Array()
		var sacados := {}  # trozo -> PackedInt32Array
		for k in range(0, indices.size() - 2, 3):
			var cual: int = trozo_de.call(indices[k], indices[k + 1], indices[k + 2])
			if cual < 0:
				quedan.append_array([indices[k], indices[k + 1], indices[k + 2]])
			else:
				if not sacados.has(cual):
					sacados[cual] = PackedInt32Array()
				sacados[cual].append_array([indices[k], indices[k + 1], indices[k + 2]])
		var material := mi.get_active_material(s)
		if sacados.is_empty():
			_agregar(resto, arreglos, indices, material, _lods(original, s, vertices.size(), trozo_de))
			continue
		movio = true
		if not quedan.is_empty():
			_agregar(resto, arreglos, quedan, material, _lods(original, s, vertices.size(), trozo_de))
		for cual in sacados:
			if not por_trozo.has(cual):
				por_trozo[cual] = ArrayMesh.new()
			_agregar(por_trozo[cual], _compactar(arreglos, sacados[cual]), PackedInt32Array(), material, {})
	if not movio:
		return
	for s in mi.get_surface_override_material_count():
		mi.set_surface_override_material(s, null)
	mi.mesh = resto
	for s in resto.get_surface_count():
		mi.set_surface_override_material(s, resto.surface_get_material(s))
	for cual in por_trozo:
		var pedazo := MeshInstance3D.new()
		pedazo.name = "%s_trozo%d" % [mi.name, cual]
		pedazo.mesh = por_trozo[cual]
		pedazo.cast_shadow = mi.cast_shadow
		pedazo.gi_mode = mi.gi_mode
		pedazo.layers = mi.layers
		mi.add_child(pedazo)  # misma transformación que la malla original
		_trozos.append({"nodo": pedazo, "caja": pedazo.global_transform * pedazo.get_aabb()})


## Agrega una superficie (con su material) a "malla". indices vacío = los arreglos ya traen los suyos.
func _agregar(malla: ArrayMesh, arreglos: Array, indices: PackedInt32Array, material: Material, lods: Dictionary) -> void:
	var copia := arreglos.duplicate()
	if not indices.is_empty():
		copia[Mesh.ARRAY_INDEX] = indices
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, copia, [], lods)
	malla.surface_set_material(malla.get_surface_count() - 1, material)


## Los LOD de la superficie, sin los triángulos del costado (si no, de lejos el muro volvería a aparecer sólido).
func _lods(malla: Mesh, s: int, cuantos_vertices: int, trozo_de: Callable) -> Dictionary:
	var lods := {}
	var datos: Dictionary = RenderingServer.mesh_get_surface(malla.get_rid(), s)
	for lod in datos.get("lods", []):
		var bytes: PackedByteArray = lod.get("index_data", PackedByteArray())
		var de_a_4 := cuantos_vertices > 65535  # índices de 32 bits; si no, de 16
		var lista := bytes.to_int32_array() if de_a_4 else _de_16(bytes)
		var quedan := PackedInt32Array()
		for k in range(0, lista.size() - 2, 3):
			if int(trozo_de.call(lista[k], lista[k + 1], lista[k + 2])) < 0:
				quedan.append_array([lista[k], lista[k + 1], lista[k + 2]])
		if not quedan.is_empty():
			lods[float(lod.get("edge_length", 0.0))] = quedan
	return lods


func _de_16(bytes: PackedByteArray) -> PackedInt32Array:
	var lista := PackedInt32Array()
	lista.resize(bytes.size() / 2)
	for i in lista.size():
		lista[i] = bytes.decode_u16(i * 2)
	return lista


## Arreglos solo con los vértices que usan estos triángulos (los trozos son chicos: no copian la ciudad entera).
func _compactar(arreglos: Array, indices: PackedInt32Array) -> Array:
	var nuevo_de := {}
	var orden := PackedInt32Array()
	var nuevos := PackedInt32Array()
	for i in indices:
		if not nuevo_de.has(i):
			nuevo_de[i] = orden.size()
			orden.append(i)
		nuevos.append(nuevo_de[i])
	var salida := []
	salida.resize(Mesh.ARRAY_MAX)
	for a in Mesh.ARRAY_MAX:
		var fuente = arreglos[a]
		if fuente == null or a == Mesh.ARRAY_INDEX or a == Mesh.ARRAY_BONES or a == Mesh.ARRAY_WEIGHTS:
			continue
		var por_vertice: int = 4 if a == Mesh.ARRAY_TANGENT else 1
		if fuente is PackedFloat32Array and a != Mesh.ARRAY_TANGENT:
			continue  # arreglos "custom" en float: los modelos de Kurt no los usan
		var destino = fuente.duplicate()
		destino.resize(orden.size() * por_vertice)
		for j in orden.size():
			for c in por_vertice:
				destino[j * por_vertice + c] = fuente[orden[j] * por_vertice + c]
		salida[a] = destino
	salida[Mesh.ARRAY_INDEX] = nuevos
	return salida


func _process(delta: float) -> void:
	if _trozos.is_empty():
		return
	if not is_instance_valid(_pelota):
		_pelota = get_tree().get_first_node_in_group("pelota") as Node3D
	var camara := get_viewport().get_camera_3d()
	var tapa_desde := Vector3.INF
	var tapa_hasta := Vector3.INF
	if is_instance_valid(_pelota) and camara != null:
		tapa_desde = _pelota.global_position
		tapa_hasta = camara.global_position
	for trozo in _trozos:
		var tapa := false
		if tapa_desde != Vector3.INF:
			var caja: AABB = (trozo.caja as AABB).grow(holgura)
			tapa = caja.has_point(tapa_desde) or caja.intersects_segment(tapa_desde, tapa_hasta)
		var nodo: MeshInstance3D = trozo.nodo
		nodo.transparency = move_toward(nodo.transparency, transparencia if tapa else 0.0, rapidez * delta)
