class_name Lobby
extends Control
## Waiting room: code, seats, rules, readiness and start.

var _cards: Array[PlayerCard] = []
var _rules: RulesPanel
var _code: Label
## Shows the biome of the chosen map.
var _backdrop := ArenaBackdrop.new()
var _copy: Button
var _main_action: Button
var _team_action: Button
var _status: Label
var _shown_settings := ""
var _shown_editable := false


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	add_child(_backdrop)
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 28)
	columns.add_theme_constant_override(&"separation", 24)
	add_child(columns)
	columns.add_child(_build_seats())
	columns.add_child(_build_rules())

	Net.state_changed.connect(_refresh)
	Net.notice.connect(func(reason: String) -> void: _status.text = tr(reason))
	Net.left.connect(_on_left)
	Sound.set_mood(SoundDirector.Mood.CALM)
	_refresh()
	_main_action.grab_focus.call_deferred()


func _build_seats() -> Control:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 16)

	var header := PanelContainer.new()
	var row := HBoxContainer.new()
	header.add_child(row)
	row.add_child(UiKit.label(tr("lobby.code"), 24))
	_code = UiKit.label(Net.code(), 46, UiKit.RED)
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_code)
	_copy = UiKit.button(tr("lobby.copy"), _copy_code)
	row.add_child(_copy)
	column.add_child(header)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 14)
	for slot: int in int(GameData.protocol()["limits"]["maxPlayers"]):
		var card := PlayerCard.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.character_changed.connect(func(id: String) -> void:
			Settings.character = id
			Settings.save()
			Net.send_profile(Settings.profile())
		)
		_cards.append(card)
		grid.add_child(card)
	column.add_child(grid)

	_status = UiKit.banner(tr("lobby.share"), 20)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_status)
	column.add_child(UiKit.banner(tr("lobby.controls"), 16))

	var actions := HBoxContainer.new()
	actions.add_child(UiKit.tint(UiKit.button(tr("lobby.leave"), _leave), UiKit.RED))
	_team_action = UiKit.button(tr("lobby.change_team"), func() -> void: Net.send_team(1 - int(Net.me().team)))
	actions.add_child(_team_action)
	_main_action = UiKit.tint(UiKit.button("", _act), UiKit.GREEN)
	_main_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_action.add_theme_font_size_override(&"font_size", 30)
	actions.add_child(_main_action)
	column.add_child(actions)
	return column


func _build_rules() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 470
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	rows.add_child(UiKit.label(tr("lobby.rules"), 28))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	_rules = RulesPanel.new()
	_rules.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules.changed.connect(func(patch: Dictionary) -> void:
		Net.send_settings(patch)
		_shown_settings = ""
	)
	scroll.add_child(_rules)
	rows.add_child(UiKit.label(tr("lobby.host_decides"), 15, Color(UiKit.INK, 0.7)))
	return panel


func _refresh() -> void:
	var state := Net.state()
	var me := Net.me()
	if state == null or me == null:
		return
	if state.phase != "lobby":
		Scenes.open(self, Scenes.MATCH)
		return
	var by_slot := {}
	for id: String in state.players:
		by_slot[state.players[id].slot] = id
	var limit := int(Net.settings()["maxPlayers"])
	var teams: bool = Net.settings()["mode"] == "team_battle"
	_team_action.visible = teams
	for slot: int in _cards.size():
		if by_slot.has(slot):
			var id: String = by_slot[slot]
			var player: ArenaState.PlayerState = state.players[id]
			var color := GameData.team_color(player.team) if teams else GameData.player_color(slot)
			_cards[slot].show_player(player, color, id == state.hostId, id == Net.session_id())
		else:
			_cards[slot].show_empty()
		_cards[slot].visible = slot < limit or by_slot.has(slot)
	_main_action.text = tr("lobby.start") if Net.is_host() else tr("lobby.not_ready" if me.ready else "lobby.ready")
	if state.settings != _shown_settings or Net.is_host() != _shown_editable:
		_shown_settings = state.settings
		_backdrop.show_theme(GameData.arena_map(Net.settings()["map"]).theme)
		_shown_editable = Net.is_host()
		_rules.show_settings(Net.settings(), _shown_editable)


func _act() -> void:
	if Net.is_host():
		Net.send_start()
	elif Net.me() != null:
		Net.send_ready(not Net.me().ready)


func _copy_code() -> void:
	DisplayServer.clipboard_set(Net.code())
	_copy.text = tr("lobby.copied")


func _leave() -> void:
	Net.leave()
	Scenes.open(self, Scenes.MAIN_MENU)


func _on_left(reason: String) -> void:
	Scenes.pending_message = reason
	Scenes.open(self, Scenes.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
