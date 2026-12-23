# game_manager.gd — ÚNICO autoload del juego (Proyecto → Configuración → Globales: "GameManager").
# LARGO (~330 líneas): partida (y partida custom) + opciones + guardar + música van juntos porque es el único autoload permitido. En la versión base: las opciones en un Resource de data/ y los controles en su propio script.
# Guarda lo que tiene que pasar de una pantalla a otra y las OPCIONES del jugador:
#   · La PARTIDA que se armó en el menú: quiénes juegan (humanos y con qué mando), cámara del comienzo, personajes al azar.
#     La escena de juego (Testing3d, partida_prueba.gd) lo lee al empezar. Si abres Testing3d directo (F6), no hay
#     partida armada y la escena queda tal como está en el editor.
#   · PARTIDA CUSTOM y MINIJUEGOS: personajes armados (camiseta, cuerpo, pelo…), quién empieza al arco (minijuego de dominadas) y,
#     al final, quiénes jugaron y quién perdió (para el minijuego de patadas). Orden de pantallas:
#     elegir_jugadores → personajes_custom → minijuego_dominadas → tutorial → partida → pantalla final → minijuego_patadas.
#   · OPCIONES: sonido (general, música, efectos), video (tamaño de ventana, pantalla completa, calidad) y controles
#     cambiados por cada jugador. Se guardan en user://opciones.cfg y se cargan solas al abrir el juego.
#   · MÚSICA de fondo: la del menú o la de la partida, según la pantalla (musika25/; una cancha puede traer la suya), y los sonidos de los botones de los menús.
#   · [online] JUEGO ONLINE por Steam: no es otro autoload, es un hijo de este ("Red", systems/red.gd): GameManager.red.
# Depende de: los buses de sonido "Musica" y "Efectos" (default_bus_layout.tres) y las acciones p1_ a p4_ del Mapa de entrada.
# Señales: opciones_cambiaron (cuando se aplica una opción).
extends Node

signal opciones_cambiaron

const ARCHIVO := "user://opciones.cfg"
const MENU := "res://ui/menu_kurt/menu_kurt.tscn"  # [mixto] menú de Kurt (el viejo de Pudú se borró el 2026-12-13)
const PANTALLA_CARGA := preload("res://ui/pantalla_carga/pantalla_carga.gd")  # [mixto] la de Kurt
const PARTIDA := "res://Testing3d.tscn"
const ELEGIR_JUGADORES := "res://ui/elegir_jugadores/elegir_jugadores.tscn"
const PERSONAJES_CUSTOM := "res://ui/personajes_custom/personajes_custom.tscn"
const MINIJUEGO_DOMINADAS := "res://escenas/pruebas/minijuegos/dominadas/minijuego_dominadas.tscn"
const MINIJUEGO_PATADAS := "res://escenas/pruebas/minijuegos/patadas/minijuego_patadas.tscn"
const MINIJUEGO_PAREDON := "res://escenas/pruebas/minijuegos/paredon/minijuego_paredon.tscn"
const TUTORIAL := "res://ui/tutorial/tutorial.tscn"
## Canchas para elegir: nombre que se ve en el menú → escena (todas con el mismo marco que cancha_baby).
## Las que todavía no existen en la carpeta se saltan solas.
const CANCHAS := {
	"Barrio": "res://escenas/pruebas/cancha/cancha_barrio.tscn",
	"Sintético": "res://escenas/pruebas/cancha/cancha_sintetico.tscn",
	"Calle": "res://escenas/pruebas/cancha/cancha_calle.tscn",
	"Valparaíso": "res://escenas/pruebas/cancha/cancha_valparaiso.tscn",
}
## Cuántos personajes hay en la partida (Testing3d tiene 4: los que no son humanos los juega la IA).
const PUESTOS := 4
## [Pudú++] Modos de juego que se eligen en ARMA TU PARTIDO (fila "Modo").
const MODOS := ["Clásico", "Pudú++", "+turbo"]
const TIPOS_PELOTA := preload("res://escenas/pruebas/pelota/tipos_pelota.gd")
## Lo que se copia del nodo Modelo de un personaje para vestir a otro igual (si el Modelo no lo tiene, se salta).
const PROPIEDADES_APARIENCIA := ["personaje_kurt", "kurt_polera", "kurt_short", "kurt_pelo", "kurt_piel", "kurt_medias",
		"kurt_ropa_polera", "kurt_ropa_pantalon", "kurt_ropa_zapatos", "kurt_ropa_sombrero", "kurt_ropa_barba"]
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
const CALIDADES := [[Viewport.MSAA_DISABLED, 0.75, 1024], [Viewport.MSAA_2X, 1.0, 2048], [Viewport.MSAA_2X, 1.0, 4096]]  # [mixto] Alta con MSAA 2x, como Kurt (antes 4x)
## [mixto] Los efectos de sonido suenan más bajo que antes (pedido de Pudú), además del volumen de Opciones (dB).
const AJUSTE_EFECTOS_DB := -6.0
const RED := preload("res://systems/red.gd")  # [online]

