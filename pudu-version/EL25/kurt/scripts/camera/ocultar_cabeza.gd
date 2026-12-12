# ocultar_cabeza.gd — (mixto-kurt) Esconde la cabeza del jugador (y el pelo, cejas y pestañas, que cuelgan del mismo
# hueso) achicando el hueso "mixamorig_Head" DESPUÉS de la animación. Lo usa la cámara en 1.ª persona
# (primera_persona_kurt.gd): así nunca se ve la propia cabeza por dentro. El cuerpo, los brazos y los pies se siguen viendo.
# Copia del HeadHider de la versión de Kurt (kurt-version/EL25/scripts/player/head_hider.gd). Solo se ve; no cambia el juego.
# Va como hijo del Skeleton3D del personaje; se prende y se apaga con "active".
extends SkeletonModifier3D

var _hueso := -1


func _process_modification_with_delta(_delta: float) -> void:
	var esqueleto := get_skeleton()
	if esqueleto == null:
		return
	if _hueso < 0:
		_hueso = esqueleto.find_bone("mixamorig_Head")
		if _hueso < 0:
			return
	esqueleto.set_bone_pose_scale(_hueso, Vector3.ONE * 0.001)
