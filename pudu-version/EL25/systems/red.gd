# red.gd — JUEGO ONLINE por Steam: la conexión y la sala. NO es otro autoload: GameManager lo crea como hijo suyo
# (nodo "Red") y se usa como GameManager.red.
# LARGO (~560 líneas): conexión, sala (con cancha, modo y personajes) y arranque de la partida van juntos en el prototipo. En la versión base: la sala
#   (lobby de Steam) en su propio script y la conexión aparte.
# CÓMO FUNCIONA: un PC es el ANFITRIÓN: crea la sala en Steam y corre el partido de verdad (pelota, física, árbitro).
#   Los demás son INVITADOS: buscan la sala, entran, mandan sus botones y dibujan lo que manda el anfitrión.
# ORDEN (2026-12-23): sala → selección de personaje, de a uno (ui/online/seleccion.tscn) → dominadas (deciden quién parte al
#   arco; se apagan en la sala) → partida → pantalla final → castigo (patadas o pelotazos), revancha o VOLVER A LA SALA.
#   Los minijuegos los copia escenas/pruebas/red/red_minijuego.gd. Todo lo decide el anfitrión (mandar_a_todos()).
#   El partido en sí lo copia escenas/pruebas/red/red_partida.gd. Hasta 4 jugadores; los puestos libres los juega la IA.
# STEAM: complemento GodotSteam (addons/godotsteam/; hoy están los archivos de Windows, para Linux y Mac se agregan los suyos) con el número de juego de PRUEBA de Valve (480,
#   "Spacewar": en Steam aparece "Jugando a Spacewar"). Cuando EL25 tenga su propio App ID, se cambia APP_ID y listo.
#   Todos tienen que tener Steam abierto y la MISMA versión del juego (VERSION; si no, la sala no aparece).
# MODO DE PRUEBA ESCONDIDO (sin Steam, dos ventanas en el mismo PC, para probar): abrir el juego con
#   -- --red-prueba=anfitrion       y otra ventana con       -- --red-prueba=invitado
#   (opcional en el anfitrión: --red-empezar=2 empieza solo al juntarse 2). No aparece en el menú.
# Señales: miembros_cambiaron (alguien entró o salió de la sala), estado_cambio(texto) (para la pantalla de la sala),
#   salas_encontradas(salas) (la lista de BUSCAR SALAS).
extends Node

signal miembros_cambiaron
signal estado_cambio(texto: String)
signal salas_encontradas(salas: Array)

## Número de juego en Steam. 480 = el de prueba de Valve (gratis). El propio de EL25 cuesta USD 100 (Steam Direct).
const APP_ID := 480
## Súbelo cuando cambie lo que se manda por red: así no se juntan dos versiones distintas del juego.
const VERSION := "el25-red-4"  # [mixto-kurt] 2: la foto lleva los autos y peatones de la Calle · 3: cancha, modo y personaje en la sala · 4: selección por turnos, dominadas y castigos online
## Los personajes de Kurt que se eligen en la sala (fila "Tu jugador").
const PERSONAJES: Array = preload("res://escenas/pruebas/jugador/modelo/modelo_kurt.gd").PERSONAJES_KURT
const MAX_JUGADORES := 4
const PUERTO_PRUEBA := 7425
const ESCENA_SALA := "res://ui/online/online.tscn"
const ESCENA_SELECCION := "res://ui/online/seleccion.tscn"

## Hay conexión: sala creada (anfitrión) o unido a una (invitado).
var activa: bool = false
## Steam abrió bien (lo intenta al abrir el juego y otra vez al entrar a ONLINE).
var steam_listo: bool = false
## Estamos en una partida online (desde que el anfitrión aprieta EMPEZAR hasta salir).
var en_partida: bool = false
## Quiénes están en la sala, en orden de puesto (0 = anfitrión): [{"id": n, "nombre": "...", "personaje": "nico"}].
## Lo manda el anfitrión.
var miembros: Array = []
## Cancha ("" = al azar) y modo de la sala: los elige el anfitrión en la sala y los ven todos.
var cancha_sala: String = ""
var modo_sala: String = "Clásico"
var pelota_sala: String = "Clásica"
## ANFITRIÓN: true = antes de la partida se juegan las dominadas (el que hace menos parte al arco).
var dominadas_sala: bool = true
## Modo de prueba escondido: "" (Steam), "anfitrion" o "invitado".
var prueba: String = ""
## Último aviso para mostrar en la sala (por ejemplo "El anfitrión cerró la sala").
var aviso: String = ""
## La copia del partido de la partida actual (red_partida.gd se anota aquí al entrar y se borra al salir).
var partida: Node = null
## Invitados que ya cargaron la cancha (el anfitrión espera a todos antes de partir).
var listos: Array = []
## Sala de Steam a la que hay que entrar apenas se abra la pantalla ONLINE (invitación de un amigo).
var unirse_pendiente: int = 0