# ---------------------------------------------------------------- Partida armada en el menú
## true = la escena de juego se arma con lo de abajo (lo pone el menú; F6 directo lo deja en false).
var partida_lista: bool = false
## Un diccionario por humano, en orden: {"prefijo": "p1_", "mando": número de mando o −1 si juega con teclado}.
var humanos: Array = []
## Nombre del nodo de la cámara con que empieza (su Camera3D se prende). "" = la que tenga Current.
var camara_inicial: String = "CamaraLateralTV"  # la "3/4" de Pudú: la lateral TV con su inclinación (la ajusta él a mano)
## Cancha de la partida (un nombre de CANCHAS). Vacío = al azar en cada partida (la partida rápida siempre).
var cancha: String = ""
## [mixto] La cancha que se sorteó para la partida que se está cargando (la pantalla de carga muestra su nombre).
var cancha_de_esta_partida: String = ""
## [Pudú++] Modo de juego (MODOS): "Clásico" = el de siempre; "Pudú++" = escenas/pruebas/modos/modo_pudu_mas_mas.gd.
var modo: String = "Clásico"
## Pelota de la partida (nombre de tipos_pelota.gd → TIPOS): cada una con su física y su piel.
var pelota: String = "Clásica"
## true = juego de barrio "solo dominadas": al terminar no hay partida, gana el que hizo más.
var solo_dominadas: bool = false
## true = a cada humano le toca un personaje al azar.
var personajes_al_azar: bool = true
## true = se armó con Partida custom (después de unirse vienen los personajes y el minijuego de dominadas).
var modo_custom: bool = false
## Personaje armado de cada puesto (0 a 3; los humanos primero, en el orden en que se unieron): un diccionario para
## vestir() (personaje_kurt, kurt_polera…). Vacío = los de la escena.
var apariencias: Array = []
## Puesto que empieza al arco (lo decide el minijuego de dominadas). −1 = el que está al arco en la escena.
var empieza_al_arco: int = -1
## Lo llena la partida al empezar: un diccionario por personaje, en orden de puesto:
## {"nombre": "PLAYER 1", "prefijo": "p1_", "mando": n, "cpu": false, "apariencia": {personaje_kurt, kurt_polera…}}.
var participantes: Array = []
## Puesto que perdió (quedó al arco al llegar a 25). Lo usa el minijuego de patadas.
var perdedor: int = -1

# ---------------------------------------------------------------- Opciones (se guardan)
var volumen := {"Master": 1.0, "Musica": 0.8, "Efectos": 1.0}  # 0 a 1
var resolucion: int = 0
var pantalla_completa: bool = false
var calidad: int = 2

## [online] El juego online (sala de Steam y conexión): systems/red.gd, hijo de este nodo.
var red: Node

