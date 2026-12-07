# convertir_mixamo.gd — HERRAMIENTA (no es parte del juego): pasa animaciones de Mixamo (esqueleto "mixamorig_*")
# al esqueleto de los modelos Quaternius (pelvis, spine_01, thigh_l...) y las guarda en animaciones_mixamo.res,
# que es lo que usa modelo_persona.gd. Los .fbx de Mixamo van en esta carpeta (bajados "Without Skin", 30 cuadros), pero
# NO se suben al repo (licencia; .gitignore): solo animaciones_mixamo.res. Para rearmarla hay que volver a bajarlos.
# Cómo correrla (cada vez que se agrega o cambia una animación):
#   Godot_v4.7.2-stable_win64.exe --headless --path <carpeta EL25> --script res://escenas/pruebas/jugador/modelo/mixamo/convertir_mixamo.gd
# Método: las dos están en pose T. Cada hueso copia cuánto giró respecto a su pose de descanso (en el mundo),
# corregido para que apunte igual que el de Mixamo; la cadera copia su movimiento a escala del modelo.
# ESPEJO: también arma la versión con la otra pierna (izquierda ↔ derecha). SIN CADERA: la cadera queda quieta
# (opción para animaciones que el juego ya mueve por código). La chilena va CON cadera: la animación hace la voltereta,
# la caída de espaldas y la levantada (golpe_chilena.gd ya no inclina el cuerpo).
# No depende de nada del juego (solo del modelo Superhero_Male). No emite señales.
# LARGO (~160 líneas): es una herramienta suelta; no se divide.
extends SceneTree

const CARPETA := "res://escenas/pruebas/jugador/modelo/mixamo/"
const MODELO := "res://escenas/pruebas/jugador/modelo/Superhero_Male_FullBody.gltf"
## Animaciones a armar: nombre → [archivo .fbx, espejo (izquierda ↔ derecha), sin movimiento de cadera].
const ANIMACIONES := {
	"dominada_der": ["Kick Soccerball.fbx", false, false],
	"dominada_izq": ["Kick Soccerball.fbx", true, false],
	"chilena": ["Scissor Kick.fbx", false, false],
}
const FPS := 30.0
## Hueso de Mixamo → hueso Quaternius.
const MAPA := {
	"mixamorig_Hips": "pelvis", "mixamorig_Spine": "spine_01", "mixamorig_Spine1": "spine_02", "mixamorig_Spine2": "spine_03",
	"mixamorig_Neck": "neck_01", "mixamorig_Head": "Head",
	"mixamorig_LeftShoulder": "clavicle_l", "mixamorig_LeftArm": "upperarm_l", "mixamorig_LeftForeArm": "lowerarm_l", "mixamorig_LeftHand": "hand_l",
	"mixamorig_RightShoulder": "clavicle_r", "mixamorig_RightArm": "upperarm_r", "mixamorig_RightForeArm": "lowerarm_r", "mixamorig_RightHand": "hand_r",
	"mixamorig_LeftUpLeg": "thigh_l", "mixamorig_LeftLeg": "calf_l", "mixamorig_LeftFoot": "foot_l", "mixamorig_LeftToeBase": "ball_l",
	"mixamorig_RightUpLeg": "thigh_r", "mixamorig_RightLeg": "calf_r", "mixamorig_RightFoot": "foot_r", "mixamorig_RightToeBase": "ball_r",
}
## Hueso que sigue en la cadena (para saber hacia dónde apunta cada hueso en su pose T).
const CADENA := {
	"mixamorig_Hips": "mixamorig_Spine", "mixamorig_Spine": "mixamorig_Spine1", "mixamorig_Spine1": "mixamorig_Spine2",
	"mixamorig_Spine2": "mixamorig_Neck", "mixamorig_Neck": "mixamorig_Head",
	"mixamorig_LeftShoulder": "mixamorig_LeftArm", "mixamorig_LeftArm": "mixamorig_LeftForeArm", "mixamorig_LeftForeArm": "mixamorig_LeftHand",
	"mixamorig_RightShoulder": "mixamorig_RightArm", "mixamorig_RightArm": "mixamorig_RightForeArm", "mixamorig_RightForeArm": "mixamorig_RightHand",
	"mixamorig_LeftUpLeg": "mixamorig_LeftLeg", "mixamorig_LeftLeg": "mixamorig_LeftFoot", "mixamorig_LeftFoot": "mixamorig_LeftToeBase",
	"mixamorig_RightUpLeg": "mixamorig_RightLeg", "mixamorig_RightLeg": "mixamorig_RightFoot", "mixamorig_RightFoot": "mixamorig_RightToeBase",
}
## Puntas (manos y pies): [hueso de Mixamo, hueso Quaternius] hacia donde apuntan.
const PUNTAS := {
	"mixamorig_LeftHand": ["mixamorig_LeftHandMiddle1", "middle_01_l"], "mixamorig_RightHand": ["mixamorig_RightHandMiddle1", "middle_01_r"],
	"mixamorig_LeftToeBase": ["mixamorig_LeftToe_End", "ball_leaf_l"], "mixamorig_RightToeBase": ["mixamorig_RightToe_End", "ball_leaf_r"],
}


