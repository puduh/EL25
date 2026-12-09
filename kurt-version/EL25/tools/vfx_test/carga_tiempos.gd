## Mide cuánto tarda (CPU) cada parte de cargar una cancha. Uso:
##   godot --headless --path . res://tools/vfx_test/carga_tiempos.tscn
extends Node

func _t(label: String, t0: int) -> int:
	var t := Time.get_ticks_usec()
	print("  %-34s %7.1f ms" % [label, (t - t0) / 1000.0])
	return t

func _ready() -> void:
	for id in ["barrio", "sintetico", "calle", "valparaiso"]:
		var c: Dictionary = Court.info(id)
		print("== ", id)
		var t := Time.get_ticks_usec()
		var ps := load(c.visual) as PackedScene
		t = _t("load glb", t)
		var v := ps.instantiate()
		add_child(v)
		t = _t("instantiate", t)
		StreetLook.apply_level_materials(v, c.dir)
		t = _t("materiales", t)
		if c.get("gi", "") != "":
			var p: String = c.dir + String(c.gi)
			if ResourceLoader.exists(p):
				load(p)
				t = _t("gi", t)
		var env = StreetLook.make_sunset_environment(2) if c.get("sky", "") == "atardecer" else StreetLook.make_environment(2)
		t = _t("environment", t)
		v.queue_free()
	var t2 := Time.get_ticks_usec()
	load("res://scenes/main/match.tscn")
	_t("match.tscn", t2)
	get_tree().quit()
