extends Node3D
## Cielo, luz y efectos de pantalla de la cancha ("Calle Remasterizada").
## [mixto] La cancha se elige con court_id (Inspector), no con el GameManager de Kurt.
## La calidad (Alta/Media/Baja) sale de GameManager.calidad de Pudú (menú de video).
## Depende de: Court (kurt/scripts/gameplay/court.gd) y StreetLook (street_look.gd). No emite señales.

## La misma cancha que el nodo Court ("barrio", "sintetico", "calle" o "valparaiso"): decide día, noche o atardecer.
@export var court_id := "barrio"


func _ready() -> void:
	var night := Court.is_night(court_id)
	var sunset := String(Court.info(court_id).get("sky", "")) == "atardecer"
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
		var sol := StreetLook.add_lights(self)
		if court_id == "calle":
			StreetLook.tune_calle(we.environment, sol)  # [mixto-kurt] luz propia de la Calle
