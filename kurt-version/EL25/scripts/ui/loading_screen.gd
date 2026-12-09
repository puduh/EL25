class_name LoadingScreen
extends CanvasLayer
## Pantalla de carga (v0.16.2). La pone GameManager al cambiar de pantalla (menú -> partido, reiniciar, volver
## al menú). Hace tres cosas para que el juego no "se quede pegado":
##   1. carga el modelo de la cancha y su luz horneada EN SEGUNDO PLANO (otros hilos), así la pantalla sigue viva
##      (pelota girando, barra) mientras se lee del disco;
##   2. carga la escena nueva y cambia a ella;
##   3. sigue tapando unos cuadros más, mientras la tarjeta de video prepara los sombreadores de la cancha
##      (esos primeros cuadros son los que se trababan), y después se desvanece.
## Lo que carga en paralelo queda guardado en GameManager.keep(), así la próxima vez es inmediato.

const MAX_WARM := 6.0     ## como mucho, segundos tapando mientras se calienta la cancha
const FADE := 0.25

var _paths: Array[String] = []
var _scene_path := ""
var _phase := 0           ## 0 cargando, 1 calentando, 2 desvaneciendo
var _t := 0.0
var _calm := 0
var _frames := 0
var _bar: ProgressBar
var _msg: Label
var _ball: Control
var _root: Control


static func show_and_load(scene_path: String, title: String) -> LoadingScreen:
	var root := (Engine.get_main_loop() as SceneTree).root
	for old in root.get_children():
		if old is LoadingScreen:
			old.queue_free()   # una sola pantalla de carga a la vez
	var ls := LoadingScreen.new()
	ls._scene_path = scene_path
	root.add_child(ls)
	ls._build(title)
	ls._start()
	return ls


## Solo tapar mientras la pantalla actual termina de prepararse (al abrir el juego: el menú con su cancha).
static func cover(title: String) -> LoadingScreen:
	var ls := LoadingScreen.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ls)
	ls._build(title)
	ls._phase = 1
	return ls


func _build(title: String) -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_root.add_child(box)
	var head := StreetUI.label("EL 25", 64, StreetUI.YELLOW)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var sub := StreetUI.label(title, 28)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(460, 10)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = StreetUI.YELLOW
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.12)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	box.add_child(_bar)
	_msg = StreetUI.label("Cargando...", 22, StreetUI.TEXT_DIM)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_msg)
	# una pelota que gira (se ve que el juego sigue vivo)
	_ball = Control.new()
	_ball.custom_minimum_size = Vector2(46, 46)
	_ball.pivot_offset = Vector2(23, 23)
	_ball.draw.connect(_draw_ball)
	var holder := CenterContainer.new()
	holder.add_child(_ball)
	box.add_child(holder)


func _draw_ball() -> void:
	var c := Vector2(23, 23)
	_ball.draw_circle(c, 21.0, Color(0.95, 0.95, 0.95))
	for k in 5:
		var a := TAU * k / 5.0
		_ball.draw_circle(c + Vector2(cos(a), sin(a)) * 13.0, 5.0, Color(0.1, 0.1, 0.1))
	_ball.draw_circle(c, 6.0, Color(0.1, 0.1, 0.1))


func _start() -> void:
	# En otros hilos solo el modelo de la cancha y su luz. La escena (partido o menú) se carga aquí mismo cuando eso
	# está listo: cargarla en otro hilo mientras el menú carga los personajes podía dejar el juego trabado para siempre.
	if _scene_path == GameManager.MATCH_SCENE or _scene_path == GameManager.MENU_SCENE:
		_paths.append_array(GameManager.court_paths(GameManager.court_id))
	for p in _paths:
		GameManager.request_load(p)


func _process(delta: float) -> void:
	_t += delta
	_ball.rotation += delta * 5.0
	var dots := ".".repeat(int(_t * 3.0) % 4)
	_msg.text = ("Cargando" if _phase == 0 else "Preparando la cancha") + dots
	match _phase:
		0:
			var prog := 0.0
			var done := true
			for p in _paths:
				var arr := []
				var st := ResourceLoader.load_threaded_get_status(p, arr) if GameManager.is_loading(p) else ResourceLoader.THREAD_LOAD_LOADED
				if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					done = false
					prog += float(arr[0]) if arr.size() > 0 else 0.0
				else:
					prog += 1.0
			_bar.value = 0.85 * prog / maxf(1.0, _paths.size())
			if done:
				for p in _paths:
					GameManager.keep(p)
				var ps := load(_scene_path) as PackedScene
				get_tree().paused = false
				get_tree().change_scene_to_packed(ps)
				print("CARGA escena lista en %.2f s" % _t)
				_phase = 1
				_t = 0.0
		1:
			# esperar a que los cuadros salgan parejos (sombreadores listos) o MAX_WARM
			_frames += 1
			_calm = _calm + 1 if delta < 0.05 else 0
			_bar.value = 0.85 + 0.15 * minf(1.0, _t / 1.5)
			if (_frames > 12 and _calm >= 6) or _t > MAX_WARM:
				print("CARGA cancha lista en %.2f s (%d cuadros)" % [_t, _frames])
				_phase = 2
				_t = 0.0
		2:
			_root.modulate.a = 1.0 - _t / FADE
			if _t >= FADE:
				queue_free()
