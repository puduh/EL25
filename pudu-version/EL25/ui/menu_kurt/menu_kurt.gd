# menu_kurt.gd — (rama mixto) PANTALLA INICIAL como la de Kurt (kurt-version scripts/ui/main_menu.gd):
#   · AL ABRIR EL JUEGO: la pantalla de carga de Kurt (ui/pantalla_carga/) tapa la cancha mientras se prepara y se desvanece.
#   · FONDO EN VIVO: un partido de verdad (Testing3d.tscn, los 4 con IA) en una cancha de Kurt, sin marcador ni menús,
#     y la cámara del menú dando vueltas despacio, alta.
#   · JUGAR: la cámara VIAJA hasta tu jugador (parado al lado de la cancha) y aparece "ARMA TU PARTIDO".
#   · CANCHA (en ese panel): al cambiarla, el fondo cambia EN VIVO a esa cancha (el partido sigue en la nueva).
#   · Los botones llevan al flujo de Pudú: Partida rápida → elegir_jugadores · Partida custom → GameManager.empezar_custom ·
#     Opciones, Cómo jugar y Créditos se abren ENCIMA (las pantallas de Pudú; avisan con su señal "cerrado") · Salir.
# LARGO (~390 líneas): menú + fondo en vivo juntos para el prototipo. En la versión base: el fondo en su propia escena
#   y las piezas del menú (ficha, tarjeta de cancha, barra de ayuda) en escenas de ui/ reutilizables.
# [mixto-kurt] Estilo "Barrio Pro" (diseño en Claude: EL 25 — Dirección de arte de menús): logo sin recuadro, placa
#   amarilla en la opción elegida, ficha del jugador, tarjeta de la cancha (LB/RB o Q/E la cambian) y barra de botones.
# Se maneja con mouse, teclado (flechas + Enter, Esc = volver) o mando (cruz o stick + A, B = volver).
# Depende de: GameManager (autoload: CANCHAS, cancha, empezar_custom, PANTALLA_CARGA), Testing3d.tscn, kurt/ (StreetUI,
#   ChoiceRow, StreetLook, personajes, logo). No emite señales.
extends Node3D

const ELEGIR_JUGADORES := "res://ui/elegir_jugadores/elegir_jugadores.tscn"
const OPCIONES := preload("res://ui/opciones/opciones.tscn")
const COMO_JUGAR := preload("res://ui/como_jugar/como_jugar.tscn")
const CREDITOS := preload("res://ui/creditos/creditos.tscn")
const PARTIDO := "res://Testing3d.tscn"
const COURT := preload("res://kurt/scripts/gameplay/court.gd")
const STREET_LOOK := preload("res://kurt/scripts/visual/street_look.gd")
const UI := preload("res://kurt/scripts/ui/street_ui.gd")
const FILA := preload("res://kurt/scripts/ui/choice_row.gd")
const PERSONAJES := "res://kurt/assets/characters/players/%s.glb"
## Lo del partido que en el menú sobra (marcador, panel de ayudas, pausa, pantalla final).
const SOBRA := ["Marcador", "PanelDebug", "Pausa", "PantallaFinal"]
const VERSION := "EL 25 · mixto-kurt (menús Barrio Pro)"
const AL_AZAR := "Al azar"
## Ancho (px) del panel "ARMA TU PARTIDO": angosto, como el de Kurt, para que tu jugador se vea entero a la derecha.
const ANCHO_PANEL := 380.0
const MODELO_KURT := preload("res://escenas/pruebas/jugador/modelo/modelo_kurt.gd")

@export_group("Fondo")
## Cancha del fondo al abrir (un nombre de GameManager.CANCHAS). Si ya elegiste una, se usa esa.
@export var cancha_inicial: String = "Valparaíso"
## "Tu jugador": personaje de Kurt que espera al lado de la cancha, y dónde (m, coordenadas de la partida).
@export var tu_jugador: String = "nico"
@export var lugar_jugador: Vector3 = Vector3(1.6, 0.25, 5.5)
## Desde dónde lo mira la cámara al apretar JUGAR y hacia dónde apunta (los dos relativos a él): lo deja a la derecha,
## entero, con la cancha y el arco detrás (así se ve en vivo la cancha que eliges).
@export var camara_cerca: Vector3 = Vector3(-1.4, 1.35, 4.6)
@export var mira_cerca: Vector3 = Vector3(-2.0, 1.0, 0.0)
## Centro de la vuelta de la cámara (donde juegan) y su tamaño (radio a lo ancho, a lo largo y alto).
@export var centro_vuelta: Vector3 = Vector3(0.0, 0.8, -2.0)
@export var vuelta: Vector3 = Vector3(12.0, 6.0, 11.0)
## Rapidez de la vuelta de la cámara (radianes por segundo) y de su viaje hasta tu jugador.
@export var vuelta_camara: float = 0.05
@export var viaje_camara: float = 1.4
## Con "Cancha: Al azar", cada cuántos segundos el fondo pasa a la siguiente cancha.
@export var rotar_cada: float = 4.0
## [mixto] Sonidos del partido de fondo: solo la pelota (bote, cuerpo, pies, reja), con estos decibeles menos
## (negativo = más bajo). Sin faltas, gol, gritos ni ambiente.
@export var volumen_sonidos_fondo: float = -8.0

