class_name MapCard
extends Button
## One arena to choose: its picture, name and what it is like. The chosen one glows.

const SIZE := Vector2(372, 262)

var _check: Control


func _init(id: String) -> void:
	custom_minimum_size = SIZE
	var picture := UiKit.picture(picture_of(id), Vector2(SIZE.x - 14, 192))
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.clip_contents = true
	add_child(UiKit.place(picture, Rect2(7, 7, SIZE.x - 14, 192)))
	var title := UiKit.heading(tr("map.%s" % id), 23)
	var about := UiKit.label(tr("map_about.%s" % id), 16, Color(UiKit.INK, 0.8))
	for label: Label in [title, about]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UiKit.place(title, Rect2(7, 200, SIZE.x - 14, 30)))
	add_child(UiKit.place(about, Rect2(7, 229, SIZE.x - 14, 24)))
	_check = UiKit.panel(UiKit.box(Color("2f8fb8"), CharacterGrid.GLOW, 10, 3, 5))
	_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_check.add_child(UiKit.picture(UiKit.icon("check"), Vector2(30, 30)))
	add_child(UiKit.place(_check, Rect2(SIZE.x - 58, 14, 44, 44)))


## Guests see the same card, but only the host can press it.
func show_choice(chosen: bool, can_choose: bool) -> void:
	_check.visible = chosen
	disabled = not can_choose
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_choose else Control.CURSOR_ARROW
	modulate = Color.WHITE if chosen or can_choose else Color(0.72, 0.76, 0.84)
	var normal := UiKit.box(UiKit.CREAM, CharacterGrid.GLOW if chosen else UiKit.SAND_DARK, 12, 6 if chosen else 3, 4)
	if chosen:
		normal.shadow_color = Color(CharacterGrid.GLOW, 0.7)
		normal.shadow_size = 12
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("fffaf0")
	if not chosen:
		hover.border_color = UiKit.GOLD
	for state: StringName in [&"normal", &"pressed", &"disabled"]:
		add_theme_stylebox_override(state, normal)
	add_theme_stylebox_override(&"hover", hover)


## The illustration of an arena, a drawn preview, or the menu backdrop for one this version does not know.
static func picture_of(id: String) -> Texture2D:
	if id in GameData.map_ids():
		for file: String in ["scene", "preview"]:
			var path := "res://assets/environments/%s/%s.webp" % [GameData.arena_map(id).theme, file]
			if ResourceLoader.exists(path):
				return load(path)
	return load(ArtBox.FOLDER + "backdrop.png")
