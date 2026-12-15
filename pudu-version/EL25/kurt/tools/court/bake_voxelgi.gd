extends SceneTree
## EL 25 — Hornea la luz indirecta de la cancha (VoxelGI) una sola vez y la guarda.
## Uso:  godot --path . -s res://kurt/tools/court/bake_voxelgi.gd -- --cancha=calle
## (necesita la tarjeta de video: sin --headless). Salida: <carpeta de la cancha>/<gi de court.gd>
## (la usa la calidad Alta en lugar de SDFGI). Volver a correrlo si cambia la forma de la cancha.
## [mixto-kurt] Rutas de esta versión (kurt/...) y la cancha se elige con --cancha (por defecto "barrio").


func _initialize() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var id := "barrio"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cancha="):
			id = a.trim_prefix("--cancha=")
	var info: Dictionary = Court.info(id)
	var OUT: String = String(info.dir) + String(info.gi)
	var court: Node3D = load(String(info.visual)).instantiate()
	root.add_child(court)
	StreetLook.apply_level_materials(court, String(info.dir))
	var sun := StreetLook.add_lights(root, 2)
	if id == "calle":
		StreetLook.tune_calle(Environment.new(), sun)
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