var _steam: Object = null
var _lobby_id: int = 0
var _se_fue_puesto: int = -1
var _aplicando: bool = false  # este PC está obedeciendo un cambio de pantalla del anfitrión
var _empezar_con: int = 0  # modo de prueba: empieza solo al juntarse estos jugadores


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(_al_conectar)
	multiplayer.connection_failed.connect(func(): _cortar("No se pudo conectar con la sala."))
	multiplayer.server_disconnected.connect(func(): _cortar("El anfitrión cerró la sala."))
	multiplayer.peer_disconnected.connect(_al_irse)
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("--red-prueba="):
			prueba = argumento.get_slice("=", 1)
		elif argumento.begins_with("--red-empezar="):
			_empezar_con = int(argumento.get_slice("=", 1))
	var args := OS.get_cmdline_args()
	var i := args.find("+connect_lobby")
	if i >= 0 and i + 1 < args.size():
		unirse_pendiente = int(args[i + 1])
	if prueba != "":
		get_tree().create_timer(0.5).timeout.connect(func(): get_tree().change_scene_to_file(ESCENA_SALA))
	elif DisplayServer.get_name() != "headless":
		iniciar_steam()  # así llegan las invitaciones de los amigos aunque estés en el menú


# ---------------------------------------------------------------- Steam

## Abre Steam (una sola vez). Devuelve true si quedó listo; si no, avisa por estado_cambio qué pasó.
func iniciar_steam() -> bool:
	if steam_listo or prueba != "":
		return true
	_steam = Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null
	if _steam == null:
		estado_cambio.emit("El online por Steam todavía no está en %s: falta su complemento (addons/godotsteam)." % OS.get_name())
		return false
	var resultado: Dictionary = _steam.steamInitEx(APP_ID, true)  # true = Steam atiende sus avisos solo
	if int(resultado.get("status", 1)) != 0:
		estado_cambio.emit("Steam no está abierto. Ábrelo, entra a tu cuenta y vuelve a intentar.")
		return false
	steam_listo = true
	_steam.lobby_created.connect(_al_crear_lobby)
	_steam.lobby_joined.connect(_al_entrar_lobby)
	_steam.lobby_match_list.connect(_al_listar_salas)
	_steam.join_requested.connect(func(lobby: int, _amigo: int): _invitacion(lobby))
	return true


## Mi nombre: el de Steam (o "PRUEBA n" en el modo escondido).
func mi_nombre() -> String:
	if prueba != "":
		return "ANFITRIÓN" if prueba == "anfitrion" else "INVITADO"
	return _steam.getPersonaName() if steam_listo else "PLAYER"


## Un amigo te invitó (o apretaste "Unirse" en su nombre en Steam): vas a la sala ONLINE y entras a la suya.
func _invitacion(lobby: int) -> void:
	if en_partida:
		return
	salir()
	unirse_pendiente = lobby
	get_tree().paused = false
	get_tree().change_scene_to_file(ESCENA_SALA)


# ---------------------------------------------------------------- Sala

## ANFITRIÓN: crea la sala (pública dentro de EL25: los que tengan esta versión la ven en BUSCAR SALAS).
func crear_sala() -> void:
	aviso = ""
	if prueba != "":
		var peer := ENetMultiplayerPeer.new()
		if peer.create_server(PUERTO_PRUEBA, MAX_JUGADORES - 1) != OK:
			estado_cambio.emit("No se pudo crear la sala de prueba (¿ya hay otra abierta?).")
			return
		_usar(peer)
		_nueva_sala()
		return
	if not iniciar_steam():
		return
	estado_cambio.emit("Creando la sala en Steam…")
	_steam.createLobby(_steam.LOBBY_TYPE_PUBLIC, MAX_JUGADORES)


