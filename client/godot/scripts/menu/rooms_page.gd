class_name RoomsPage
extends Page
## The rooms open on the server right now: enter one, watch a match, or open a new room.

const LIST := Rect2(4, 4, 966, 664)
const SIDE := Rect2(990, 4, 404, 664)
const REFRESH_INTERVAL := 2.5

var _header := UiKit.heading("", 23)
var _rows := VBoxContainer.new()
var _message := UiKit.label("", 24)
var _code := LineEdit.new()
var _quick: Button
var _toast := Toast.new()
var _dialog: RoomDialog
var _rooms: Array = []
var _shown := ""
var _since_refresh := REFRESH_INTERVAL
var _refreshing := false
var _connecting := false


func _init() -> void:
	super(tr("rooms.heading"))


func _ready() -> void:
	_build_list()
	_build_side()
	add_child(_toast)
	Net.joined.connect(func() -> void: Scenes.open(self, Scenes.LOBBY))
	Net.join_failed.connect(_on_join_failed)
	_say("rooms.loading")


func _build_list() -> void:
	var panel := UiKit.panel(UiKit.box(Color(UiKit.NAVY, 0.95), Color("c9a469"), 14, 4, 16))
	body.add_child(UiKit.place(panel, LIST))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	_header.add_theme_color_override(&"font_color", UiKit.LIGHT)
	column.add_child(_header)
	_message.add_theme_color_override(&"font_color", UiKit.LIGHT)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_message)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override(&"margin_right", 14)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	_rows.add_theme_constant_override(&"separation", 10)
	margin.add_child(_rows)


func _build_side() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	body.add_child(UiKit.place(column, SIDE))
	var create := BigButton.create(tr("menu.create"), tr("rooms.create_note"), _ask_new_room, 40)
	create.custom_minimum_size.y = 140
	column.add_child(create)
	_quick = UiKit.button(tr("rooms.quick"), _enter_quickly, "pointed_blue", 28)
	_quick.custom_minimum_size.y = 80
	column.add_child(_quick)
	column.add_child(_note("rooms.quick_note"))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	var heading := UiKit.heading(tr("play.have_code"), 26)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	_code.placeholder_text = tr("menu.room_code")
	_code.max_length = int(GameData.match_config()["codeLength"])
	_code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code.add_theme_font_size_override(&"font_size", 36)
	_code.text_changed.connect(func(text: String) -> void:
		var caret := _code.caret_column
		_code.text = text.to_upper()
		_code.caret_column = caret
	)
	_code.text_submitted.connect(func(_text: String) -> void: _enter_by_code())
	column.add_child(_code)
	var join := UiKit.button(tr("menu.join"), _enter_by_code, "pointed_green", 27)
	join.custom_minimum_size.y = 72
	column.add_child(join)
	create.grab_focus.call_deferred()


func _note(key: String) -> Label:
	var note := UiKit.label(tr(key), 18, Color(UiKit.INK, 0.8))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return note


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= REFRESH_INTERVAL and not _refreshing and not _connecting:
		refresh()


func refresh() -> void:
	_refreshing = true
	var reply := await Net.fetch_rooms(Settings.server_url)
	_refreshing = false
	_since_refresh = 0.0
	if not is_inside_tree():
		return
	var current: bool = reply.ok() and int(reply.body.get("version", 0)) == int(GameData.protocol()["version"])
	_rooms = reply.body["rooms"] if current else []
	if not reply.ok():
		_say("rooms.unreachable")
	elif not current:
		_say("error.version")
	else:
		_say("rooms.none" if _rooms.is_empty() else "")
	_header.text = tr("rooms.count") % _rooms.size() if current else ""
	_show_rooms()


func _say(key: String) -> void:
	_message.text = tr(key) if not key.is_empty() else ""
	_message.visible = not key.is_empty()
	(_rows.get_parent().get_parent() as Control).visible = key.is_empty()


## Rebuilds the list only when something changed, and leaves the focus on the same room.
func _show_rooms() -> void:
	var now := JSON.stringify(_rooms)
	if now == _shown:
		return
	_shown = now
	var focused := ""
	for card: Node in _rows.get_children():
		if (card as RoomCard).button.has_focus():
			focused = card.name
		_rows.remove_child(card)
		card.queue_free()
	for room: Dictionary in _rooms:
		var card := RoomCard.new(room)
		card.name = room["code"]
		card.entered.connect(_enter)
		_rows.add_child(card)
		if room["code"] == focused:
			card.button.grab_focus()


func _enter(room: Dictionary) -> void:
	if room["hasPassword"]:
		_ask_password(room["code"])
	else:
		_join(room["code"])


## The fullest room that waits for players, or a new one when there is none.
func _enter_quickly() -> void:
	await refresh()
	for room: Dictionary in _rooms:
		if room["open"] and room["phase"] in ["lobby", "maps"] and not room["hasPassword"]:
			_join(room["code"])
			return
	_create("", "")


func _enter_by_code() -> void:
	var code := _code.text.strip_edges()
	if code.is_empty():
		return
	for room: Dictionary in _rooms:
		if room["code"] == code:
			_enter(room)
			return
	_join(code)


func _ask_new_room() -> void:
	_open_dialog(RoomDialog.new(tr("play.new_room"), tr("menu.create"), true), _create)


func _ask_password(code: String) -> void:
	_open_dialog(RoomDialog.new(tr("rooms.locked"), tr("rooms.enter"), false), func(_title: String, password: String) -> void:
		_join(code, password)
	)


func _open_dialog(dialog: RoomDialog, action: Callable) -> void:
	_close_dialog()
	_dialog = dialog
	dialog.cancelled.connect(_close_dialog)
	dialog.confirmed.connect(func(title: String, password: String) -> void:
		_close_dialog()
		action.call(title, password)
	)
	add_child(dialog)


func _close_dialog() -> void:
	if _dialog != null:
		_dialog.queue_free()
		_dialog = null
		_quick.grab_focus()


func _create(title: String, password: String) -> void:
	var profile := await _start_connecting()
	if not profile.is_empty():
		Net.create_room(Settings.server_url, profile, {}, {"title": title, "password": password})


func _join(code: String, password: String = "") -> void:
	var profile := await _start_connecting()
	if not profile.is_empty():
		Net.join_room(Settings.server_url, code, profile, password)


## Name, character and account for the server, or nothing when it cannot let this player in.
func _start_connecting() -> Dictionary:
	if _connecting:
		return {}
	_connecting = true
	_toast.say(tr("menu.connecting"), true)
	var options := await Account.join_options()
	if not is_inside_tree():
		return {}
	if Account.needs_platform:
		_on_join_failed("error.login")
		return {}
	return options


func _on_join_failed(reason: String) -> void:
	_connecting = false
	_since_refresh = REFRESH_INTERVAL
	_toast.say(tr(reason))


func leave() -> void:
	if _dialog != null:
		_close_dialog()
		return
	Net.leave()
	super()