var _musica: AudioStreamPlayer
var _menu_mover: AudioStreamPlayer
var _menu_elegir: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue funcionando con el juego en pausa
	red = RED.new()
	red.name = "Red"
	add_child(red)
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
	if escena != null and (escena.scene_file_path in [PARTIDA, TUTORIAL] or escena.scene_file_path.begins_with("res://escenas/pruebas/minijuegos/")):
		ruta = MUSICA_PARTIDA
	elif escena != null and escena.scene_file_path.begins_with("res://ui/"):
		ruta = MUSICA_MENU
	if ruta == "":
		_musica.stop()
		return
	if ruta == MUSICA_PARTIDA:
		ruta = _musica_de_la_cancha(ruta)
	if _musica.playing and _musica.stream != null and _musica.stream.resource_path == ruta:
		return
	var cancion := load(ruta) as AudioStreamMP3
	if cancion == null:
		return
	cancion.loop = true
	_musica.stream = cancion
	_musica.play(INICIO_MUSICA_MENU if ruta == MUSICA_MENU else 0.0)


## Si la cancha de la partida (grupo "cancha") trae su propia canción (variable "musica"), suena esa.
func _musica_de_la_cancha(por_defecto: String) -> String:
	var cancha := get_tree().get_first_node_in_group("cancha")
	if cancha != null and cancha.get("musica") is AudioStream:
		return cancha.musica.resource_path
	return por_defecto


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
	if personajes_al_azar and not modo_custom:
		apariencias = []  # [mixto] cada uno, su personaje de Kurt por orden ("auto")
	_asignar_mandos()
	_cambiar_escena(PARTIDA)


func ir_al_menu() -> void:
	if red.activa:
		red.salir()  # [online] salir de la sala (si eras el anfitrión, se cierra para todos)
	_cambiar_escena(MENU)


## Al volver al menú de inicio: se olvida la partida armada (la próxima parte de cero).
func limpiar_partida() -> void:
	partida_lista = false
	modo_custom = false
	solo_dominadas = false
	cancha = ""
	apariencias = []
	participantes = []
	empieza_al_arco = -1
	perdedor = -1


## PARTIDA CUSTOM: primero se unen los jugadores (misma pantalla que la partida rápida), después los personajes.
func empezar_custom() -> void:
	limpiar_partida()
	modo_custom = true
	_cambiar_escena(ELEGIR_JUGADORES)


## Se unieron todos en la partida custom: guarda quiénes y pasa a armar los personajes.
func armar_personajes(lista_humanos: Array) -> void:
	humanos = lista_humanos
	_asignar_mandos()
	_cambiar_escena(PERSONAJES_CUSTOM)


## Personajes armados (uno por puesto, camisetas sin repetir): pasa al minijuego de dominadas.
func ir_a_dominadas(lista_apariencias: Array) -> void:
	apariencias = lista_apariencias
	_cambiar_escena(MINIJUEGO_DOMINADAS)


## [online] Las dominadas antes de una partida online (systems/red.gd ya puso cancha, modo y personajes).
func ir_a_dominadas_online(lista_humanos: Array) -> void:
	humanos = lista_humanos
	partida_lista = true
	_asignar_mandos()
	_cambiar_escena(MINIJUEGO_DOMINADAS)


## Terminó el minijuego de dominadas: guarda quién va al arco y muestra el tutorial (el tutorial después arranca la partida).
func ir_al_tutorial(puesto_al_arco: int) -> void:
	if red.en_partida:
		empezar_con_arquero(puesto_al_arco)  # [online] sin tutorial: directo a la partida
		return
	empieza_al_arco = puesto_al_arco
	_cambiar_escena(TUTORIAL)


## Arranca la partida con ese puesto al arco (al terminar el minijuego de dominadas, o "Otra partida" después de las patadas).
func empezar_con_arquero(puesto_al_arco: int) -> void:
	if red.mandar_a_todos("partida", puesto_al_arco):
		return  # [online] cambia a todos; vuelve a entrar aquí en cada PC
	empieza_al_arco = puesto_al_arco
	partida_lista = true
	_cambiar_escena(PARTIDA)