func _al_crear_lobby(conectado: int, lobby: int) -> void:
	if conectado != 1:
		estado_cambio.emit("Steam no pudo crear la sala (código %d)." % conectado)
		return
	_lobby_id = lobby
	_steam.setLobbyData(lobby, "el25", VERSION)
	_steam.setLobbyData(lobby, "nombre", mi_nombre())
	_steam.setLobbyJoinable(lobby, true)
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer.call("create_host", 0) != OK:
		estado_cambio.emit("Steam no pudo abrir la conexión de la sala.")
		return
	_usar(peer)
	_nueva_sala()


func _nueva_sala() -> void:
	cancha_sala = GameManager.cancha  # parte con lo elegido en ARMA TU PARTIDO
	modo_sala = GameManager.modo
	pelota_sala = GameManager.pelota
	miembros = []
	miembros.append({"id": 1, "nombre": mi_nombre(), "personaje": _personaje_libre()})
	estado_cambio.emit("Sala lista. Invita a tus amigos o diles que entren a BUSCAR SALAS.")
	miembros_cambiaron.emit()


## INVITADO: pide a Steam las salas de EL25 abiertas (llegan por salas_encontradas).
func buscar_salas() -> void:
	if prueba != "":
		salas_encontradas.emit([{"id": -1, "nombre": "SALA DE PRUEBA (este PC)", "jugadores": 0}])
		return
	if not iniciar_steam():
		return
	estado_cambio.emit("Buscando salas…")
	_steam.addRequestLobbyListDistanceFilter(_steam.LOBBY_DISTANCE_FILTER_WORLDWIDE)
	_steam.addRequestLobbyListStringFilter("el25", VERSION, _steam.LOBBY_COMPARISON_EQUAL)
	_steam.requestLobbyList()


func _al_listar_salas(lobbies: Array) -> void:
	var salas := []
	for lobby in lobbies:
		salas.append({"id": lobby, "nombre": _steam.getLobbyData(lobby, "nombre"), "jugadores": _steam.getNumLobbyMembers(lobby)})
	estado_cambio.emit("No hay salas abiertas. Pídele al anfitrión que cree una." if salas.is_empty() else "Elige una sala.")
	salas_encontradas.emit(salas)


## INVITADO: entra a una sala (id de Steam; −1 = la de prueba de este PC).
func unirse(lobby: int) -> void:
	aviso = ""
	if prueba != "" or lobby == -1:
		var peer := ENetMultiplayerPeer.new()
		peer.create_client("127.0.0.1", PUERTO_PRUEBA)
		_usar(peer)
		estado_cambio.emit("Conectando…")
		return
	if not iniciar_steam():
		return
	estado_cambio.emit("Entrando a la sala…")
	_steam.joinLobby(lobby)


func _al_entrar_lobby(lobby: int, _permisos: int, _bloqueada: bool, respuesta: int) -> void:
	if respuesta != _steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		estado_cambio.emit("No se pudo entrar a la sala (llena o cerrada).")
		return
	var dueno: int = _steam.getLobbyOwner(lobby)
	if dueno == _steam.getSteamID():
		return  # el anfitrión también recibe este aviso al crear su sala
	_lobby_id = lobby
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	if peer.call("create_client", dueno, 0) != OK:
		estado_cambio.emit("No se pudo conectar con el anfitrión.")
		return
	_usar(peer)
	estado_cambio.emit("Conectando con el anfitrión…")


