class_name CharacterInfo
extends BoxContainer
## The chosen character, large, with what this player did with it so far.

var _preview: CharacterPreview
var _name := UiKit.heading("", 34)
var _about := UiKit.label("", 20)
var _record := UiKit.label("", 20, UiKit.BROWN)
var _records: Array = []
var _loaded := false
var _shown := ""


func _init(preview_size: Vector2, stacked: bool) -> void:
	vertical = stacked
	add_theme_constant_override(&"separation", 18)
	alignment = BoxContainer.ALIGNMENT_CENTER
	_preview = CharacterPreview.new(preview_size, 6.0)
	add_child(_preview)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override(&"separation", 6)
	add_child(rows)
	var note := UiKit.label(tr("character.note"), 17, Color(UiKit.INK, 0.75))
	for line: Label in [_name, _about, _record, note]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if stacked:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(line)


func _ready() -> void:
	var mine := await Account.fetch_mine()
	if mine.ok() and is_inside_tree():
		_records = mine.body["characters"]
		_loaded = true
		show_character(_shown)


func show_character(id: String) -> void:
	_shown = id
	_preview.show_character(id)
	_name.text = tr("character.%s" % id)
	_about.text = tr("character.%s.about" % id)
	_record.visible = _loaded
	_record.text = tr("character.unused")
	for record: Dictionary in _records:
		if record["character"] == id:
			_record.text = tr("character.record") % [int(record["matches"]), int(record["wins"])]
