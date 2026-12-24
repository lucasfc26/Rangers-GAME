class_name CartoonDraw
extends RefCounted
## Outlined vector shapes for the temporary (pre-Milestone 7) artwork.

const INK := Color("241a2e")


static func shape(canvas: CanvasItem, points: PackedVector2Array, fill: Color, outline: float = 3.0) -> void:
	canvas.draw_colored_polygon(points, fill)
	if outline > 0.0:
		var closed := points.duplicate()
		closed.append(points[0])
		closed.append(points[1])
		canvas.draw_polyline(closed, INK, outline, true)


static func ellipse(center: Vector2, radius: Vector2, segments: int = 28) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i: int in segments:
		points.append(center + Vector2.from_angle(TAU * i / segments) * radius)
	return points


static func rounded_rect(rect: Rect2, radius: float, corner_segments: int = 5) -> PackedVector2Array:
	var points := PackedVector2Array()
	var r := minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	var inner := rect.grow(-r)
	var corners: Array[Vector2] = [
		inner.end, Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y)
	]
	for corner: int in 4:
		for i: int in corner_segments + 1:
			var angle := (corner + float(i) / corner_segments) * PI / 2.0
			points.append(corners[corner] + Vector2.from_angle(angle) * r)
	return points


## An arrow whose tip is at the given point.
static func arrow(canvas: CanvasItem, tip: Vector2, angle: float, length: float = 38.0) -> void:
	var along := Vector2.from_angle(angle)
	var side := along.orthogonal()
	var tail := tip - along * length
	canvas.draw_line(tail, tip - along * 6.0, INK, 7.0, true)
	canvas.draw_line(tail, tip - along * 6.0, Color("e2b878"), 3.0, true)
	shape(canvas, PackedVector2Array([
		tip, tip - along * 12.0 + side * 6.0, tip - along * 9.0, tip - along * 12.0 - side * 6.0
	]), Color("dfe7f3"), 2.0)
	for direction: float in [-1.0, 1.0]:
		shape(canvas, PackedVector2Array([
			tail + along * 11.0, tail + along * 5.0 + side * 6.5 * direction,
			tail - along * 4.0 + side * 6.5 * direction, tail
		]), Color("e8504a"), 1.8)


## A thick rounded limb with an outline.
static func limb(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, fill: Color) -> void:
	for pass_index: int in 2:
		var color := INK if pass_index == 0 else fill
		var thickness := width + 5.0 if pass_index == 0 else width
		canvas.draw_line(from, to, color, thickness, true)
		canvas.draw_circle(from, thickness / 2.0, color, true, -1.0, true)
		canvas.draw_circle(to, thickness / 2.0, color, true, -1.0, true)
