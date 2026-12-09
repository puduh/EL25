extends Node
## GameManager (autoload): cambia de pantalla (menú ↔ partido), maneja la pausa y guarda los ajustes.
## Los ajustes se guardan en el PC (user://ajustes.cfg) y vuelven al abrir el juego. En Windows queda en
## %APPDATA%\Godot\app_userdata\EL 25\ajustes.cfg. Lo que se pasa por línea de comandos manda sobre lo guardado.
## Además tiene herramientas de prueba que se activan por línea de comandos
## (después de "--" al ejecutar Godot):
##   --autoplay        todos los participantes son IA (partida de prueba sola)
##   --fast=4          acelera el tiempo x4 (pruebas)
##   --shot=ruta.png   saca una captura a los --shot-at segundos y cierra
##   --quit-after=60   cierra el juego después de N segundos
##   --camera=lateral  arranca con la cámara lateral pura (por defecto 3/4)
##   --calidad=alta|media|baja  calidad gráfica (también con F3)
##   --fps             muestra el contador de rendimiento desde el inicio (también con F4)
##   --partido         entra directo al partido (sin menú)
##   --pantalla-carga  usa la pantalla de carga también en las partidas de prueba
##   --sonido-log      escribe en la consola cada sonido que suena (pruebas)
##   --menu_jugar_en=1 desde el menú, aprieta "¡A JUGAR!" solo a los N segundos (prueba de la carga)
##   --pausa-en=5      pone pausa a los 5 s (para revisar el menú de pausa con --shot)
##   --final-en=5      termina el partido a los 5 s (para revisar la pantalla final con --shot)
##   --auto-en=3       cancha "calle": el primer auto viene a los 3 s (pruebas del tráfico)
##   --jugador=pato    con quién juegas (si no, el guardado en Ajustes)
##   F11               pantalla completa / ventana

## Aviso corto para mostrar en pantalla (lo escucha el HUD).
signal notice(text: String)
## La pausa empezó o terminó (lo escucha el menú de pausa).
signal pause_changed(paused: bool)

const MENU_SCENE := "res://scenes/menus/main_menu.tscn"
const MATCH_SCENE := "res://scenes/main/match.tscn"
const SETTINGS_PATH := "user://ajustes.cfg"
## Los 6 del barrio, en el orden en que aparecen al elegir.
const CHARACTER_IDS := ["nico", "tomi", "benja", "coke", "fena", "pato"]
const BURN_NAMES := ["Desde 15", "Desde 20", "Sin quemar"]
## Multijugador local (Fase 6). Dispositivo -1 = teclado (+ mouse); 0, 1, 2... = número de mando.
const KEYBOARD := -1
const MAX_HUMANS := 6
## Color de cada jugador humano (anillo en el piso, etiqueta J1..J6, tarjeta en la sala).
const SLOT_COLORS := [Color(1.0, 0.85, 0.1), Color(0.25, 0.8, 1.0), Color(1.0, 0.4, 0.75),
		Color(0.45, 0.95, 0.35), Color(1.0, 0.55, 0.15), Color(0.8, 0.7, 1.0)]

