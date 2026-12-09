extends Node3D
## Menú principal de EL 25 (Fase 8). Fondo: la cancha de verdad, con los 6 del barrio esperando cerca del arco
## y la cámara dando vueltas despacio. Páginas: inicio · arma tu partido · opciones · cómo se juega.
## Las partidas de prueba (--autoplay, --bench, --shot...) se saltan el menú y entran directo al partido.

const VERSION := "v0.17.1 · Fase 5"
const CHAR_DIR := "res://resources/characters/%s.tres"
const DIFF_NAMES := ["Fácil", "Normal", "Difícil"]
## Dónde esperan los 6 en el fondo (cerca del arco, que está en x = 9,6) y hacia dónde miran.
const CROWD := [Vector3(6.6, 0, -1.6), Vector3(5.6, 0, 0.6), Vector3(6.9, 0, 1.9),
		Vector3(4.6, 0, -0.6), Vector3(5.2, 0, -2.6), Vector3(9.0, 0, 0.2)]
const PREVIEW_SPOT := Vector3(-2.6, 0, 1.6)  # dónde aparece tu jugador al elegir
## Nombres para mostrar mientras se cargan las fichas (después se usa display_name de cada ficha).
const NAMES := {"nico": "Nico", "tomi": "Tomi", "benja": "Benja", "coke": "Coke", "fena": "Feña", "pato": "Pato"}

@onready var cam: Camera3D = $Camera3D

var _ui: Control
var _pages := {}
var _page := ""
var _datas := {}            # id -> CharacterData
var _crowd := {}            # id -> PlayerVisual del fondo
var _preview: PlayerVisual
var _preview_id := ""
var _orbit := 0.6
var _cam_t := 0.0           # 0 = vuelta lenta; 1 = mirando a tu jugador
var _stats_box: VBoxContainer
var _name_label: Label
var _player_row: ChoiceRow
var _players_box: VBoxContainer   # tarjetas J2..J6 (los que se unieron con su mando)
var _kb_row: ChoiceRow            # "Teclado: juega / no juega" (aparece cuando hay mandos unidos)


func _ready() -> void:
	if GameManager.is_test_run():
		GameManager.start_match.call_deferred()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# cada ficha trae su modelo 3D (pesado): se cargan en segundo plano para que el menú aparezca al tiro
	for id in GameManager.CHARACTER_IDS:
		ResourceLoader.load_threaded_request(CHAR_DIR % id)
	# las canchas también se van cargando de fondo: así cambiar de cancha y jugar es al tiro
	# (la escena del partido NO: cargarla en otro hilo junto con los personajes trababa el juego)
	for id in Court.COURTS:
		for p in GameManager.court_paths(id):
			GameManager.request_load(p)
	_build_ui()
	var start: String = GameManager.menu_page if GameManager.menu_page != "" else "main"
	GameManager.menu_page = ""
	_show(start)
	if GameManager.options.has("menu_jugar_en"):
		# prueba: aprieta "¡A JUGAR!" solo a los N segundos (con los personajes todavía cargando)
		get_tree().create_timer(float(GameManager.options["menu_jugar_en"])).timeout.connect(GameManager.start_match)
	if GameManager.options.has("menu_capturas"):
		_capture_tour(String(GameManager.options["menu_capturas"]))


## Solo para revisar: recorre las páginas y guarda una captura de cada una.  -- --menu_capturas=carpeta
func _capture_tour(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var t0 := Time.get_ticks_msec()
	while _crowd.size() < GameManager.CHARACTER_IDS.size() and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	for step in [["menu_1_inicio", "main", -1], ["menu_2_partido", "setup", -1], ["menu_2b_sala_3_jugadores", "setup", -2],
			["menu_3_partido_fena", "setup", 4],
			["menu_4_opciones", "options", -1], ["menu_5_como_se_juega", "help", -1]]:
		_show(step[1])
		if step[2] == -2:
			# simula que se unieron 2 mandos (para ver la sala con 3 jugadores)
			for dev in [0, 1]:
				GameManager.human_players.append({"device": dev, "character": _free_character("")})
			_refresh_players()
		elif step[2] >= 0:
			while _player_row.index != step[2]:
				_player_row.step(1)
		for i in 90:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, step[0]])
		print("CAPTURA ", step[0])
	get_tree().quit()


