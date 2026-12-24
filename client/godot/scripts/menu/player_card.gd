class_name PlayerCard
extends Control
## One seat in the room: number, portrait, name, title and readiness on the player's color.

const SIZE := Vector2(162, 208)

var _panel := Panel.new()
var _preview := CharacterPreview.new(Vector2(SIZE.x - 8, 112), 4.0)
var _badge := Panel.new()
var _number := UiKit.heading("", 20, UiKit.LIGHT)
var _name := UiKit.heading("", 20, UiKit.LIGHT)
var _title := UiKit.label("", 14, Color("ffe08a"))
var _pill := Panel.new()
var _status := UiKit.heading("", 15, UiKit.LIGHT)
## What is on the card, so an unchanged card costs nothing.
var _shown := ""


func _init() -> void:
	custom_minimum_size = SIZE
	_preview.zoom = 1.45
	add_child(UiKit.place(_panel, Rect2(Vector2.ZERO, SIZE)))
	add_child(UiKit.place(_preview, Rect2(4, 6, SIZE.x - 8, 112)))
	add_child(UiKit.place(_badge, Rect2(-8, -8, 38, 38)))
	add_child(UiKit.place(_number, Rect2(-8, -8, 38, 38)))
	add_child(UiKit.place(_name, Rect2(4, 120, SIZE.x - 8, 26)))
	add_child(UiKit.place(_title, Rect2(4, 146, SIZE.x - 8, 20)))
	add_child(UiKit.place(_pill, Rect2(20, 172, SIZE.x - 40, 27)))
	add_child(UiKit.place(_status, Rect2(20, 172, SIZE.x - 40, 27)))
	for label: Label in [_number, _name, _title, _status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for label: Label in [_name, _title]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func show_empty(number: int) -> void:
	if _changed("empty"):
		_dress(Color("4a6078"), number, false)
		_preview.hide()
		_name.text = tr("lobby.empty")
		_name.add_theme_font_size_override(&"font_size", 15)
		_name.modulate.a = 0.75
		_title.text = ""
		_pill.hide()
		_status.text = ""


func show_player(player: ArenaState.PlayerState, number: int, color: Color, is_host: bool, is_me: bool) -> void:
	var look := "|".join([player.character, player.name, player.title, player.ready, player.connected, color, is_host, is_me])
	if not _changed(look):
		return
	_dress(color, number, is_me)
	# Ready players dance.
	_preview.show()
	_preview.show_character(player.character, CharacterView.Gesture.TAUNT if player.ready else CharacterView.Gesture.NONE)
	_preview.modulate.a = 1.0 if player.connected else 0.4
	_name.text = player.name
	_name.add_theme_font_size_override(&"font_size", 20)
	_name.modulate.a = 1.0
	_title.text = "« %s »" % tr("achievement.%s" % player.title) if not player.title.is_empty() else ""
	var fill := UiKit.GREEN if player.ready else Color("d99a2b")
	var status := "lobby.ready" if player.ready else "lobby.not_ready"
	if not player.connected:
		fill = UiKit.RED
		status = "lobby.offline"
	elif is_host:
		fill = Color("2f7fb8")
		status = "lobby.host"
	_pill.show()
	_pill.add_theme_stylebox_override(&"panel", UiKit.box(fill, fill.lightened(0.45), 13, 2, 0))
	_status.text = tr(status)


func _changed(look: String) -> bool:
	if look == _shown:
		return false
	_shown = look
	return true


func _dress(color: Color, number: int, is_me: bool) -> void:
	var fill := color.lerp(UiKit.NAVY_DARK, 0.35)
	var style := UiKit.box(fill, UiKit.GOLD if is_me else color.lightened(0.35), 10, 4 if is_me else 3, 0)
	_panel.add_theme_stylebox_override(&"panel", style)
	_badge.add_theme_stylebox_override(&"panel", UiKit.box(fill.darkened(0.2), color.lightened(0.45), 19, 3, 0))
	_number.text = str(number)