## true después de la primera vez que se abre el menú (la cortina de carga solo tapa al abrir el juego).
static var _ya_abierto := false

var _camara: Camera3D
var _partido: Node3D
var _jugador: Node3D
var _paginas := {}
var _pagina := ""
var _angulo := 0.6
var _viaje := 0.0  # 0 = dando vueltas · 1 = mirando a tu jugador
var _nombre_cancha := ""
var _al_azar := false  # "Al azar" elegido en el panel: el fondo va rotando
var _rotar_en := 0.0
var _tarjeta: Control
var _nombre_tarjeta: Label
var _etiqueta_tarjeta: Label
var _fila_cancha: ChoiceRow


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var elegida: String = GameManager.cancha
	GameManager.limpiar_partida()
	GameManager.cancha = elegida  # la cancha elegida en el menú se mantiene al volver
	_nombre_cancha = elegida if GameManager.CANCHAS.has(elegida) else cancha_inicial
	_armar_fondo()
	_armar_menu()
	_mostrar("inicio")
	if not _ya_abierto and DisplayServer.get_name() != "headless":
		var cancha := _partido.get_node("Cancha")
		var id = cancha.get("court_id")
		GameManager.PANTALLA_CARGA.tapar(COURT.info(id).name if id != null else _nombre_cancha)
	_ya_abierto = true


# ---------------------------------------------------------------- fondo en vivo
func _armar_fondo() -> void:
	_partido = (load(PARTIDO) as PackedScene).instantiate()
	for n in SOBRA:
		var sobra := _partido.get_node_or_null(n)
		if sobra != null:
			_partido.remove_child(sobra)
			sobra.free()
	_poner_cancha(_partido, _nombre_cancha)
	var sonidos := _partido.get_node_or_null("Sonidos")
	if sonidos != null:  # [mixto] en el fondo solo suena la pelota, más bajo (antes de entrar al árbol: así no parte el ambiente)
		sonidos.set("solo_pelota", true)
		sonidos.set("volumen_extra", volumen_sonidos_fondo)
	_partido.get_node("Arbitro").set("congelar_en_falta", false)  # una falta del fondo no puede congelar el menú
	_partido.set("flecha_de_la_pelota", false)  # antes de entrar: la flecha es del juego, no del fondo
	add_child(_partido)
	_partido.set("mostrar_ayudas", false)
	_partido.set_process_unhandled_input(false)  # sus teclas (F2 cámaras, Retroceso ayudas) no corren en el menú
	for ia in _partido.find_children("IA", "", true, false):
		ia.activar.call_deferred(true)  # los 4 juegan solos
	_jugador = (load(PERSONAJES % tu_jugador) as PackedScene).instantiate()
	add_child(_jugador)
	_jugador.position = lugar_jugador
	STREET_LOOK.dress_character(_jugador)
	var ap := _jugador.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.play(MODELO_KURT.respiracion(ap))  # respira tranquilo (el idle de Kurt se estiraba)
	_camara = Camera3D.new()
	_camara.fov = 50.0
	add_child(_camara)
	_camara.make_current.call_deferred()


## Cambia el nodo "Cancha" del partido por la escena de esa cancha (mismo nombre y lugar en el árbol).
func _poner_cancha(partido: Node, nombre: String) -> void:
	var ruta: String = GameManager.CANCHAS.get(nombre, "")
	var vieja := partido.get_node_or_null("Cancha")
	if ruta == "" or vieja == null or vieja.scene_file_path == ruta:
		return
	var lugar := vieja.get_index()
	partido.remove_child(vieja)
	vieja.queue_free()
	var nueva: Node = (load(ruta) as PackedScene).instantiate()
	nueva.name = "Cancha"
	partido.add_child(nueva)
	partido.move_child(nueva, lugar)


