# seleccion.gd — SELECCIÓN DE PERSONAJE ONLINE, de a UNO: después de EMPEZAR, los 6 personajes están parados en la cancha y
# cada jugador, por turno, elige el suyo (◀ ▶ y Elegir). Los demás ven en vivo cuál está mirando. No se repiten.
# Si a alguien se le acaba el tiempo (o se va), queda el que tenía marcado. Al final sigue a las dominadas o a la partida.
# LARGO (~260 líneas): turnos + pantalla. En la versión base: los turnos (anfitrión) en su propio script.
# El ANFITRIÓN lleva los turnos: los demás solo piden "mover" o "elegir" (GameManager.red.pedir) y muestran lo que él manda.
# Depende de: GameManager.red (systems/red.gd), kurt/ (personajes, StreetUI) y las canchas. No emite señales.
extends Node3D

const UI := preload("res://kurt/scripts/ui/street_ui.gd")
const PERSONAJE := "res://kurt/assets/characters/players/%s.glb"
const STREET_LOOK := preload("res://kurt/scripts/visual/street_look.gd")
const MODELO_KURT := preload("res://escenas/pruebas/jugador/modelo/modelo_kurt.gd")

## Segundos que tiene cada uno para elegir, y pausa (s) al final antes de seguir.
@export var segundos_por_turno: float = 20.0
@export var pausa_final: float = 1.8
## Segundos que el anfitrión espera a que todos carguen esta pantalla.
@export var espera_maxima: float = 20.0
## Separación entre personajes (m), su lugar en la cancha y cuánto da un paso adelante el que está marcado.
@export var separacion: float = 1.25
@export var lugar: Vector3 = Vector3(0.0, 0.25, 0.0)
@export var paso_adelante: float = 0.9

var _red: Node
var _munecos: Array = []
var _animadores: Array = []
var _placas: Array = []  # Label3D sobre cada personaje
var _titulo: Label
var _ayuda: Label
var _lista: VBoxContainer
var _reloj: Label
# Estado (lo lleva el anfitrión y lo copian los demás)
var _turno := -1  # puesto que elige; −1 = todavía no parte; 99 = listo
var _cursor := 0
var _elegidos := {}  # puesto → índice del personaje
var _queda := 0.0
var _espera := 0.0


func _ready() -> void:
	_red = GameManager.red
	_red.partida = self
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_armar_escena()
	_armar_pantalla()
	_mostrar()
	if _red.es_anfitrion():
		revisar_listos()
	else:
		_red.avisar_listo()


func _exit_tree() -> void:
	if _red.partida == self:
		_red.partida = null


# ---------------------------------------------------------------- Turnos (anfitrión)

func revisar_listos() -> void:
	if not _red.es_anfitrion() or _turno >= 0:
		return
	if _espera < espera_maxima:
		for miembro in _red.miembros:
			if int(miembro.id) != 0 and int(miembro.id) != _red.mi_id() and not int(miembro.id) in _red.listos:
				return
	_siguiente_turno()


func se_fue(_id: int) -> void:
	if _turno < 0:
		revisar_listos()
	elif _turno < _red.miembros.size() and int(_red.miembros[_turno].id) == 0:
		_siguiente_turno()


func _siguiente_turno() -> void:
	_turno += 1
	while _turno < _red.miembros.size() and int(_red.miembros[_turno].id) == 0:
		_turno += 1
	_queda = segundos_por_turno
	if _turno >= _red.miembros.size():
		_turno = 99
		_avisar()
		await get_tree().create_timer(pausa_final).timeout
		if is_inside_tree() and _red.activa:
			var personajes := {}
			for puesto in _elegidos:
				personajes[puesto] = _red.PERSONAJES[_elegidos[puesto]]
			_red.terminar_seleccion(personajes)
		return
	_cursor = _libre(_red.PERSONAJES.find(_red.personaje_de(_turno)), 0)
	_avisar()


