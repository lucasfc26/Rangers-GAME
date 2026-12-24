class_name UiKit
extends RefCounted
## The game's interface look: illustrated frames, ribbons and buttons on cream and navy panels.

const INK := Color("4a2c17")
const CREAM := Color("fbf0d9")
const SAND := Color("eddcbd")
const SAND_DARK := Color("cbb083")
const NAVY := Color("2b4d70")
const NAVY_DARK := Color("1f3a57")
const BROWN := Color("6b4a31")
const GOLD := Color("f3b93c")
const GREEN := Color("4f9d48")
const RED := Color("c8413a")
const BLUE := Color("4fa3d8")
const LIGHT := Color("fff6e0")
const ICONS := "res://assets/UI/icons/%s.svg"

static var _theme: Theme
## Weight and spacing → font.
static var _fonts: Dictionary[Vector2, FontVariation] = {}


static func theme() -> Theme:
	if _theme == null:
		_theme = _build_theme()
	return _theme


static func font(size: int) -> Font:
	return _condensed(0.45, size)


## Titles and buttons.
static func heavy_font(size: int) -> Font:
	return _condensed(0.75, size)


static func icon(id: String) -> Texture2D:
	return load(ICONS % id)


## A flat rounded panel, for cards, tiles and tracks.
static func box(fill: Color, border: Color = INK, radius: int = 10, border_width: int = 2, margin: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	style.anti_aliasing_size = 1.0
	return style


## Narrow letters. Only their shapes shrink, so the space between them is taken out by size.
static func _condensed(weight: float, size: int) -> FontVariation:
	var spacing := -roundi(size * 0.045)
	var key := Vector2(weight, spacing)
	if not _fonts.has(key):
		var result := FontVariation.new()
		result.base_font = ThemeDB.fallback_font
		result.variation_embolden = weight
		result.variation_transform = Transform2D(Vector2(0.9, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
		result.spacing_glyph = spacing
		_fonts[key] = result
	return _fonts[key]


static func _build_theme() -> Theme:
	var result := Theme.new()
	result.default_font = font(21)
	result.default_font_size = 21
	result.set_color(&"font_color", &"Label", INK)
	result.set_stylebox(&"panel", &"PanelContainer", ArtBox.frame(CREAM))
	result.set_constant(&"separation", &"VBoxContainer", 10)
	result.set_constant(&"separation", &"HBoxContainer", 12)
	_theme_buttons(result)
	_theme_fields(result)
	return result


static func _theme_buttons(result: Theme) -> void:
	_set_states(func(state: StringName, style: StyleBox) -> void: result.set_stylebox(state, &"Button", style), "button_blue")
	result.set_font(&"font", &"Button", heavy_font(23))
	result.set_font_size(&"font_size", &"Button", 23)
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		result.set_color(color, &"Button", LIGHT)
	result.set_color(&"font_disabled_color", &"Button", Color(LIGHT, 0.7))
	result.set_color(&"font_outline_color", &"Button", Color("2a2433", 0.85))
	result.set_constant(&"outline_size", &"Button", 5)
	result.set_constant(&"icon_max_width", &"Button", 30)
	result.set_constant(&"h_separation", &"Button", 10)

	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		result.set_stylebox(state, &"CheckButton", StyleBoxEmpty.new())
	result.set_stylebox(&"focus", &"CheckButton", _focus())
	result.set_font(&"font", &"CheckButton", result.default_font)
	result.set_font_size(&"font_size", &"CheckButton", 20)
	result.set_constant(&"outline_size", &"CheckButton", 0)
	result.set_constant(&"icon_max_width", &"CheckButton", 0)
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
		result.set_color(color, &"CheckButton", INK)
	result.set_color(&"font_disabled_color", &"CheckButton", Color(INK, 0.6))
	for name: String in ["checked", "unchecked"]:
		var picture := icon("toggle_on" if name == "checked" else "toggle_off")
		result.set_icon(name, &"CheckButton", _scaled(picture, Vector2(58, 31)))
		result.set_icon(name + "_disabled", &"CheckButton", _scaled(picture, Vector2(58, 31), 0.6))


static func _theme_fields(result: Theme) -> void:
	var field := box(Color("fffaf0"), SAND_DARK, 8, 2, 9)
	var lit := box(Color("fffaf0"), GOLD, 8, 3, 8)
	result.set_stylebox(&"normal", &"LineEdit", field)
	result.set_stylebox(&"focus", &"LineEdit", lit)
	for color: StringName in [&"font_color", &"caret_color"]:
		result.set_color(color, &"LineEdit", INK)
	result.set_color(&"font_placeholder_color", &"LineEdit", Color(INK, 0.5))
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		var style: StyleBoxFlat = (lit if state in [&"hover", &"focus"] else field).duplicate()
		style.draw_center = state != &"focus"
		style.content_margin_left = 14.0
		style.content_margin_right = 14.0
		style.set_content_margin(SIDE_TOP, 5.0)
		style.set_content_margin(SIDE_BOTTOM, 5.0)
		result.set_stylebox(state, &"OptionButton", style)
	for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		result.set_color(color, &"OptionButton", INK)
	result.set_color(&"font_disabled_color", &"OptionButton", Color(INK, 0.7))
	result.set_constant(&"outline_size", &"OptionButton", 0)
	result.set_font(&"font", &"OptionButton", result.default_font)
	result.set_icon(&"arrow", &"OptionButton", icon("arrow_down"))
	result.set_stylebox(&"panel", &"PopupMenu", box(CREAM, BROWN, 8, 2, 8))
	result.set_stylebox(&"hover", &"PopupMenu", box(SAND, SAND, 6, 0, 4))
	result.set_color(&"font_color", &"PopupMenu", INK)
	result.set_color(&"font_hover_color", &"PopupMenu", INK)

	result.set_stylebox(&"slider", &"HSlider", box(BROWN, BROWN.darkened(0.25), 7, 2, 6))
	result.set_stylebox(&"grabber_area", &"HSlider", box(GOLD, BROWN.darkened(0.25), 7, 2, 6))
	result.set_stylebox(&"grabber_area_highlight", &"HSlider", box(GOLD.lightened(0.2), BROWN.darkened(0.25), 7, 2, 6))
	result.set_icon(&"grabber", &"HSlider", icon("knob"))
	result.set_icon(&"grabber_highlight", &"HSlider", icon("knob_lit"))
	result.set_stylebox(&"scroll", &"VScrollBar", box(Color(BROWN, 0.35), BROWN, 6, 1, 5))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		result.set_stylebox(state, &"VScrollBar", box(BROWN.lightened(0.25), BROWN, 6, 1, 5))


static func _scaled(picture: Texture2D, size: Vector2, alpha: float = 1.0) -> Texture2D:
	var image := picture.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(int(size.x), int(size.y), Image.INTERPOLATE_LANCZOS)
	if alpha < 1.0:
		for y: int in image.get_height():
			for x: int in image.get_width():
				var pixel := image.get_pixel(x, y)
				image.set_pixel(x, y, Color(pixel, pixel.a * alpha))
	return ImageTexture.create_from_image(image)


static func _focus() -> StyleBoxFlat:
	var focus := box(Color.TRANSPARENT, Color("fff0a0"), 12, 3, 8)
	focus.draw_center = false
	focus.set_expand_margin_all(2.0)
	return focus


static func _set_states(assign: Callable, piece: String, margin: float = 0.0) -> void:
	var looks: Dictionary[StringName, Color] = {
		&"normal": Color.WHITE, &"hover": Color(1.13, 1.13, 1.13), &"pressed": Color(0.82, 0.82, 0.82),
		&"hover_pressed": Color(0.9, 0.9, 0.9), &"disabled": Color(0.62, 0.62, 0.66),
	}
	var pointed := piece.begins_with("pointed") or piece == "button_start"
	var margin_x := margin if margin > 0.0 else (34.0 if pointed else 18.0)
	for state: StringName in looks:
		assign.call(state, ArtBox.of(piece, margin_x, margin if margin > 0.0 else 9.0, looks[state]))
	if pointed:
		var glow := ArtBox.of(piece, margin_x, 9.0, Color(1.0, 0.95, 0.6, 0.35))
		assign.call(&"focus", glow)
	else:
		assign.call(&"focus", _focus())


## Dresses a button in one of the pieces called button_* or pointed_*.
static func dress(button: Button, piece: String) -> Button:
	_set_states(button.add_theme_stylebox_override, piece)
	return button


static func button(text: String, action: Callable, piece: String = "button_blue", font_size: int = 23) -> Button:
	var result := Button.new()
	result.text = text
	result.custom_minimum_size.y = 50.0
	result.add_theme_font_size_override(&"font_size", font_size)
	result.add_theme_font_override(&"font", heavy_font(font_size))
	if piece != "button_blue":
		dress(result, piece)
	result.pressed.connect(func() -> void: Sound.play_interface("click"))
	result.pressed.connect(action)
	return result


## A square button with a white picture, or with a piece that already contains one.
static func icon_button(icon_id: String, action: Callable, tooltip: String) -> Button:
	var result := button("", action, "button_icon")
	result.icon = icon(icon_id)
	_set_states(result.add_theme_stylebox_override, "button_icon", 9.0)
	result.add_theme_constant_override(&"icon_max_width", 40)
	result.expand_icon = true
	result.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.custom_minimum_size = Vector2(64, 64)
	result.tooltip_text = tooltip
	return result


## The drawn cross or arrow.
static func picture_button(piece: String, action: Callable, tooltip: String) -> Button:
	var result := button("", action, piece)
	result.custom_minimum_size = ArtBox.natural_size(piece)
	result.tooltip_text = tooltip
	return result


static func label(text: String, size: int = 20, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override(&"font_size", size)
	result.add_theme_font_override(&"font", font(size))
	result.add_theme_color_override(&"font_color", color)
	return result


## Heavy text for titles.
static func heading(text: String, size: int = 26, color: Color = INK) -> Label:
	var result := label(text, size, color)
	result.add_theme_font_override(&"font", heavy_font(size))
	return result


## Large light text with a dark outline, readable over any background.
static func banner(text: String, size: int, color: Color = LIGHT) -> Label:
	var result := heading(text, size, color)
	result.add_theme_color_override(&"font_outline_color", Color("33231c"))
	result.add_theme_constant_override(&"outline_size", maxi(size / 4, 7))
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Text on one of the drawn headers or ribbons.
static func plate(piece: String, text: String, font_size: int, color: Color = LIGHT, margin_x: float = 60.0) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override(&"panel", ArtBox.of(piece, margin_x, 4.0))
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := heading(text, font_size, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.name = "Text"
	result.add_child(title)
	return result


static func panel(style: StyleBox) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override(&"panel", style)
	return result


static func progress_bar(value: float, goal: float, color: Color, text: String = "", height: float = 22.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxf(goal, 0.001)
	bar.value = minf(value, goal)
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override(&"background", box(BROWN.darkened(0.1), BROWN.darkened(0.35), int(height / 2.0), 2, 0))
	bar.add_theme_stylebox_override(&"fill", box(color, BROWN.darkened(0.35), int(height / 2.0), 2, 0))
	var caption := banner(text, int(height * 0.72))
	caption.add_theme_constant_override(&"outline_size", 5)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(caption)
	return bar


static func picture(texture: Texture2D, size: Vector2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.custom_minimum_size = size
	result.size = size
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func art(id: String, size: Vector2) -> TextureRect:
	return picture(load(ArtBox.FOLDER + id + ".png"), size)


static func place(control: Control, rect: Rect2) -> Control:
	control.position = rect.position
	control.size = rect.size
	return control
