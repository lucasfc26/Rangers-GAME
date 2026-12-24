class_name ForestScenery
extends Scenery
## Enchanted wood: light shafts, giant trees, glowing mushrooms and fireflies.


func draw_still(c: CanvasItem) -> void:
	gradient(c, [Color("4aa6b5"), Color("8fd3b4"), Color("dff2b8"), Color("a9d79a")])
	glow(c, Vector2(860, 260), 420.0, Color(1.0, 1.0, 0.8, 0.55))
	for i: int in 12:
		_trunk(c, i * 142.0 + hash_at(i) * 60.0 - 30.0, 26.0 + 14.0 * hash_at(i, 1), Color("7fbfa4"), 0.0)
	_canopy(c, 70.0, 60.0, Color("86c9a0"), 3)
	hills(c, 690.0, 26.0, 0.006, 1.0, Color("7dbb8c"), Color("4f8f74"))
	for i: int in 5:
		var x := 200.0 + i * 310.0
		var shaft := PackedVector2Array([Vector2(x, -10), Vector2(x + 90, -10), Vector2(x - 130, 900), Vector2(x - 330, 900)])
		c.draw_polygon(shaft, PackedColorArray([Color(1, 1, 0.8, 0.3), Color(1, 1, 0.8, 0.3), Color(1, 1, 0.8, 0.0), Color(1, 1, 0.8, 0.0)]))
	for spot: Vector2 in [Vector2(90, 74), Vector2(560, 58), Vector2(1080, 62), Vector2(1500, 80)]:
		_trunk(c, spot.x, spot.y, Color("4f8a78"), 1.0)
	_canopy(c, 34.0, 78.0, Color("4e9a70"), 9)
	hills(c, 776.0, 20.0, 0.008, 3.2, Color("4f8f62"), Color("28574c"))
	for i: int in 9:
		var x := 70.0 + i * 182.0 + 60.0 * hash_at(i, 3)
		_mushroom(c, Vector2(x, height_at(x, 784.0, 20.0, 0.008, 3.2)), 0.6 + 0.6 * hash_at(i, 4))
	for i: int in 34:
		var x := i * 49.0 + 20.0 * hash_at(i, 6)
		_fern(c, Vector2(x, 905), 40.0 + 36.0 * hash_at(i, 7), Color("2f6b54"))


