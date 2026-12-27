class_name Lobby
extends Control
## The room: choose a character, see who is here, talk and set the rules. Next comes MapSelect.

const LEFT := Rect2(62, 176, 718, 694)
const RIGHT := Rect2(819, 176, 719, 494)

var _cards: Array[PlayerCard] = []
var _rules := RulesPanel.new()
var _rules_window: Control
var _characters := CharacterGrid.new(Vector2(154, 178))
var _info := CharacterInfo.new(Vector2(250, 214), false)
var _title := UiKit.heading("", 26, UiKit.LIGHT)
var _code := UiKit.heading("", 18, Color("bcd3e6"))
var _mode: Label
var _summary := UiKit.heading("", 20, UiKit.LIGHT)
var _latency := UiKit.heading("", 20)
var _copy: Button
var _start: BigButton
var _team: Button
var _chat := RoomChat.new()
var _toast := Toast.new()
var _settings: SettingsPage
var _shown_settings := ""
var _shown_editable := false


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	add_child(Page.backdrop())
	_build_top()
	_build_characters()
	_build_players()
	_build_actions()
	_build_rules()
	add_child(_toast)

	Net.state_changed.connect(_refresh)
	Net.notice.connect(func(reason: String) -> void:
		_toast.say(tr(reason))
		_chat.add_system(tr(reason))
	)
	Net.left.connect(_on_left)
	Sound.set_mood(SoundDirector.Mood.CALM)
	_refresh()
	_start.grab_focus.call_deferred()


func _build_top() -> void:
	var bar := Panel.new()
	bar.add_theme_stylebox_override(&"panel", UiKit.box(UiKit.NAVY, Color("c9a469"), 0, 0, 0))
	add_child(UiKit.place(bar, Rect2(0, 0, 1600, 72)))
	var line := ColorRect.new()
	line.color = Color("c9a469")
	add_child(UiKit.place(line, Rect2(0, 72, 1600, 4)))
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(UiKit.place(_title, Rect2(28, 6, 540, 36)))
	add_child(UiKit.place(_code, Rect2(28, 41, 540, 26)))
	var strip := UiKit.panel(UiKit.box(Color(UiKit.NAVY, 0.96), Color("c9a469"), 16, 0, 8))
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	strip.add_child(_summary)
	add_child(UiKit.place(strip, Rect2(480, 70, 640, 66)))
	var plate := UiKit.plate("header_gold", "", 28, UiKit.INK, 64.0)
	_mode = plate.get_node("Text")
	add_child(UiKit.place(plate, Rect2(601, 16, 398, 78)))
	_latency.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(UiKit.place(_latency, Rect2(1390, 20, 110, 34)))
	var gear := UiKit.icon_button("gear", _open_settings, tr("menu.settings"))
	gear.custom_minimum_size = Vector2(54, 54)
	add_child(UiKit.place(gear, Rect2(1522, 9, 54, 54)))
	add_child(GameLogo.create(Vector2(62, 78), 196))
	add_child(UiKit.place(UiKit.button(tr("lobby.leave"), _leave, "button_red", 22), Rect2(1390, 92, 148, 46)))
	_team = UiKit.button(tr("lobby.change_team"), func() -> void: Net.send_team(1 - int(Net.me().team)), "button_purple", 20)
	add_child(UiKit.place(_team, Rect2(1196, 92, 182, 46)))


func _build_characters() -> void:
	var cream := Panel.new()
	cream.add_theme_stylebox_override(&"panel", UiKit.box(UiKit.CREAM, UiKit.CREAM, 6, 0, 0))
	add_child(UiKit.place(UiKit.panel(ArtBox.frame(UiKit.NAVY)), LEFT))
	add_child(UiKit.place(cream, Rect2(LEFT.position.x + 10, LEFT.position.y + 436, LEFT.size.x - 20, LEFT.size.y - 446)))
	add_child(UiKit.place(UiKit.plate("header_navy", tr("lobby.choose_character"), 25), Rect2(LEFT.position.x + 134, LEFT.position.y - 24, 450, 60)))
	_characters.position = LEFT.position + Vector2(30, 50)
	add_child(_characters)
	_characters.chosen.connect(func(id: String) -> void:
		Settings.character = id
		Settings.save()
		_info.show_character(id)
		Net.send_profile(Settings.profile())
	)
	add_child(UiKit.place(_info, Rect2(LEFT.position.x + 34, LEFT.position.y + 444, LEFT.size.x - 68, 236)))


func _build_players() -> void:
	add_child(UiKit.place(UiKit.panel(ArtBox.frame(UiKit.NAVY)), RIGHT))
	add_child(UiKit.place(UiKit.plate("header_navy", tr("lobby.players"), 25), Rect2(RIGHT.position.x + 134, RIGHT.position.y - 24, 450, 60)))
	for slot: int in int(GameData.protocol()["limits"]["maxPlayers"]):
		var card := PlayerCard.new()
		card.position = RIGHT.position + Vector2(26 + (slot % 4) * 170, 46 + (slot / 4) * 220)
		_cards.append(card)
		add_child(card)


