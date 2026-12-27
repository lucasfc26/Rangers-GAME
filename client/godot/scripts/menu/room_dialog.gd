class_name RoomDialog
extends Control
## A small window over the list of rooms: name and password for a new room, or the password of an existing one.

## Title is empty when only the password was asked.
signal confirmed(title: String, password: String)
signal cancelled

var _title := LineEdit.new()
var _password := LineEdit.new()
var _asks_title: bool


func _init(heading: String, confirm: String, asks_title: bool) -> void:
	_asks_title = asks_title
	theme = UiKit.theme()
	size = Vector2(1600, 900)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.1, 0.18, 0.6)
	add_child(UiKit.place(shade, Rect2(Vector2.ZERO, size)))
	var height := 500.0 if asks_title else 370.0
	var top := 450.0 - height / 2.0
	var frame := UiKit.panel(ArtBox.frame(UiKit.CREAM, 52.0))
	add_child(UiKit.place(frame, Rect2(480, top, 640, height)))
	add_child(UiKit.place(UiKit.plate("header_navy", heading, 28), Rect2(570, top - 30, 460, 66)))
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override(&"separation", 12)
	frame.add_child(rows)
	var limits := GameData.match_config()
	if asks_title:
		rows.add_child(UiKit.heading(tr("rooms.title"), 22))
		_title.max_length = int(limits["roomTitleMaxLength"])
		_title.placeholder_text = tr("rooms.default_title") % Settings.player_name if not Settings.player_name.is_empty() else ""
		rows.add_child(_title)
	rows.add_child(UiKit.heading(tr("rooms.password_optional" if asks_title else "rooms.password"), 22))
	_password.max_length = int(limits["passwordMaxLength"])
	_password.secret = not asks_title
	rows.add_child(_password)
	for field: LineEdit in [_title, _password]:
		field.add_theme_font_size_override(&"font_size", 25)
		field.text_submitted.connect(func(_text: String) -> void: _confirm())
	if asks_title:
		var note := UiKit.label(tr("rooms.password_note"), 18, Color(UiKit.INK, 0.8))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(note)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 18)
	rows.add_child(actions)
	for button: Button in [
		UiKit.button(tr("common.back"), func() -> void: cancelled.emit(), "pointed_grey", 25),
		UiKit.button(confirm, _confirm, "pointed_green", 25),
	]:
		button.custom_minimum_size.y = 66
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)


func _ready() -> void:
	(_title if _asks_title else _password).grab_focus.call_deferred()


func _confirm() -> void:
	confirmed.emit(_title.text, _password.text)
