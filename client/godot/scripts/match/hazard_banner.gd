class_name HazardBanner
extends Control
## Sign under the clock that announces an environmental event and shows how long it lasts.

const SIZE := Vector2(380, 62)

var _kind := ""
var _active := false
var _progress := 0.0
var _clock := 0.0
var _pop := 0.0


func _ready() -> void:
	position = Vector2(800 - SIZE.x / 2.0, 118)
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func warn(kind: String) -> void:
	_kind = kind
	_pop = 1.0


func show_state(state: ArenaState) -> void:
	visible = state.phase == "playing" and not String(state.hazard).is_empty()
	if not visible:
		return
	_kind = state.hazard
	_active = state.hazardActive
	var config := GameData.hazards_config()
	var total := float(config["warningTicks"])
	if _active:
		var event: Dictionary = config[_kind]
		total = float(event.get("activeTicks", float(event.get("count", 1)) * float(event.get("everyTicks", 60))))
	_progress = clampf(state.hazardTicks / total, 0.0, 1.0)


func _process(delta: float) -> void:
	_clock += delta
	_pop = maxf(_pop - delta * 3.0, 0.0)
	if visible:
		queue_redraw()


func _draw() -> void:
	var blink := 0.5 + 0.5 * sin(_clock * 12.0)
	var fill := Color("d8433f") if _active else Color("f0a03c").lerp(Color("ffd257"), blink)
	var scale_factor := 1.0 + 0.25 * _pop
	draw_set_transform(SIZE / 2.0 * (1.0 - scale_factor), 0.0, Vector2.ONE * scale_factor)
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(Vector2.ZERO, SIZE), 16.0), fill, 4.0)
	draw_rect(Rect2(18, SIZE.y - 13, (SIZE.x - 36) * _progress, 5), Color("fff6e4"))
	_draw_icon(Vector2(36, 28))
	var font := get_theme_font(&"font", &"Label")
	var text := tr("hazard.%s" % _kind)
	draw_string_outline(font, Vector2(66, 37), text, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 76, 25, 8, CartoonDraw.INK)
	draw_string(font, Vector2(66, 37), text, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 76, 25, Color("fff6e4"))
	draw_set_transform(Vector2.ZERO)


func _draw_icon(at: Vector2) -> void:
	var triangle := PackedVector2Array([at + Vector2(0, -19), at + Vector2(20, 15), at + Vector2(-20, 15)])
	CartoonDraw.shape(self, triangle, Color("fff6e4"), 3.5)
	draw_line(at + Vector2(0, -7), at + Vector2(0, 4), CartoonDraw.INK, 5.0, true)
	draw_circle(at + Vector2(0, 10), 2.8, CartoonDraw.INK, true, -1.0, true)
