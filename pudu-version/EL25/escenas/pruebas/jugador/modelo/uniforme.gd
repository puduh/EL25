# uniforme.gd — Marca en la malla del cuerpo qué parte va con camiseta, short, medias o zapatillas.
# Lo usa modelo_persona.gd una vez al cargar el cuerpo; polera.gdshader lee las marcas y pinta el uniforme.
# Cómo: mira qué hueso mueve más a cada vértice y dónde queda ese vértice a lo largo del hueso (en pose de reposo).
#   COLOR = (camiseta, short, medias, zapatillas), CUSTOM0 = (borde blanco, suela).
#   Los valores van de 0 a 1 de a poco: el corte de cada prenda queda donde cruzan 0,5, así sale recto.
# GUATA: también puede inflar la panza de la malla (se mueven los vértices de adelante entre la cadera y el pecho).
# No depende de nada del juego (solo de los nombres de huesos de Quaternius). No emite señales.
extends RefCounted


## Cambia la malla de "malla" por una copia con las marcas del uniforme.
## Largos (0 a 1 a lo largo del hueso): manga = hombro → codo; short = cadera → rodilla;
## medias = desde dónde empiezan, de rodilla (0) a tobillo (1). guata = 0 (plano) a 1 (guatón).
static func marcar(malla: MeshInstance3D, manga: float, short: float, medias: float, guata: float = 0.0) -> void:
	var skin := malla.skin
	var reposo := {}  # nombre del hueso → dónde está en pose de reposo
	var nombres: Array[String] = []
	for i in skin.get_bind_count():
		nombres.append(String(skin.get_bind_name(i)))
		reposo[nombres[i]] = skin.get_bind_pose(i).affine_inverse().origin
	var viejo: ArrayMesh = malla.mesh
	var nuevo := ArrayMesh.new()
	for superficie in viejo.get_surface_count():
		var datos := viejo.surface_get_arrays(superficie)
		var marcas := _marcas(datos, nombres, reposo, manga, short, medias)  # antes de la guata: con el cuerpo plano
		if guata > 0.0:
			_inflar_guata(datos, nombres, reposo, guata)
		datos[Mesh.ARRAY_COLOR] = marcas[0]
		datos[Mesh.ARRAY_CUSTOM0] = marcas[1]
		var formato := (viejo.surface_get_format(superficie) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) \
				| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		nuevo.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos, [], {}, formato)
		nuevo.surface_set_material(superficie, viejo.surface_get_material(superficie))
	malla.mesh = nuevo


static func _marcas(datos: Array, nombres: Array[String], reposo: Dictionary, manga: float, short: float, medias: float) -> Array:
	var vertices: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
	var huesos = datos[Mesh.ARRAY_BONES]
	var pesos: PackedFloat32Array = datos[Mesh.ARRAY_WEIGHTS]
	var por_vertice := pesos.size() / vertices.size()
	var piso := INF
	for p in vertices:
		piso = minf(piso, p.y)
	var cuello: float = reposo["neck_01"].y + 0.015
	var cintura: float = reposo["pelvis"].y + 0.06
	var colores := PackedColorArray()
	colores.resize(vertices.size())
	var extra := PackedFloat32Array()
	extra.resize(vertices.size() * 4)
	for k in vertices.size():
		var mayor := 0
		var peso_mayor := -1.0
		for j in por_vertice:
			if pesos[k * por_vertice + j] > peso_mayor:
				peso_mayor = pesos[k * por_vertice + j]
				mayor = huesos[k * por_vertice + j]
		var hueso: String = nombres[mayor]
		var lado := "_l" if hueso.ends_with("_l") else "_r"
		var p := vertices[k]
		var c := Color(0, 0, 0, 0)
		var borde := 0.0
		var suela := 0.0
		if hueso.begins_with("spine") or hueso.begins_with("clavicle") or hueso == "neck_01" or hueso == "pelvis":
			c.r = _corte(cuello - p.y, 0.02) * _corte(p.y - cintura, 0.02)
			c.g = _corte(cintura + 0.08 - p.y, 0.02)  # el short sube un poco bajo la camiseta
			borde = _corte(p.y - (cuello - 0.025), 0.01)  # cuello
		elif hueso.begins_with("upperarm"):
			var t := _a_lo_largo(p, reposo["upperarm" + lado], reposo["lowerarm" + lado])
			c.r = _corte(manga - t, 0.06)
			borde = _corte(t - (manga - 0.08), 0.03)  # puño de la manga
		elif hueso.begins_with("thigh"):
			c.g = _corte(short - _a_lo_largo(p, reposo["thigh" + lado], reposo["calf" + lado]), 0.06)
		elif hueso.begins_with("calf"):
			var t := _a_lo_largo(p, reposo["calf" + lado], reposo["foot" + lado])
			c.b = _corte(t - medias, 0.06)
			borde = _corte(medias + 0.1 - t, 0.03)  # franja de arriba de la media
		elif hueso.begins_with("foot") or hueso.begins_with("ball"):
			c.a = _corte(reposo["foot" + lado].y + 0.025 - p.y, 0.02)
			c.b = 1.0 - c.a
			suela = _corte(piso + 0.022 - p.y, 0.01)
		colores[k] = c
		extra[k * 4] = borde
		extra[k * 4 + 1] = suela
	return [colores, extra]


