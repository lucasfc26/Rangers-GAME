class_name CharacterGrid
extends GridContainer
## One card per character; the chosen one glows.

signal chosen(id: String)

const GLOW := Color("6fe3ff")

var _card_size: Vector2
var _cards: Dictionary[String, Button] = {}
var _ribbons: Dictionary[String, Control] = {}


func _init(card_size: Vector2) -> void:
	_card_size = card_size
	columns = 4
	add_theme_constant_override(&"h_separation", 14)
	add_theme_constant_override(&"v_separation", 14)
	for id: String in GameData.match_config()["characters"]:
		add_child(_card(id))


func _card(id: String) -> Button:
	var card := Button.new()
	card.custom_minimum_size = _card_size
	card.pressed.connect(func() -> void:
		Sound.play_interface("click")
		mark(id)
		chosen.emit(id)
	)
	var preview := CharacterPreview.new(_card_size - Vector2(10, 40), 4.0)
	preview.show_character(id)
	card.add_child(UiKit.place(preview, Rect2(5, 6, _card_size.x - 10, _card_size.y - 42)))
	var strip := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND, 6, 0, 0))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := UiKit.heading(tr("character.%s" % id), 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.add_child(title)
	card.add_child(UiKit.place(strip, Rect2(5, _card_size.y - 35, _card_size.x - 10, 30)))
	var ribbon := UiKit.panel(UiKit.box(Color("2f8fb8"), GLOW, 8, 2, 3))
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_child(UiKit.picture(UiKit.icon("check"), Vector2(20, 20)))
	card.add_child(UiKit.place(ribbon, Rect2(_card_size.x - 34, 6, 28, 28)))
	_cards[id] = card
	_ribbons[id] = ribbon
	return card


func mark(selected: String) -> void:
	for id: String in _cards:
		var on := id == selected
		var normal := UiKit.box(UiKit.CREAM, GLOW if on else UiKit.SAND_DARK, 10, 4 if on else 3, 4)
		if on:
			normal.shadow_color = Color(GLOW, 0.65)
			normal.shadow_size = 9
		var hover: StyleBoxFlat = normal.duplicate()
		hover.bg_color = Color("fffaf0")
		if not on:
			hover.border_color = UiKit.GOLD
		for state: StringName in [&"normal", &"pressed"]:
			_cards[id].add_theme_stylebox_override(state, normal)
		_cards[id].add_theme_stylebox_override(&"hover", hover)
		_ribbons[id].visible = on


func focus_on(id: String) -> void:
	_cards[id].grab_focus()
