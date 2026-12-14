# convertir_mixamo_kurt.gd — HERRAMIENTA (no es parte del juego), rama mixto: pasa
# las animaciones de Mixamo a los personajes de KURT (kurt/assets/characters/players/*.glb, esqueleto "mixamorig_*",
# el mismo de Mixamo, con otras medidas) y las guarda en animaciones_mixamo_kurt.res, que usa modelo_kurt.gd.
# Son las que Kurt no tiene: la dominada con el pie (derecha e izquierda) y la chilena de Pudú (sus tiempos están
# ajustados en golpe_chilena.gd para esta animación). Los .fbx de Mixamo van en esta carpeta y NO se suben (.gitignore).
# Cómo correrla:
#   Godot_v4.7.2-stable_win64.exe --headless --path <carpeta EL25> --script res://escenas/pruebas/jugador/modelo/mixamo/convertir_mixamo_kurt.gd
# Método (el del convertir_mixamo.gd de Pudú, borrado el 2026-12-13 con el muñeco Quaternius): cada hueso copia cuánto giró respecto a su pose T, corregido para que apunte igual).
# No depende de nada del juego (solo del modelo de Nico; los 6 de Kurt comparten esqueleto). No emite señales.
# LARGO (~150 líneas): es una herramienta suelta; no se divide.
extends SceneTree

const CARPETA := "res://escenas/pruebas/jugador/modelo/mixamo/"
const MODELO := "res://kurt/assets/characters/players/nico.glb"
## Ruta del esqueleto dentro de los modelos de Kurt (desde la raíz, donde está su AnimationPlayer).
const ESQUELETO := "Hero_Rig/Skeleton3D"
## Animaciones a armar: nombre → [archivo .fbx, espejo (izquierda ↔ derecha), sin movimiento de cadera].
const ANIMACIONES := {
	"dominada_der": ["Kick Soccerball.fbx", false, false],
	"dominada_izq": ["Kick Soccerball.fbx", true, false],
	"chilena": ["Scissor Kick.fbx", false, false],
}
const FPS := 30.0
## Huesos que se copian (mismos nombres en Mixamo y en los personajes de Kurt).
const HUESOS := ["mixamorig_Hips", "mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2", "mixamorig_Neck", "mixamorig_Head",
	"mixamorig_LeftShoulder", "mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand",
	"mixamorig_RightShoulder", "mixamorig_RightArm", "mixamorig_RightForeArm", "mixamorig_RightHand",
	"mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "mixamorig_LeftFoot", "mixamorig_LeftToeBase",
	"mixamorig_RightUpLeg", "mixamorig_RightLeg", "mixamorig_RightFoot", "mixamorig_RightToeBase"]
## Hueso que sigue en la cadena (para saber hacia dónde apunta cada hueso en su pose T).
const CADENA := {
	"mixamorig_Hips": "mixamorig_Spine", "mixamorig_Spine": "mixamorig_Spine1", "mixamorig_Spine1": "mixamorig_Spine2",
	"mixamorig_Spine2": "mixamorig_Neck", "mixamorig_Neck": "mixamorig_Head",
	"mixamorig_LeftShoulder": "mixamorig_LeftArm", "mixamorig_LeftArm": "mixamorig_LeftForeArm", "mixamorig_LeftForeArm": "mixamorig_LeftHand",
	"mixamorig_RightShoulder": "mixamorig_RightArm", "mixamorig_RightArm": "mixamorig_RightForeArm", "mixamorig_RightForeArm": "mixamorig_RightHand",
	"mixamorig_LeftUpLeg": "mixamorig_LeftLeg", "mixamorig_LeftLeg": "mixamorig_LeftFoot", "mixamorig_LeftFoot": "mixamorig_LeftToeBase",
	"mixamorig_RightUpLeg": "mixamorig_RightLeg", "mixamorig_RightLeg": "mixamorig_RightFoot", "mixamorig_RightFoot": "mixamorig_RightToeBase",
	"mixamorig_LeftHand": "mixamorig_LeftHandMiddle1", "mixamorig_RightHand": "mixamorig_RightHandMiddle1",
}


