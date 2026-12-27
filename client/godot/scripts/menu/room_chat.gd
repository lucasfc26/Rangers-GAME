class_name RoomChat
extends PanelContainer
## Messages between the people in a room, plus notices from the server.

const MAX_LINES := 60

## Translation key of the first line.
var greeting := "lobby.share"

var _lines := RichTextLabel.new()
var _edit := LineEdit.new()


func _ready() -> void:
	add_theme_stylebox_override(&"panel", UiKit.box(Color(UiKit.NAVY_DARK, 0.93), Color("7fa6c4"), 8, 2, 8))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	add_child(rows)
	var header := HBoxContainer.new()
	var title := UiKit.heading(tr("chat.title"), 18, UiKit.LIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(UiKit.picture(UiKit.icon("chat"), Vector2(24, 24)))
	rows.add_child(header)
	_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lines.scroll_following = true
	_lines.add_theme_font_size_override(&"normal_font_size", 17)
	_lines.focus_mode = Control.FOCUS_NONE
	rows.add_child(_lines)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 6)
	rows.add_child(bar)
	_edit.placeholder_text = tr("chat.placeholder")
	_edit.max_length = int(GameData.match_config()["chat"]["maxLength"])
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.add_theme_font_size_override(&"font_size", 17)
	_edit.add_theme_stylebox_override(&"normal", UiKit.box(Color("16293f"), Color("5d84a3"), 6, 2, 5))
	_edit.add_theme_stylebox_override(&"focus", UiKit.box(Color("16293f"), UiKit.GOLD, 6, 2, 5))
	_edit.add_theme_color_override(&"font_color", UiKit.LIGHT)
	_edit.add_theme_color_override(&"caret_color", UiKit.LIGHT)
	_edit.add_theme_color_override(&"font_placeholder_color", Color(UiKit.LIGHT, 0.5))
	_edit.keep_editing_on_text_submit = true
	_edit.text_submitted.connect(func(_text: String) -> void: _submit())
	bar.add_child(_edit)
	var send := UiKit.icon_button("send", _submit, tr("chat.send"))
	send.custom_minimum_size = Vector2(38, 36)
	bar.add_child(send)
	Net.chat_received.connect(_on_line)
	add_system(tr(greeting))


func _submit() -> void:
	if not _edit.text.strip_edges().is_empty():
		Net.send_chat(_edit.text)
		_edit.clear()


func _on_line(line: Dictionary) -> void:
	# add_text shows whatever people write as plain text, never as formatting.
	_start_line()
	_lines.push_color(GameData.player_color(int(line["slot"])).lightened(0.35))
	_lines.add_text("%s: " % line["name"])
	_lines.pop()
	_lines.add_text(str(line["text"]))


func add_system(text: String) -> void:
	_start_line()
	_lines.push_color(Color("ffd97a"))
	_lines.add_text(text)
	_lines.pop()


func _start_line() -> void:
	if _lines.get_paragraph_count() > MAX_LINES:
		_lines.remove_paragraph(0)
	if not _lines.get_parsed_text().is_empty():
		_lines.newline()
