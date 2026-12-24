class_name SettingsPage
extends Page
## Settings with tabs: sound and graphics, controls, name and server.

const LANGUAGES: Dictionary[String, String] = {"en": "English", "pt_BR": "Português (Brasil)"}
const TABS: Dictionary[String, String] = {"general": "gear", "controls": "controller", "account": "account"}
const CONTROLS: Array[String] = ["move", "jump", "crouch", "sprint", "aim", "shoot", "interact", "throw", "discard", "taunt", "menu"]

## Inside a room the name, server and language stay as they are.
var in_room := false

var _tabs: Dictionary[String, Button] = {}
var _content := VBoxContainer.new()
var _tab := "general"


func _init() -> void:
	super(tr("menu.settings"))


func _ready() -> void:
	var side := UiKit.panel(UiKit.box(UiKit.NAVY, UiKit.NAVY_DARK, 10, 3, 14))
	body.add_child(UiKit.place(side, Rect2(0, 4, 300, 660)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	side.add_child(column)
	for id: String in TABS:
		if id == "account" and in_room:
			continue
		var tab := UiKit.button(tr("settings.%s" % id), _show.bind(id), "button_blue", 24)
		tab.icon = UiKit.icon(TABS[id])
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.custom_minimum_size.y = 76
		column.add_child(tab)
		_tabs[id] = tab
	_content.add_theme_constant_override(&"separation", 16)
	body.add_child(UiKit.place(_content, Rect2(320, 4, 1070, 570)))
	var restore := UiKit.button(tr("settings.restore"), _restore, "pointed_grey", 23)
	body.add_child(UiKit.place(restore, Rect2(440, 596, 380, 64)))
	var save := UiKit.button(tr("common.save"), leave, "pointed_green", 25)
	body.add_child(UiKit.place(save, Rect2(850, 596, 380, 64)))
	add_mascot("archer", false)
	_show(_tab)
	save.grab_focus.call_deferred()


func _show(id: String) -> void:
	_tab = id
	for other: String in _tabs:
		_tabs[other].modulate = Color.WHITE if other == id else Color(0.62, 0.68, 0.78)
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	match id:
		"general":
			_content.add_child(SettingsForm.new())
			if not in_room:
				_add_language()
		"controls":
			_add_controls()
		"account":
			_add_account()


func _add_language() -> void:
	var rows := SettingsForm.section(_content, "settings.language")
	var language := OptionButton.new()
	language.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	language.custom_minimum_size.x = 340
	for locale: String in LANGUAGES:
		language.add_item(LANGUAGES[locale])
		if locale == Settings.language:
			language.select(language.item_count - 1)
	language.item_selected.connect(func(index: int) -> void:
		Settings.language = LANGUAGES.keys()[index]
		Settings.apply()
		Settings.save()
		get_tree().reload_current_scene.call_deferred()
	)
	rows.add_child(language)


func _add_controls() -> void:
	var rows := SettingsForm.section(_content, "settings.controls")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 30)
	grid.add_theme_constant_override(&"v_separation", 9)
	rows.add_child(grid)
	for heading: String in ["controls.action", "controls.keyboard", "controls.gamepad"]:
		grid.add_child(UiKit.heading(tr(heading), 20, UiKit.BROWN))
	for id: String in CONTROLS:
		for part: String in ["", ".keys", ".pad"]:
			var cell := UiKit.label(tr("control.%s%s" % [id, part]), 20)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(cell)


func _add_account() -> void:
	var rows := SettingsForm.section(_content, "settings.account")
	rows.add_child(UiKit.label(tr("menu.your_name")))
	var name_edit := LineEdit.new()
	name_edit.text = Settings.player_name
	name_edit.max_length = int(GameData.match_config()["nameMaxLength"])
	name_edit.text_changed.connect(func(text: String) -> void: Settings.player_name = text)
	rows.add_child(name_edit)
	rows.add_child(UiKit.label(tr("settings.server")))
	var server := LineEdit.new()
	server.text = Settings.server_url
	server.text_changed.connect(func(text: String) -> void: Settings.server_url = AppSettings.normalize_server_url(text))
	rows.add_child(server)
	var status := UiKit.heading("", 20)
	var test := UiKit.button(tr("settings.test_server"), func() -> void:
		status.text = tr("title.checking")
		var up := await Account.is_server_up()
		if is_instance_valid(status):
			status.text = tr("title.online" if up else "title.offline")
	)
	var row := HBoxContainer.new()
	row.add_child(test)
	row.add_child(status)
	rows.add_child(row)
	var note := UiKit.label(tr("settings.account_note"), 18, Color(UiKit.INK, 0.8))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(note)


func _restore() -> void:
	Settings.restore_defaults()
	_show(_tab)


func leave() -> void:
	Settings.save()
	super()
