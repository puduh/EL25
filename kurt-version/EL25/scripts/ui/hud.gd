class_name HUD
extends CanvasLayer
## Marcador y avisos. SOLO escucha señales del MatchManager: nunca decide nada.
## Estilo callejero: paneles inclinados, amarillo/negro, letras con borde.

@export var match_ref: MatchManager
@export var camera_ref: CameraDirector

const YELLOW := Color(1.0, 0.82, 0.12)
const RED := Color(0.95, 0.25, 0.2)
const DARK := Color(0.05, 0.05, 0.06, 0.82)

var _score: Label
var _target: Label
var _bar: ProgressBar
var _keeper: Label
var _next: Label
var _burn: Label
var _banner: Label
var _cam: Label
var _final: PanelContainer
var _final_text: Label
var _final_buttons: HBoxContainer


func _ready() -> void:
	GameManager.notice.connect(func(t: String) -> void: _on_announce(t, &"info"))
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- marcador (arriba a la izquierda)
	var panel := _panel(DARK, -0.12)
	panel.position = Vector2(28, 22)
	root.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var title := _label("EL 25  ·  " + String(Court.info(GameManager.court_id).short), 16, YELLOW)
	vb.add_child(title)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	_score = _label("0", 64, Color.WHITE)
	hb.add_child(_score)
	_target = _label(" / 25", 30, Color(1, 1, 1, 0.7))
	_target.size_flags_vertical = Control.SIZE_SHRINK_END
	hb.add_child(_target)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(250, 12)
	_bar.show_percentage = false
	_bar.max_value = 25
	var fill := StyleBoxFlat.new()
	fill.bg_color = YELLOW
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.15)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", bg)
	vb.add_child(_bar)
	_keeper = _label("Al arco: —", 22, Color.WHITE)
	vb.add_child(_keeper)

	# --- valores del próximo gol (arriba a la derecha)
	var p2 := _panel(DARK, -0.12)
	p2.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p2.position = Vector2(-470, 22)
	root.add_child(p2)
	var vb2 := VBoxContainer.new()
	p2.add_child(vb2)
	_next = _label("", 18, Color.WHITE)
	vb2.add_child(_next)
	_burn = _label("QUEMAR: desde 15", 18, Color(1, 1, 1, 0.6))
	vb2.add_child(_burn)

	# --- aviso grande al centro
	_banner = _label("", 54, YELLOW)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.position = Vector2(-700, 150)
	_banner.size = Vector2(1400, 80)
	_banner.pivot_offset = Vector2(700, 40)
	root.add_child(_banner)

	# --- ayuda de controles (abajo a la izquierda) y modo de cámara
	var help := _label("Mover WASD · Pase J · Tiro K · Centro L · Taco I · Pedir ESPACIO · Correr SHIFT · Arquero: J = atajar (a tiempo), I + dir = estirada, K mantenido = quemar · Cámara C (girar: mouse o Q/E) · IA F2 · Gráficos F3 · FPS F4 · Pantalla F11 · Pausa Esc · Reiniciar R", 15, Color(1, 1, 1, 0.75))
	help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help.position = Vector2(24, -40)
	root.add_child(help)
	_cam = _label("", 16, YELLOW)
	_cam.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_cam.position = Vector2(-250, -110)
	root.add_child(_cam)

	# --- pantalla final
	_final = _panel(Color(0, 0, 0, 0.85), -0.08)
	_final.set_anchors_preset(Control.PRESET_CENTER)
	_final.position = Vector2(-420, -40)
	_final.custom_minimum_size = Vector2(840, 0)
	_final.visible = false
	root.add_child(_final)
	_final_text = _label("", 30, Color.WHITE)
	_final_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 14)
	_final.add_child(fv)
	fv.add_child(_final_text)
	# botones del final: Revancha (otra vez lo mismo) · Menú
	_final_buttons = HBoxContainer.new()
	_final_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_final_buttons.add_theme_constant_override("separation", 24)
	fv.add_child(_final_buttons)
	var again := StreetUI.button("REVANCHA", 28, 300)
	again.pressed.connect(GameManager.restart_match)
	_final_buttons.add_child(again)
	var menu := StreetUI.button("MENÚ", 28, 220)
	menu.pressed.connect(func() -> void: GameManager.go_to_menu())
	_final_buttons.add_child(menu)

	# menú de pausa (Esc / Start)
	add_child(PauseMenu.new())

	if match_ref:
		match_ref.score_changed.connect(_on_score)
		match_ref.keeper_changed.connect(_on_keeper)
		match_ref.announce.connect(_on_announce)
		match_ref.match_finished.connect(_on_finished)
		match_ref.penitence_finished.connect(_on_penitence_finished)
		match_ref.burn_state_changed.connect(_on_burn)
	_on_score(0, 25, 0, "")


