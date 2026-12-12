# aviso_dominar.gd — (mixto-kurt) Cuadro "CÓMO DOMINAR" que aparece antes del primer turno de cada jugador humano en el
# minijuego de dominadas, con SUS teclas (o los botones de su mando, leídos del Mapa de entrada). Se cierra cuando ese
# jugador suelta Dominar (al soltar, para que ese mismo apretón no le pegue a la pelota) y avisa con "listo".
# Lo crea minijuego_dominadas.gd (mostrar()). Estilo "Barrio Pro" (kurt/scripts/ui/street_ui.gd). Solo se ve; no cambia el juego.
# Señales: listo (el jugador cerró el cuadro).
extends CanvasLayer

signal listo

const NOMBRES_MANDO := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "SELECT", JOY_BUTTON_START: "START"}

var _prefijo := "p1_"
var _mando := -1


## Arma el cuadro para ese jugador: nombre ("PLAYER 1"), prefijo de sus acciones ("p1_"), su mando (−1 = teclado) y su color.
func mostrar(nombre: String, prefijo: String, mando: int, color: Color) -> void:
	_prefijo = prefijo
	_mando = mando
	layer = 20
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.55)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)
	var caja := StreetUI.panel()
	caja.custom_minimum_size = Vector2(640, 0)
	centro.add_child(caja)
	var columna := StreetUI.column(10)
	caja.add_child(columna)
	columna.add_child(StreetUI.label(nombre, 22, color, StreetUI.FONT_UI))
	columna.add_child(StreetUI.title("CÓMO DOMINAR", 46))
	var dominar := _tecla("dominar")
	var mover := "el stick izquierdo" if _mando >= 0 else _teclas_mover()
	for linea in [
			"1.  Aprieta y suelta %s: la pelota sube desde el piso." % dominar,
			"2.  Cuando venga bajando, vuelve a soltar %s antes de que toque el piso." % dominar,
			"3.  Mantén %s un poco antes de soltar para que suba más alto." % dominar,
			"4.  Muévete con %s para quedar debajo: después de cada toque se desvía." % mover,
			"Mientras más limpio el toque, menos se desvía la pelota.",
			"El que haga MENOS toques va al arco."]:
		var texto := StreetUI.label(linea, 21, StreetUI.TEXT if linea.begins_with("El que") == false else StreetUI.YELLOW)
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texto.custom_minimum_size = Vector2(580, 0)
		columna.add_child(texto)
	var pie := HBoxContainer.new()
	pie.alignment = BoxContainer.ALIGNMENT_END
	pie.add_child(StreetUI.hint(dominar, "Aprieta y suelta para empezar", 20))
	columna.add_child(pie)


func _input(evento: InputEvent) -> void:
	if not evento.is_action_released(_prefijo + "dominar"):
		return
	if evento is InputEventJoypadButton and _mando >= 0 and evento.device != _mando:
		return
	get_viewport().set_input_as_handled()
	listo.emit()
	queue_free()


## Nombre de la tecla (o botón del mando) de una acción de este jugador: "K", "A"...
func _tecla(accion: String) -> String:
	for evento in InputMap.action_get_events(_prefijo + accion):
		if _mando >= 0 and evento is InputEventJoypadButton:
			return NOMBRES_MANDO.get(evento.button_index, "botón %d" % evento.button_index)
		if _mando < 0 and evento is InputEventKey:
			return _nombre_tecla(evento)
	return accion.capitalize()


## Las cuatro teclas de moverse, ej. "W A S D".
func _teclas_mover() -> String:
	var teclas: Array = []
	for accion in ["adelante", "izquierda", "atras", "derecha"]:
		for evento in InputMap.action_get_events(_prefijo + accion):
			if evento is InputEventKey:
				teclas.append(_nombre_tecla(evento))
				break
	return " ".join(teclas) if not teclas.is_empty() else "las flechas"


static func _nombre_tecla(evento: InputEventKey) -> String:
	var codigo := evento.keycode
	if codigo == KEY_NONE:
		codigo = DisplayServer.keyboard_get_keycode_from_physical(evento.physical_keycode)
	return OS.get_keycode_string(codigo)
