# pantalla_carga.gd — (rama mixto) PANTALLA DE CARGA de Kurt (kurt-version scripts/ui/loading_screen.gd), para el juego de
# Pudú: cortina oscura con "EL 25", el nombre de la cancha, una barra amarilla y una pelota que gira. No es un autoload:
# GameManager la crea encima de todo (hija de la raíz del árbol) al cambiar de pantalla, y ella sola se borra al terminar.
#   1. CARGA la escena nueva (y la cancha) EN SEGUNDO PLANO: la pantalla sigue viva mientras se lee del disco.
#   2. CAMBIA a la escena nueva.
#   3. TAPA unos cuadros más, mientras la tarjeta de video prepara los sombreadores de la cancha (los primeros cuadros
#      se traban), y después SE DESVANECE.
# También sirve para tapar el menú al abrir el juego (tapar()), igual que en el juego de Kurt.
# [mixto-kurt] Antes de un PARTIDO, en vez de desvanecerse al tiro muestra la PREVIA unos segundos (con el juego en
#   pausa): la cancha en una franja amarilla, los jugadores con su color y quién parte al arco. Luego se desvanece.
# Depende de: kurt/scripts/ui/street_ui.gd (colores y letras de Kurt). No emite señales.
extends CanvasLayer

const UI := preload("res://kurt/scripts/ui/street_ui.gd")

## Como mucho, segundos tapando mientras se prepara la cancha; y cuánto dura el desvanecido.
@export var maximo_preparando: float = 6.0
@export var desvanecer: float = 0.25
## [mixto-kurt] Segundos que se ve la previa antes de un partido (0 = sin previa).
@export var segundos_previa: float = 3.0

var _escena := ""
var _rutas: Array[String] = []
var _fase := 0  # 0 cargando · 1 preparando · 2 desvaneciendo
var _t := 0.0
var _parejos := 0
var _cuadros := 0
var _barra: ProgressBar
var _texto: Label
var _pelota: Control
var _raiz: Control
var _titulo := ""
var _caja: Control


## Carga "escena" (y "extras", por ejemplo la cancha) detrás de la cortina y cambia a ella.
static func cargar(escena: String, titulo: String, extras: Array[String] = []) -> void:
	var pantalla = _nueva(titulo)
	pantalla._escena = escena
	pantalla._rutas.append(escena)
	for r in extras:
		if r != "" and ResourceLoader.exists(r):
			pantalla._rutas.append(r)
	for r in pantalla._rutas:
		ResourceLoader.load_threaded_request(r)


## Solo tapa mientras la pantalla actual termina de prepararse (al abrir el juego: el menú con su cancha).
static func tapar(titulo: String) -> void:
	var pantalla = _nueva(titulo)
	pantalla._fase = 1


static func _nueva(titulo: String):
	var raiz := (Engine.get_main_loop() as SceneTree).root
	for vieja in raiz.get_children():
		if vieja.get_script() == load("res://ui/pantalla_carga/pantalla_carga.gd"):
			vieja.queue_free()  # una sola pantalla de carga a la vez
	var pantalla = load("res://ui/pantalla_carga/pantalla_carga.gd").new()
	pantalla._armar(titulo)
	# diferido: al abrir el juego la raíz está ocupada agregando el menú y un add_child directo falla
	raiz.add_child.call_deferred(pantalla)
	return pantalla


