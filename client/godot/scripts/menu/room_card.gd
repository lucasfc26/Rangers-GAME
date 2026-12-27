class_name RoomCard
extends PanelContainer
## One room of the list: its arena, name, rules, how full it is and a button to go in.

signal entered(room: Dictionary)

const THUMBNAIL := Vector2(140, 79)

var button: Button


func _init(room: Dictionary) -> void:
	var waiting: bool = room["phase"] in ["lobby", "results"]
	add_theme_stylebox_override(&"panel", UiKit.box(Color("fdf6e6") if room["open"] else UiKit.SAND, UiKit.SAND_DARK, 12, 3, 9))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	add_child(row)
	row.add_child(_thumbnail(room["map"]))

	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 1)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	texts.add_child(top)
	if room["hasPassword"]:
		var lock := UiKit.picture(UiKit.icon("lock"), Vector2(26, 26))
		lock.modulate = UiKit.BROWN
		top.add_child(lock)
	var title := UiKit.heading(title_of(room["title"], room["host"]), 25)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(title)
	texts.add_child(_line("%s  •  %s" % [tr("mode.%s" % room["mode"]), tr("map.%s" % room["map"])]))
	texts.add_child(_line(tr("rooms.host") % room["host"]))

	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override(&"separation", -2)
	side.custom_minimum_size.x = 150
	row.add_child(side)
	var count := UiKit.heading("%d/%d" % [int(room["players"]), int(room["maxPlayers"])], 30)
	var status := UiKit.heading(tr("rooms.waiting" if waiting else "rooms.playing"), 17, UiKit.GREEN.darkened(0.25) if waiting else UiKit.RED)
	for label: Label in [count, status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(label)

	var action := "rooms.enter" if waiting else "rooms.watch"
	button = UiKit.button(tr(action if room["open"] else "rooms.closed"), func() -> void: entered.emit(room), "button_green" if waiting else "button_blue", 22)
	button.disabled = not room["open"]
	button.custom_minimum_size = Vector2(140, 58)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(button)


## The name its creator chose, or one made from the host's name in this player's language.
static func title_of(title: String, host: String) -> String:
	return title if not title.is_empty() else TranslationServer.translate("rooms.default_title") % host


func _line(text: String) -> Label:
	var line := UiKit.label(text, 18, Color(UiKit.INK, 0.85))
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return line


func _thumbnail(map_id: String) -> Control:
	var path := ""
	if map_id in GameData.map_ids():
		path = "res://assets/environments/%s/scene.webp" % GameData.arena_map(map_id).theme
	var texture: Texture2D = load(path if ResourceLoader.exists(path) else ArtBox.FOLDER + "backdrop.png")
	var result := UiKit.picture(texture, THUMBNAIL)
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return result
