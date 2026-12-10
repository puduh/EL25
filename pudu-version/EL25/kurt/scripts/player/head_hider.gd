class_name HeadHider
extends SkeletonModifier3D
## Esconde la cabeza (y el pelo, cejas y pestañas, que cuelgan del mismo hueso) achicando el hueso "Head"
## DESPUÉS de la animación. Lo usa la cámara en 1ª persona: así nunca se ve la propia cabeza por dentro ni
## desde arriba, mires hacia donde mires. El cuerpo, los brazos y los pies siguen visibles.

var bone := -1


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if bone < 0:
		bone = sk.find_bone("mixamorig_Head")
		if bone < 0:
			return
	sk.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