# ---------------------------------------------------------------- fondo 3D
func _process(delta: float) -> void:
	_spawn_ready_models()
	_update_world(delta)
	_orbit += delta * 0.05
	var want := 1.0 if _page == "setup" else 0.0
	_cam_t = move_toward(_cam_t, want, delta * 1.4)
	var k := smoothstep(0.0, 1.0, _cam_t)
	var orbit_pos := Vector3(cos(_orbit) * 13.5, 5.2, sin(_orbit) * 10.0)
	var orbit_xf := Transform3D.IDENTITY.translated(orbit_pos).looking_at(Vector3(1.5, 1.2, 0), Vector3.UP)
	var near_pos := PREVIEW_SPOT + Vector3(0.2, 1.3, 3.3)
	var near_xf := Transform3D.IDENTITY.translated(near_pos).looking_at(PREVIEW_SPOT + Vector3(-1.0, 1.0, 0), Vector3.UP)
	cam.global_transform = orbit_xf.interpolate_with(near_xf, k)
	if _preview:
		_preview.rotation.y = PI + sin(Time.get_ticks_msec() * 0.0006) * 0.35  # mira a la cámara, se mueve un poco


## Los jugadores se cargan en segundo plano: el menú aparece al tiro y ellos llegan cuando están listos.
func _spawn_ready_models() -> void:
	if _crowd.size() == GameManager.CHARACTER_IDS.size():
		return
	for i in GameManager.CHARACTER_IDS.size():
		var id: String = GameManager.CHARACTER_IDS[i]
		if _crowd.has(id):
			continue
		var path := CHAR_DIR % id
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var d := ResourceLoader.load_threaded_get(path) as CharacterData if st == ResourceLoader.THREAD_LOAD_LOADED else null
		_datas[id] = d
		if d == null or d.model == null:
			_crowd[id] = null
			continue
		var v := _make_visual(d)
		v.position = CROWD[i]
		v.rotation.y = -PI * 0.5 + (i - 2.5) * 0.25  # mirando hacia la cancha, cada uno un poco distinto
		if i == 5:
			v.play_loop("keeper_idle")  # el último espera al arco
		_crowd[id] = v
		if id == GameManager.player_character:
			_fill_stats()
			if _page == "setup":
				_show_preview(id)


## Al elegir otra cancha: no se carga al tiro (pasando con las flechas se cargaban todas las del medio y el menú
## se trababa). Se espera un momento a que dejes de cambiar, se carga en segundo plano y recién ahí se cambia.
var _world_wait := -1.0
var _world_note: Label


func _want_world() -> void:
	_world_wait = 0.35
	for p in GameManager.court_paths(GameManager.court_id):
		GameManager.request_load(p)
	if _world_note == null:
		_world_note = StreetUI.label("Cargando cancha...", 20, StreetUI.TEXT_DIM)
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		layer.add_child(_world_note)
		_world_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_world_note.visible = true


func _update_world(delta: float) -> void:
	if _world_wait < 0.0:
		return
	_world_wait -= delta
	if _world_wait > 0.0:
		return
	for p in GameManager.court_paths(GameManager.court_id):
		if not GameManager.is_ready(p):
			return
	_world_wait = -1.0
	_world_note.visible = false
	_rebuild_world()


## Cambia la cancha del fondo (y su luz) al elegir otra en "Cancha".
func _rebuild_world() -> void:
	for n in ["Ambiente", "Barrio"]:
		var old := get_node_or_null(n)
		if old:
			remove_child(old)
			old.queue_free()
	var amb := Node3D.new()
	amb.name = "Ambiente"
	amb.set_script(load("res://scripts/visual/street_lighting.gd"))
	add_child(amb)
	move_child(amb, 0)
	var court := (load("res://scenes/stadiums/barrio.tscn") as PackedScene).instantiate()
	court.name = "Barrio"
	add_child(court)
	move_child(court, 1)


func _make_visual(d: CharacterData) -> PlayerVisual:
	var v := PlayerVisual.new()
	add_child(v)
	v.setup(d)
	return v


func _show_preview(id: String) -> void:
	if _preview_id == id and _preview:
		return
	if _preview:
		_preview.queue_free()
		_preview = null
	var d: CharacterData = _datas.get(id)
	if d == null or d.model == null:
		return  # todavía cargando: aparece apenas esté (ver _spawn_ready_models)
	_preview = _make_visual(d)
	_preview.position = PREVIEW_SPOT
	_preview_id = id


