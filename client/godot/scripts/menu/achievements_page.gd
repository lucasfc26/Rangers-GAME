class_name AchievementsPage
extends Page
## Goals counted by the server from the matches played. A completed one unlocks a title to wear.

const TABS: Dictionary[String, String] = {"all": "trophy", "combat": "swords", "heroes": "helmet", "special": "star"}

var _tabs: Dictionary[String, Button] = {}
var _list := VBoxContainer.new()
var _total := HBoxContainer.new()
var _achievements: Array = []
var _worn := ""
var _tab := "all"


func _init() -> void:
	super(tr("menu.achievements"))


func _ready() -> void:
	var trophy := UiKit.art("trophy", Vector2(128, 136))
	trophy.position = Vector2(430, 26)
	add_child(trophy)
	add_child(UiKit.place(_total, Rect2(1130, 124, 350, 44)))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 12)
	body.add_child(UiKit.place(bar, Rect2(30, 12, 1340, 64)))
	for id: String in TABS:
		var tab := UiKit.button(tr("achievements.%s" % id), _show_tab.bind(id), "button_blue", 24)
		tab.icon = UiKit.icon(TABS[id])
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(tab)
		_tabs[id] = tab
	var back := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND_DARK, 12, 3, 14))
	body.add_child(UiKit.place(back, Rect2(20, 84, 1360, 580)))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	back.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 12)
	scroll.add_child(_list)
	add_mascot("mage", true)
	add_mascot("skeleton", false)
	_message("statistics.loading")
	_tabs["all"].grab_focus.call_deferred()
	var mine := await Account.fetch_mine()
	if not is_inside_tree():
		return
	if not mine.ok():
		_message("achievements.unavailable")
		return
	_achievements = mine.body["achievements"]
	_worn = mine.body["profile"]["title"]
	_show_total()
	_show_tab(_tab)


static func is_complete(achievement: Dictionary) -> bool:
	return int(achievement["value"]) >= int(achievement["goal"])


func _show_total() -> void:
	var done := _achievements.filter(is_complete).size()
	var count := _achievements.size()
	var bar := UiKit.progress_bar(done, count, UiKit.GOLD, tr("achievements.total") % [done, count], 30)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_total.add_child(bar)


func _message(key: String) -> void:
	_clear()
	var label := UiKit.label(tr(key), 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.y = 400
	_list.add_child(label)


func _clear() -> void:
	for child: Node in _list.get_children():
		_list.remove_child(child)
		child.queue_free()


func _show_tab(id: String) -> void:
	_tab = id
	for other: String in _tabs:
		_tabs[other].modulate = Color.WHITE if other == id else Color(0.62, 0.68, 0.78)
	if _achievements.is_empty():
		return
	_clear()
	var open := _achievements.filter(func(a: Dictionary) -> bool: return not is_complete(a))
	for achievement: Dictionary in _achievements.filter(is_complete) + open:
		if id == "all" or achievement["group"] == id:
			_list.add_child(_card(achievement))


func _card(achievement: Dictionary) -> Control:
	var id: String = achievement["id"]
	var value := int(achievement["value"])
	var goal := int(achievement["goal"])
	var complete := is_complete(achievement)
	var card := UiKit.panel(UiKit.box(Color("ffe9a8") if complete else UiKit.CREAM, UiKit.GOLD if complete else UiKit.SAND_DARK, 12, 3, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 20)
	card.add_child(row)
	var medal := UiKit.art("medal_%s" % achievement["group"], Vector2(104, 104))
	medal.modulate = Color.WHITE if complete else Color(1, 1, 1, 0.45)
	row.add_child(medal)

	var texts := VBoxContainer.new()
	texts.custom_minimum_size.x = 660
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 5)
	row.add_child(texts)
	texts.add_child(UiKit.heading(tr("achievement.%s" % id), 26))
	texts.add_child(UiKit.label(tr("achievement.%s.about" % id), 20))
	texts.add_child(UiKit.progress_bar(value, goal, UiKit.GOLD if complete else UiKit.BLUE, "%d / %d" % [mini(value, goal), goal], 24))

	var reward := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND, 8, 0, 10))
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(reward)
	var reward_rows := VBoxContainer.new()
	reward_rows.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.add_child(reward_rows)
	for line: Label in [UiKit.label(tr("achievements.title"), 17), UiKit.heading("« %s »" % tr("achievement.%s" % id), 21, UiKit.RED.darkened(0.15))]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reward_rows.add_child(line)

	var action := CenterContainer.new()
	action.custom_minimum_size.x = 196
	row.add_child(action)
	if not complete:
		action.add_child(UiKit.heading(tr("achievements.in_progress") % (100 * value / goal), 19, UiKit.BROWN))
	else:
		var wearing := id == _worn
		var button := UiKit.button(
			tr("achievements.wearing" if wearing else "achievements.wear"), _wear.bind("" if wearing else id),
			"pointed_green" if wearing else "pointed_gold", 20
		)
		button.custom_minimum_size = Vector2(190, 56)
		action.add_child(button)
	return card


func _wear(id: String) -> void:
	var reply := await Account.wear_title(id)
	if not is_inside_tree():
		return
	if reply.ok():
		_worn = reply.body["profile"]["title"]
	_show_tab(_tab)