func _process(_delta: float) -> void:
	if camera_ref:
		_cam.text = camera_ref.mode_name() + "  (C)\nIA: " + (match_ref.ai_settings.display_name if match_ref and match_ref.ai_settings else "") + "  (F2)\nGráficos: " + GameManager.QUALITY_NAMES[GameManager.graphics_quality] + "  (F3)"


func _on_score(score: int, target: int, _points: int, _label_txt: String) -> void:
	_score.text = str(score)
	_target.text = " / %d" % target
	_bar.max_value = target
	create_tween().tween_property(_bar, "value", score, 0.4)
	if match_ref and match_ref.rules_engine:
		var e := match_ref.rules_engine
		_next.text = "Gol +%d  ·  Cabeza/Volea/Caño +%d  ·  Chilena: GANA" % [
			e.points_for(RuleEngine.GoalType.NORMAL), e.points_for(RuleEngine.GoalType.HEADER)]
		_burn.text = "QUEMAR: desde %d" % match_ref.rules.burn_from_score


func _on_keeper(keeper_name: String, is_human: bool) -> void:
	_keeper.text = "Al arco: " + ("¡TÚ!" if is_human and GameManager.human_count() <= 1 else keeper_name)
	_keeper.label_settings.font_color = RED if is_human else Color.WHITE


func _on_burn(active: bool) -> void:
	_burn.text = "¡QUEMAR ACTIVO!" if active else "QUEMAR: desde %d" % match_ref.rules.burn_from_score
	_burn.label_settings.font_color = RED if active else Color(1, 1, 1, 0.6)


func _on_announce(text: String, kind: StringName) -> void:
	_banner.text = text
	var col := YELLOW
	match kind:
		&"swap", &"burn", &"auto":
			col = RED
		&"info":
			col = Color.WHITE
	_banner.label_settings.font_color = col
	_banner.modulate = Color(1, 1, 1, 1)
	_banner.scale = Vector2(1.35, 1.35)
	var tw := create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.6)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.4)


func _on_finished(loser_name: String, loser_is_human: bool) -> void:
	var who := "¡TÚ!" if loser_is_human and GameManager.human_count() <= 1 else loser_name
	if match_ref.penitence_running:
		# primero el paredón; la pantalla final aparece cuando termine
		_on_announce("¡LLEGARON A 25!  Pierde %s" % who, &"goal")
		return
	_show_final("¡LLEGARON A 25!\nPierde: %s (quedó al arco)" % who)


func _on_penitence_finished(loser_name: String, loser_is_human: bool, hits: int, shots: int) -> void:
	loser_is_human = loser_is_human and GameManager.human_count() <= 1  # con varios: se nombra (J2...)
	var who := "¡TÚ!" if loser_is_human else loser_name
	var how := "¡Lo esquivó todo!" if hits == 0 else ("Le dieron %d de %d pelotazos" % [hits, shots])
	if loser_is_human:
		how = "¡Esquivaste todo!" if hits == 0 else ("Te dieron %d de %d pelotazos" % [hits, shots])
	_show_final("¡LLEGARON A 25!\nPierde: %s · Paredón: %s" % [who, how])


func _show_final(text: String) -> void:
	_final.visible = true
	_final_text.text = text
	# suelta el mouse (en 3ª/1ª persona estaba atrapado) y deja listo "Revancha" para teclado o mando
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not GameManager.is_autoplay():
		(_final_buttons.get_child(0) as Button).grab_focus()


func _panel(color: Color, skew: float) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.skew = Vector2(skew, 0)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	sb.border_width_left = 6
	sb.border_color = YELLOW
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = maxi(4, size / 7)
	ls.outline_color = Color(0, 0, 0, 0.9)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