## Guata redonda: un huevo (elipsoide) delante de la panza; los vértices de la panza que quedan dentro
## se empujan a su superficie, y su normal pasa a ser la del huevo (así la luz la muestra lisa y redonda).
static func _inflar_guata(datos: Array, nombres: Array[String], reposo: Dictionary, guata: float) -> void:
	var vertices: PackedVector3Array = datos[Mesh.ARRAY_VERTEX]
	var normales: PackedVector3Array = datos[Mesh.ARRAY_NORMAL]
	var huesos = datos[Mesh.ARRAY_BONES]
	var pesos: PackedFloat32Array = datos[Mesh.ARRAY_WEIGHTS]
	var por_vertice := pesos.size() / vertices.size()
	var abajo: float = reposo["pelvis"].y
	var arriba: float = reposo["spine_03"].y
	var tronco := arriba - abajo
	var ombligo := lerpf(abajo, arriba, 0.42)
	# Lo más adelante de la panza a la altura del ombligo.
	var frente := -INF
	for k in vertices.size():
		var p := vertices[k]
		if absf(p.y - ombligo) < 0.03 and absf(p.x - reposo["pelvis"].x) < 0.08:
			frente = maxf(frente, p.z)
	var radio := Vector3(0.5, 0.0, 0.42) * tronco  # ancho y fondo del huevo
	var alto_arriba := 0.55 * tronco
	var alto_abajo := 0.38 * tronco
	var centro := Vector3(reposo["pelvis"].x, ombligo, frente - radio.z + 0.28 * tronco * guata)
	for k in vertices.size():
		var del_tronco := 0.0
		for j in por_vertice:
			var hueso: String = nombres[huesos[k * por_vertice + j]]
			if hueso.begins_with("spine") or hueso == "pelvis":
				del_tronco += pesos[k * por_vertice + j]
		var p := vertices[k]
		if del_tronco < 0.3 or p.z < centro.z:
			continue
		var r := Vector3(radio.x, alto_arriba if p.y > centro.y else alto_abajo, radio.z)
		var d := (p - centro) / r
		if d.length() >= 1.0:
			continue
		var peso := minf(del_tronco, 1.0)
		vertices[k] = p.lerp(centro + d.normalized() * r, peso)
		var normal_huevo := (d.normalized() / r).normalized()
		normales[k] = normales[k].lerp(normal_huevo, peso).normalized()
	datos[Mesh.ARRAY_VERTEX] = vertices
	datos[Mesh.ARRAY_NORMAL] = normales


## 0 lejos de un lado del corte, 1 lejos del otro, y de a poco en "ancho" alrededor.
static func _corte(x: float, ancho: float) -> float:
	return clampf(x / ancho + 0.5, 0.0, 1.0)


## Qué tan lejos está p en el hueso que va de a a b (0 = en a, 1 = en b).
static func _a_lo_largo(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	return clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