## Al llegar a 25, desde la pantalla final: el que quedó al arco recibe las patadas.
func ir_a_patadas(puesto_perdedor: int) -> void:
	if red.mandar_a_todos("patadas", puesto_perdedor):
		return
	perdedor = puesto_perdedor
	_cambiar_escena(MINIJUEGO_PATADAS)


## Castigo al final, otra opción: el paredón (pelotazos al que perdió). Se elige en la pantalla final.
func ir_al_paredon(puesto_perdedor: int) -> void:
	if red.mandar_a_todos("paredon", puesto_perdedor):
		return
	perdedor = puesto_perdedor
	_cambiar_escena(MINIJUEGO_PAREDON)


## [mixto-kurt] La cancha de esta partida: la elegida en el menú, o la ya sorteada (en las dominadas), o una al azar.
func cancha_para_jugar() -> String:
	if cancha != "":
		cancha_de_esta_partida = cancha
	elif cancha_de_esta_partida == "" or not CANCHAS.has(cancha_de_esta_partida):
		cancha_de_esta_partida = canchas_disponibles().pick_random()
	return cancha_de_esta_partida


## Nombres de las canchas de CANCHAS cuya escena existe (en el orden de la lista).
func canchas_disponibles() -> Array:
	var lista := []
	for nombre in CANCHAS:
		if ResourceLoader.exists(CANCHAS[nombre]):
			lista.append(nombre)
	return lista


## Cómo se ve un puesto: lo que se anotó en la partida, o el personaje armado en la custom, o nada (el de la escena).
func apariencia_de(puesto: int) -> Dictionary:
	if puesto < participantes.size():
		return participantes[puesto].apariencia
	if puesto < apariencias.size():
		return apariencias[puesto]
	return {}  # el de la escena (personaje de Kurt según su orden)


## Viste un nodo Modelo (modelo_kurt.gd) con una apariencia. Hay que llamarlo ANTES de que entre a la escena.
func vestir(modelo: Node, apariencia: Dictionary) -> void:
	for propiedad in apariencia:
		if propiedad in modelo:
			modelo.set(propiedad, apariencia[propiedad])


## Lee la apariencia de un nodo Modelo (para vestir igual a otro personaje).
func leer_apariencia(modelo: Node) -> Dictionary:
	var apariencia := {}
	for propiedad in PROPIEDADES_APARIENCIA:
		if propiedad in modelo:
			apariencia[propiedad] = modelo.get(propiedad)
	if "personaje_puesto" in modelo and modelo.personaje_puesto != "":  # [mixto] el de Kurt que le tocó (no "auto")
		apariencia["personaje_kurt"] = modelo.personaje_puesto
	return apariencia


## Quién maneja un puesto: {"prefijo", "mando"} o vacío si lo juega la IA.
## Si nadie se unió (minijuego abierto directo con F6), el puesto 1 es PLAYER 1 con teclado.
func humano_de(puesto: int) -> Dictionary:
	if humanos.is_empty():
		return {"prefijo": "p1_", "mando": -1} if puesto == 0 else {}
	return humanos[puesto] if puesto < humanos.size() else {}


## Nombre de un puesto: [mixto] TODOS se llaman "PLAYER n" por su puesto (humanos y CPU; pedido de Pudú 2026-12-10).
## (Los nombres sorteados de la CPU y el sorteo de personajes del muñeco se borraron el 2026-12-13.)
func nombre_puesto(puesto: int) -> String:
	if red.en_partida and red.nombre_de_puesto(puesto) != "":
		return red.nombre_de_puesto(puesto).to_upper().left(14)  # [online] el nombre de Steam de quien lo juega
	return "PLAYER %d" % (puesto + 1)


## [online] Mi puesto (0 a 3): el que manejo en este PC. Offline, siempre el 0 (PLAYER 1, el de las cámaras 1A y 3.ª persona).
func puesto_local() -> int:
	return red.puesto_local() if red.en_partida else 0


