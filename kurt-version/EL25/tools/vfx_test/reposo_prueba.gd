## Muestra las versiones de reposo pasivo lado a lado y guarda capturas (prueba visual).
##   godot --path . res://tools/vfx_test/reposo_prueba.tscn -- --salida=/tmp/reposo
extends Node3D

var _vis: Array[PlayerVisual] = []
var _names: Array[String] = []


func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = StreetLook.make_environment(1)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 10)
	floor_.mesh = pm
	add_child(floor_)
	var ids := ["benja", "coke", "fena", "nico", "pato", "tomi"]
	var probe := PlayerVisual.new()
	add_child(probe)
	probe.setup(load("res://resources/characters/benja.tres"))
	_names = probe.get("_rest_names")
	probe.queue_free()
	print("REPOSOS ", _names)
	for i in _names.size():
		var d := load("res://resources/characters/%s.tres" % ids[i % ids.size()]) as CharacterData
		var v := PlayerVisual.new()
		add_child(v)
		v.setup(d)
		v.position = Vector3((i - (_names.size() - 1) / 2.0) * 0.95, 0, 0)
		v.rotation.y = PI + 0.35   # de frente a la cámara, un poco girado
		_vis.append(v)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.4, 6.2) if not GameManager.options.has("cerca") else Vector3(-1.6, 1.45, 2.0)
	cam.fov = 60 if not GameManager.options.has("cerca") else 40
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0) if not GameManager.options.has("cerca") else Vector3(-2.2, 1.2, 0))
	var out := String(GameManager.options.get("salida", "/tmp/reposo"))
	DirAccess.make_dir_recursive_absolute(out)
	for t in [1.0, 3.0, 5.0]:
		for i in _vis.size():
			var v := _vis[i]
			v.anim.play(_names[i], 0.0)
			v.anim.speed_scale = 1.0
			v.anim.seek(t, true)
			v.anim.speed_scale = 0.0
			v.set("_target_speed", 0.0)
			v.set("_rest_now", _names[i])
			v.set("_rest_left", 999.0)
			v.set("_current", "idle")
		for k in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/reposo_t%.1f.png" % [out, t])
		print("CAPTURA ", t)
	get_tree().quit()
