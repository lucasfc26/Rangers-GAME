class_name CartoonDraw
extends RefCounted
## Outlined vector shapes: the building blocks of all artwork.
## Nothing asks for antialiased strokes. The viewport's MSAA already smooths every edge, and smoothing
## each stroke as well tripled the cost of a frame.

const INK := Color("241a2e")
const DISC_PIXELS := 128

static var _disc_texture: ImageTexture


static func shape(canvas: CanvasItem, points: PackedVector2Array, fill: Color, outline: float = 3.0) -> void:
	# Squashed poses can fold a shape over itself; its hull still reads right for a frame.
	var triangles := Geometry2D.triangulate_polygon(points)
	if triangles.is_empty():
		points = Geometry2D.convex_hull(points)
		triangles = Geometry2D.triangulate_polygon(points)
		if triangles.is_empty():
			return
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), triangles, points, PackedColorArray([fill]))
	if outline > 0.0:
		var closed := points.duplicate()
		closed.append(points[0])
		closed.append(points[1])
		canvas.draw_polyline(closed, INK, outline)


## A filled circle. Drawn as a tinted image: redrawing a real circle uploads a new mesh every time, and
## characters are redrawn constantly.
static func disc(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	oval(canvas, center, Vector2(radius, radius), color, 0.0)


## An ellipse with an outline centred on its edge, like shape().
static func oval(canvas: CanvasItem, center: Vector2, radius: Vector2, fill: Color, outline: float = 3.0) -> void:
	if _disc_texture == null:
		_disc_texture = _paint_disc()
	var half := Vector2.ONE * outline / 2.0
	if outline > 0.0:
		canvas.draw_texture_rect(_disc_texture, Rect2(center - radius - half, (radius + half) * 2.0), false, INK)
	var inner := (radius - half).max(Vector2.ZERO)
	canvas.draw_texture_rect(_disc_texture, Rect2(center - inner, inner * 2.0), false, fill)


static func _paint_disc() -> ImageTexture:
	var image := Image.create_empty(DISC_PIXELS, DISC_PIXELS, false, Image.FORMAT_RGBA8)
	var middle := Vector2.ONE * (DISC_PIXELS - 1) / 2.0
	for y: int in DISC_PIXELS:
		for x: int in DISC_PIXELS:
			var inside := DISC_PIXELS / 2.0 - Vector2(x, y).distance_to(middle)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(inside, 0.0, 1.0)))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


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
	# Light comes from above, whichever way the arrow points.
	var up := side if side.y < 0.0 else -side
	canvas.draw_line(tail, tip - along * 6.0, INK, 5.2)
	canvas.draw_line(tail, tip - along * 6.0, Color("9a5f38"), 2.8)
	canvas.draw_line(tail + up * 0.7, tip - along * 6.0 + up * 0.7, Color("d79a5f"), 1.2)
	shape(canvas, PackedVector2Array([
		tip, tip - along * 12.5 + side * 5.6, tip - along * 9.5, tip - along * 12.5 - side * 5.6
	]), Color("8f9bb0"), 1.8)
	canvas.draw_colored_polygon(PackedVector2Array([
		tip - along * 1.4, tip - along * 11.4 + up * 4.4, tip - along * 9.2
	]), Color("eef3fb"))
	for direction: float in [-1.0, 1.0]:
		shape(canvas, PackedVector2Array([
			tail + along * 10.0, tail + along * 5.5 + side * 4.8 * direction,
			tail - along * 3.0 + side * 5.2 * direction, tail
		]), Color("f06a5e") if side * direction == up else Color("c93b3e"), 1.5)


## A thick rounded limb with an outline.
static func limb(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, fill: Color) -> void:
	for pass_index: int in 2:
		var color := INK if pass_index == 0 else fill
		var thickness := width + 5.0 if pass_index == 0 else width
		canvas.draw_line(from, to, color, thickness)
		disc(canvas, from, thickness / 2.0, color)
		disc(canvas, to, thickness / 2.0, color)


## A keycap telling the player what to press.
static func key_prompt(canvas: CanvasItem, center: Vector2, key: String) -> void:
	shape(canvas, rounded_rect(Rect2(center - Vector2(14, 14), Vector2(28, 28)), 7.0), Color("fff6e4"))
	canvas.draw_string(
		ThemeDB.fallback_font, center + Vector2(-14, 7), key, HORIZONTAL_ALIGNMENT_CENTER, 28.0, 20, INK
	)


## A heart whose top centre notch is at about the given point.
static func heart(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i: int in 24:
		var t := TAU * i / 24.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		points.append(center + Vector2(x, -y) * size / 32.0)
	shape(canvas, points, color, 2.5)
