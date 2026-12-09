extends Node
## Capturas de la cancha Valparaíso desde varias cámaras, en una sola corrida (blockout y revisiones).
## Uso: godot --path . --fixed-fps 60 --resolution 1600x900 tools/vfx_test/valpo_vistas.tscn -- --autoplay --calidad=media --salida=/tmp/valpo
## Guarda: partido.png (cámara de partido), bahia.png (vista general hacia la bahía), cerro.png (desde la cancha
## hacia el cerro), arco.png (desde atrás del arco hacia la cancha), escalera.png, atardecer.png (el sol sobre
## el mar, desde el borde de la cancha), calles.png (las terrazas y calles del cerro) y arquero.png (1ª persona).
const VIEWS := [
	["bahia", Vector3(-16.0, 16.0, 20.0), Vector3(70.0, -30.0, -80.0)],
	["ascensor", Vector3(8.0, 6.5, 5.0), Vector3(40.0, -22.0, -10.0)],
	["arquero_sol", Vector3(10.0, 1.7, 0.5), Vector3(400.0, -20.0, -150.0)],
	["costado", Vector3(9.0, 1.7, -1.0), Vector3(20.0, -4.0, 80.0)],
	["cerro_vecino", Vector3(0.0, 2.5, 6.5), Vector3(2.0, 6.0, 90.0)],
	["enfrente", Vector3(-8.0, 1.7, -6.5), Vector3(-2.0, 4.0, 40.0)],
	["enfrente_alto", Vector3(-6.0, 14.0, -24.0), Vector3(-4.0, 2.0, 40.0)],
	["horizonte", Vector3(6.0, 4.0, 3.0), Vector3(946.0, -14.0, -339.0)],
	["cerro", Vector3(4.0, 1.7, 6.0), Vector3(-2.0, 8.0, -30.0)],
	["arco", Vector3(22.0, 6.0, 4.0), Vector3(-2.0, 0.0, -1.0)],
	["escalera", Vector3(-4.0, 3.0, 2.0), Vector3(-24.0, 6.0, -6.0)],
	["atardecer", Vector3(9.8, 1.8, 3.0), Vector3(245.0, -36.0, -85.0)],
	["calles", Vector3(-6.0, 20.0, 24.0), Vector3(-8.0, 8.0, -26.0)],
	["arquero", Vector3(8.6, 1.7, 0.0), Vector3(-12.0, 3.0, -4.0)],
]
var out := "/tmp/valpo"


func _ready() -> void:
	GameManager.court_id = "valparaiso"
	out = String(GameManager.options.get("salida", out))
	DirAccess.make_dir_recursive_absolute(out)
	var m: Node = load("res://scenes/main/match.tscn").instantiate()
	add_child(m)
	for i in 150:
		await get_tree().process_frame
	await _shot("partido")
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 200.0   # como la cámara del partido: la cancha debe subirla sola (valparaiso_ambience.gd)
	add_child(cam)
	cam.make_current()
	var only := String(GameManager.options.get("vistas", "")).split(",", false)
	for v in VIEWS:
		if not only.is_empty() and not only.has(v[0]):
			continue
		cam.global_position = v[1]
		cam.look_at(v[2], Vector3.UP)
		for i in 8:
			await get_tree().process_frame
		await _shot(v[0])
	print("VISTAS_LISTAS ", out)
	get_tree().quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out + "/" + name + ".png")
	print("VISTA ", name)
