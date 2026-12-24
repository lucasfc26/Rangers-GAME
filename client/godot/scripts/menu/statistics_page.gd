class_name StatisticsPage
extends Page
## This player's card and totals, favourite characters, match history and the server's ranking.

const CARD := Rect2(10, 4, 380, 660)
const CONTENT := Rect2(410, 4, 980, 580)
const MEDALS: Array[Color] = [Color("f3c64a"), Color("b9c4d0"), Color("d79a6a")]

var _content := Control.new()
var _buttons: Dictionary[String, Button] = {}
var _mine: Dictionary = {}
var _ranking: Array = []


func _init() -> void:
	super(tr("menu.statistics"))


func _ready() -> void:
	body.add_child(UiKit.place(_content, CONTENT))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 18)
	body.add_child(UiKit.place(actions, Rect2(410, 604, 900, 62)))
	for entry: Array in [["summary", "pointed_blue"], ["ranking", "pointed_gold"], ["recent", "pointed_teal"]]:
		var button := UiKit.button(tr("statistics.%s" % entry[0]), _show.bind(entry[0]), entry[1], 23)
		button.custom_minimum_size = Vector2(284, 60)
		actions.add_child(button)
		_buttons[entry[0]] = button
	_message("statistics.loading")
	_show_card({})
	add_mascot("archer", false)
	_buttons["summary"].grab_focus.call_deferred()
	var mine := await Account.fetch_mine()
	var ranking := await Account.fetch_ranking()
	if not is_inside_tree():
		return
	if not mine.ok() or not ranking.ok():
		_message("statistics.unavailable")
		return
	_mine = mine.body
	_ranking = ranking.body["ranking"]
	_show_card(_mine)
	_show("summary")


func _clear() -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()


func _message(key: String) -> void:
	_clear()
	var label := UiKit.label(tr(key), 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(UiKit.place(label, Rect2(60, 0, CONTENT.size.x - 120, CONTENT.size.y)))


func _show(section: String) -> void:
	if _mine.is_empty():
		return
	for id: String in _buttons:
		_buttons[id].modulate = Color.WHITE if id == section else Color(0.72, 0.74, 0.8)
	_clear()
	match section:
		"summary":
			_show_totals(_mine["statistics"])
			_show_favourites(_mine["characters"])
		"ranking":
			_show_table("statistics.ranking", _ranking_rows())
		"recent":
			_show_table("statistics.recent", _match_rows())


## The navy card: who this is, and how far their achievements are.
func _show_card(mine: Dictionary) -> void:
	var old := body.get_node_or_null("Card")
	if old != null:
		old.free()
	var card := UiKit.panel(UiKit.box(UiKit.NAVY, Color("c9a469"), 14, 4, 22))
	card.name = "Card"
	body.add_child(UiKit.place(card, CARD))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 14)
	card.add_child(rows)
	var frame := UiKit.panel(UiKit.box(UiKit.BLUE.darkened(0.2), UiKit.GOLD, 14, 5, 6))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var face := CharacterPreview.new(Vector2(210, 200), 4.0)
	face.zoom = 1.45
	face.show_character(Settings.character)
	frame.add_child(face)
	rows.add_child(frame)
	var profile: Dictionary = mine.get("profile", Settings.profile())
	var player_name := UiKit.heading(profile["name"], 34, UiKit.LIGHT)
	player_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_name.clip_text = true
	rows.add_child(player_name)
	if mine.is_empty():
		return
	var worn: String = profile["title"]
	rows.add_child(UiKit.plate("header_gold", tr("achievement.%s" % worn) if not worn.is_empty() else tr("statistics.no_title"), 21, UiKit.INK, 46.0))
	var done: int = mine["achievements"].filter(AchievementsPage.is_complete).size()
	var count: int = mine["achievements"].size()
	rows.add_child(UiKit.heading(tr("menu.achievements"), 21, UiKit.LIGHT))
	rows.add_child(UiKit.progress_bar(done, count, UiKit.GOLD, "%d / %d" % [done, count], 28))
	rows.add_child(UiKit.label(tr("statistics.time"), 19, Color("bcd3e6")))
	var minutes := int(mine["statistics"]["secondsPlayed"]) / 60
	rows.add_child(UiKit.heading("%d h %02d min" % [minutes / 60, minutes % 60], 30, UiKit.LIGHT))


func _section(rect: Rect2, title: String) -> VBoxContainer:
	var panel := UiKit.panel(UiKit.box(Color("fdf6e6"), UiKit.SAND_DARK, 12, 3, 16))
	_content.add_child(UiKit.place(panel, rect))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 12)
	panel.add_child(rows)
	var header := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND_DARK, 16, 2, 6))
	var text := UiKit.heading(tr(title), 21)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(text)
	rows.add_child(header)
	return rows