## Desde "i", el primer personaje que nadie eligió, avanzando hacia "paso" (0 = parte por el mismo i).
func _libre(i: int, paso: int) -> int:
	var total: int = _red.PERSONAJES.size()
	i = wrapi(i + paso, 0, total)
	for _n in total:
		if not i in _elegidos.values():
			return i
		i = wrapi(i + (paso if paso != 0 else 1), 0, total)
	return i


## Alguien pidió moverse o elegir. Solo vale si es su turno.
func recibir_pedido(id: int, que: String, valor: int) -> void:
	if not _red.es_anfitrion() or _turno < 0 or _red.puesto_de(id) != _turno:
		return
	if que == "mover":
		_cursor = _libre(_cursor, signi(valor))
		_avisar()
	elif que == "elegir" and not _cursor in _elegidos.values():
		_elegidos[_turno] = _cursor
		_siguiente_turno()


func _avisar() -> void:
	_red.enviar_aviso("", "estado", [_turno, _cursor, _elegidos, _queda])
	_mostrar()


func recibir_aviso(_ruta: String, que: String, datos: Array) -> void:
	if que == "estado":
		_turno = datos[0]
		_cursor = datos[1]
		_elegidos = datos[2]
		_queda = datos[3]
		_mostrar()


func _process(delta: float) -> void:
	_queda = maxf(_queda - delta, 0.0)
	_reloj.text = "%d" % ceili(_queda) if _turno >= 0 and _turno != 99 else ""
	if _red.es_anfitrion():
		if _turno < 0:
			_espera += delta
			revisar_listos()
		elif _turno != 99 and _queda <= 0.0:
			recibir_pedido(int(_red.miembros[_turno].id), "elegir", 0)
	for i in _munecos.size():  # el marcado da un paso adelante
		var meta := lugar.z + (paso_adelante if _turno != 99 and _turno >= 0 and i == _cursor else 0.0)
		var m: Node3D = _munecos[i]
		m.position.z = lerpf(m.position.z, meta, 1.0 - exp(-8.0 * delta))


func _es_mi_turno() -> bool:
	return _turno >= 0 and _turno == _red.puesto_de(_red.mi_id())


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_left"):
		_pedir("mover", -1)
	elif evento.is_action_pressed("ui_right"):
		_pedir("mover", 1)
	elif evento.is_action_pressed("ui_accept") and not evento.is_echo():
		_pedir("elegir", 0)


func _pedir(que: String, valor: int) -> void:
	if _es_mi_turno():
		_red.pedir(que, valor)


# ---------------------------------------------------------------- Lo que se ve

func _armar_escena() -> void:
	var nombre: String = _red.cancha_sala if GameManager.CANCHAS.has(_red.cancha_sala) else "Barrio"
	var cancha: Node = load(GameManager.CANCHAS[nombre]).instantiate()
	for sobra in ["con_autos", "con_peatones", "muros_transparentes"]:
		cancha.set(sobra, false)
	cancha.name = "Cancha"
	add_child(cancha)
	var total: int = _red.PERSONAJES.size()
	for i in total:
		var m: Node3D = (load(PERSONAJE % _red.PERSONAJES[i]) as PackedScene).instantiate()
		add_child(m)
		m.position = lugar + Vector3((i - (total - 1) / 2.0) * separacion, 0, 0)
		STREET_LOOK.dress_character(m)
		var animador := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		animador.play(MODELO_KURT.respiracion(animador))
		animador.seek(randf() * 3.0, true)
		_munecos.append(m)
		_animadores.append(animador)
		var placa := Label3D.new()
		placa.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		placa.font = UI.FONT_TITLE
		placa.font_size = 64
		placa.outline_size = 18
		placa.pixel_size = 0.0033
		placa.position = Vector3(0, 2.05, 0)
		m.add_child(placa)
		_placas.append(placa)
	var camara := Camera3D.new()
	camara.fov = 38.0
	add_child(camara)
	camara.look_at_from_position(lugar + Vector3(0, 1.7, 7.4), lugar + Vector3(0, 1.0, 0))
	camara.make_current()


