class_name ParticipantManager
extends Node
## Crea a los participantes según la configuración y lleva quién es el arquero.

signal keeper_changed(new_keeper: Player, old_keeper: Player)

@export var player_scene: PackedScene
@export var players_root: Node3D

var players: Array[Player] = []
var keeper: Player = null


func spawn(config: MatchConfig, match_ref: Node, ball: Ball, autoplay: bool) -> void:
	for i in config.participants.size():
		var slot: ParticipantSlot = config.participants[i]
		var p := player_scene.instantiate() as Player
		p.data = slot.character
		p.participant_id = i
		p.display_name = slot.character.display_name
		p.name = "P%d_%s" % [i, slot.character.display_name]
		p.match_ref = match_ref
		p.ball = ball
		p.setup_rng(1000 + i * 31)
		var human := slot.control == ParticipantSlot.ControlType.HUMAN and not autoplay
		p.is_human = human
		if human:
			p.human_slot = slot.input_slot
			if GameManager.human_count() > 1:
				p.display_name = "%s (J%d)" % [p.display_name, slot.input_slot + 1]
			var hc := HumanController.new()
			hc.slot = slot.input_slot
			hc.uses_mouse = InputManager.slot_uses_mouse(slot.input_slot)
			hc.name = "Control"
			p.controller = hc
			p.add_child(hc)
		else:
			var ai := AIController.new()
			ai.skill = slot.ai_skill
			ai.boldness = slot.ai_boldness
			ai.name = "Control"
			p.controller = ai
			p.add_child(ai)
		players_root.add_child(p)
		players.append(p)


func set_keeper(p: Player) -> void:
	var old := keeper
	if old:
		old.role = Player.Role.FIELD
		old.holding_ball = false
		old.refresh_markers()
	keeper = p
	p.role = Player.Role.KEEPER
	p.refresh_markers()
	keeper_changed.emit(p, old)


func by_id(id: int) -> Player:
	for p in players:
		if p.participant_id == id:
			return p
	return null


func field_players() -> Array[Player]:
	var out: Array[Player] = []
	for p in players:
		if p.role == Player.Role.FIELD:
			out.append(p)
	return out