func _init() -> void:
	var modelo: Node = load(MODELO).instantiate()
	var destino: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	var biblioteca := AnimationLibrary.new()
	for nombre in ANIMACIONES:
		var datos: Array = ANIMACIONES[nombre]
		var fuente: Node = load(CARPETA + datos[0]).instantiate()
		var esqueleto: Skeleton3D = fuente.find_child("Skeleton3D", true, false)
		var reproductor: AnimationPlayer = fuente.find_child("AnimationPlayer", true, false)
		var original: Animation = reproductor.get_animation(reproductor.get_animation_list()[0])
		biblioteca.add_animation(nombre, _convertir(original, esqueleto, destino, datos[1], datos[2]))
		print("%s: %.2f s (%s)" % [nombre, original.length, datos[0]])
		fuente.free()
	var error := ResourceSaver.save(biblioteca, CARPETA + "animaciones_mixamo.res")
	print("Guardado animaciones_mixamo.res: ", "bien" if error == OK else "ERROR %d" % error)
	modelo.free()
	quit()


func _convertir(a: Animation, fuente: Skeleton3D, destino: Skeleton3D, espejo: bool, sin_cadera: bool) -> Animation:
	var nueva := Animation.new()
	nueva.length = a.length
	var cadera := fuente.find_bone("mixamorig_Hips")
	var pelvis := destino.find_bone("pelvis")
	var escala: float = destino.get_bone_global_rest(pelvis).origin.y / fuente.get_bone_global_rest(cadera).origin.y
	# Ajuste de la pose T: gira el hueso destino para que apunte igual que el de Mixamo.
	var ajuste := {}
	var pistas := {}
	for s in MAPA:
		var d_t := _direccion(destino, MAPA[s], _siguiente(s, true))
		var d_s := _direccion(fuente, s, _siguiente(s, false))
		ajuste[s] = Quaternion(d_t, d_s) if not d_t.is_zero_approx() and not d_s.is_zero_approx() else Quaternion.IDENTITY
		pistas[s] = nueva.add_track(Animation.TYPE_ROTATION_3D)
		nueva.track_set_path(pistas[s], "Armature/Skeleton3D:" + MAPA[s])
	var pista_cadera := nueva.add_track(Animation.TYPE_POSITION_3D)
	nueva.track_set_path(pista_cadera, "Armature/Skeleton3D:pelvis")
	for c in int(ceil(a.length * FPS)) + 1:
		var t := minf(c / FPS, a.length)
		var giro := _giros_del_cuadro(a, fuente, t)  # cuánto giró cada hueso de Mixamo (en el mundo)
		var global_t := {}
		for s in MAPA:
			var de: String = _otro_lado(s) if espejo else s
			var delta: Quaternion = giro[de]
			if espejo:
				delta = Quaternion(delta.x, -delta.y, -delta.z, delta.w)  # reflejo izquierda ↔ derecha
			if sin_cadera:
				delta = giro["mixamorig_Hips"].inverse() * delta  # la cadera no gira: todo relativo a ella
			global_t[MAPA[s]] = delta * ajuste[s] * _descanso(destino, destino.find_bone(MAPA[s]))
			if sin_cadera and s == "mixamorig_Hips":
				global_t[MAPA[s]] = _descanso(destino, pelvis)  # la cadera queda en su pose de descanso
		for s in pistas:
			var i := destino.find_bone(MAPA[s])
			var padre := destino.get_bone_parent(i)
			var nombre_padre := destino.get_bone_name(padre) if padre >= 0 else ""
			var g_padre: Quaternion = global_t.get(nombre_padre, _descanso(destino, padre) if padre >= 0 else Quaternion.IDENTITY)
			nueva.rotation_track_insert_key(pistas[s], t, (g_padre.inverse() * global_t[MAPA[s]]).normalized())
		# Cadera: copia su movimiento (quieta si "sin_cadera").
		var p := a.find_track("Skeleton3D:mixamorig_Hips", Animation.TYPE_POSITION_3D)
		var mov := Vector3.ZERO
		if p >= 0 and not sin_cadera:
			mov = (a.position_track_interpolate(p, t) - fuente.get_bone_rest(cadera).origin) * escala
			if espejo:
				mov.x = -mov.x
			# El movimiento viene con "arriba" = Y, pero la pelvis Quaternius cuelga de "root", que está girado
			# (su arriba es Z): se pasa a los ejes de "root". Sin esto, bajar la cadera la movía hacia adelante
			# y el jugador quedaba flotando al caer de espaldas.
			var padre_pelvis := destino.get_bone_parent(pelvis)
			if padre_pelvis >= 0:
				mov = destino.get_bone_global_rest(padre_pelvis).basis.inverse() * mov
		nueva.position_track_insert_key(pista_cadera, t, destino.get_bone_rest(pelvis).origin + mov)
	return nueva


