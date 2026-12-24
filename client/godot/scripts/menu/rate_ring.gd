class_name RateRing
extends Control
## A percentage as a ring.

var rate := 0.0
var caption := ""
var known := true


func _init() -> void:
	custom_minimum_size = Vector2(190, 190)


func _draw() -> void:
	var middle := size / 2.0
	var radius := minf(size.x, size.y) / 2.0 - 14.0
	draw_arc(middle, radius, 0.0, TAU, 72, UiKit.BROWN, 25.0, true)
	draw_arc(middle, radius, 0.0, TAU, 72, Color("f0c869") if known else UiKit.SAND_DARK, 19.0, true)
	if rate > 0.0:
		draw_arc(middle, radius, -PI / 2.0, -PI / 2.0 + TAU * rate, 72, Color("3f8fd0"), 19.0, true)
	draw_string(UiKit.font(17), middle + Vector2(-70, -12), caption, HORIZONTAL_ALIGNMENT_CENTER, 140, 17, UiKit.INK)
	draw_string(UiKit.heavy_font(32), middle + Vector2(-70, 22), "%.1f%%" % (rate * 100.0) if known else "–", HORIZONTAL_ALIGNMENT_CENTER, 140, 32, UiKit.INK)