func _init() -> void:
	var modelo: Node = load(MODELO).instantiate()
	var destino: Skeleton3D = modelo.get_node(ESQUELETO)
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
	var error := ResourceSaver.save(biblioteca, CARPETA + "animaciones_mixamo_kurt.res")
	print("Guardado animaciones_mixamo_kurt.res: ", "bien" if error == OK else "ERROR %d" % error)
	modelo.free()
	quit()


func _convertir(a: Animation, fuente: Skeleton3D, destino: Skeleton3D, espejo: bool, sin_cadera: bool) -> Animation:
	var nueva := Animation.new()
	nueva.length = a.length
	var cadera := fuente.find_bone("mixamorig_Hips")
	var cadera_d := destino.find_bone("mixamorig_Hips")
	var escala: float = destino.get_bone_global_rest(cadera_d).origin.y / fuente.get_bone_global_rest(cadera).origin.y
	var ajuste := {}
	var pistas := {}
	for s in HUESOS:
		var d_t := _direccion(destino, s, CADENA.get(s, ""))
		var d_s := _direccion(fuente, s, CADENA.get(s, ""))
		ajuste[s] = Quaternion(d_t, d_s) if not d_t.is_zero_approx() and not d_s.is_zero_approx() else Quaternion.IDENTITY
		pistas[s] = nueva.add_track(Animation.TYPE_ROTATION_3D)
		nueva.track_set_path(pistas[s], ESQUELETO + ":" + s)
	var pista_cadera := nueva.add_track(Animation.TYPE_POSITION_3D)
	nueva.track_set_path(pista_cadera, ESQUELETO + ":mixamorig_Hips")
	for c in int(ceil(a.length * FPS)) + 1:
		var t := minf(c / FPS, a.length)
		var giro := _giros_del_cuadro(a, fuente, t)
		var global_t := {}
		for s in HUESOS:
			var de: String = _otro_lado(s) if espejo else s
			var delta: Quaternion = giro[de]
			if espejo:
				delta = Quaternion(delta.x, -delta.y, -delta.z, delta.w)  # reflejo izquierda ↔ derecha
			if sin_cadera:
				delta = giro["mixamorig_Hips"].inverse() * delta
			global_t[s] = delta * ajuste[s] * _descanso(destino, destino.find_bone(s))
			if sin_cadera and s == "mixamorig_Hips":
				global_t[s] = _descanso(destino, cadera_d)
		for s in pistas:
			var i := destino.find_bone(s)
			var padre := destino.get_bone_parent(i)
			var nombre_padre := destino.get_bone_name(padre) if padre >= 0 else ""
			var g_padre: Quaternion = global_t.get(nombre_padre, _descanso(destino, padre) if padre >= 0 else Quaternion.IDENTITY)
			nueva.rotation_track_insert_key(pistas[s], t, (g_padre.inverse() * global_t[s]).normalized())
		var p := a.find_track("Skeleton3D:mixamorig_Hips", Animation.TYPE_POSITION_3D)
		var mov := Vector3.ZERO
		if p >= 0 and not sin_cadera:
			mov = (a.position_track_interpolate(p, t) - fuente.get_bone_rest(cadera).origin) * escala
			if espejo:
				mov.x = -mov.x
			var padre_cadera := destino.get_bone_parent(cadera_d)
			if padre_cadera >= 0:
				mov = destino.get_bone_global_rest(padre_cadera).basis.inverse() * mov
		nueva.position_track_insert_key(pista_cadera, t, destino.get_bone_rest(cadera_d).origin + mov)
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


func _direccion(esqueleto: Skeleton3D, hueso: String, hacia: String) -> Vector3:
	var i := esqueleto.find_bone(hueso)
	var j := esqueleto.find_bone(hacia)
	if i < 0 or j < 0:
		return Vector3.ZERO
	return (esqueleto.get_bone_global_rest(j).origin - esqueleto.get_bone_global_rest(i).origin).normalized()