func _armar(titulo: String) -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_raiz)
	var fondo := ColorRect.new()
	fondo.color = Color(0.071, 0.071, 0.078)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(fondo)
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER)
	caja.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caja.grow_vertical = Control.GROW_DIRECTION_BOTH
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 14)
	_raiz.add_child(caja)
	_caja = caja
	_titulo = titulo
	# [mixto-kurt] el logo (sin recuadro) en vez del texto "EL 25", y la cancha en Anton
	var logo := TextureRect.new()
	logo.texture = load("res://kurt/assets/ui/logo_el25.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(300, 190)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_child(logo)
	var sub := UI.title(titulo.to_upper(), 34)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(sub)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(460, 6)
	_barra.show_percentage = false
	_barra.max_value = 1.0
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = UI.YELLOW
	var atras := StyleBoxFlat.new()
	atras.bg_color = Color(1, 1, 1, 0.12)
	_barra.add_theme_stylebox_override("fill", lleno)
	_barra.add_theme_stylebox_override("background", atras)
	caja.add_child(_barra)
	_texto = UI.label("Cargando...", 22, UI.TEXT_DIM)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(_texto)
	_pelota = Control.new()  # una pelota que gira: se ve que el juego sigue vivo
	_pelota.custom_minimum_size = Vector2(46, 46)
	_pelota.pivot_offset = Vector2(23, 23)
	_pelota.draw.connect(_dibujar_pelota)
	var centro := CenterContainer.new()
	centro.add_child(_pelota)
	caja.add_child(centro)


func _dibujar_pelota() -> void:
	var c := Vector2(23, 23)
	_pelota.draw_circle(c, 21.0, Color(0.95, 0.95, 0.95))
	for k in 5:
		var a := TAU * k / 5.0
		_pelota.draw_circle(c + Vector2(cos(a), sin(a)) * 13.0, 5.0, Color(0.1, 0.1, 0.1))
	_pelota.draw_circle(c, 6.0, Color(0.1, 0.1, 0.1))


func _process(delta: float) -> void:
	_t += delta
	_pelota.rotation += delta * 5.0
	_texto.text = ("Cargando" if _fase == 0 else "Preparando la cancha") + ".".repeat(int(_t * 3.0) % 4)
	match _fase:
		0:
			var avance := 0.0
			var listo := true
			for r in _rutas:
				var parte := []
				if ResourceLoader.load_threaded_get_status(r, parte) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					listo = false
					avance += float(parte[0]) if parte.size() > 0 else 0.0
				else:
					avance += 1.0
			_barra.value = 0.85 * avance / maxf(1.0, _rutas.size())
			if listo:
				var escena := ResourceLoader.load_threaded_get(_escena) as PackedScene
				for r in _rutas.slice(1):
					ResourceLoader.load_threaded_get(r)  # queda en el caché: la escena la usa al tiro
				get_tree().paused = false
				get_tree().change_scene_to_packed(escena)
				_fase = 1
				_t = 0.0
		1:
			# espera a que los cuadros salgan parejos (sombreadores listos) o "maximo_preparando"
			_cuadros += 1
			_parejos = _parejos + 1 if delta < 0.05 else 0
			_barra.value = 0.85 + 0.15 * minf(1.0, _t / 1.5)
			if (_cuadros > 12 and _parejos >= 6) or _t > maximo_preparando:
				_fase = 2
				_t = 0.0
				if _es_partido() and segundos_previa > 0.0 and DisplayServer.get_name() != "headless":
					_armar_previa()
					get_tree().paused = true
					_fase = 3
		3:
			_barra.value = 1.0
			if _t >= segundos_previa:
				get_tree().paused = false
				_fase = 2
				_t = 0.0
		2:
			_raiz.modulate.a = 1.0 - _t / desvanecer
			if _t >= desvanecer:
				queue_free()


# ---------------------------------------------------------------- [mixto-kurt] previa del partido
const RETRATOS := "res://kurt/assets/ui/retratos/%s.png"


func _es_partido() -> bool:
	return _escena.ends_with("Testing3d.tscn")


## Franja amarilla con la cancha, los jugadores del partido (color, nombre, retrato) y la regla en una línea.
func _armar_previa() -> void:
	_caja.visible = false
	var fondo := _raiz.get_child(0) as ColorRect
	fondo.color.a = 0.82  # se ve la cancha (en pausa) detrás
	var franja := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.YELLOW
	sb.skew = Vector2(-0.18, 0)
	sb.content_margin_left = 70
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	franja.add_theme_stylebox_override("panel", sb)
	franja.set_anchors_preset(Control.PRESET_TOP_WIDE)
	franja.offset_left = -40
	franja.offset_right = 40
	franja.offset_top = 40
	franja.rotation = deg_to_rad(-3.0)
	var nombre := UI.title(_titulo.replace(" (Kurt)", "").to_upper(), 86, UI.INK)
	nombre.label_settings.outline_size = 0
	franja.add_child(nombre)
	_raiz.add_child(franja)
	var sub := UI.label("EL 25   ·   PARTIDO", 20, UI.YELLOW, UI.FONT_UI)
	sub.position = Vector2(70, 178)
	_raiz.add_child(sub)
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	fila.offset_left = 60
	fila.offset_right = -60
	fila.offset_top = -380
	fila.offset_bottom = -64
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 36)
	_raiz.add_child(fila)
	var jugadores := get_tree().get_nodes_in_group("jugadores")
	for i in jugadores.size():
		fila.add_child(_ficha_previa(jugadores[i], i))
	var regla := UI.label("EL PRIMERO EN LLEGAR A 25 GANA   ◆   EL QUE FALLA, VA AL ARCO", 18, UI.TEXT, UI.FONT_UI)
	regla.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	regla.grow_horizontal = Control.GROW_DIRECTION_BOTH
	regla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	regla.offset_top = -44
	_raiz.add_child(regla)


func _ficha_previa(jugador: Node, i: int) -> Control:
	var color: Color = UI.PLAYER_COLORS[i % UI.PLAYER_COLORS.size()]
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(190, 0)
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 4)
	if bool(jugador.get("al_arco")):
		var arco := UI.title("PARTE AL ARCO", 18, UI.INK)
		arco.label_settings.outline_size = 0
		var etiqueta := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = UI.TEXT
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		etiqueta.add_theme_stylebox_override("panel", sb)
		etiqueta.add_child(arco)
		etiqueta.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		etiqueta.rotation = deg_to_rad(4.0)
		col.add_child(etiqueta)
	var modelo := jugador.get_node_or_null("Cuerpo/Modelo")
	var id := String(modelo.get("personaje_puesto")) if modelo != null and modelo.get("personaje_puesto") != null else ""
	if id != "" and ResourceLoader.exists(RETRATOS % id):
		var retrato := TextureRect.new()
		retrato.texture = load(RETRATOS % id)
		retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		retrato.custom_minimum_size = Vector2(190, 230)
		col.add_child(retrato)
	var raya := ColorRect.new()
	raya.color = color
	raya.custom_minimum_size = Vector2(0, 5)
	col.add_child(raya)
	var nombre := UI.title(String(jugador.get("nombre_jugador")).to_upper(), 30)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(nombre)
	return col
