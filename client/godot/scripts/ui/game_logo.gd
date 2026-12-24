class_name GameLogo
extends Control
## The title, pierced by the one arrow everyone fights over.

const TITLE := "ARROW CHAOS"
const FONT_SIZE := 118

var _clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var font := UiKit.theme().default_font
	var total := font.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var x := (size.x - total) / 2.0 - 50.0
	var base := 158.0
	var letters: Array[Vector2] = []
	for i: int in TITLE.length():
		letters.append(Vector2(x, base + 5.0 * sin(_clock * 2.0 + i * 0.6)))
		x += font.get_string_size(TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	for i: int in TITLE.length():
		draw_string_outline(font, letters[i] + Vector2(0, 8), TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 40, CartoonDraw.INK)
	for i: int in TITLE.length():
		draw_string(font, letters[i] + Vector2(0, 7), TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color("b8641f"))
	for i: int in TITLE.length():
		draw_string(font, letters[i], TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, UiKit.GOLD if i < 5 else Color("ff8f5c"))
	draw_set_transform(Vector2(size.x / 2.0 + total / 2.0 + 150.0, base - 40.0), -0.09, Vector2.ONE * 4.2)
	CartoonDraw.arrow(self, Vector2.ZERO, 0.0, 26.0)
	draw_set_transform(Vector2.ZERO)