# ---------------------------------------------------------------- páginas
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	_ui.add_child(StreetUI.side_shade())
	var ver := StreetUI.label(VERSION + "   ·   Enter / A = elegir   ·   Esc / B = volver", 16, StreetUI.TEXT_DIM)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(40, -40)
	_ui.add_child(ver)
	_pages["main"] = _page_main()
	_pages["setup"] = _page_setup()
	_pages["help"] = _page_help()
	var op := OptionsPanel.new()
	op.position = Vector2(90, 120)
	op.closed.connect(func(quality_changed: bool) -> void:
		if quality_changed:
			GameManager.go_to_menu("")  # recarga el menú con la calidad nueva
		else:
			_show("main"))
	_ui.add_child(op)
	_pages["options"] = op
	for p in _pages.values():
		p.visible = false


func _show(page: String) -> void:
	_page = page
	for k in _pages:
		_pages[k].visible = k == page
	match page:
		"main":
			_focus_first(_pages["main"])
		"setup":
			_show_preview(GameManager.player_character)
			_player_row.grab_focus()
		"options":
			(_pages["options"] as OptionsPanel).open()
		"help":
			_focus_first(_pages["help"])


func _focus_first(root: Control) -> void:
	for c in root.find_children("*", "Button", true, false):
		(c as Button).grab_focus()
		return


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and _page in ["setup", "help"]:
		get_viewport().set_input_as_handled()
		_show("main")


func _page_main() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	# el logo es el mismo grafiti del muro de la cancha (tools/demo/gen_demo_textures.py, sin desgaste)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo_el25.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.position = Vector2(52, 14)
	logo.size = Vector2(520, 340)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(logo)
	var sub := StreetUI.label("Fútbol de barrio  ·  lleguen a 25 sin quedar al arco", 26, StreetUI.TEXT)
	sub.position = Vector2(92, 350)
	root.add_child(sub)
	var col := StreetUI.column(16)
	col.position = Vector2(92, 420)
	root.add_child(col)
	var items := [["JUGAR", func() -> void: _show("setup")],
		["OPCIONES", func() -> void: _show("options")],
		["CÓMO SE JUEGA", func() -> void: _show("help")],
		["SALIR", func() -> void: get_tree().quit()]]
	for it in items:
		var b := StreetUI.button(it[0])
		b.pressed.connect(it[1])
		col.add_child(b)
	return root


func _page_setup() -> Control:
	var p := StreetUI.panel()
	p.position = Vector2(80, 60)
	_ui.add_child(p)
	var v := StreetUI.column(12)
	p.add_child(v)
	v.add_child(StreetUI.label("ARMA TU PARTIDO", 44, StreetUI.YELLOW))
	var names: Array = []
	for id in GameManager.CHARACTER_IDS:
		names.append(NAMES.get(id, id))
	var cur := maxi(GameManager.CHARACTER_IDS.find(GameManager.player_character), 0)
	_player_row = ChoiceRow.make("Tu jugador", names, cur)
	_player_row.changed.connect(func(i: int) -> void:
		_set_character(0, GameManager.CHARACTER_IDS[i]))
	v.add_child(_player_row)
	# multijugador local: los que se unen con su mando
	_players_box = StreetUI.column(4)
	v.add_child(_players_box)
	_kb_row = ChoiceRow.make("Teclado", ["Juega", "No juega"], 0)
	_kb_row.changed.connect(_on_keyboard_row)
	v.add_child(_kb_row)
	v.add_child(StreetUI.label("¿Más jugadores? Aprieten START / OPTIONS en su mando (hasta 6).\nCon su mando: L1 / R1 = cambiar de jugador · SELECT / SHARE = salir", 16, StreetUI.TEXT_DIM))
	_stats_box = StreetUI.column(6)
	v.add_child(_stats_box)
	_refresh_players()
	var dif := ChoiceRow.make("Dificultad de la IA", DIFF_NAMES, GameManager.difficulty_level)
	dif.changed.connect(func(i: int) -> void:
		GameManager.difficulty_level = i
		GameManager.save_settings())
	v.add_child(dif)
	var burn := ChoiceRow.make("Quemar", GameManager.BURN_NAMES, GameManager.burn_mode)
	burn.changed.connect(func(i: int) -> void:
		GameManager.burn_mode = i
		GameManager.save_settings())
	v.add_child(burn)
	var pd := ChoiceRow.make("Paredón al que pierde", ["Sí", "No"], 0 if GameManager.paredon else 1)
	pd.changed.connect(func(i: int) -> void:
		GameManager.paredon = i == 0
		GameManager.save_settings())
	v.add_child(pd)
	var cams: Array = []
	for n in CameraDirector.MODE_NAMES:
		cams.append(String(n).trim_prefix("Cámara "))
	var cam_row := ChoiceRow.make("Cámara", cams, maxi(GameManager.camera_mode, 0))
	cam_row.changed.connect(func(i: int) -> void:
		GameManager.camera_mode = i
		GameManager.save_settings())
	v.add_child(cam_row)
	var court_ids: Array = Court.COURTS.keys()
	var court_names: Array = []
	for id in court_ids:
		court_names.append(Court.COURTS[id].name)
	var court_row := ChoiceRow.make("Cancha", court_names, maxi(court_ids.find(GameManager.court_id), 0))
	court_row.changed.connect(func(i: int) -> void:
		GameManager.court_id = court_ids[i]
		GameManager.save_settings()
		_want_world())
	v.add_child(court_row)
	var go := StreetUI.button("¡A JUGAR!", 32, 560)
	go.pressed.connect(GameManager.start_match)
	v.add_child(go)
	var back := StreetUI.button("VOLVER", 24, 560)
	back.pressed.connect(func() -> void: _show("main"))
	v.add_child(back)
	return p