## Cambia de pantalla con la cortina de carga (las del online, que traen una cancha de fondo).
func cambiar_con_carga(ruta: String, titulo: String) -> void:
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(ruta)
	else:
		PANTALLA_CARGA.cargar(ruta, titulo)


func reiniciar_partida() -> void:
	if red.en_partida:
		red.reiniciar()  # [online] solo el anfitrión reinicia, para todos
		return
	get_tree().paused = false
	get_tree().reload_current_scene()


func _cambiar_escena(ruta: String) -> void:
	get_tree().paused = false
	if ruta == MENU:
		cancha_de_esta_partida = ""  # [mixto-kurt] al volver al menú se olvida la cancha sorteada
	# [mixto] Partida, dominadas y menú: con la pantalla de carga de Kurt (ui/pantalla_carga/), que dice el nombre de la cancha.
	# [mixto-kurt] Las dominadas ya se juegan en la cancha de la partida: se sortea ahí y la partida usa la misma.
	if DisplayServer.get_name() != "headless" and (ruta == PARTIDA or ruta == MENU or ruta == MINIJUEGO_DOMINADAS):
		if ruta == MENU:
			PANTALLA_CARGA.cargar(MENU, "Volviendo al barrio")
			return
		PANTALLA_CARGA.cargar(ruta, cancha_para_jugar(), [CANCHAS.get(cancha_de_esta_partida, "")])
		return
	get_tree().change_scene_to_file(ruta)


## Cada jugador humano maneja su mando; los mandos de los puestos sin mando quedan sin uso (número 90+),
## así un mando no mueve a dos jugadores a la vez.
func _asignar_mandos() -> void:
	for numero in range(1, 5):
		var prefijo := "p%d_" % numero
		var mando := 90 + numero
		for humano in humanos:
			if humano.is_empty():
				continue  # [online] puesto de la IA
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
			AudioServer.set_bus_volume_db(indice, linear_to_db(maxf(volumen[bus], 0.0001)) + (AJUSTE_EFECTOS_DB if bus == "Efectos" else 0.0))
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
	_guardar_controles()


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

## Guarda el sonido y el video (los controles, en _guardar_controles).
func guardar() -> void:
	var archivo := ConfigFile.new()
	archivo.load(ARCHIVO)  # conserva los controles ya guardados
	for bus in BUSES:
		archivo.set_value("sonido", bus, volumen[bus])
	archivo.set_value("video", "resolucion", resolucion)
	archivo.set_value("video", "pantalla_completa", pantalla_completa)
	archivo.set_value("video", "calidad", calidad)
	archivo.save(ARCHIVO)


## Los controles se guardan aparte y SOLO al cambiar uno (Opciones → Controles). Una acción sin botones no se guarda:
## así un minijuego que los apaga por un rato (dominadas: pase y remate) nunca los borra del archivo.
func _guardar_controles() -> void:
	var archivo := ConfigFile.new()
	archivo.load(ARCHIVO)  # conserva el sonido y el video
	for numero in range(1, 5):
		for accion in ACCIONES:
			var nombre := "p%d_%s" % [numero, accion]
			var eventos: Array = []
			for evento in InputMap.action_get_events(nombre):
				var copia: InputEvent = evento.duplicate()
				if not copia is InputEventKey:
					copia.device = numero - 1  # se guarda con el mando "de siempre" del jugador
				eventos.append(copia)
			if not eventos.is_empty():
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
				var guardados: Array = archivo.get_value("controles", accion, [])
				if InputMap.has_action(accion) and not guardados.is_empty():  # vacía = borrada sin querer: quedan los de siempre
					InputMap.action_erase_events(accion)
					for evento in guardados:
						InputMap.action_add_event(accion, evento)
	_aplicar.call_deferred()


## Conecta los sonidos de los botones que ya estaban en pantalla (y de todo lo que cuelga de ellos).
func _sonidos_de_todo(nodo: Node) -> void:
	_sonidos_de_menu(nodo)
	for hijo in nodo.get_children():
		_sonidos_de_todo(hijo)
