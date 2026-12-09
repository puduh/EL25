extends SceneTree
## EL 25 — Hornea la luz indirecta de la cancha (VoxelGI) una sola vez y la guarda.
## Uso:  godot --headless --path . -s tools/court/bake_voxelgi.gd
## Salida: assets/environments/barrio_v2/court_gi.res  (la usa la calidad Alta en lugar de SDFGI)
## Volver a correrlo si cambia la forma de la cancha (tools/court/build_court_v2.py).

const OUT := "res://assets/environments/barrio_v2/court_gi.res"


func _initialize() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var court: Node3D = load("res://assets/environments/barrio_v2/court_v2.glb").instantiate()
	root.add_child(court)
	StreetLook.apply_level_materials(court, "res://assets/environments/barrio_v2/")
	var sun := StreetLook.add_lights(root, 2)
	for l in root.find_children("*", "Light3D", true, false):
		(l as Light3D).light_bake_mode = Light3D.BAKE_STATIC  # el sol no se mueve: su rebote queda horneado
	var gi := VoxelGI.new()
	gi.size = Vector3(30, 9, 22)
	gi.position = Vector3(0.5, 4.0, 0.0)
	gi.subdiv = VoxelGI.SUBDIV_128
	root.add_child(gi)
	await process_frame
	var t := Time.get_ticks_msec()
	gi.bake(root, false)
	print("VOXELGI_BAKE ms=", Time.get_ticks_msec() - t, " data=", gi.data != null)
	if gi.data:
		var err := ResourceSaver.save(gi.data, OUT)
		print("VOXELGI_SAVED ", OUT, " err=", err)
	quit()
