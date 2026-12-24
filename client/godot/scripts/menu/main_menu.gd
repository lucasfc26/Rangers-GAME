class_name MainMenu
extends Control
## First screen: play, choose a character, see statistics, change settings.

var _panel: PanelContainer
var _content: VBoxContainer
var _status: Label
var _name_edit: LineEdit
var _connecting := false
## The chosen character and a rival, either side of the panel.
var _heroes: Array[CharacterPreview] = []
var _screen := ""


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	add_child(ArenaBackdrop.new())

	for i: int in 2:
		_heroes.append(CharacterPreview.new(Vector2(330, 400), 4.2))
		_heroes[i].position = Vector2(70 if i == 0 else 1190, 440)
		_heroes[i].size = Vector2(330, 400)
		add_child(_heroes[i])
	add_child(GameLogo.new())
	var tagline := UiKit.banner(tr("menu.tagline"), 26)
	tagline.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tagline.offset_top = 204
	add_child(tagline)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.offset_top = 262
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	_content = VBoxContainer.new()
	_panel.add_child(_content)

	_status = UiKit.banner("", 26, Color("ffd9c9"))
	_status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status.offset_top = -80
	_status.offset_bottom = -30
	add_child(_status)

	Net.joined.connect(func() -> void: Scenes.open(self, Scenes.LOBBY))
	Net.join_failed.connect(_on_join_failed)
	if not Scenes.pending_message.is_empty():
		_status.text = tr(Scenes.pending_message)
		Scenes.pending_message = ""
	Sound.set_mood(SoundDirector.Mood.CALM)
	_show_home()


## Empties the panel for another page.
func _open(screen: String) -> void:
	_screen = screen
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	var ids: Array = GameData.match_config()["characters"]
	var rival: String = ids[(ids.find(Settings.character) + 3) % ids.size()]
	_heroes[0].show_character(Settings.character, GameData.player_color(0))
	_heroes[1].show_character(rival, GameData.player_color(1), CharacterView.Gesture.TAUNT)
	for hero: CharacterPreview in _heroes:
		hero.visible = screen != "characters" and screen != "statistics"
	_panel.reset_size()


func _show_home() -> void:
	_open("home")
	_content.add_child(UiKit.label(tr("menu.your_name")))
	_name_edit = LineEdit.new()
	_name_edit.text = Settings.player_name
	_name_edit.max_length = int(GameData.match_config()["nameMaxLength"])
	_name_edit.text_changed.connect(func(text: String) -> void: Settings.player_name = text)
	_content.add_child(_name_edit)
	var play := UiKit.tint(UiKit.button(tr("menu.play"), _show_play), UiKit.GREEN)
	play.add_theme_font_size_override(&"font_size", 34)
	_content.add_child(play)
	_content.add_child(UiKit.button(tr("menu.character"), _show_characters))
	_content.add_child(UiKit.button(tr("menu.statistics"), _show_statistics))
	_content.add_child(UiKit.button(tr("menu.settings"), _show_settings))
	_content.add_child(UiKit.button(tr("menu.quit"), func() -> void: get_tree().quit()))
	play.grab_focus.call_deferred()


func _show_play() -> void:
	_open("play")
	var create := UiKit.tint(UiKit.button(tr("menu.create"), _create_room), UiKit.GREEN)
	_content.add_child(create)
	_content.add_child(UiKit.tint(UiKit.button(tr("menu.join"), _show_join), UiKit.GREEN))
	_content.add_child(UiKit.button(tr("menu.practice"), func() -> void: Scenes.open(self, Scenes.PRACTICE)))
	_content.add_child(UiKit.button(tr("common.back"), _show_home))
	create.grab_focus.call_deferred()


func _show_characters() -> void:
	_open("characters")
	var picker := CharacterPicker.new()
	picker.closed.connect(_show_home)
	_content.add_child(picker)


func _show_statistics() -> void:
	_open("statistics")
	var panel := StatisticsPanel.new()
	panel.closed.connect(_show_home)
	_content.add_child(panel)


func _show_join() -> void:
	_open("join")
	_content.add_child(UiKit.label(tr("menu.room_code")))
	var code := LineEdit.new()
	code.max_length = int(GameData.match_config()["codeLength"])
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.add_theme_font_size_override(&"font_size", 44)
	code.text_changed.connect(func(text: String) -> void:
		var caret := code.caret_column
		code.text = text.to_upper()
		code.caret_column = caret
	)
	code.text_submitted.connect(func(_text: String) -> void: _join_room(code.text))
	_content.add_child(code)
	_content.add_child(UiKit.tint(UiKit.button(tr("common.join"), func() -> void: _join_room(code.text)), UiKit.GREEN))
	_content.add_child(UiKit.button(tr("common.back"), _show_play))
	code.grab_focus.call_deferred()


func _show_settings() -> void:
	_open("settings")
	var form := SettingsForm.new()
	form.closed.connect(_show_home)
	form.language_changed.connect(func() -> void: get_tree().reload_current_scene.call_deferred())
	_content.add_child(form)


func _create_room() -> void:
	_start_connecting()
	Net.create_room(Settings.server_url, await Account.join_options())


func _join_room(code: String) -> void:
	if code.strip_edges().is_empty():
		return
	_start_connecting()
	Net.join_room(Settings.server_url, code, await Account.join_options())


func _start_connecting() -> void:
	_connecting = true
	Settings.save()
	_status.text = tr("menu.connecting")
	for child: Node in _content.get_children():
		if child is Button:
			(child as Button).disabled = true


func _on_join_failed(reason: String) -> void:
	_connecting = false
	_status.text = tr(reason)
	for child: Node in _content.get_children():
		if child is Button:
			(child as Button).disabled = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause") and not _connecting and _screen != "home":
		_show_home()