## Cambio de cancha EN VIVO (fila "Cancha" del panel): el partido sigue, con la pelota de nuevo al arquero.
func _cambiar_cancha(nombre: String) -> void:
	GameManager.cancha = "" if nombre == AL_AZAR else nombre
	_al_azar = nombre == AL_AZAR
	_rotar_en = rotar_cada
	if not _al_azar:
		_mostrar_cancha(nombre)
	_actualizar_tarjeta()


## "Al azar": el fondo va pasando por las canchas, una cada "rotar_cada" segundos (solo con el panel abierto).
func _rotar_al_azar(delta: float) -> void:
	if not _al_azar or _pagina != "jugar":
		return
	_rotar_en -= delta
	if _rotar_en > 0.0:
		return
	_rotar_en = rotar_cada
	var nombres: Array = GameManager.canchas_disponibles()
	_mostrar_cancha(nombres[(nombres.find(_nombre_cancha) + 1) % nombres.size()])


## Pone esa cancha de fondo (el partido sigue en ella).
func _mostrar_cancha(nombre: String) -> void:
	if nombre == _nombre_cancha:
		return
	_nombre_cancha = nombre
	_actualizar_tarjeta()
	_poner_cancha(_partido, nombre)
	var pelota := get_tree().get_first_node_in_group("pelota")
	if pelota != null:
		pelota.reiniciar()
	_camara.make_current()


func _process(delta: float) -> void:
	_rotar_al_azar(delta)
	_angulo += delta * vuelta_camara
	_viaje = move_toward(_viaje, 1.0 if _pagina == "jugar" else 0.0, delta * viaje_camara)
	var k := smoothstep(0.0, 1.0, _viaje)
	var lejos := Transform3D.IDENTITY.translated(centro_vuelta + Vector3(cos(_angulo) * vuelta.x, vuelta.y, sin(_angulo) * vuelta.z)) \
			.looking_at(centro_vuelta, Vector3.UP)
	var cerca := Transform3D.IDENTITY.translated(lugar_jugador + camara_cerca) \
			.looking_at(lugar_jugador + mira_cerca, Vector3.UP)
	_camara.global_transform = lejos.interpolate_with(cerca, k)
	if _jugador:
		_jugador.rotation.y = sin(Time.get_ticks_msec() * 0.0004) * 0.15  # mira a la cámara, se mueve apenas


# ---------------------------------------------------------------- páginas (estilo "Barrio Pro", ver StreetUI)
func _armar_menu() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(ui)
	ui.add_child(UI.side_shade(0.92))
	ui.add_child(_sombra_abajo())
	_paginas["inicio"] = _pagina_inicio(ui)
	_paginas["jugar"] = _pagina_jugar(ui)
	ui.add_child(_ficha_jugador())
	_tarjeta = _tarjeta_cancha()
	ui.add_child(_tarjeta)
	ui.add_child(_barra_ayuda())


