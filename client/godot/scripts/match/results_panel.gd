class_name ResultsPanel
extends Control
## Winner and ranking after a match, with rematch and lobby actions for the host.

signal leave_requested

const FRAME := Rect2(280, 130, 1040, 740)

var _title: PanelContainer
## The winners, celebrating.
var _podium := HBoxContainer.new()
var _table: GridContainer
var _duration: Label
var _host_actions: HBoxContainer
var _waiting: Label
var _unlocked := VBoxContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.place(UiKit.panel(ArtBox.frame(UiKit.CREAM)), FRAME))
	_title = UiKit.plate("title_ribbon", "", 40, Color("fbe3ae"), 150.0)
	add_child(_title)
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override(&"separation", 10)
	add_child(UiKit.place(rows, FRAME.grow_individual(-44, -72, -44, -34)))
	_podium.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(_podium)
	var back := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND_DARK, 12, 2, 12))
	rows.add_child(back)
	_table = GridContainer.new()
	_table.add_theme_constant_override(&"h_separation", 22)
	_table.add_theme_constant_override(&"v_separation", 3)
	back.add_child(_table)
	_duration = UiKit.label("", 17, UiKit.BROWN)
	_duration.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_duration)
	_waiting = UiKit.heading(tr("results.wait"), 21)
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_waiting)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 18)
	rows.add_child(actions)
	_host_actions = HBoxContainer.new()
	_host_actions.add_theme_constant_override(&"separation", 18)
	_host_actions.add_child(_action("results.rematch", func() -> void: Net.send_start(), "pointed_gold"))
	_host_actions.add_child(_action("results.lobby", func() -> void: Net.send_return_to_lobby(), "pointed_blue"))
	actions.add_child(_host_actions)
	actions.add_child(_action("lobby.leave", leave_requested.emit, "button_red"))
	add_child(UiKit.place(_unlocked, Rect2(20, 150, 250, 600)))


func _action(key: String, action: Callable, piece: String) -> Button:
	var button := UiKit.button(tr(key), action, piece)
	button.custom_minimum_size = Vector2(250, 58)
	return button


## Medals beside the panel for what this match completed.
func show_unlocked(ids: Array) -> void:
	for definition: Dictionary in GameData.achievements():
		if not ids.has(definition["id"]):
			continue
		var card := UiKit.panel(UiKit.box(Color("ffe9a8"), UiKit.GOLD, 12, 4, 10))
		var rows := VBoxContainer.new()
		card.add_child(rows)
		rows.add_child(UiKit.art("medal_%s" % definition["group"], Vector2(92, 92)))
		for line: Label in [UiKit.label(tr("results.unlocked"), 16), UiKit.heading(tr("achievement.%s" % definition["id"]), 21)]:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rows.add_child(line)
		_unlocked.add_child(card)
	Sound.play_interface("ready")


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
			var winner := CharacterPreview.new(Vector2(180, 170), 3.0)
			winner.show_character(player["character"], CharacterView.Gesture.VICTORY)
			_podium.add_child(winner)
	var text := tr("results.draw")
	if not names.is_empty():
		text = tr("results.wins" if names.size() == 1 else "results.team_wins") % ", ".join(names)
	var title: Label = _title.get_node("Text")
	title.text = text
	title.add_theme_font_size_override(&"font_size", 40 if text.length() < 26 else 26)
	_title.size = Vector2(maxf(_title.get_combined_minimum_size().x, 640.0), 128)
	_title.position = Vector2(800.0 - _title.size.x / 2.0, 66)
	for child: Node in _table.get_children():
		child.queue_free()
	_fill_table(results)


func _fill_table(results: Dictionary) -> void:
	_table.columns = 8
	for heading: String in ["", "", "eliminations", "deaths", "lives", "accuracy", "arrows", "falls"]:
		_table.add_child(_cell(tr("results.%s" % heading) if not heading.is_empty() else "", 16, UiKit.BROWN))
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
