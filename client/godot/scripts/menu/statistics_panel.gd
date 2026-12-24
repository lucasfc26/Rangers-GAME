class_name StatisticsPanel
extends VBoxContainer
## This player's totals, latest matches and the server's ranking.

signal closed

var _content := VBoxContainer.new()


func _ready() -> void:
	var title := UiKit.label(tr("menu.statistics"), 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	add_child(_content)
	var back := UiKit.tint(UiKit.button(tr("common.back"), closed.emit), UiKit.GREEN)
	add_child(back)
	back.grab_focus.call_deferred()
	_message("statistics.loading")
	var mine := await Account.fetch_mine()
	var ranking := await Account.fetch_ranking()
	if not is_inside_tree():
		return
	if mine.ok() and ranking.ok():
		_show(mine.body, ranking.body["ranking"])
	else:
		_message("statistics.unavailable")


func _message(key: String) -> void:
	_clear()
	var label := UiKit.label(tr(key), 20)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(620, 120)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_content.add_child(label)


func _clear() -> void:
	for child: Node in _content.get_children():
		child.queue_free()


func _show(mine: Dictionary, ranking: Array) -> void:
	_clear()
	var totals: Dictionary = mine["statistics"]
	var fired := int(totals["arrowsFired"])
	var accuracy := "%d%%" % roundi(100.0 * totals["arrowsHit"] / fired) if fired > 0 else "–"
	var tiles := GridContainer.new()
	tiles.columns = 4
	tiles.add_theme_constant_override(&"h_separation", 10)
	tiles.add_theme_constant_override(&"v_separation", 10)
	for tile: Array in [
		["matches", str(int(totals["matches"]))], ["wins", str(int(totals["wins"]))], ["eliminations", str(int(totals["eliminations"]))],
		["accuracy", accuracy], ["arrows", str(fired)], ["deaths", str(int(totals["deaths"]))], ["falls", str(int(totals["falls"]))],
		["time", "%d min" % (int(totals["secondsPlayed"]) / 60)],
	]:
		tiles.add_child(_tile(tr("statistics.%s" % tile[0]), tile[1]))
	_content.add_child(tiles)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override(&"separation", 26)
	_content.add_child(columns)
	columns.add_child(_table("statistics.recent", mine["matches"].slice(0, 6).map(_match_line)))
	columns.add_child(_table("statistics.ranking", _ranking_lines(ranking.slice(0, 6))))


func _tile(caption: String, value: String) -> Control:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(176, 78)
	tile.add_theme_stylebox_override(&"panel", UiKit.box(UiKit.PARCHMENT_DARK, UiKit.WOOD_DARK, 12, 2, 8))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 0)
	for line: Label in [UiKit.label(value, 28, UiKit.RED), UiKit.label(caption, 15)]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(line)
	tile.add_child(rows)
	return tile


func _match_line(entry: Dictionary) -> String:
	var outcome := tr("statistics.won") if entry["won"] else tr("statistics.place") % [int(entry["placement"]), int(entry["players"])]
	return "%s – %s" % [tr("map.%s" % entry["map"]), outcome]


func _ranking_lines(entries: Array) -> Array:
	var lines: Array = []
	for i: int in entries.size():
		lines.append("%d. %s – %s" % [i + 1, entries[i]["name"], tr("statistics.wins_count") % int(entries[i]["wins"])])
	return lines


func _table(title: String, lines: Array) -> Control:
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.custom_minimum_size.x = 350
	rows.add_child(UiKit.label(tr(title), 22, UiKit.WOOD_DARK))
	if lines.is_empty():
		lines = [tr("statistics.none")]
	for line: String in lines:
		var label := UiKit.label(line, 17)
		label.clip_text = true
		rows.add_child(label)
	return rows