var options := {}
## 0 = Fácil, 1 = Normal, 2 = Difícil. Se mantiene al reiniciar la partida.
var difficulty_level := 1
## Calidad gráfica: 0 = Baja, 1 = Media, 2 = Alta (ver scripts/visual/street_look.gd). F3 la cambia.
var graphics_quality := 2
## Cámara elegida (ver CameraDirector.Mode). Tecla C. Se mantiene al reiniciar la partida. -1 = aún no elegida.
var camera_mode := -1
## Ajustes elegidos en los menús (también se guardan).
var player_character := "nico"   ## con quién juegas (id de resources/characters)
var burn_mode := 0                ## 0 = quemar desde 15, 1 = desde 20, 2 = sin quemar
var paredon := true               ## castigo al perdedor (Fase 4)
var court_id := "barrio"          ## cancha elegida (ver Court.COURTS)
var fullscreen := false
var mouse_sens := 1.0             ## multiplica la sensibilidad del mouse de la cámara (0,5 a 2)
var show_fps := false
var sound_volume := 0.8           ## volumen general, 0 a 1 (Opciones -> Volumen)
## Quiénes juegan: [{"device": -1 o nº de mando, "character": "nico"}...]. J1 es el primero.
## Con un solo jugador de teclado, también le sirve el primer mando (como siempre).
var human_players: Array = []
## Página a abrir al volver al menú (p. ej. "options" después de cambiar la calidad).
var menu_page := ""
const QUALITY_NAMES := ["Baja", "Media", "Alta"]
var _elapsed := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	for arg in OS.get_cmdline_user_args():
		var kv := arg.trim_prefix("--").split("=", true, 1)
		options[kv[0]] = kv[1] if kv.size() > 1 else "true"
	if options.has("fast"):
		Engine.time_scale = float(options["fast"])
	if options.has("difficulty"):
		difficulty_level = clampi(int(options["difficulty"]), 0, 2)
	if options.has("calidad"):
		var qi := ["baja", "media", "alta"].find(String(options["calidad"]).to_lower())
		graphics_quality = qi if qi >= 0 else 2
	if options.has("jugador"):
		player_character = String(options["jugador"])
	if options.has("cancha"):
		court_id = String(options["cancha"])
	human_players = [{"device": KEYBOARD, "character": player_character}]
	if options.has("humanos"):
		# para probar sin mandos de verdad: --humanos=3 → teclado + mandos 0 y 1, con personajes seguidos
		human_players = []
		var n := clampi(int(options["humanos"]), 1, MAX_HUMANS)
		for i in n:
			human_players.append({"device": KEYBOARD if i == 0 else i - 1,
				"character": CHARACTER_IDS[(CHARACTER_IDS.find(player_character) + i) % CHARACTER_IDS.size()]})
	apply_fullscreen.call_deferred()
	var sb := SoundBoard.new()   # el sonido del juego (scripts/audio/sound_board.gd)
	sb.name = "Sonido"
	add_child(sb)
	# al abrir el juego, una pantalla de carga tapa el menú mientras su cancha se prepara (antes se veía trabado)
	var direct := is_test_run() or DisplayServer.get_name() == "headless" or options.has("menu_capturas")
	if not direct:
		(func() -> void: LoadingScreen.cover(Court.info(court_id).name)).call_deferred()


# ---------------------------------------------------------------- ajustes guardados
func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	graphics_quality = clampi(int(cf.get_value("graficos", "calidad", graphics_quality)), 0, 2)
	fullscreen = bool(cf.get_value("graficos", "pantalla_completa", fullscreen))
	show_fps = bool(cf.get_value("graficos", "mostrar_fps", show_fps))
	sound_volume = clampf(float(cf.get_value("sonido", "volumen", sound_volume)), 0.0, 1.0)
	camera_mode = int(cf.get_value("camara", "modo", camera_mode))
	mouse_sens = clampf(float(cf.get_value("camara", "sensibilidad_mouse", mouse_sens)), 0.25, 3.0)
	difficulty_level = clampi(int(cf.get_value("partido", "dificultad", difficulty_level)), 0, 2)
	burn_mode = clampi(int(cf.get_value("partido", "quemar", burn_mode)), 0, 2)
	paredon = bool(cf.get_value("partido", "paredon", paredon))
	court_id = String(cf.get_value("partido", "cancha", court_id))
	var pc := String(cf.get_value("partido", "jugador", player_character))
	if pc in CHARACTER_IDS:
		player_character = pc