# ---------------------------------------------------------------- multijugador local (Fase 6)
func _input(e: InputEvent) -> void:
	if _page != "setup" or not (e is InputEventJoypadButton) or not e.pressed:
		return
	var dev: int = e.device
	var idx := _player_index(dev)
	match e.button_index:
		JOY_BUTTON_START:
			if idx < 0 and GameManager.human_players.size() < GameManager.MAX_HUMANS:
				GameManager.human_players.append({"device": dev, "character": _free_character("")})
				_refresh_players()
				get_viewport().set_input_as_handled()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if idx >= 0:
				var step := 1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
				_cycle_character(idx, step)
				get_viewport().set_input_as_handled()
		JOY_BUTTON_BACK:
			if idx >= 0 and GameManager.human_players.size() > 1:
				GameManager.human_players.remove_at(idx)
				_refresh_players()
				get_viewport().set_input_as_handled()


func _player_index(dev: int) -> int:
	for i in GameManager.human_players.size():
		if int(GameManager.human_players[i]["device"]) == dev:
			return i
	return -1


## El primer personaje que nadie tiene (empezando por "after").
func _free_character(after: String) -> String:
	var ids: Array = GameManager.CHARACTER_IDS
	var start := ids.find(after) + 1
	for k in ids.size():
		var id: String = ids[(start + k) % ids.size()]
		if not _taken(id, -1):
			return id
	return ids[0]


func _taken(id: String, except_idx: int) -> bool:
	for i in GameManager.human_players.size():
		if i != except_idx and String(GameManager.human_players[i]["character"]) == id:
			return true
	return false


func _cycle_character(idx: int, step: int) -> void:
	var ids: Array = GameManager.CHARACTER_IDS
	var cur := ids.find(String(GameManager.human_players[idx]["character"]))
	for k in range(1, ids.size()):
		var id: String = ids[wrapi(cur + step * k, 0, ids.size())]
		if not _taken(id, idx):
			_set_character(idx, id)
			return


## Cambia el personaje de un jugador. Si otro humano ya lo tenía, se lo cambian (intercambio).
func _set_character(idx: int, id: String) -> void:
	var hp: Array = GameManager.human_players
	var old := String(hp[idx]["character"])
	for i in hp.size():
		if i != idx and String(hp[i]["character"]) == id:
			hp[i]["character"] = old
	hp[idx]["character"] = id
	if idx == 0:
		GameManager.player_character = id
		GameManager.save_settings()
	_refresh_players()


func _on_keyboard_row(i: int) -> void:
	var hp: Array = GameManager.human_players
	var kb := _player_index(GameManager.KEYBOARD)
	if i == 1 and kb >= 0 and hp.size() > 1:
		hp.remove_at(kb)  # el teclado no juega: J1 pasa a ser el primer mando
	elif i == 0 and kb < 0:
		hp.insert(0, {"device": GameManager.KEYBOARD, "character": _free_character("")})
	_refresh_players()