## Para cada hueso de Mixamo: su giro en el mundo respecto a la pose T, en el segundo t.
func _giros_del_cuadro(a: Animation, esqueleto: Skeleton3D, t: float) -> Dictionary:
	var global := {}
	var giro := {}
	for i in esqueleto.get_bone_count():
		var nombre := esqueleto.get_bone_name(i)
		var local := esqueleto.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		var pista := a.find_track("Skeleton3D:" + nombre, Animation.TYPE_ROTATION_3D)
		if pista >= 0:
			local = a.rotation_track_interpolate(pista, t)
		var padre := esqueleto.get_bone_parent(i)
		global[i] = (global[padre] * local) if padre >= 0 else local
		giro[nombre] = global[i] * _descanso(esqueleto, i).inverse()
	return giro


func _descanso(esqueleto: Skeleton3D, i: int) -> Quaternion:
	return esqueleto.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()


func _otro_lado(s: String) -> String:
	if s.contains("Left"):
		return s.replace("Left", "Right")
	return s.replace("Right", "Left")


func _siguiente(s: String, en_destino: bool) -> String:
	if CADENA.has(s):
		return MAPA[CADENA[s]] if en_destino else CADENA[s]
	if PUNTAS.has(s):
		return PUNTAS[s][1] if en_destino else PUNTAS[s][0]
	return ""


func _direccion(esqueleto: Skeleton3D, hueso: String, hacia: String) -> Vector3:
	var i := esqueleto.find_bone(hueso)
	var j := esqueleto.find_bone(hacia)
	if i < 0 or j < 0:
		return Vector3.ZERO
	return (esqueleto.get_bone_global_rest(j).origin - esqueleto.get_bone_global_rest(i).origin).normalized()
