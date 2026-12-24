class_name UiKit
extends RefCounted
## The game's interface look: parchment panels, wooden buttons, chunky outlines.

const INK := Color("3a2418")
const PARCHMENT := Color("f8ecca")
const PARCHMENT_DARK := Color("e6d1a0")
const WOOD := Color("b9793f")
const WOOD_DARK := Color("7a4a2b")
const GOLD := Color("f6c445")
const GREEN := Color("5fb04a")
const RED := Color("d8483f")

static var _theme: Theme


static func theme() -> Theme:
	if _theme == null:
		_theme = _build_theme()
	return _theme


static func box(fill: Color, border: Color = INK, radius: int = 14, border_width: int = 4, margin: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.border_width_bottom = border_width + 3
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	style.anti_aliasing_size = 1.2
	return style


static func _build_theme() -> Theme:
	var result := Theme.new()
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.7
	result.default_font = font
	result.default_font_size = 20

	result.set_color(&"font_color", &"Label", INK)
	result.set_stylebox(&"panel", &"PanelContainer", box(PARCHMENT, WOOD_DARK, 20, 5, 22))
	result.set_stylebox(&"panel", &"PopupMenu", box(PARCHMENT, WOOD_DARK, 10, 3, 8))
	result.set_color(&"font_color", &"PopupMenu", INK)
	result.set_color(&"font_hover_color", &"PopupMenu", WOOD_DARK)
	result.set_constant(&"separation", &"VBoxContainer", 10)
	result.set_constant(&"separation", &"HBoxContainer", 12)

	var focus := box(Color.TRANSPARENT, GOLD, 16, 4, 14)
	focus.draw_center = false
	focus.border_width_bottom = 4
	focus.set_expand_margin_all(4)
	for type: StringName in [&"Button", &"OptionButton"]:
		result.set_stylebox(&"normal", type, _button(WOOD))
		result.set_stylebox(&"hover", type, _button(WOOD.lightened(0.18)))
		result.set_stylebox(&"pressed", type, _button(WOOD.darkened(0.15), true))
		result.set_stylebox(&"disabled", type, _button(Color("b7a78c")))
		result.set_stylebox(&"focus", type, focus)
		for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			result.set_color(color, type, Color("fff8e6"))
		result.set_color(&"font_disabled_color", type, Color("efe6d2"))
		result.set_color(&"font_outline_color", type, INK)
		result.set_constant(&"outline_size", type, 6)
	result.set_font_size(&"font_size", &"Button", 22)

	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		result.set_color(color, &"CheckButton", INK)
	result.set_color(&"font_disabled_color", &"CheckButton", INK.lightened(0.35))
	result.set_stylebox(&"focus", &"CheckButton", focus)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		result.set_stylebox(state, &"CheckButton", StyleBoxEmpty.new())
	result.set_constant(&"outline_size", &"CheckButton", 0)

	result.set_stylebox(&"normal", &"LineEdit", box(Color("fffaf0"), WOOD_DARK, 10, 3, 10))
	result.set_stylebox(&"focus", &"LineEdit", box(Color("fffaf0"), GOLD, 10, 3, 10))
	result.set_color(&"font_color", &"LineEdit", INK)
	result.set_color(&"caret_color", &"LineEdit", INK)
	result.set_color(&"font_placeholder_color", &"LineEdit", Color(INK, 0.45))

	var track := box(PARCHMENT_DARK, WOOD_DARK, 6, 2, 4)
	result.set_stylebox(&"slider", &"HSlider", track)
	result.set_stylebox(&"grabber_area", &"HSlider", box(GOLD, WOOD_DARK, 6, 2, 4))
	result.set_stylebox(&"grabber_area_highlight", &"HSlider", box(GOLD.lightened(0.2), WOOD_DARK, 6, 2, 4))
	return result


static func _button(fill: Color, sunken: bool = false) -> StyleBoxFlat:
	var style := box(fill, INK, 14, 3, 12)
	style.content_margin_left = 22
	style.content_margin_right = 22
	if sunken:
		style.border_width_bottom = 3
		style.expand_margin_top = -3
	return style


## Recolors one button, for the main action of a screen or a dangerous one.
static func tint(button: Button, fill: Color) -> Button:
	button.add_theme_stylebox_override(&"normal", _button(fill))
	button.add_theme_stylebox_override(&"hover", _button(fill.lightened(0.15)))
	button.add_theme_stylebox_override(&"pressed", _button(fill.darkened(0.15), true))
	return button


static func label(text: String, size: int = 20, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override(&"font_size", size)
	result.add_theme_color_override(&"font_color", color)
	return result


## Large light text with a dark outline, readable over any background.
static func banner(text: String, size: int, color: Color = Color("fff3d0")) -> Label:
	var result := label(text, size, color)
	result.add_theme_color_override(&"font_outline_color", Color("2b1a2e"))
	result.add_theme_constant_override(&"outline_size", maxi(size / 4, 8))
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func button(text: String, action: Callable) -> Button:
	var result := Button.new()
	result.text = text
	result.pressed.connect(func() -> void: Sound.play_interface("click"))
	result.pressed.connect(action)
	return result
