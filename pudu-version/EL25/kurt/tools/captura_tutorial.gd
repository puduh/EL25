# captura_tutorial.gd — (mixto-kurt) Saca las IMÁGENES DEL TUTORIAL (ui/tutorial/imagenes/*.jpg) con el gráfico
# actual: personajes y cancha de Kurt, y a la derecha los botones de cada jugador con el estilo "Barrio Pro".
# No es parte del juego. Se corre con ventana (no headless), a 1300 × 540:
#   Godot --path . --resolution 1300x540 res://kurt/tools/captura_menus.tscn -- --solo=tutorial --salida=<carpeta>
# Cada página arma una POSE congelada (animación de Kurt en un cuadro elegido, pelota quieta en el aire) en la cancha
# "cancha" del Inspector. Lo llama captura_menus.gd. Depende de: Testing3d.tscn, modelo_kurt.gd, StreetUI. Sin señales.
extends Node

const PARTIDO := "res://Testing3d.tscn"
const UI := preload("res://kurt/scripts/ui/street_ui.gd")
## Lo del partido que en la foto sobra.
const SOBRA := ["Marcador", "PanelDebug", "Pausa", "PantallaFinal", "Sonidos"]
## Botones de cada página: P1, P2, P3 y Mando (cada uno, una lista de teclas que van con "+").
const BOTONES := {
	"pase": [["L"], ["Num 2"], ["B"], ["X"]],
	"remate": [["J"], ["Num 3"], ["N"], ["B"]],
	"dominar": [["K"], ["Num 1"], ["V"], ["A"]],
	"globo": [["L", "K"], ["Num 2", "Num 1"], ["B", "V"], ["X", "A"]],
	"taco": [["L / J"], ["Num 2 / Num 3"], ["B / N"], ["X / B"]],
	"chilena": [["J", "Espacio"], ["Num 3", "Num 0"], ["N", "Y"], ["B", "Y"]],
	"tirarse": [["Espacio", "A / D"], ["Num 0", "← / →"], ["Y", "F / H"], ["Y", "Stick"]],
	"atajar": [["I"], ["Num 5"], ["C"], ["LT / LB"]],
	"quemar": [["J"], ["Num 3"], ["N"], ["B"]],
}

## Cancha de Kurt donde se sacan las fotos (un nombre de GameManager.CANCHAS).
@export var cancha: String = "Barrio"
## Ancho (px) del panel de botones a la derecha.
@export var ancho_panel: float = 360.0

var _partido: Node3D
var _camara: Camera3D
var _panel: VBoxContainer


func sacar(salida: String) -> void:
	_armar()
	for _i in 40:
		await get_tree().process_frame
	_congelar()
	for pagina in BOTONES:
		_posar(pagina)
		_botones(BOTONES[pagina])
		for _i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var imagen := get_viewport().get_texture().get_image()
		imagen.save_jpg("%s/%s.jpg" % [salida, pagina], 0.9)
		print("FOTO ", pagina)


# ---------------------------------------------------------------- el partido, quieto
func _armar() -> void:
	_partido = (load(PARTIDO) as PackedScene).instantiate()
	for n in SOBRA:
		var sobra := _partido.get_node_or_null(n)
		if sobra != null:
			_partido.remove_child(sobra)
			sobra.free()
	var ruta: String = GameManager.CANCHAS.get(cancha, "")
	var vieja := _partido.get_node("Cancha")
	if ruta != "":
		var lugar := vieja.get_index()
		_partido.remove_child(vieja)
		vieja.free()
		var nueva: Node = (load(ruta) as PackedScene).instantiate()
		nueva.set("con_autos", false)
		nueva.name = "Cancha"
		_partido.add_child(nueva)
		_partido.move_child(nueva, lugar)
	add_child(_partido)
	_partido.set("mostrar_ayudas", false)
	_partido.set_process_unhandled_input(false)
	_camara = Camera3D.new()
	_camara.fov = 50.0
	add_child(_camara)
	_camara.make_current.call_deferred()
	var capa := CanvasLayer.new()
	add_child(capa)
	var fondo := ColorRect.new()
	fondo.color = UI.INK
	fondo.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	fondo.offset_left = -ancho_panel
	capa.add_child(fondo)
	var raya := ColorRect.new()
	raya.color = UI.YELLOW
	raya.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	raya.offset_right = 5
	fondo.add_child(raya)
	_panel = VBoxContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 34
	_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_theme_constant_override("separation", 8)
	fondo.add_child(_panel)


