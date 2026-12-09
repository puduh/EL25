# game_manager.gd — ÚNICO autoload del juego (Proyecto → Configuración → Globales: "GameManager").
# LARGO (~250 líneas): partida + opciones + guardar + música van juntos porque es el único autoload permitido. En la versión base: las opciones en un Resource de data/ y los controles en su propio script.
# Guarda lo que tiene que pasar de una pantalla a otra y las OPCIONES del jugador:
#   · La PARTIDA que se armó en el menú: quiénes juegan (humanos y con qué mando), cámara del comienzo, personajes al azar.
#     La escena de juego (Testing3d, partida_prueba.gd) lo lee al empezar. Si abres Testing3d directo (F6), no hay
#     partida armada y la escena queda tal como está en el editor.
#   · OPCIONES: sonido (general, música, efectos), video (tamaño de ventana, pantalla completa, calidad) y controles
#     cambiados por cada jugador. Se guardan en user://opciones.cfg y se cargan solas al abrir el juego.
#   · MÚSICA de fondo: la del menú o la de la partida, según la pantalla (musika25/), y los sonidos de los botones de los menús.
# Depende de: los buses de sonido "Musica" y "Efectos" (default_bus_layout.tres) y las acciones p1_ a p4_ del Mapa de entrada.
# Señales: opciones_cambiaron (cuando se aplica una opción).
extends Node

signal opciones_cambiaron

const ARCHIVO := "user://opciones.cfg"
const MENU := "res://ui/menu_inicio/menu_inicio.tscn"
const PARTIDA := "res://Testing3d.tscn"
## Acciones de cada jugador (sin el prefijo p1_…p4_).
const ACCIONES := ["adelante", "atras", "izquierda", "derecha", "correr", "saltar", "dominar", "pasar", "rematar", "atajar"]
const BUSES := ["Master", "Musica", "Efectos"]
## MÚSICA de fondo (bus "Musica"): una para los menús y otra para la partida. Sigue sonando al cambiar de pantalla.
const MUSICA_MENU := "res://musika25/menu.mp3"
## La canción del menú empieza ya avanzada estos segundos (la de la partida empieza desde el principio).
const INICIO_MUSICA_MENU := 20.0
const MUSICA_PARTIDA := "res://musika25/gameplay.mp3"
## Volumen de la música (dB) bajo los efectos. 0 = como viene el archivo; −6 = la mitad.
const VOLUMEN_MUSICA := -6.0
## SONIDOS DE LOS MENÚS (bus "Efectos"): moverse entre botones y elegir. Suenan en todos los botones y barras, sin tocar cada pantalla.
const SONIDO_MENU_MOVER := preload("res://audio/efectos/menu_mover.wav")
const SONIDO_MENU_ELEGIR := preload("res://audio/efectos/menu_elegir.mp3")
## Tamaños de ventana que ofrece el menú de video.
const RESOLUCIONES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
## Calidad: 0 baja, 1 media, 2 alta. Cada una: [antialiasing, escala 3D, tamaño de sombras].
const CALIDADES := [[Viewport.MSAA_DISABLED, 0.75, 1024], [Viewport.MSAA_2X, 1.0, 2048], [Viewport.MSAA_4X, 1.0, 4096]]

# ---------------------------------------------------------------- Partida armada en el menú
## true = la escena de juego se arma con lo de abajo (lo pone el menú; F6 directo lo deja en false).
var partida_lista: bool = false
## Un diccionario por humano, en orden: {"prefijo": "p1_", "mando": número de mando o −1 si juega con teclado}.
var humanos: Array = []
## Nombre del nodo de la cámara con que empieza (su Camera3D se prende). "" = la que tenga Current.
var camara_inicial: String = "CamaraLateralTV"
## true = a cada humano le toca un personaje al azar.
var personajes_al_azar: bool = true

# ---------------------------------------------------------------- Opciones (se guardan)
var volumen := {"Master": 1.0, "Musica": 0.8, "Efectos": 1.0}  # 0 a 1
var resolucion: int = 0
var pantalla_completa: bool = false
var calidad: int = 2