func _pagina_inicio(ui: Control) -> Control:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(raiz)
	var logo := TextureRect.new()
	logo.texture = load("res://kurt/assets/ui/logo_el25.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.position = Vector2(56, 30)
	logo.size = Vector2(330, 208)
	logo.pivot_offset = logo.size / 2
	logo.rotation = deg_to_rad(-3.0)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(logo)
	var sub := UI.label("FÚTBOL DE BARRIO   ◆   LLEGA A 25 SIN QUEDAR AL ARCO", 15, UI.TEXT_DIM, UI.FONT_UI)
	sub.position = Vector2(62, 254)
	raiz.add_child(sub)
	var columna := UI.column(2)
	columna.position = Vector2(56, 290)
	raiz.add_child(columna)
	var jugar := _boton(columna, "JUGAR", func(): _mostrar("jugar"), false, 38, 430.0)
	jugar.custom_minimum_size.y = 60
	_boton(columna, "OPCIONES", func(b): _abrir(OPCIONES, b), true, 25, 430.0)
	_boton(columna, "CÓMO JUGAR", func(b): _abrir(COMO_JUGAR, b), true, 25, 430.0)
	_boton(columna, "CRÉDITOS", func(b): _abrir(CREDITOS, b), true, 25, 430.0)
	_boton(columna, "SALIR", func(): get_tree().quit(), false, 25, 430.0)
	return raiz


func _pagina_jugar(ui: Control) -> Control:
	var panel := UI.panel()
	panel.position = Vector2(48, 24)
	ui.add_child(panel)
	var columna := UI.column(4)
	panel.add_child(columna)
	columna.add_child(UI.title("ARMA TU PARTIDO", 32, UI.YELLOW))
	var nombres: Array = GameManager.canchas_disponibles()
	nombres.append(AL_AZAR)
	var actual := nombres.find(GameManager.cancha) if GameManager.cancha != "" else nombres.size() - 1
	_fila_cancha = FILA.make("Cancha", nombres, maxi(actual, 0), ANCHO_PANEL)
	_fila_cancha.add_theme_font_size_override("font_size", 20)
	_fila_cancha.changed.connect(func(i: int): _cambiar_cancha(nombres[i]))
	_al_azar = GameManager.cancha == ""
	_rotar_en = rotar_cada
	columna.add_child(_fila_cancha)
	# [Pudú++] Modo de juego: "Clásico" (el de siempre) o "Pudú++" (escenas/pruebas/modos/modo_pudu_mas_mas.gd).
	var fila_modo := FILA.make("Modo", GameManager.MODOS, maxi(GameManager.MODOS.find(GameManager.modo), 0), ANCHO_PANEL)
	fila_modo.add_theme_font_size_override("font_size", 20)
	fila_modo.changed.connect(func(i: int): GameManager.modo = GameManager.MODOS[i])
	columna.add_child(fila_modo)
	var pelotas: Array = GameManager.TIPOS_PELOTA.TIPOS.keys()  # cada una con su física y su piel
	var fila_pelota := FILA.make("Pelota", pelotas, maxi(pelotas.find(GameManager.pelota), 0), ANCHO_PANEL)
	fila_pelota.add_theme_font_size_override("font_size", 20)
	fila_pelota.changed.connect(func(i: int): GameManager.pelota = pelotas[i])
	columna.add_child(fila_pelota)
	var ayuda := UI.label("Juego rápido: se unen los que juegan y a la cancha.\nElige tu jugador: armas tu personaje y las dominadas deciden quién parte al arco.\nOnline: con tus amigos por Steam, cada uno en su PC.\nSolo dominadas: gana el que hace más.", 14, UI.TEXT_DIM)
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.custom_minimum_size.x = ANCHO_PANEL
	columna.add_child(ayuda)
	_boton(columna, "JUEGO RÁPIDO", func(): get_tree().change_scene_to_file(ELEGIR_JUGADORES), false, 24, ANCHO_PANEL)
	_boton(columna, "ELIGE TU JUGADOR", _empezar_custom, false, 24, ANCHO_PANEL)
	# [online] La sala de Steam (ui/online/): juega con tus amigos, cada uno en su PC, con esta cancha y este modo.
	_boton(columna, "ONLINE", func(): GameManager.cambiar_con_carga(GameManager.red.ESCENA_SALA, "Online"), false, 24, ANCHO_PANEL)
	_boton(columna, "SOLO DOMINADAS", _empezar_dominadas, false, 24, ANCHO_PANEL)
	_boton(columna, "VOLVER", func(): _mostrar("inicio"), false, 20, ANCHO_PANEL)
	return panel


## Arriba a la derecha: quién juega (tu jugador del fondo).
func _ficha_jugador() -> Control:
	var ficha := PanelContainer.new()
	ficha.add_theme_stylebox_override("panel", _caja(Color(UI.DARK, 0.8), 10, 8))
	ficha.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ficha.position = Vector2(-210, 30)
	ficha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fila := UI.column(0)
	fila.add_child(UI.label("JUGADOR 1", 13, UI.YELLOW, UI.FONT_UI))
	fila.add_child(UI.title(tu_jugador.to_upper(), 24))
	ficha.add_child(fila)
	return ficha


## Abajo a la derecha: la cancha del fondo; LB / RB (o Q / E) la cambian desde el inicio.
func _tarjeta_cancha() -> Control:
	var tarjeta := PanelContainer.new()
	var sb := _caja(Color(UI.DARK, 0.86), 18, 12)
	sb.border_width_top = 3
	sb.border_color = UI.ORANGE
	tarjeta.add_theme_stylebox_override("panel", sb)
	tarjeta.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tarjeta.position = Vector2(-300, -138)
	tarjeta.custom_minimum_size = Vector2(256, 0)
	tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := UI.column(0)
	_etiqueta_tarjeta = UI.label("CANCHA", 13, UI.ORANGE, UI.FONT_UI)
	col.add_child(_etiqueta_tarjeta)
	_nombre_tarjeta = UI.title("", 26)
	col.add_child(_nombre_tarjeta)
	var cambiar := HBoxContainer.new()
	cambiar.add_theme_constant_override("separation", 14)
	cambiar.add_child(UI.hint("LB", "", 13))
	cambiar.add_child(UI.hint("RB", "Cambiar", 13))
	col.add_child(cambiar)
	tarjeta.add_child(col)
	_actualizar_tarjeta()
	return tarjeta


func _actualizar_tarjeta() -> void:
	if _nombre_tarjeta == null:
		return
	_etiqueta_tarjeta.text = "CANCHA · AL AZAR" if _al_azar else "CANCHA"
	_nombre_tarjeta.text = _nombre_cancha.replace(" (Kurt)", "").to_upper()


## Barra de abajo: botones del mando y la versión.
func _barra_ayuda() -> Control:
	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 26)
	barra.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	barra.offset_left = 58
	barra.offset_right = -40
	barra.offset_top = -46
	barra.offset_bottom = -20
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(UI.hint("A", "Elegir"))
	barra.add_child(UI.hint("B", "Volver"))
	barra.add_child(UI.hint("LB/RB", "Cancha"))
	var relleno := Control.new()
	relleno.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_child(relleno)
	var version := UI.label(VERSION, 13, Color(UI.TEXT, 0.45))
	version.label_settings.outline_size = 0
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	barra.add_child(version)
	return barra