func _usar(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer = peer
	activa = true


func _al_conectar() -> void:
	_hola.rpc_id(1, mi_nombre(), VERSION)


## ANFITRIÓN: un invitado se presenta. Entra si tiene la misma versión, hay lugar y no empezó la partida.
@rpc("any_peer", "reliable")
func _hola(nombre: String, version: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	var motivo := ""
	if version != VERSION:
		motivo = "Tu versión del juego es distinta a la del anfitrión. Hagan pull los dos."
	elif miembros.size() >= MAX_JUGADORES:
		motivo = "La sala está llena."
	elif en_partida:
		motivo = "La partida ya empezó."
	if motivo != "":
		_rechazo.rpc_id(id, motivo)
		return
	miembros.append({"id": id, "nombre": nombre, "personaje": _personaje_libre()})
	_enviar_miembros()
	if _empezar_con > 0 and miembros.size() >= _empezar_con:
		get_tree().create_timer(2.0).timeout.connect(empezar)  # modo de prueba: un rato para que elijan personaje


@rpc("authority", "reliable")
func _rechazo(motivo: String) -> void:
	_cortar(motivo)


func _al_irse(id: int) -> void:
	if not multiplayer.is_server():
		return
	for i in miembros.size():
		if miembros[i].id == id:
			if en_partida:  # su puesto queda (vacío): si se borrara, los demás invitados cambiarían de jugador
				miembros[i].id = 0
				miembros[i].nombre = ""
				if i < GameManager.humanos.size():
					_se_fue_puesto = i
			else:
				miembros.remove_at(i)
			break
	if partida != null:
		partida.se_fue(id)  # su jugador pasa a la IA
	if _se_fue_puesto >= 0 and _se_fue_puesto < GameManager.humanos.size():
		GameManager.humanos[_se_fue_puesto] = {}  # desde ahora ese puesto es de la CPU
	_se_fue_puesto = -1
	if not en_partida:
		_enviar_miembros()


## Los que siguen conectados (al volver a la sala o en la revancha, los que se fueron dejan su puesto).
func _sacar_a_los_que_se_fueron() -> void:
	miembros = miembros.filter(func(m): return int(m.id) != 0)


func _enviar_miembros() -> void:
	_miembros.rpc(miembros, cancha_sala, modo_sala)
	miembros_cambiaron.emit()


@rpc("authority", "reliable")
func _miembros(lista: Array, cancha: String, modo: String) -> void:
	var recien_entro := miembros.is_empty()
	miembros = lista
	cancha_sala = cancha
	modo_sala = modo
	if recien_entro:
		estado_cambio.emit("Estás en la sala. Espera a que el anfitrión empiece: ahí eligen jugador, de a uno.")
	miembros_cambiaron.emit()


## ANFITRIÓN: cambia la cancha ("" = al azar) o el modo de la sala (filas de la sala).
func cambiar_sala(cancha: String, modo: String) -> void:
	if not es_anfitrion():
		return
	cancha_sala = cancha
	modo_sala = modo
	_enviar_miembros()


## Elijo mi personaje en la sala (cualquiera de PERSONAJES; dos pueden tener el mismo).
func elegir_personaje(personaje: String) -> void:
	if es_anfitrion():
		_poner_personaje(mi_id(), personaje)
	elif activa:
		_personaje.rpc_id(1, personaje)


@rpc("any_peer", "reliable")
func _personaje(personaje: String) -> void:
	_poner_personaje(multiplayer.get_remote_sender_id(), personaje)


func _poner_personaje(id: int, personaje: String) -> void:
	var puesto := puesto_de(id)
	if puesto < 0 or not personaje in PERSONAJES or en_partida:
		return
	miembros[puesto].personaje = personaje
	_enviar_miembros()


## El personaje de un puesto: el que eligió esa persona, o (CPU) el primero que nadie eligió.
func personaje_de(puesto: int) -> String:
	if puesto < miembros.size():
		return str(miembros[puesto].get("personaje", PERSONAJES[puesto % PERSONAJES.size()]))
	var usados := []
	for i in puesto:
		usados.append(personaje_de(i))
	for p in PERSONAJES:
		if not p in usados:
			return p
	return PERSONAJES[puesto % PERSONAJES.size()]


## El primer personaje que nadie de la sala tiene (para el que recién entra).
func _personaje_libre() -> String:
	for p in PERSONAJES:
		if miembros.all(func(m): return m.get("personaje", "") != p):
			return p
	return PERSONAJES[0]


## Invita amigos con la ventana de Steam (Shift+Tab).
func invitar() -> void:
	if steam_listo and _lobby_id != 0:
		_steam.activateGameOverlayInviteDialog(_lobby_id)


func es_anfitrion() -> bool:
	return activa and multiplayer.is_server()


func mi_id() -> int:
	return multiplayer.get_unique_id()


## Puesto de un jugador de la sala (0 a 3), o −1 si no está.
func puesto_de(id: int) -> int:
	for i in miembros.size():
		if miembros[i].id == id:
			return i
	return -1


## Mi puesto en la partida online (0 = el anfitrión).
func puesto_local() -> int:
	return maxi(puesto_de(mi_id()), 0)


## Nombre del humano de un puesto, o "" si lo juega la IA.
func nombre_de_puesto(puesto: int) -> String:
	return str(miembros[puesto].nombre) if puesto < miembros.size() else ""


# ---------------------------------------------------------------- Partida

## ANFITRIÓN, botón EMPEZAR: primero la selección de personaje, de a uno. Al terminar, ella llama a terminar_seleccion().
func empezar() -> void:
	if not es_anfitrion() or en_partida:
		return
	_a_la_seleccion.rpc(miembros, cancha_sala)


@rpc("authority", "call_local", "reliable")
func _a_la_seleccion(lista: Array, cancha: String) -> void:
	miembros = lista
	cancha_sala = cancha
	en_partida = true
	listos = []
	get_tree().paused = false
	GameManager.cambiar_con_carga(ESCENA_SELECCION, "Elige tu jugador")


## ANFITRIÓN: ya eligieron todos (personajes por puesto): a las dominadas o a la partida.
func terminar_seleccion(personajes: Dictionary) -> void:
	for puesto in personajes:
		miembros[puesto].personaje = personajes[puesto]
	# sin dominadas, el arquero que parte se sortea (uno para todos los PC)
	_partir(dominadas_sala, -1 if dominadas_sala else randi() % GameManager.PUESTOS)


## ANFITRIÓN: arma la partida para todos ("Al azar" se sortea aquí, una cancha para todos).
func _partir(con_dominadas: bool, al_arco := -1) -> void:
	var cancha: String = cancha_sala
	if cancha == "" or not cancha in GameManager.canchas_disponibles():
		cancha = GameManager.canchas_disponibles().pick_random()
	_empezar.rpc({"cancha": cancha, "modo": modo_sala, "pelota": pelota_sala, "miembros": miembros,
			"perdedor": GameManager.perdedor, "dominadas": con_dominadas, "al_arco": al_arco})


## Revancha (desde la pausa o la pantalla final): la misma sala, de nuevo.
func reiniciar() -> void:
	if es_anfitrion() and en_partida:
		_sacar_a_los_que_se_fueron()
		_partir(false)


## ANFITRIÓN: cambia a todos de pantalla (castigo, u otra partida con ese puesto al arco). Lo llama GameManager:
## devuelve true si la partida es online (entonces GameManager no hace nada más: llega por aquí a todos, él incluido).
func mandar_a_todos(que: String, puesto: int) -> bool:
	if not en_partida or _aplicando:
		return false
	if es_anfitrion():
		_ir.rpc(que, puesto)
	return true


@rpc("authority", "call_local", "reliable")
func _ir(que: String, puesto: int) -> void:
	listos = []
	_aplicando = true
	match que:
		"partida":
			GameManager.empezar_con_arquero(puesto)
		"patadas":
			GameManager.ir_a_patadas(puesto)
		"paredon":
			GameManager.ir_al_paredon(puesto)
	_aplicando = false


## ANFITRIÓN: todos de vuelta a la sala, sin cortar la conexión, para armar otra partida (o invitar a más amigos).
func volver_a_la_sala() -> void:
	if not es_anfitrion():
		return
	_sacar_a_los_que_se_fueron()
	_a_la_sala.rpc(miembros)


@rpc("authority", "call_local", "reliable")
func _a_la_sala(lista: Array) -> void:
	miembros = lista
	en_partida = false
	listos = []
	aviso = "De vuelta en la sala. " + ("Cuando estén listos, EMPEZAR." if es_anfitrion() else "Espera a que el anfitrión empiece.")
	GameManager.limpiar_partida()
	get_tree().paused = false
	GameManager.cambiar_con_carga(ESCENA_SALA, "Volviendo a la sala")


@rpc("authority", "call_local", "reliable")
func _empezar(config: Dictionary) -> void:
	miembros = config.miembros
	en_partida = true
	listos = []
	var perdedor: int = config.get("perdedor", -1)
	GameManager.limpiar_partida()
	GameManager.perdedor = perdedor  # en la revancha, el que perdió lleva su etiqueta
	GameManager.cancha = config.cancha
	GameManager.modo = config.modo
	GameManager.pelota = config.get("pelota", "Clásica")
	GameManager.personajes_al_azar = false  # cada uno en su puesto, igual en todos los PC
	var humanos := []
	for puesto in GameManager.PUESTOS:
		GameManager.apariencias.append({"personaje_kurt": personaje_de(puesto)})  # el elegido en la sala
		if puesto < miembros.size():
			var mio: bool = int(miembros[puesto].id) == mi_id()
			humanos.append({"prefijo": "p1_", "mando": _mi_mando() if mio else -1, "red": int(miembros[puesto].id)})
		else:
			humanos.append({})  # lo juega la IA
	GameManager.empieza_al_arco = config.get("al_arco", -1)
	if config.get("dominadas", false):
		GameManager.ir_a_dominadas_online(humanos)
	else:
		GameManager.empezar_partida(humanos)


## El mando de este PC: el primero conectado (no siempre es el 0: depende de cómo Windows o Steam los numeran).
func _mi_mando() -> int:
	var mandos := Input.get_connected_joypads()
	return mandos[0] if not mandos.is_empty() else 0


## INVITADO: ya cargó la cancha (el anfitrión espera a todos antes de partir).
func avisar_listo() -> void:
	if not es_anfitrion():
		_listo.rpc_id(1)


@rpc("any_peer", "reliable")
func _listo() -> void:
	listos.append(multiplayer.get_remote_sender_id())
	if partida != null:
		partida.revisar_listos()


## Sale de la sala o de la partida (al volver al menú). Si es el anfitrión, la sala se cierra para todos.
func salir() -> void:
	if _lobby_id != 0 and steam_listo:
		_steam.leaveLobby(_lobby_id)
	_lobby_id = 0
	if multiplayer.multiplayer_peer != null and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	activa = false
	en_partida = false
	miembros = []
	listos = []
	GameManager.personajes_al_azar = true


## Se cortó la conexión: avisa y, si estabas jugando, vuelve a la sala ONLINE.
func _cortar(motivo: String) -> void:
	var jugando := en_partida
	salir()
	aviso = motivo
	estado_cambio.emit(motivo)
	miembros_cambiaron.emit()
	if jugando:
		get_tree().paused = false
		get_tree().change_scene_to_file(ESCENA_SALA)


# ---------------------------------------------------------------- Mensajes del partido (los usa red_partida.gd)

## INVITADO → ANFITRIÓN: los botones de este ciclo.
func enviar_entrada(paquete: Dictionary) -> void:
	if activa:
		_entrada.rpc_id(1, paquete)


@rpc("any_peer", "unreliable_ordered")
func _entrada(paquete: Dictionary) -> void:
	if partida != null and partida.has_method("recibir_entrada"):
		partida.recibir_entrada(multiplayer.get_remote_sender_id(), paquete)


## ANFITRIÓN → INVITADOS: la foto del partido (posiciones y estados).
func enviar_foto(foto: PackedFloat32Array) -> void:
	_foto.rpc(foto)


@rpc("authority", "unreliable_ordered")
func _foto(foto: PackedFloat32Array) -> void:
	if partida != null and partida.has_method("recibir_foto"):
		partida.recibir_foto(foto)


## ANFITRIÓN → INVITADOS: la foto de un minijuego (red_minijuego.gd): posiciones y lo que muestra su pantalla.
func enviar_foto_minijuego(foto: PackedFloat32Array, estado: Dictionary) -> void:
	_foto_minijuego.rpc(foto, estado)


@rpc("authority", "unreliable_ordered")
func _foto_minijuego(foto: PackedFloat32Array, estado: Dictionary) -> void:
	if partida != null and partida.has_method("recibir_foto_minijuego"):
		partida.recibir_foto_minijuego(foto, estado)


## INVITADO → ANFITRIÓN: un pedido que no se puede perder (la selección de personaje: "mover" o "elegir").
func pedir(que: String, valor: int) -> void:
	if es_anfitrion():
		partida.recibir_pedido(mi_id(), que, valor)
	elif activa:
		_pedido.rpc_id(1, que, valor)


@rpc("any_peer", "reliable")
func _pedido(que: String, valor: int) -> void:
	if partida != null and partida.has_method("recibir_pedido"):
		partida.recibir_pedido(multiplayer.get_remote_sender_id(), que, valor)


## ANFITRIÓN → INVITADOS: un aviso (señal) que tiene que repetirse en los invitados.
func enviar_aviso(ruta: String, senal: String, argumentos: Array) -> void:
	_aviso.rpc(ruta, senal, argumentos)


@rpc("authority", "reliable")
func _aviso(ruta: String, senal: String, argumentos: Array) -> void:
	if partida != null:
		partida.recibir_aviso(ruta, senal, argumentos)
