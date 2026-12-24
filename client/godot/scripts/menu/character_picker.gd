class_name CharacterPicker
extends VBoxContainer
## Choice of character. They only differ in looks.

signal closed

const COLUMNS := 4

var _buttons: Dictionary[String, Button] = {}


func _ready() -> void:
	var title := UiKit.label(tr("menu.character"), 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var note := UiKit.label(tr("character.note"), 16, Color(UiKit.INK, 0.75))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(note)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 12)
	grid.add_theme_constant_override(&"v_separation", 12)
	add_child(grid)
	var ids: Array = GameData.match_config()["characters"]
	for i: int in ids.size():
		grid.add_child(_choice(ids[i], GameData.player_color(i)))
	_mark(Settings.character)
	var back := UiKit.tint(UiKit.button(tr("common.save"), _close), UiKit.GREEN)
	add_child(back)
	_buttons[Settings.character].grab_focus.call_deferred()


func _choice(id: String, color: Color) -> Button:
	var button := UiKit.button("", _choose.bind(id))
	button.custom_minimum_size = Vector2(176, 176)
	var preview := CharacterPreview.new(Vector2(176, 134), 1.3)
	preview.show_character(id, color)
	button.add_child(preview)
	var title := UiKit.banner(tr("character.%s" % id), 18)
	title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title.offset_top = -36
	title.offset_bottom = -8
	button.add_child(title)
	_buttons[id] = button
	return button


func _choose(id: String) -> void:
	Settings.character = id
	_mark(id)


func _mark(chosen: String) -> void:
	for id: String in _buttons:
		UiKit.tint(_buttons[id], UiKit.GOLD.darkened(0.1) if id == chosen else UiKit.WOOD.lightened(0.25))


func _close() -> void:
	Settings.save()
	closed.emit()