## Nadie se mueve solo: sin física, sin IA, sin teclado; el modelo no elige animación (la elige _posar).
func _congelar() -> void:
	for j: CharacterBody3D in _jugadores():
		j.soltar_pelota()
		j.set_physics_process(false)
		for n in ["IA", "Control"]:
			var nodo: Node = j.get_node_or_null(n)
			if nodo != null:
				nodo.set_physics_process(false)
		j.get_node("Cuerpo/Modelo").set_process(false)
	for ayuda in get_tree().get_nodes_in_group("ayudas_visuales"):
		ayuda.visible = false
	_pelota().freeze = true


func _jugadores() -> Array:
	return ["pj", "pj2", "pj3", "pj4"].map(func(n): return _partido.get_node(n))


func _pelota() -> RigidBody3D:
	return get_tree().get_first_node_in_group("pelota") as RigidBody3D


## Un jugador en "pies" (en el piso), mirando a "hacia", en el cuadro "segundo" de la animación de Kurt "animacion".
func _pose(nombre: String, pies: Vector3, hacia: Vector3, animacion: String, segundo: float, alto := 0.0) -> void:
	var j: CharacterBody3D = _partido.get_node(nombre)
	j.global_position = pies + Vector3.UP * (j.media_altura + alto)
	j.mirar_hacia(hacia, true)
	var ap: AnimationPlayer = j.get_node("Cuerpo/Modelo").get("_kurt")
	ap.speed_scale = 1.0
	ap.play(animacion, 0.0)
	ap.seek(segundo, true)
	ap.pause()


func _bola(lugar: Vector3) -> void:
	var b := _pelota()
	b.global_position = lugar
	b.linear_velocity = Vector3.ZERO


func _mirar(desde: Vector3, hacia: Vector3, corrimiento := 1.0) -> void:
	_camara.global_position = desde
	_camara.look_at(hacia)
	_camara.h_offset = corrimiento  # deja lo importante a la izquierda (a la derecha va el panel)


