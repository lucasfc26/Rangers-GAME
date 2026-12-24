class_name Toast
extends PanelContainer
## A short message at the top of a screen that goes away by itself.

const LIFETIME := 4.0

var _label := UiKit.banner("", 24)
var _age := LIFETIME


func _init() -> void:
	theme = UiKit.theme()
	add_theme_stylebox_override(&"panel", UiKit.box(Color(UiKit.NAVY_DARK, 0.95), UiKit.GOLD, 14, 3, 12))
	add_child(_label)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50
	hide()


## `lasting` keeps it until the next message.
func say(text: String, lasting: bool = false) -> void:
	_label.text = text
	_age = -INF if lasting else 0.0
	visible = not text.is_empty()
	reset_size()
	size.x = maxf(get_combined_minimum_size().x + 24.0, 260.0)
	position = Vector2(800.0 - size.x / 2.0, 140)


func _process(delta: float) -> void:
	_age += delta
	modulate.a = clampf((LIFETIME - _age) * 2.0, 0.0, 1.0)
	if _age >= LIFETIME:
		hide()