func _trunk(c: CanvasItem, x: float, width: float, color: Color, detail: float) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(x - width * 0.42, -20), Vector2(x + width * 0.42, -20), Vector2(x + width * 0.5, 620), Vector2(x + width * 1.15, 830), Vector2(x - width * 1.15, 830), Vector2(x - width * 0.5, 620)
	]), color)
	if detail <= 0.0:
		return
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(x + width * 0.12, -20), Vector2(x + width * 0.42, -20), Vector2(x + width * 0.5, 620), Vector2(x + width * 1.15, 830), Vector2(x + width * 0.3, 830), Vector2(x + width * 0.14, 600)
	]), color.darkened(0.14))
	for i: int in 6:
		var y := 90.0 + i * 105.0
		c.draw_arc(Vector2(x - width * 0.12, y), width * 0.2, 0.3, PI * 1.2, 10, color.darkened(0.2), 3.0, true)
	for i: int in 2:
		var knot := Vector2(x - width * 0.05, 250.0 + 240.0 * i)
		c.draw_circle(knot, width * 0.16, color.darkened(0.3), true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var root := Vector2(x + side * width * 0.4, 230.0 + side * 60.0)
		c.draw_polyline(PackedVector2Array([root, root + Vector2(side * 60, -46), root + Vector2(side * 128, -62)]), color, width * 0.2, true)
		for i: int in 5:
			c.draw_circle(root + Vector2(side * (96.0 + 26.0 * hash_at(i, int(x))), -70.0 + 34.0 * hash_at(i, 9)), 24.0 + 9.0 * hash_at(i, 2), Color("5fae7a"), true, -1.0, true)


func _canopy(c: CanvasItem, base: float, size: float, color: Color, salt: int) -> void:
	for i: int in 30:
		var at := Vector2(i * 56.0 - 10.0, base * hash_at(i, salt) - 6.0)
		c.draw_circle(at, size * (0.7 + 0.5 * hash_at(i, salt + 1)), color.darkened(0.08 * hash_at(i, salt + 2)), true, -1.0, true)
	for i: int in 16:
		var x := i * 104.0 + 40.0 * hash_at(i, salt + 4)
		var length := 90.0 + 110.0 * hash_at(i, salt + 5)
		var vine := PackedVector2Array()
		for step: int in 7:
			vine.append(Vector2(x + 7.0 * sin(step * 1.1 + i), base * 0.6 + length * step / 6.0))
		c.draw_polyline(vine, color.darkened(0.14), 4.0, true)
		for step: int in range(1, 7):
			c.draw_circle(vine[step] + Vector2(5 if step % 2 == 0 else -5, 0), 5.0, color.lightened(0.08), true, -1.0, true)


func _mushroom(c: CanvasItem, foot: Vector2, size: float) -> void:
	glow(c, foot + Vector2(0, -34) * size, 60.0 * size, Color(0.6, 1.0, 0.95, 0.4))
	c.draw_colored_polygon(PackedVector2Array([foot + Vector2(-7, 4) * size, foot + Vector2(-5, -32) * size, foot + Vector2(5, -32) * size, foot + Vector2(8, 4) * size]), Color("e6f3dc"))
	var cap := PackedVector2Array()
	for i: int in 13:
		cap.append(foot + (Vector2(0, -30) + Vector2.from_angle(PI + PI * i / 12.0) * Vector2(28, 26)) * size)
	c.draw_colored_polygon(cap, Color("5fd0c4"))
	for spot: Vector2 in [Vector2(-12, -38), Vector2(3, -46), Vector2(14, -36)]:
		c.draw_circle(foot + spot * size, 3.6 * size, Color("dffcf2"), true, -1.0, true)


func _fern(c: CanvasItem, foot: Vector2, height: float, color: Color) -> void:
	for i: int in 5:
		var angle := -PI / 2.0 + (i - 2) * 0.36
		var tip := foot + Vector2.from_angle(angle) * height
		var side := Vector2.from_angle(angle + PI / 2.0) * height * 0.09
		c.draw_colored_polygon(PackedVector2Array([foot - side * 0.4, foot.lerp(tip, 0.5) - side, tip, foot.lerp(tip, 0.5) + side, foot + side * 0.4]), color.lightened(0.05 * (i % 2)))


func draw_moving(c: CanvasItem, clock: float) -> void:
	for i: int in 28:
		var at := Vector2(hash_at(i) * 1600.0 + 40.0 * sin(clock * 0.5 + i), 180.0 + hash_at(i, 1) * 640.0 + 26.0 * sin(clock * 0.8 + i * 2.0))
		var pulse := 0.5 + 0.5 * sin(clock * 2.4 + i * 1.9)
		c.draw_circle(at, 9.0, Color(1.0, 1.0, 0.6, 0.2 * pulse), true, -1.0, true)
		c.draw_circle(at, 3.2, Color(1.0, 1.0, 0.75, 0.9 * pulse), true, -1.0, true)
	for i: int in 14:
		var fall := fposmod(hash_at(i, 2) * 960.0 + clock * (22.0 + 12.0 * hash_at(i, 3)), 960.0) - 30.0
		var at := Vector2(hash_at(i, 4) * 1600.0 + 34.0 * sin(clock * 0.9 + i), fall)
		c.draw_set_transform(at, sin(clock * 1.7 + i) * 0.9)
		c.draw_colored_polygon(CartoonDraw.ellipse(Vector2.ZERO, Vector2(7, 3), 10), Color("d7e36a"))
	c.draw_set_transform(Vector2.ZERO)