func _show_totals(totals: Dictionary) -> void:
	var rows := _section(Rect2(0, 0, 540, 580), "statistics.general")
	var matches := int(totals["matches"])
	var wins := int(totals["wins"])
	var eliminations := int(totals["eliminations"])
	var deaths := int(totals["deaths"])
	var fired := int(totals["arrowsFired"])
	var top := HBoxContainer.new()
	rows.add_child(top)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_tile("statistics.matches", str(matches), "swords"))
	var pair := HBoxContainer.new()
	pair.add_child(_tile("statistics.wins", str(wins)))
	pair.add_child(_tile("statistics.losses", str(matches - wins)))
	left.add_child(pair)
	top.add_child(left)
	var ring := RateRing.new()
	ring.rate = float(wins) / matches if matches > 0 else 0.0
	ring.caption = tr("statistics.win_rate")
	ring.known = matches > 0
	top.add_child(ring)
	var middle := HBoxContainer.new()
	middle.add_child(_tile("statistics.eliminations", str(eliminations)))
	middle.add_child(_tile("statistics.deaths", str(deaths)))
	middle.add_child(_tile("statistics.ratio", "%.2f" % (float(eliminations) / deaths) if deaths > 0 else "–"))
	rows.add_child(middle)
	var bottom := HBoxContainer.new()
	bottom.add_child(_tile("statistics.accuracy", "%.1f%%" % (100.0 * totals["arrowsHit"] / fired) if fired > 0 else "–"))
	bottom.add_child(_tile("statistics.arrows", str(fired)))
	bottom.add_child(_tile("statistics.falls", str(int(totals["falls"]))))
	rows.add_child(bottom)
	for part: Control in [top, middle, bottom]:
		part.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _tile(caption: String, value: String, icon: String = "") -> Control:
	var tile := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND_DARK, 10, 2, 9))
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	tile.add_child(row)
	if not icon.is_empty():
		var picture := UiKit.picture(UiKit.icon(icon), Vector2(46, 46))
		picture.modulate = UiKit.BROWN
		row.add_child(picture)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", -2)
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(rows)
	for line: Label in [UiKit.label(tr(caption), 18), UiKit.heading(value, 32)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(line)
	return tile


func _show_favourites(characters: Array) -> void:
	var rows := _section(Rect2(556, 0, 424, 580), "statistics.favourites")
	if characters.is_empty():
		rows.add_child(_centered(tr("statistics.none")))
	for i: int in mini(characters.size(), 4):
		var record: Dictionary = characters[i]
		var card := UiKit.panel(UiKit.box(MEDALS[i].lightened(0.55) if i < MEDALS.size() else UiKit.CREAM, UiKit.SAND_DARK, 10, 2, 8))
		var row := HBoxContainer.new()
		card.add_child(row)
		var place := UiKit.heading(str(i + 1), 28, UiKit.BROWN)
		place.custom_minimum_size.x = 28
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(place)
		var face := CharacterPreview.new(Vector2(84, 84), 1.0)
		face.zoom = 1.4
		face.show_character(record["character"])
		row.add_child(face)
		var texts := VBoxContainer.new()
		texts.alignment = BoxContainer.ALIGNMENT_CENTER
		texts.add_theme_constant_override(&"separation", 0)
		texts.add_child(UiKit.heading(tr("character.%s" % record["character"]), 23))
		var played := int(record["matches"])
		texts.add_child(UiKit.label(tr("statistics.character_line") % [played, roundi(100.0 * record["wins"] / played)], 18))
		row.add_child(texts)
		rows.add_child(card)


func _centered(text: String) -> Label:
	var label := UiKit.label(text, 21)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _ranking_rows() -> Array:
	var result: Array = [["#", tr("statistics.player"), tr("statistics.wins"), tr("statistics.eliminations"), tr("statistics.matches")]]
	for i: int in mini(_ranking.size(), 10):
		var entry: Dictionary = _ranking[i]
		result.append([str(i + 1), entry["name"], str(int(entry["wins"])), str(int(entry["eliminations"])), str(int(entry["matches"]))])
	return result


func _match_rows() -> Array:
	var result: Array = [[tr("statistics.result"), tr("setting.map"), tr("setting.mode"), tr("menu.character"), tr("statistics.eliminations")]]
	for entry: Dictionary in _mine["matches"].slice(0, 10):
		var outcome := tr("statistics.won") if entry["won"] else tr("statistics.place") % [int(entry["placement"]), int(entry["players"])]
		result.append([
			outcome, tr("map.%s" % entry["map"]), tr("mode.%s" % entry["mode"]), tr("character.%s" % entry["character"]),
			str(int(entry["eliminations"])),
		])
	return result


## The first row holds the headings.
func _show_table(title: String, lines: Array) -> void:
	var rows := _section(Rect2(0, 0, 980, 580), title)
	if lines.size() == 1:
		rows.add_child(_centered(tr("statistics.none")))
		return
	var grid := GridContainer.new()
	grid.columns = lines[0].size()
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 11)
	rows.add_child(grid)
	for i: int in lines.size():
		for text: String in lines[i]:
			var cell := UiKit.heading(text, 19, UiKit.BROWN) if i == 0 else UiKit.label(text, 21)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.clip_text = true
			cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			grid.add_child(cell)
