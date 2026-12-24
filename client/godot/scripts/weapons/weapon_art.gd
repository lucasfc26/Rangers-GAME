class_name WeaponArt
extends RefCounted
## Draws special weapons and supply crates. Weapons point along +x with the grip near the origin.

const STEEL := Color("cdd7e8")
const STEEL_DARK := Color("8b99b8")
const WOOD := Color("a4683a")
const GOLD := Color("f6c445")
const RED := Color("d8433f")


static func weapon(canvas: CanvasItem, id: String, at: Vector2, angle: float, size: float = 1.0, clock: float = 0.0) -> void:
	weapon_in(canvas, id, Transform2D(angle, Vector2.ONE * size, 0.0, at), clock)
	canvas.draw_set_transform(Vector2.ZERO)


## Like weapon(), under any transform. Leaves the canvas transform changed.
static func weapon_in(canvas: CanvasItem, id: String, where: Transform2D, clock: float = 0.0) -> void:
	canvas.draw_set_transform_matrix(where)
	match id:
		"hammer":
			_shaft(canvas, Vector2(-20, 0), Vector2(12, 0), 5.0)
			_shape(canvas, CartoonDraw.rounded_rect(Rect2(6, -15, 17, 30), 4.0), STEEL_DARK)
			canvas.draw_rect(Rect2(9, -12, 5, 24), STEEL)
			canvas.draw_line(Vector2(7, 0), Vector2(22, 0), GOLD, 4.0)
		"dagger":
			_shape(canvas, [Vector2(-1, -4.5), Vector2(12, -4), Vector2(22, 0), Vector2(12, 4), Vector2(-1, 4.5)], STEEL)
			canvas.draw_line(Vector2(1, 0), Vector2(16, 0), STEEL_DARK, 2.0, true)
			_shaft(canvas, Vector2(-13, 0), Vector2(-4, 0), 4.5, RED)
			_shape(canvas, CartoonDraw.rounded_rect(Rect2(-5, -8, 5, 16), 2.0), GOLD)
		"sword":
			_shape(canvas, [Vector2(-6, -5), Vector2(24, -5), Vector2(33, 0), Vector2(24, 5), Vector2(-6, 5)], STEEL)
			canvas.draw_line(Vector2(-3, 0), Vector2(25, 0), STEEL_DARK, 2.5, true)
			_shaft(canvas, Vector2(-19, 0), Vector2(-8, 0), 5.0, Color("3f7fe0"))
			_shape(canvas, CartoonDraw.rounded_rect(Rect2(-10, -11, 6, 22), 2.5), GOLD)
			_shape(canvas, CartoonDraw.ellipse(Vector2(-21, 0), Vector2(4, 4), 12), GOLD)
		"axe":
			_shaft(canvas, Vector2(-22, 0), Vector2(20, 0), 5.0)
			_shape(canvas, [Vector2(6, -4), Vector2(3, -17), Vector2(14, -21), Vector2(24, -16), Vector2(18, -4)], STEEL)
			_shape(canvas, [Vector2(6, 4), Vector2(3, 17), Vector2(14, 21), Vector2(24, 16), Vector2(18, 4)], STEEL)
			canvas.draw_circle(Vector2(12, 0), 3.5, GOLD, true, -1.0, true)
		"bomb":
			_shape(canvas, CartoonDraw.ellipse(Vector2.ZERO, Vector2(13, 13)), Color("3b3550"))
			canvas.draw_arc(Vector2.ZERO, 8.5, PI * 1.05, PI * 1.5, 10, Color(1, 1, 1, 0.7), 3.0, true)
			_shape(canvas, CartoonDraw.rounded_rect(Rect2(-5, -17, 10, 7), 2.0), STEEL_DARK)
			canvas.draw_polyline([Vector2(0, -17), Vector2(3, -23), Vector2(9, -25)], CartoonDraw.INK, 5.0, true)
			canvas.draw_polyline([Vector2(0, -17), Vector2(3, -23), Vector2(9, -25)], Color("e2b878"), 2.5, true)
			if clock > 0.0:
				var spark := 5.0 + 2.5 * sin(clock * 45.0)
				canvas.draw_circle(Vector2(9, -25), spark, Color("ff8a3d"), true, -1.0, true)
				canvas.draw_circle(Vector2(9, -25), spark * 0.5, Color("fff3a8"), true, -1.0, true)
		"boomerang":
			_shape(canvas, [Vector2(-15, -14), Vector2(-9, -18), Vector2(9, -5), Vector2(14, 0), Vector2(9, 5), Vector2(-9, 18), Vector2(-15, 14), Vector2(0, 0)], Color("e0893c"))
			canvas.draw_line(Vector2(-11, -13), Vector2(-6, -9), GOLD, 4.0, true)
			canvas.draw_line(Vector2(-11, 13), Vector2(-6, 9), GOLD, 4.0, true)
		"spear":
			_shaft(canvas, Vector2(-38, 0), Vector2(18, 0), 4.0)
			_shape(canvas, [Vector2(14, -6), Vector2(33, 0), Vector2(14, 6), Vector2(18, 0)], STEEL)
			_shape(canvas, [Vector2(12, 0), Vector2(3, -8), Vector2(-2, -4), Vector2(5, 0), Vector2(-2, 4), Vector2(3, 8)], RED)


## Bottom centre at the given point.
static func crate(canvas: CanvasItem, at: Vector2, falling: bool, clock: float) -> void:
	var sway := sin(clock * 3.0) * 0.08 if falling else 0.0
	canvas.draw_set_transform(at, sway)
	if falling:
		for x: float in [-34.0, -12.0, 12.0, 34.0]:
			canvas.draw_line(Vector2(x, -84), Vector2(signf(x) * 18, -42), CartoonDraw.INK, 2.0, true)
		var canopy := PackedVector2Array()
		for i: int in 17:
			canopy.append(Vector2(0, -84) + Vector2.from_angle(PI + PI * i / 16.0) * Vector2(46, 34))
		for i: int in range(3, -1, -1):
			canopy.append(Vector2(-23.0 + 23.0 * (i - 1) + 11.0, -78))
		_shape(canvas, Geometry2D.convex_hull(canopy).slice(0, -1), RED)
		for x: float in [-23.0, 0.0, 23.0]:
			canvas.draw_line(Vector2(x * 0.45, -117), Vector2(x, -81), Color("fff3d0"), 6.0, true)
	_shape(canvas, CartoonDraw.rounded_rect(Rect2(-22, -44, 44, 44), 5.0), Color("c68a4e"))
	for y: float in [-31.0, -18.0]:
		canvas.draw_line(Vector2(-19, y), Vector2(19, y), Color("8a5a30"), 2.5, true)
	canvas.draw_rect(Rect2(-20, -42, 7, 40), Color("a4683a"))
	canvas.draw_rect(Rect2(13, -42, 7, 40), Color("a4683a"))
	_shape(canvas, CartoonDraw.rounded_rect(Rect2(-9, -31, 18, 18), 4.0), GOLD)
	canvas.draw_string(ThemeDB.fallback_font, Vector2(-9, -16), "?", HORIZONTAL_ALIGNMENT_CENTER, 18, 17, CartoonDraw.INK)
	canvas.draw_set_transform(Vector2.ZERO)


static func _shape(canvas: CanvasItem, points: PackedVector2Array, fill: Color) -> void:
	CartoonDraw.shape(canvas, points, fill, 2.5)


static func _shaft(canvas: CanvasItem, from: Vector2, to: Vector2, width: float, color: Color = WOOD) -> void:
	CartoonDraw.limb(canvas, from, to, width, color)