func save_settings() -> void:
	if is_test_run():
		return  # las pruebas automáticas no tocan los ajustes de nadie
	var cf := ConfigFile.new()
	cf.set_value("graficos", "calidad", graphics_quality)
	cf.set_value("graficos", "pantalla_completa", fullscreen)
	cf.set_value("graficos", "mostrar_fps", show_fps)
	cf.set_value("sonido", "volumen", sound_volume)
	cf.set_value("camara", "modo", camera_mode)
	cf.set_value("camara", "sensibilidad_mouse", mouse_sens)
	cf.set_value("partido", "dificultad", difficulty_level)
	cf.set_value("partido", "quemar", burn_mode)
	cf.set_value("partido", "paredon", paredon)
	cf.set_value("partido", "cancha", court_id)
	cf.set_value("partido", "jugador", player_character)
	cf.save(SETTINGS_PATH)


func apply_fullscreen() -> void:
	if Engine.is_embedded_in_editor() or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen
			else DisplayServer.WINDOW_MODE_WINDOWED)


## Partidas de prueba (autoplay, capturas, mediciones): entran directo al partido y no guardan nada.
func is_test_run() -> bool:
	for k in ["autoplay", "bench", "shot", "quit-after", "partido", "pausa-en", "final-en", "humanos"]:
		if options.has(k):
			return true
	return false


# ---------------------------------------------------------------- pantallas
func in_match() -> bool:
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path == MATCH_SCENE


func go_to_menu(page := "") -> void:
	menu_page = page
	_unpause()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_go(MENU_SCENE, "Volviendo al barrio")


## Cambia de pantalla con la pantalla de carga (carga en segundo plano, sin congelar el juego). Las partidas de
## prueba (--autoplay, --shot...) cambian directo, como antes, salvo con --pantalla-carga.
func _go(path: String, title: String) -> void:
	var direct := is_test_run() or DisplayServer.get_name() == "headless"
	if direct and not options.has("pantalla-carga"):
		get_tree().change_scene_to_file(path)
		return
	LoadingScreen.show_and_load(path, title)


# ---------------------------------------------------------------- carga en segundo plano (v0.16.2)
## Lo cargado se guarda aquí (escenas, modelos de canchas, luz horneada): la segunda vez es inmediato.
var _kept := {}
var _loading := {}


## Archivos pesados de una cancha: su modelo y (si existe) su luz horneada.
func court_paths(id: String) -> Array[String]:
	var c := Court.info(id)
	var out: Array[String] = [String(c.visual)]
	var gi := String(c.get("gi", ""))
	if gi != "" and ResourceLoader.exists(String(c.dir) + gi):
		out.append(String(c.dir) + gi)
	return out


## Pide cargar un archivo en otro hilo (no hace nada si ya está cargado o pedido).
func request_load(path: String) -> void:
	if _kept.has(path) or _loading.has(path) or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		_loading[path] = true


func is_loading(path: String) -> bool:
	return _loading.has(path)


## ¿Ya está listo para usar sin esperar?
func is_ready(path: String) -> bool:
	_poll(path)
	return _kept.has(path) or not ResourceLoader.exists(path)


## Guarda lo cargado (espera si todavía falta).
func keep(path: String) -> void:
	if _loading.has(path):
		_kept[path] = ResourceLoader.load_threaded_get(path)
		_loading.erase(path)


func kept(path: String) -> Resource:
	return _kept.get(path)


func _poll(path: String) -> void:
	if _loading.has(path) and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		keep(path)


func human_count() -> int:
	return human_players.size()


func slot_color(slot: int) -> Color:
	return SLOT_COLORS[clampi(slot, 0, SLOT_COLORS.size() - 1)]


## Etiqueta corta de un jugador humano: "TÚ" si juega uno solo; "J1", "J2"... si son varios.
func human_label(slot: int) -> String:
	return "TÚ" if human_count() <= 1 else "J%d" % (slot + 1)


func start_match() -> void:
	if not human_players.is_empty():
		player_character = String(human_players[0]["character"])
	save_settings()
	_unpause()
	_go(MATCH_SCENE, Court.info(court_id).name)


