class_name ResultsPanel
extends PanelContainer
## Winner and ranking after a match, with rematch and lobby actions for the host.

signal leave_requested

var _title: Label
## The winners, celebrating.
var _podium := HBoxContainer.new()
var _table: GridContainer
var _duration: Label
var _host_actions: HBoxContainer
var _waiting: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size.x = 860
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 16)
	add_child(rows)
	_title = UiKit.label("", 42, UiKit.RED)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	_podium.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(_podium)
	_table = GridContainer.new()
	_table.add_theme_constant_override(&"h_separation", 24)
	rows.add_child(_table)
	_duration = UiKit.label("", 16, UiKit.WOOD_DARK)
	_duration.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_duration)
	_host_actions = HBoxContainer.new()
	_host_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_host_actions.add_child(UiKit.tint(UiKit.button(tr("results.rematch"), func() -> void: Net.send_start()), UiKit.GREEN))
	_host_actions.add_child(UiKit.button(tr("results.lobby"), func() -> void: Net.send_return_to_lobby()))
	rows.add_child(_host_actions)
	_waiting = UiKit.label(tr("results.wait"), 20)
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_waiting)
	var leave := UiKit.button(tr("lobby.leave"), leave_requested.emit)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(leave)


func set_host(is_host: bool) -> void:
	_host_actions.visible = is_host
	_waiting.visible = not is_host


func show_results(results: Dictionary) -> void:
	var names: Array[String] = []
	for player: Dictionary in results["players"]:
		if results["winners"].has(player["slot"]):
			names.append(player["name"])
	for child: Node in _podium.get_children():
		child.queue_free()
	for player: Dictionary in results["players"]:
		if results["winners"].has(player["slot"]):
			var winner := CharacterPreview.new(Vector2(110, 118), 1.45)
			winner.show_character(player["character"], _color_of(player), CharacterView.Gesture.VICTORY)
			_podium.add_child(winner)
	if names.is_empty():
		_title.text = tr("results.draw")
	else:
		_title.text = tr("results.wins" if names.size() == 1 else "results.team_wins") % ", ".join(names)
	for child: Node in _table.get_children():
		child.queue_free()
	_fill_table(results)


func _fill_table(results: Dictionary) -> void:
	_table.columns = 8
	for heading: String in ["", "", "eliminations", "deaths", "lives", "accuracy", "arrows", "falls"]:
		_table.add_child(_cell(tr("results.%s" % heading) if not heading.is_empty() else "", 16, UiKit.WOOD_DARK))
	for player: Dictionary in results["players"]:
		var fired := int(player["arrowsFired"])
		var accuracy := "%d%%" % roundi(100.0 * player["arrowsHit"] / fired) if fired > 0 else "–"
		_table.add_child(_cell("%d." % int(player["placement"]), 22))
		var title := UiKit.label(player["name"], 22, _color_of(player).darkened(0.25))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_table.add_child(title)
		for value: String in [
			str(int(player["eliminations"])), str(int(player["deaths"])), str(int(player["lives"])), accuracy, str(fired), str(int(player["falls"]))
		]:
			_table.add_child(_cell(value, 20))
	_duration.text = tr("results.duration") % [int(results["durationSeconds"]) / 60, int(results["durationSeconds"]) % 60]


func _color_of(player: Dictionary) -> Color:
	var team := int(player["team"])
	return GameData.team_color(team) if team >= 0 else GameData.player_color(int(player["slot"]))


func _cell(text: String, font_size: int, color: Color = UiKit.INK) -> Label:
	var cell := UiKit.label(text, font_size, color)
	cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return cell
