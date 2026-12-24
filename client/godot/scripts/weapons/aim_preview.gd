class_name AimPreview
extends Node2D
## Dotted ballistic path, impact marker and, for the bow, a power bar.

const DOT_SPACING := 20.0
const WEAK := Color("fff6e4")
const STRONG := Color("ff8a3d")

var _preview: ArenaSimulation.ShotPreview
var _charge := 0.0
var _feet := Vector2.ZERO


func show_shot(preview: ArenaSimulation.ShotPreview, charge: float = 1.0, feet: Vector2 = Vector2.INF) -> void:
	_preview = preview
	_charge = charge
	_feet = feet
	show()
	queue_redraw()


func _draw() -> void:
	if _preview == null:
		return
	var color := WEAK.lerp(STRONG, _charge)
	# Even spacing along the path, starting outside the bow.
	var next_dot := 62.0
	var travelled := 0.0
	for i: int in range(1, _preview.points.size()):
		var from := _preview.points[i - 1]
		var to := _preview.points[i]
		var length := from.distance_to(to)
		while length > 0.0 and next_dot <= travelled + length:
			var at := from.lerp(to, (next_dot - travelled) / length)
			draw_circle(at, 5.0, Color(CartoonDraw.INK, 0.75), true, -1.0, true)
			draw_circle(at, 3.0, color, true, -1.0, true)
			next_dot += DOT_SPACING
		travelled += length
	if _preview.hits_platform:
		var impact := _preview.points[-1]
		draw_arc(impact, 11.0, 0.0, TAU, 28, CartoonDraw.INK, 7.0, true)
		draw_arc(impact, 11.0, 0.0, TAU, 28, color, 3.5, true)
		draw_circle(impact, 3.5, color, true, -1.0, true)
	if _feet != Vector2.INF:
		_draw_power(color)


func _draw_power(color: Color) -> void:
	var bar := Rect2(_feet + Vector2(-27.0, 12.0), Vector2(54.0, 9.0))
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(bar, 4.5), Color("4a3a55"), 3.0)
	var filled := Rect2(bar.position + Vector2(1.5, 1.5), Vector2(maxf(51.0 * _charge, 6.0), 6.0))
	draw_colored_polygon(CartoonDraw.rounded_rect(filled, 3.0), color)