## Redibuja: fila de J1, tarjetas de los demás (con su color), fila del teclado, vista 3D y barras.
func _refresh_players() -> void:
	var hp: Array = GameManager.human_players
	if hp.is_empty():
		hp.append({"device": GameManager.KEYBOARD, "character": GameManager.player_character})
	var first := String(hp[0]["character"])
	_player_row.title = "Tu jugador" if hp.size() == 1 else "J1 · %s" % InputManager.pad_label(int(hp[0]["device"]))
	_player_row.index = maxi(GameManager.CHARACTER_IDS.find(first), 0)
	_player_row._refresh()
	_player_row.add_theme_color_override("font_color", GameManager.slot_color(0) if hp.size() > 1 else StreetUI.TEXT)
	for c in _players_box.get_children():
		c.queue_free()
	for i in range(1, hp.size()):
		var name: String = NAMES.get(String(hp[i]["character"]), "?")
		var l := StreetUI.label("J%d · %s · %s" % [i + 1, InputManager.pad_label(int(hp[i]["device"])), name], 24,
				GameManager.slot_color(i))
		_players_box.add_child(l)
	var pads := false
	for p in hp:
		if int(p["device"]) >= 0:
			pads = true
	_kb_row.visible = pads
	_kb_row.index = 0 if _player_index(GameManager.KEYBOARD) >= 0 else 1
	_kb_row._refresh()
	GameManager.player_character = first
	if _stats_box:
		_fill_stats()
		_stats_box.visible = hp.size() == 1  # con varios no caben (y serían solo las de J1)
	if _page == "setup":
		_show_preview(first)


## Barras de tu jugador. Velocidad y tiro van de 0,85 a 1,15 en la ficha; puntería y arco, de 0 a 1.
func _fill_stats() -> void:
	for c in _stats_box.get_children():
		c.queue_free()
	var d: CharacterData = _datas.get(GameManager.player_character)
	if d == null:
		return
	_stats_box.add_child(StreetUI.stat_bar("Velocidad", inverse_lerp(0.8, 1.15, d.speed)))
	_stats_box.add_child(StreetUI.stat_bar("Tiro", inverse_lerp(0.8, 1.15, d.shot_power)))
	_stats_box.add_child(StreetUI.stat_bar("Puntería", d.accuracy))
	_stats_box.add_child(StreetUI.stat_bar("Arquero", d.keeping))


func _page_help() -> Control:
	var p := StreetUI.panel()
	p.position = Vector2(80, 60)
	_ui.add_child(p)
	var v := StreetUI.column(10)
	p.add_child(v)
	v.add_child(StreetUI.label("CÓMO SE JUEGA", 44, StreetUI.YELLOW))
	var rules := StreetUI.label(
		"Todos contra el arquero. El equipo suma puntos con cada gol hasta llegar a 25.\n" +
		"Gol 5 · desde 20, gol 1 · cabeza, volea o caño al arquero 10 · CHILENA: ganan al tiro.\n" +
		"Al arco se va: el que la tira afuera, el que la toca dos veces seguidas, o el que tira\n" +
		"y el arquero la atrapa sin bote. Desde 15 el arquero puede QUEMAR: lanzar con la mano,\n" +
		"y al que le pega antes del bote, va al arco.  Al llegar a 25, pierde el que quedó al arco.\n" +
		"PAREDÓN: el que perdió se para de espaldas contra el muro, quieto, y cada uno le tira un\n" +
		"pelotazo desde 7 m. Si perdiste, solo aguantas. Si tiras tú: apunta y mantén K.", 20)
	v.add_child(rules)
	v.add_child(StreetUI.label("CONTROLES  (teclado · mando)", 26, StreetUI.YELLOW))
	var keys := StreetUI.label(
		"Mover: WASD o flechas · stick izq.      Correr: Shift · RB/R1      Pase: J · A/✕      Tiro: K · B/○\n" +
		"Centro: L · X/□      Taco: I · Y/△      Pedir la pelota: Espacio · LB/L1\n" +
		"Arquero con la pelota: apunta con el mouse, WASD (la flecha gira) o el stick;\n" +
		"   J = saque · K mantenido = cargar y lanzar (desde 15, quemas)\n" +
		"Arquero sin la pelota: J · ✕ = ATAJAR justo antes de que llegue · I + dirección = estirada.\n" +
		"   Si no haces nada, la pelota te rebota en el cuerpo (no la agarras).\n" +
		"Cámara: C · Back (girar con mouse o Q/E · stick der.)   Pausa: Esc · Start   Reiniciar: R\n" +
		"Calidad: F3   Contador FPS: F4   Pantalla completa: F11\n" +
		"VARIOS JUGADORES: en Arma tu partido, cada uno aprieta START/OPTIONS en su mando para unirse.", 20)
	v.add_child(keys)
	var back := StreetUI.button("VOLVER", 24, 420)
	back.pressed.connect(func() -> void: _show("main"))
	v.add_child(back)
	return p