func restart_match() -> void:
	_unpause()
	get_tree().reload_current_scene()


func set_paused(on: bool) -> void:
	if not in_match():
		return
	get_tree().paused = on
	pause_changed.emit(on)


func _unpause() -> void:
	get_tree().paused = false
	Engine.time_scale = float(options.get("fast", "1"))
	pause_changed.emit(false)


## Arma la partida con lo elegido en el menú: tu jugador es humano y los demás IA; quemar desde 15/20/no.
## No cambia la configuración guardada en el proyecto: trabaja sobre una copia.
func apply_choices(base: MatchConfig) -> MatchConfig:
	if base == null:
		return base
	var c := base.duplicate() as MatchConfig
	c.rules = base.rules.duplicate() as RuleSet if base.rules else null
	var slots: Array[ParticipantSlot] = []
	for s in base.participants:
		slots.append(s.duplicate() as ParticipantSlot if s else null)
	# personaje → número de jugador humano (J1 = 0, J2 = 1...)
	var want := {}
	for i in human_players.size():
		want[String(human_players[i]["character"])] = i
	var found := false
	for s in slots:
		if s and s.character and want.has(s.character.resource_path.get_file().get_basename()):
			found = true
	if found:
		for s in slots:
			if s == null or s.character == null:
				continue
			var id := s.character.resource_path.get_file().get_basename()
			s.control = ParticipantSlot.ControlType.HUMAN if want.has(id) else ParticipantSlot.ControlType.AI
			if want.has(id):
				s.input_slot = want[id]
	c.participants = slots
	InputManager.configure_players(human_players)
	if c.rules:
		c.rules.burn_enabled = burn_mode != 2
		c.rules.burn_from_score = 20 if burn_mode == 1 else 15
		c.rules.penitence_enabled = paredon
	return c


func is_autoplay() -> bool:
	return options.has("autoplay")


func _process(delta: float) -> void:
	_elapsed += delta
	for p in _loading.keys():
		_poll(p)
	if options.has("shot") and _elapsed >= float(options.get("shot-at", "4")):
		var img := get_viewport().get_texture().get_image()
		img.save_png(options["shot"])
		print("CAPTURA_GUARDADA ", options["shot"])
		options.erase("shot")
		if not options.has("quit-after"):
			get_tree().quit()
	if options.has("quit-after") and _elapsed >= float(options["quit-after"]):
		get_tree().quit()
	if options.has("pausa-en") and in_match() and _elapsed >= float(options["pausa-en"]):
		options.erase("pausa-en")
		set_paused(true)
	if options.has("final-en") and in_match() and _elapsed >= float(options["final-en"]):
		options.erase("final-en")
		var mm := get_tree().current_scene.get_node_or_null("MatchManager")
		if mm and mm.has_method("_finish"):
			mm.call("_finish", mm.keeper(), "prueba")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if in_match():
			set_paused(not get_tree().paused)
	elif event.is_action_pressed("difficulty_cycle"):
		if not in_match():
			return
		difficulty_level = (difficulty_level + 1) % 3
		save_settings()
		restart_match()
	elif event.is_action_pressed("quality_cycle"):
		graphics_quality = (graphics_quality + 2) % 3  # Alta -> Media -> Baja -> Alta
		save_settings()
		if in_match():
			restart_match()
		else:
			go_to_menu(menu_page)
	elif event.is_action_pressed("fullscreen_toggle"):
		toggle_fullscreen()
	elif event.is_action_pressed("restart_match"):
		if in_match():
			restart_match()


func toggle_fullscreen() -> void:
	if Engine.is_embedded_in_editor():
		# dentro de la pestaña "Juego" del editor la ventana no puede ponerse en pantalla completa
		notice.emit("Pantalla completa: ejecuta el juego en su propia ventana (ver docs/COMO_PROBAR.md)")
		return
	fullscreen = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
	apply_fullscreen()
	save_settings()