func _armar_pantalla() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	var arriba := UI.column(0)
	arriba.set_anchors_preset(Control.PRESET_TOP_WIDE)
	arriba.offset_top = 22
	arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(arriba)
	_titulo = UI.title("", 46, UI.YELLOW)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arriba.add_child(_titulo)
	_ayuda = UI.label("", 22, UI.TEXT, UI.FONT_UI)
	_ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arriba.add_child(_ayuda)
	_reloj = UI.title("", 44)
	_reloj.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_reloj.position = Vector2(-110, 24)
	capa.add_child(_reloj)
	var abajo := HBoxContainer.new()  # botones con el mouse (con teclado o mando: flechas y Enter o A)
	abajo.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	abajo.offset_top = -92
	abajo.offset_bottom = -30
	abajo.alignment = BoxContainer.ALIGNMENT_CENTER
	abajo.add_theme_constant_override("separation", 18)
	capa.add_child(abajo)
	for b in [["◀", "mover", -1, 90.0], ["ELEGIR", "elegir", 0, 260.0], ["▶", "mover", 1, 90.0]]:
		var boton := UI.button(b[0], 30, b[3])
		boton.focus_mode = Control.FOCUS_NONE  # así las flechas mueven los personajes y no los botones
		boton.alignment = HORIZONTAL_ALIGNMENT_CENTER
		boton.pressed.connect(_pedir.bind(b[1], b[2]))
		abajo.add_child(boton)
	abajo.name = "Botones"
	abajo.set_meta("solo_mi_turno", true)
	_lista = UI.column(2)
	_lista.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_lista.position = Vector2(40, -150)
	_lista.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_lista)
	_botones = abajo


var _botones: Control


func _mostrar() -> void:
	_botones.visible = _es_mi_turno()
	if _turno < 0:
		_titulo.text = "ELIGE TU JUGADOR"
		_ayuda.text = "Esperando a todos…"
	elif _turno == 99:
		_titulo.text = "¡LISTOS!"
		_ayuda.text = "A la cancha"
	else:
		var quien: String = _red.nombre_de_puesto(_turno).to_upper()
		_titulo.text = "TE TOCA: ELIGE TU JUGADOR" if _es_mi_turno() else "ELIGE %s" % quien
		_ayuda.text = "◀ ▶ para cambiar   ·   Enter o A para elegir" if _es_mi_turno() else "Espera tu turno: pasan de a uno"
	for i in _placas.size():
		var placa: Label3D = _placas[i]
		var dueno := -1
		for puesto in _elegidos:
			if _elegidos[puesto] == i:
				dueno = puesto
		var nombre: String = str(_red.PERSONAJES[i]).to_upper()
		placa.text = nombre if dueno < 0 else "%s\n%s" % [_red.nombre_de_puesto(dueno).to_upper().left(12), nombre]
		var marcado: bool = i == _cursor and _turno >= 0 and _turno != 99
		placa.modulate = UI.PLAYER_COLORS[dueno] if dueno >= 0 else (UI.PLAYER_COLORS[_turno] if marcado else Color(1, 1, 1, 0.75))
		var festeja: bool = dueno >= 0
		var animador: AnimationPlayer = _animadores[i]
		if festeja and not animador.has_meta("festejo") and animador.has_animation("celebrate"):
			animador.set_meta("festejo", true)
			animador.play("celebrate", 0.15)
			animador.queue("el25/respirar")
	for hijo in _lista.get_children():
		hijo.queue_free()
	for puesto in _red.miembros.size():
		if int(_red.miembros[puesto].id) == 0:
			continue
		var estado := "elige ahora" if puesto == _turno else ("esperando" if not _elegidos.has(puesto) else str(_red.PERSONAJES[_elegidos[puesto]]).capitalize())
		_lista.add_child(UI.label("%d.  %s  ·  %s" % [puesto + 1, _red.nombre_de_puesto(puesto).to_upper(), estado], 22, UI.PLAYER_COLORS[puesto], UI.FONT_UI))
