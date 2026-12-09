extends Node3D
## Cielo, luz y efectos de pantalla de la cancha ("Calle Remasterizada").
## La calidad (Alta/Media/Baja) sale de GameManager.graphics_quality (tecla F3).


func _ready() -> void:
	var night := Court.is_night(GameManager.court_id)
	var sunset := String(Court.info(GameManager.court_id).get("sky", "")) == "atardecer"
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	if night:
		we.environment = StreetLook.make_night_environment()
	elif sunset:
		we.environment = StreetLook.make_sunset_environment()
	else:
		we.environment = StreetLook.make_environment()
	StreetLook.apply_render_settings(we.environment)
	if night:
		we.environment.sdfgi_enabled = false  # de noche la luz indirecta del sol no aplica
	add_child(we)
	if night:
		StreetLook.add_night_lights(self)
	elif sunset:
		StreetLook.add_sunset_lights(self)
	else:
		StreetLook.add_lights(self)