var _musica: AudioStreamPlayer
var _menu_mover: AudioStreamPlayer
var _menu_elegir: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue funcionando con el juego en pausa
	cargar()
	_mando_en_menus()
	_musica = AudioStreamPlayer.new()
	_musica.bus = &"Musica"
	_musica.volume_db = VOLUMEN_MUSICA
	add_child(_musica)
	get_tree().scene_changed.connect(_musica_de_la_escena)
	_musica_de_la_escena.call_deferred()
	_menu_mover = AudioStreamPlayer.new()
	_menu_mover.stream = SONIDO_MENU_MOVER
	_menu_mover.bus = &"Efectos"
	add_child(_menu_mover)
	_menu_elegir = AudioStreamPlayer.new()
	_menu_elegir.stream = SONIDO_MENU_ELEGIR
	_menu_elegir.bus = &"Efectos"
	add_child(_menu_elegir)
	get_tree().node_added.connect(_sonidos_de_menu)
	# La primera pantalla (menú de inicio) entra antes que esto: sus botones se conectan aquí.
	_sonidos_de_todo.call_deferred(get_tree().root)


## Cada botón, lista o barra que aparece en pantalla suena al cambiar la selección (con mando, teclado o al pasar
## el mouse encima), al apretarlo, al elegir otra opción de una lista y al mover una barra.
func _sonidos_de_menu(nodo: Node) -> void:
	if not (nodo is BaseButton or nodo is Slider) or nodo.focus_entered.is_connected(_al_tomar_seleccion):
		return
	nodo.focus_entered.connect(_al_tomar_seleccion)
	nodo.mouse_entered.connect(_al_pasar_mouse.bind(nodo))
	if nodo is OptionButton:
		nodo.item_selected.connect(func(_i): _menu_elegir.play())
	elif nodo is BaseButton:
		nodo.pressed.connect(_menu_elegir.play)
	if nodo is Slider:
		nodo.value_changed.connect(func(_v): _menu_mover.play())


## Pone la canción que le toca a la pantalla: la partida tiene la suya; los menús (ui/), la del menú.
## Otras escenas (pruebas, escenarios con F6) quedan en silencio. Si ya suena la que toca, no la corta.
func _musica_de_la_escena() -> void:
	var escena := get_tree().current_scene
	var ruta := ""
	if escena != null and escena.scene_file_path == PARTIDA:
		ruta = MUSICA_PARTIDA
	elif escena != null and escena.scene_file_path.begins_with("res://ui/"):
		ruta = MUSICA_MENU
	if ruta == "":
		_musica.stop()
		return
	if _musica.playing and _musica.stream != null and _musica.stream.resource_path == ruta:
		return
	var cancion := load(ruta) as AudioStreamMP3
	if cancion == null:
		return
	cancion.loop = true
	_musica.stream = cancion
	_musica.play(INICIO_MUSICA_MENU if ruta == MUSICA_MENU else 0.0)


## Moverse con teclado, mando o mouse a otro botón: suena el de moverse (menu_mover).
func _al_tomar_seleccion() -> void:
	_menu_mover.play()


## Pasar el mouse sobre un botón lo selecciona (suena al tomar la selección); si ya estaba seleccionado, suena aquí.
func _al_pasar_mouse(nodo: Control) -> void:
	if nodo.has_focus() or nodo.focus_mode == Control.FOCUS_NONE:
		_menu_mover.play()
	else:
		nodo.grab_focus()


## Menús con mando: A = elegir (ui_accept) y B = volver (ui_cancel), con cualquier mando.
## Godot trae esas acciones solo con teclado; la cruz y el stick ya navegan.
func _mando_en_menus() -> void:
	for par in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var boton := InputEventJoypadButton.new()
		boton.device = -1
		boton.button_index = par[1]
		if not InputMap.action_has_event(par[0], boton):
			InputMap.action_add_event(par[0], boton)


## Arma la partida y abre la escena de juego.
func empezar_partida(lista_humanos: Array) -> void:
	humanos = lista_humanos
	partida_lista = true
	_asignar_mandos()
	_cambiar_escena(PARTIDA)


func ir_al_menu() -> void:
	_cambiar_escena(MENU)