func _build_actions() -> void:
	add_child(UiKit.place(_chat, Rect2(819, 688, 356, 186)))
	_start = BigButton.create("", "", _act, 38)
	add_child(UiKit.place(_start, Rect2(1190, 686, 350, 116)))
	add_child(UiKit.place(UiKit.button(tr("lobby.rules_short"), _toggle_rules, "button_green", 22), Rect2(1194, 814, 168, 54)))
	_copy = UiKit.button(tr("lobby.copy"), _copy_code, "button_blue", 20)
	add_child(UiKit.place(_copy, Rect2(1370, 814, 168, 54)))


func _build_rules() -> void:
	_rules_window = Control.new()
	_rules_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.1, 0.18, 0.6)
	_rules_window.add_child(UiKit.place(shade, Rect2(0, 0, 1600, 900)))
	var frame := UiKit.panel(ArtBox.frame(UiKit.CREAM, 44.0))
	_rules_window.add_child(UiKit.place(frame, Rect2(380, 70, 840, 780)))
	_rules_window.add_child(UiKit.place(UiKit.plate("header_navy", tr("lobby.rules"), 28), Rect2(560, 40, 480, 66)))
	var rows := VBoxContainer.new()
	frame.add_child(rows)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_right", 22)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_rules)
	scroll.add_child(margin)
	_rules.changed.connect(func(patch: Dictionary) -> void:
		Net.send_settings(patch)
		_shown_settings = ""
	)
	var note := UiKit.label(tr("lobby.host_decides"), 18, Color(UiKit.INK, 0.75))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(note)
	var close := UiKit.picture_button("close", _toggle_rules, tr("common.close"))
	close.position = Vector2(1184, 48)
	_rules_window.add_child(close)
	_rules_window.hide()
	add_child(_rules_window)


func _refresh() -> void:
	var state := Net.state()
	var me := Net.me()
	if state == null or me == null:
		return
	if state.phase != "lobby":
		Scenes.open(self, Scenes.MAP_SELECT if state.phase == "maps" else Scenes.LOADING)
		return
	var by_slot := {}
	for id: String in state.players:
		by_slot[state.players[id].slot] = id
	var settings := Net.settings()
	var teams: bool = settings["mode"] == "team_battle"
	_team.visible = teams
	for slot: int in _cards.size():
		_cards[slot].visible = slot < int(settings["maxPlayers"]) or by_slot.has(slot)
		if by_slot.has(slot):
			var id: String = by_slot[slot]
			var player: ArenaState.PlayerState = state.players[id]
			var color := GameData.team_color(player.team) if teams else GameData.player_color(slot)
			_cards[slot].show_player(player, slot + 1, color, id == state.hostId, id == Net.session_id())
		else:
			_cards[slot].show_empty(slot + 1)
	var host: ArenaState.PlayerState = state.players.get(state.hostId)
	_title.text = RoomCard.title_of(state.title, host.name if host != null else me.name)
	_code.text = tr("lobby.code_locked" if state.hasPassword else "lobby.code") % Net.code()
	_show_start(state, me)
	if state.settings != _shown_settings or Net.is_host() != _shown_editable:
		_shown_settings = state.settings
		_shown_editable = Net.is_host()
		_rules.show_settings(settings, _shown_editable)
		_mode.text = tr("mode.%s" % settings["mode"])
		var lives := 1 if settings["mode"] == "sudden_death" else int(settings["lives"])
		_summary.text = tr("lobby.summary") % [int(settings["durationMinutes"]), lives]
		_characters.mark(me.character)
		_info.show_character(me.character)


func _show_start(state: ArenaState, me: ArenaState.PlayerState) -> void:
	var guests: int = state.players.size() - 1
	var ready_guests := 0
	for id: String in state.players:
		if id != state.hostId and state.players[id].ready:
			ready_guests += 1
	var count := tr("lobby.ready_count") % [ready_guests, guests] if guests > 0 else tr("lobby.alone")
	if Net.is_host():
		_start.write(tr("lobby.start"), count)
	else:
		_start.write(tr("lobby.cancel_ready") if me.ready else tr("lobby.get_ready"), count)


func _process(_delta: float) -> void:
	_latency.text = "%d ms" % roundi(Net.rtt_ms)
	_latency.add_theme_color_override(&"font_color", MatchHud.latency_color(Net.rtt_ms))


func _act() -> void:
	if Net.is_host():
		Net.send_start()
	elif Net.me() != null:
		Net.send_ready(not Net.me().ready)


func _copy_code() -> void:
	DisplayServer.clipboard_set(Net.code())
	_copy.text = tr("lobby.copied")
	get_tree().create_timer(2.0).timeout.connect(func() -> void: _copy.text = tr("lobby.copy"))


func _toggle_rules() -> void:
	_rules_window.visible = not _rules_window.visible


func _open_settings() -> void:
	_settings = SettingsPage.new()
	_settings.in_room = true
	_settings.closed.connect(func() -> void:
		_settings.queue_free()
		_settings = null
	)
	add_child(_settings)


func _leave() -> void:
	Net.leave()
	Scenes.back_to_rooms = true
	Scenes.open(self, Scenes.MAIN_MENU)


func _on_left(reason: String) -> void:
	Scenes.pending_message = reason
	Scenes.back_to_rooms = true
	Scenes.open(self, Scenes.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause") and _rules_window.visible:
		_toggle_rules()
