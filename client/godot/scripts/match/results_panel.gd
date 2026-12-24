class_name ResultsPanel
extends PanelContainer
## Winner and ranking after a match, with rematch and lobby actions for the host.

signal leave_requested

var _title: Label
var _table: GridContainer
var _host_actions: HBoxContainer
var _waiting: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size.x = 640
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 16)
	add_child(rows)
	_title = UiKit.label("", 42, UiKit.RED)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_title)
	_table = GridContainer.new()
	_table.add_theme_constant_override(&"h_separation", 24)
	rows.add_child(_table)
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
	_title.text = tr("results.draw") if names.is_empty() else tr("results.wins") % ", ".join(names)
	for child: Node in _table.get_children():
		child.queue_free()
	_fill_table(results)


func _fill_table(results: Dictionary) -> void:
	_table.columns = 2
	for player: Dictionary in results["players"]:
		_table.add_child(UiKit.label("%d." % int(player["placement"]), 24))
		var title := UiKit.label(player["name"], 24, GameData.player_color(int(player["slot"])).darkened(0.25))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_table.add_child(title)
