class_name MainMenu
extends Control
## First screen: create or join a room, practice offline, change settings.

var _content: VBoxContainer
var _status: Label
var _name_edit: LineEdit
var _connecting := false


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	add_child(ArenaBackdrop.new())

	var title := UiKit.banner("ARROW CHAOS", 112, UiKit.GOLD)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 56
	add_child(title)
	var tagline := UiKit.banner(tr("menu.tagline"), 26)
	tagline.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tagline.offset_top = 204
	add_child(tagline)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_top = 270
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	_content = VBoxContainer.new()
	panel.add_child(_content)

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
	_show_home()


func _clear() -> void:
	for child: Node in _content.get_children():
		child.queue_free()


func _show_home() -> void:
	_clear()
	_content.add_child(UiKit.label(tr("menu.your_name")))
	_name_edit = LineEdit.new()
	_name_edit.text = Settings.player_name
	_name_edit.max_length = int(GameData.match_config()["nameMaxLength"])
	_name_edit.text_changed.connect(func(text: String) -> void: Settings.player_name = text)
	_content.add_child(_name_edit)
	var create := UiKit.tint(UiKit.button(tr("menu.create"), _create_room), UiKit.GREEN)
	_content.add_child(create)
	_content.add_child(UiKit.button(tr("menu.join"), _show_join))
	_content.add_child(UiKit.button(tr("menu.practice"), func() -> void: Scenes.open(self, Scenes.PRACTICE)))
	_content.add_child(UiKit.button(tr("menu.settings"), _show_settings))
	_content.add_child(UiKit.button(tr("menu.quit"), func() -> void: get_tree().quit()))
	create.grab_focus.call_deferred()


func _show_join() -> void:
	_clear()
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
	_content.add_child(UiKit.button(tr("common.back"), _show_home))
	code.grab_focus.call_deferred()


func _show_settings() -> void:
	_clear()
	var form := SettingsForm.new()
	form.closed.connect(_show_home)
	form.language_changed.connect(func() -> void: get_tree().reload_current_scene.call_deferred())
	_content.add_child(form)


func _create_room() -> void:
	_start_connecting()
	Net.create_room(Settings.server_url, Settings.profile())


func _join_room(code: String) -> void:
	if code.strip_edges().is_empty():
		return
	_start_connecting()
	Net.join_room(Settings.server_url, code, Settings.profile())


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
	elif event.is_action_pressed(&"pause") and not _connecting:
		_show_home()