func _sombra_abajo() -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0.03, 0.03, 0.035, 0.85)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tr.offset_top = -130
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


func _caja(color: Color, lados: float, arriba: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.content_margin_left = lados
	sb.content_margin_right = lados
	sb.content_margin_top = arriba
	sb.content_margin_bottom = arriba
	return sb


## LB / RB (o Q / E): cambia la cancha del fondo desde el inicio, igual que la fila "Cancha" de ARMA TU PARTIDO.
func _paso_cancha(d: int) -> void:
	var nombres: Array = GameManager.canchas_disponibles()
	nombres.append(AL_AZAR)
	var i := nombres.find(AL_AZAR if _al_azar else _nombre_cancha)
	var siguiente: String = nombres[wrapi(i + d, 0, nombres.size())]
	_cambiar_cancha(siguiente)
	if _fila_cancha != null:
		_fila_cancha.index = nombres.find(siguiente)
		_fila_cancha._refresh()


## La custom de Pudú limpia la partida al empezar: se le devuelve la cancha elegida aquí.
func _empezar_custom() -> void:
	var elegida: String = GameManager.cancha
	GameManager.empezar_custom()
	GameManager.cancha = elegida


## Juego de barrio: solo dominadas (se unen, eligen personaje y gana el que hace más; no hay partida).
func _empezar_dominadas() -> void:
	_empezar_custom()
	GameManager.solo_dominadas = true


## Botón del menú (StreetUI). Si "con_boton", la función recibe el botón (para devolverle el foco al cerrar lo que abrió).
func _boton(padre: Control, texto: String, al_apretar: Callable, con_boton := false, tamano := 30, ancho := 420.0) -> Button:
	var b := UI.button(texto, tamano, ancho)
	b.pressed.connect(al_apretar.bind(b) if con_boton else al_apretar)
	padre.add_child(b)
	return b


func _mostrar(pagina: String) -> void:
	_pagina = pagina
	for k in _paginas:
		_paginas[k].visible = k == pagina
	if _tarjeta != null:
		_tarjeta.visible = pagina == "inicio"  # en ARMA TU PARTIDO la cancha está en su fila
	for b in _paginas[pagina].find_children("*", "Button", true, false):
		(b as Button).grab_focus()
		return


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel") and _pagina == "jugar":
		get_viewport().set_input_as_handled()
		_mostrar("inicio")
		return
	var paso := 0
	if evento is InputEventJoypadButton and evento.pressed:
		paso = -1 if evento.button_index == JOY_BUTTON_LEFT_SHOULDER else (1 if evento.button_index == JOY_BUTTON_RIGHT_SHOULDER else 0)
	elif evento is InputEventKey and evento.pressed and not evento.echo:
		paso = -1 if evento.keycode == KEY_Q else (1 if evento.keycode == KEY_E else 0)
	if paso != 0:
		get_viewport().set_input_as_handled()
		_paso_cancha(paso)


## Abre una pantalla de Pudú encima; al cerrarla, el foco vuelve al botón que la abrió.
func _abrir(escena: PackedScene, boton: Button) -> void:
	var capa := CanvasLayer.new()
	capa.layer = 10
	add_child(capa)
	var pantalla := escena.instantiate()
	capa.add_child(pantalla)
	pantalla.cerrado.connect(func():
		capa.queue_free()
		boton.grab_focus())