# ---------------------------------------------------------------- las 9 poses
func _posar(pagina: String) -> void:
	var piso: float = _partido.get_node("Cancha").get("altura_piso") if _partido.get_node("Cancha").get("altura_piso") != null else 0.0
	var p1 := Vector3(1.0, piso, 1.0)
	var arco := Vector3(0.0, piso, -6.2)
	# los demás, de fondo
	_pose("pj2", Vector3(-3.0, piso, -1.5), Vector3(1, 0, 1), "el25/respirar", 0.5)
	_pose("pj4", Vector3(3.6, piso, -2.2), Vector3(-1, 0, 1), "el25/respirar", 2.0)
	_pose("pj3", arco, Vector3.BACK, "keeper_idle", 0.3)
	var adelante := Vector3.FORWARD
	var cam_campo := p1 + Vector3(2.4, 1.6, 3.0)
	match pagina:
		"pase":
			var al_2 := (Vector3(-3.0, piso, -1.5) - p1).normalized()
			_pose("pj", p1, al_2, "pass", 6.0 / 30.0)
			_bola(p1 + al_2 * 0.75 + Vector3.UP * 0.12)
			_mirar(cam_campo, p1 + Vector3(-1.2, 0.6, -2.0))
		"remate":
			_pose("pj", p1, adelante, "shoot", 7.0 / 30.0)
			_bola(p1 + Vector3(-0.15, 0.35, -1.3))
			_mirar(cam_campo, p1 + Vector3(-0.6, 0.6, -3.5))
		"dominar":
			_pose("pj", p1, adelante, "mixamo/dominada_der", 0.22)
			_bola(p1 + Vector3(0.1, 0.75, -0.4))
			_mirar(p1 + Vector3(2.3, 1.2, 1.3), p1 + Vector3(-0.2, 0.7, -0.2), 0.7)
		"globo":
			var al_4 := (Vector3(3.6, piso, -2.2) - p1).normalized()
			_pose("pj", p1, al_4, "pass", 9.0 / 30.0)
			_bola(p1 + al_4 * 1.6 + Vector3.UP * 2.3)
			_mirar(p1 + Vector3(-1.5, 1.5, 3.4), p1 + Vector3(1.2, 1.4, -1.5), 0.6)
		"taco":
			_pose("pj", p1, adelante, "skill", 5.0 / 30.0)
			_bola(p1 + Vector3(0.05, 0.14, 0.55))
			_mirar(p1 + Vector3(2.4, 1.1, 0.9), p1 + Vector3(0.0, 0.6, 0.1), 0.7)
		"chilena":
			_pose("pj", p1, Vector3.BACK, "mixamo/chilena", 1.05)
			_bola(p1 + Vector3(0.0, 1.9, -0.3))
			_mirar(p1 + Vector3(3.0, 1.3, 0.6), p1 + Vector3(0.0, 1.1, -0.2), 0.8)
		"tirarse":
			_pose("pj", p1, adelante, "el25/respirar", 0.0)
			_pose("pj3", arco, Vector3.BACK, "keeper_dive_r", 0.32, 0.35)
			_bola(arco + Vector3(-1.6, 1.3, 0.5))
			_mirar(arco + Vector3(0.8, 1.3, 4.2), arco + Vector3(-0.6, 0.9, 0.0), 0.8)
		"atajar":
			_pose("pj", p1, adelante, "shoot", 0.8)
			_pose("pj3", arco, Vector3.BACK, "keeper_catch", 0.2)
			_bola(arco + Vector3(0.05, 1.4, 0.5))
			_mirar(arco + Vector3(1.6, 1.4, 3.6), arco + Vector3(-0.2, 1.0, 0.0), 0.8)
		"quemar":
			_pose("pj", Vector3(-0.8, piso, -2.6), Vector3.FORWARD, "el25/respirar", 1.0)
			_pose("pj3", arco, Vector3.BACK, "throw", 7.0 / 30.0)
			_bola(arco + Vector3(-0.3, 1.5, 1.6))
			_mirar(arco + Vector3(3.2, 1.6, 2.8), arco + Vector3(-0.8, 1.0, 1.6), 0.8)


# ---------------------------------------------------------------- panel de botones (derecha)
func _botones(filas: Array) -> void:
	for hijo in _panel.get_children():
		hijo.free()
	var nombres := ["P1", "P2", "P3", "MANDO"]
	for i in filas.size():
		var quien := UI.label(nombres[i], 30, UI.PLAYER_COLORS[i] if i < 3 else UI.TEXT_DIM, UI.FONT_UI)
		_panel.add_child(quien)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		var teclas: Array = filas[i]
		for k in teclas.size():
			if k > 0:
				fila.add_child(UI.label("+", 32, UI.TEXT_DIM, UI.FONT_UI))
			fila.add_child(_tecla(teclas[k], i == 3))
		_panel.add_child(fila)
		var espacio := Control.new()
		espacio.custom_minimum_size.y = 16
		_panel.add_child(espacio)


## Una tecla: placa clara con letra oscura (teclado) o el botón del mando (A, B, X, Y de color; el resto con borde).
func _tecla(texto: String, mando: bool) -> Control:
	if mando and texto in ["A", "B", "X", "Y"]:
		var glifo := UI.hint(texto, "", 34)
		return glifo
	var placa := PanelContainer.new()
	var caja := StyleBoxFlat.new()
	caja.bg_color = Color(UI.TEXT, 0.12) if mando else UI.TEXT
	caja.border_color = Color(UI.TEXT, 0.7)
	caja.set_border_width_all(2 if mando else 0)
	caja.set_corner_radius_all(6)
	caja.skew = Vector2(UI.SKEW, 0)
	caja.content_margin_left = 14
	caja.content_margin_right = 14
	caja.content_margin_top = 2
	caja.content_margin_bottom = 2
	placa.add_theme_stylebox_override("panel", caja)
	var letra := UI.label(texto, 34, UI.TEXT if mando else UI.INK, UI.FONT_UI)
	letra.label_settings.outline_size = 0
	placa.add_child(letra)
	return placa