func reiniciar_partida() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _cambiar_escena(ruta: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(ruta)


## Cada jugador humano maneja su mando; los mandos de los puestos sin mando quedan sin uso (número 90+),
## así un mando no mueve a dos jugadores a la vez.
func _asignar_mandos() -> void:
	for numero in range(1, 5):
		var prefijo := "p%d_" % numero
		var mando := 90 + numero
		for humano in humanos:
			if humano.prefijo == prefijo and humano.mando >= 0:
				mando = humano.mando
		for accion in ACCIONES:
			for evento in InputMap.action_get_events(prefijo + accion):
				if evento is InputEventJoypadButton or evento is InputEventJoypadMotion:
					evento.device = mando


# ---------------------------------------------------------------- Sonido y video

func cambiar_volumen(bus: String, valor: float) -> void:
	volumen[bus] = clampf(valor, 0.0, 1.0)
	_aplicar()


func cambiar_video(nueva_resolucion: int, completa: bool, nueva_calidad: int) -> void:
	resolucion = clampi(nueva_resolucion, 0, RESOLUCIONES.size() - 1)
	pantalla_completa = completa
	calidad = clampi(nueva_calidad, 0, CALIDADES.size() - 1)
	_aplicar()


func _aplicar() -> void:
	for bus in BUSES:
		var indice := AudioServer.get_bus_index(bus)
		if indice >= 0:
			AudioServer.set_bus_volume_db(indice, linear_to_db(maxf(volumen[bus], 0.0001)))
	var ventana := get_window()
	if DisplayServer.get_name() != "headless":
		if pantalla_completa:
			ventana.mode = Window.MODE_FULLSCREEN
		else:
			ventana.mode = Window.MODE_WINDOWED
			ventana.size = RESOLUCIONES[resolucion]
			ventana.move_to_center()
	ventana.msaa_3d = CALIDADES[calidad][0]
	ventana.scaling_3d_scale = CALIDADES[calidad][1]
	RenderingServer.directional_shadow_atlas_set_size(CALIDADES[calidad][2], true)
	opciones_cambiaron.emit()


# ---------------------------------------------------------------- Controles

## Cambia el botón de una acción ("p2_saltar"). Teclado: reemplaza sus teclas. Mando: reemplaza sus botones
## (y gatillos/sticks si el nuevo es un gatillo o stick). El mando queda con el número del jugador.
func cambiar_control(accion: String, nuevo: InputEvent) -> void:
	var es_mando := not nuevo is InputEventKey
	for evento in InputMap.action_get_events(accion):
		var mismo_tipo: bool = evento.get_class() == nuevo.get_class() if es_mando else evento is InputEventKey
		if mismo_tipo:
			InputMap.action_erase_event(accion, evento)
	if es_mando:
		nuevo.device = int(accion.substr(1, 1)) - 1
	InputMap.action_add_event(accion, nuevo)
	guardar()


## Vuelve todos los controles a los del proyecto.
func restablecer_controles() -> void:
	InputMap.load_from_project_settings()
	_mando_en_menus()
	var archivo := ConfigFile.new()
	archivo.load(ARCHIVO)
	if archivo.has_section("controles"):
		archivo.erase_section("controles")
	archivo.save(ARCHIVO)


# ---------------------------------------------------------------- Guardar y cargar

func guardar() -> void:
	var archivo := ConfigFile.new()
	archivo.load(ARCHIVO)  # conserva los controles ya guardados
	for bus in BUSES:
		archivo.set_value("sonido", bus, volumen[bus])
	archivo.set_value("video", "resolucion", resolucion)
	archivo.set_value("video", "pantalla_completa", pantalla_completa)
	archivo.set_value("video", "calidad", calidad)
	for numero in range(1, 5):
		for accion in ACCIONES:
			var nombre := "p%d_%s" % [numero, accion]
			var eventos: Array = []
			for evento in InputMap.action_get_events(nombre):
				var copia: InputEvent = evento.duplicate()
				if not copia is InputEventKey:
					copia.device = numero - 1  # se guarda con el mando "de siempre" del jugador
				eventos.append(copia)
			archivo.set_value("controles", nombre, eventos)
	archivo.save(ARCHIVO)


func cargar() -> void:
	var archivo := ConfigFile.new()
	if archivo.load(ARCHIVO) == OK:
		for bus in BUSES:
			volumen[bus] = archivo.get_value("sonido", bus, volumen[bus])
		resolucion = archivo.get_value("video", "resolucion", resolucion)
		pantalla_completa = archivo.get_value("video", "pantalla_completa", pantalla_completa)
		calidad = archivo.get_value("video", "calidad", calidad)
		if archivo.has_section("controles"):
			for accion in archivo.get_section_keys("controles"):
				if InputMap.has_action(accion):
					InputMap.action_erase_events(accion)
					for evento in archivo.get_value("controles", accion, []):
						InputMap.action_add_event(accion, evento)
	_aplicar.call_deferred()


## Conecta los sonidos de los botones que ya estaban en pantalla (y de todo lo que cuelga de ellos).
func _sonidos_de_todo(nodo: Node) -> void:
	_sonidos_de_menu(nodo)
	for hijo in nodo.get_children():
		_sonidos_de_todo(hijo)
