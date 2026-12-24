class_name MainMenu
extends Control
## Play, choose a character, see achievements and statistics, change settings.

const PANEL := Rect2(806, 70, 726, 770)

## Everything except the pages that open over it.
var _home := Control.new()
var _content := VBoxContainer.new()
var _hero := CharacterPreview.new(Vector2(560, 480), 6.0)
var _hero_name: PanelContainer
var _toast := Toast.new()
var _page: Page
var _screen := ""


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	add_child(Page.backdrop())
	_home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_home)
	_home.add_child(GameLogo.create(Vector2(126, 24), 560))
	_home.add_child(UiKit.place(_hero, Rect2(126, 296, 560, 480)))
	_hero_name = UiKit.plate("banner", "", 28, UiKit.INK, 70.0)
	_home.add_child(_hero_name)
	_home.add_child(UiKit.place(UiKit.panel(ArtBox.frame(UiKit.CREAM)), PANEL))
	var header := UiKit.plate("header_navy", tr("menu.tagline"), 24)
	_home.add_child(UiKit.place(header, Rect2(PANEL.position.x + 63, PANEL.position.y - 26, 600, 62)))
	_content.add_theme_constant_override(&"separation", 14)
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_home.add_child(UiKit.place(_content, PANEL.grow_individual(-56, -64, -56, -44)))
	add_child(_toast)

	Net.joined.connect(func() -> void: Scenes.open(self, Scenes.LOBBY))
	Net.join_failed.connect(_on_join_failed)
	if not Scenes.pending_message.is_empty():
		_toast.say(tr(Scenes.pending_message))
		Scenes.pending_message = ""
	Sound.set_mood(SoundDirector.Mood.CALM)
	_show_home()


## Empties the panel for other content.
func _open(screen: String) -> void:
	_screen = screen
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_hero.show_character(Settings.character)
	(_hero_name.get_node("Text") as Label).text = tr("character.%s" % Settings.character)
	_hero_name.size = Vector2(340, 72)
	_hero_name.position = Vector2(406 - 170, 790)


func _show_home() -> void:
	_open("home")
	_content.add_child(UiKit.heading(tr("menu.your_name"), 22))
	var name_edit := LineEdit.new()
	name_edit.text = Settings.player_name
	name_edit.max_length = int(GameData.match_config()["nameMaxLength"])
	name_edit.add_theme_font_size_override(&"font_size", 26)
	name_edit.text_changed.connect(func(text: String) -> void: Settings.player_name = text)
	_content.add_child(name_edit)
	var play := BigButton.create(tr("menu.play"), tr("menu.play_note"), _show_play, 50)
	play.custom_minimum_size.y = 160
	_content.add_child(play)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 14)
	_content.add_child(grid)
	for entry: Array in [
		["menu.practice", "star", func() -> void: Scenes.open(self, Scenes.PRACTICE)],
		["menu.character", "helmet", func() -> void: _open_page(CharacterPage.new())],
		["menu.achievements", "trophy", func() -> void: _open_page(AchievementsPage.new())],
		["menu.statistics", "swords", func() -> void: _open_page(StatisticsPage.new())],
		["menu.settings", "gear", func() -> void: _open_page(SettingsPage.new())],
		["menu.quit", "", func() -> void: get_tree().quit()],
	]:
		var button := UiKit.button(tr(entry[0]), entry[2], "button_red" if entry[1] == "" else "button_blue", 25)
		if entry[1] != "":
			button.icon = UiKit.icon(entry[1])
		button.custom_minimum_size.y = 98
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
	play.grab_focus.call_deferred()


func _show_play() -> void:
	_open("play")
	_content.add_child(_centered(UiKit.heading(tr("play.new_room"), 30)))
	var note := _centered(UiKit.label(tr("play.new_room_note"), 20))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(note)
	var create := BigButton.create(tr("menu.create"), "", _create_room, 40)
	create.custom_minimum_size.y = 112
	_content.add_child(create)
	_content.add_child(_spacer(12))
	_content.add_child(_centered(UiKit.heading(tr("play.have_code"), 30)))
	var code := LineEdit.new()
	code.placeholder_text = tr("menu.room_code")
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
	var join := UiKit.button(tr("menu.join"), func() -> void: _join_room(code.text), "pointed_green", 28)
	join.custom_minimum_size.y = 72
	_content.add_child(join)
	_content.add_child(_spacer(12))
	_content.add_child(UiKit.button(tr("common.back"), _show_home))
	create.grab_focus.call_deferred()


func _centered(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _spacer(height: float) -> Control:
	var space := Control.new()
	space.custom_minimum_size.y = height
	return space


func _open_page(page: Page) -> void:
	_page = page
	_home.hide()
	Settings.save()
	page.closed.connect(func() -> void:
		page.queue_free()
		_page = null
		_home.show()
		_show_home()
	)
	add_child(page)
	move_child(_toast, -1)


func _create_room() -> void:
	_start_connecting()
	Net.create_room(Settings.server_url, await Account.join_options())


func _join_room(code: String) -> void:
	if code.strip_edges().is_empty():
		return
	_start_connecting()
	Net.join_room(Settings.server_url, code, await Account.join_options())


func _start_connecting() -> void:
	Settings.save()
	_toast.say(tr("menu.connecting"), true)
	_set_enabled(false)


func _on_join_failed(reason: String) -> void:
	_toast.say(tr(reason))
	_set_enabled(true)


func _set_enabled(enabled: bool) -> void:
	for child: Node in _content.get_children():
		if child is Button:
			(child as Button).disabled = not enabled


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause") and _page == null and _screen == "play":
		_show_home()
