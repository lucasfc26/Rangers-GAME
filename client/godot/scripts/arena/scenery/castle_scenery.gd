class_name CastleScenery
extends Scenery
## Ruined castle at dusk, with banners, lit windows and crows.

const FAR := Color("8c86b8")
const WALL := Color("77709f")
const ROOF := Color("8a4f6e")
const WINDOW := Color("ffd98a")


func draw_still(c: CanvasItem) -> void:
	gradient(c, [Color("3f6cc4"), Color("8f9ad6"), Color("e9b7b0"), Color("ffd9a0"), Color("ffe6b8")])
	glow(c, Vector2(1230, 300), 330.0, Color(1.0, 0.92, 0.65, 0.5))
	c.draw_circle(Vector2(1230, 300), 66.0, Color("fff2c6"), true, -1.0, true)
	mountains(c, 560.0, [Vector3(180, 230, 330), Vector3(520, 160, 260), Vector3(1090, 190, 300), Vector3(1460, 270, 360)], Color("a7a6d6"), Color("9291c8"), Color("e6e2f4"))
	hills(c, 640.0, 40.0, 0.005, 0.6, Color("9a9bc9"), Color("d9b9c4"))
	_castle(c, Vector2(800, 700))
	hills(c, 716.0, 30.0, 0.0065, 2.0, Color("7f9f8c"), Color("5f7f78"))
	for i: int in 26:
		var x := i * 66.0 + hash_at(i) * 40.0 - 20.0
		if absf(x - 800.0) > 260.0:
			pine(c, Vector2(x, height_at(x, 722.0, 30.0, 0.0065, 2.0)), 46.0 + 38.0 * hash_at(i, 1), Color("5d8274"))
	hills(c, 806.0, 22.0, 0.009, 4.0, Color("5f8a5e"), Color("39523f"))
	_broken_wall(c, Vector2(20, 812), 210.0)
	_broken_wall(c, Vector2(1390, 816), 200.0)


func _castle(c: CanvasItem, at: Vector2) -> void:
	c.draw_rect(Rect2(at + Vector2(-250, -210), Vector2(500, 330)), WALL)
	for i: int in 11:
		c.draw_rect(Rect2(at + Vector2(-250 + i * 48, -228), Vector2(28, 20)), WALL)
	c.draw_rect(Rect2(at + Vector2(-250, -210), Vector2(500, 7)), WALL.lightened(0.16))
	_tower(c, at + Vector2(-290, 0), 88.0, 330.0, true)
	_tower(c, at + Vector2(208, 0), 88.0, 285.0, false)
	_tower(c, at + Vector2(-72, 0), 144.0, 430.0, true)
	var gate := PackedVector2Array([at + Vector2(-34, 110), at + Vector2(-34, -50)])
	for i: int in 9:
		gate.append(at + Vector2(0, -50) + Vector2.from_angle(PI + PI * i / 8.0) * Vector2(34, 40))
	gate.append(at + Vector2(34, 110))
	c.draw_colored_polygon(gate, Color("4a4468"))
	for i: int in 5:
		c.draw_line(at + Vector2(-26 + 13 * i, -78), at + Vector2(-26 + 13 * i, 60), Color("6a6390"), 3.0, true)


func _tower(c: CanvasItem, foot: Vector2, width: float, height: float, whole: bool) -> void:
	var top := foot.y - height
	c.draw_rect(Rect2(foot.x, top, width, height + 120), FAR)
	c.draw_rect(Rect2(foot.x + width * 0.68, top, width * 0.32, height + 120), WALL)
	for i: int in 14:
		var brick := Vector2(foot.x + hash_at(i, int(width)) * (width - 22), top + 24 + hash_at(i, 5) * (height - 20))
		c.draw_rect(Rect2(brick, Vector2(18, 7)), Color(WALL.darkened(0.12), 0.6))
	if whole:
		c.draw_rect(Rect2(foot.x - 9, top - 8, width + 18, 20), WALL.lightened(0.08))
		c.draw_colored_polygon(PackedVector2Array([Vector2(foot.x - 16, top - 8), Vector2(foot.x + width / 2, top - width * 1.05), Vector2(foot.x + width + 16, top - 8)]), ROOF)
		c.draw_colored_polygon(PackedVector2Array([Vector2(foot.x + width * 0.62, top - 8), Vector2(foot.x + width / 2, top - width * 1.05), Vector2(foot.x + width + 16, top - 8)]), ROOF.darkened(0.16))
	else:
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(foot.x, top + 2), Vector2(foot.x, top - 34), Vector2(foot.x + width * 0.22, top - 12), Vector2(foot.x + width * 0.4, top - 26), Vector2(foot.x + width * 0.6, top + 2)
		]), FAR)
	for i: int in 3:
		var at := Vector2(foot.x + width / 2, top + 48 + i * 78)
		if at.y > foot.y - 60:
			break
		glow(c, at, 26.0, Color(WINDOW, 0.35))
		c.draw_rect(Rect2(at + Vector2(-7, -12), Vector2(14, 26)), WINDOW)
		c.draw_circle(at + Vector2(0, -12), 7.0, WINDOW, true, -1.0, true)
		c.draw_line(at + Vector2(0, -18), at + Vector2(0, 14), WALL, 2.0)


func _broken_wall(c: CanvasItem, at: Vector2, width: float) -> void:
	var color := Color("5a5478")
	var points := PackedVector2Array([at + Vector2(0, 100)])
	for i: int in 9:
		var y := -56.0 * hash_at(i, int(at.x)) - (18.0 if i % 2 == 0 else 0.0)
		points.append(at + Vector2(width * i / 8.0, y))
		if i < 8:
			points.append(at + Vector2(width * (i + 0.9) / 8.0, y))
	points.append(at + Vector2(width, 100))
	c.draw_colored_polygon(points, color)


func draw_moving(c: CanvasItem, clock: float) -> void:
	for i: int in 6:
		cloud(c, Vector2(drift(clock, 5.0 + 2.0 * (i % 3), i * 330.0), 110.0 + 62.0 * (i % 4)), 0.55 + 0.14 * (i % 3), Color(1.0, 0.96, 0.93, 0.92), Color(0.86, 0.76, 0.85, 0.9))
	for i: int in 3:
		var from: Vector2 = [Vector2(554, 268), Vector2(800, 118), Vector2(1052, 384)][i]
		var flag := PackedVector2Array([from])
		for step: int in range(1, 6):
			flag.append(from + Vector2(9.0 * step, sin(clock * 5.0 - step * 0.9 + i) * 3.0))
		for step: int in range(5, 0, -1):
			flag.append(from + Vector2(9.0 * step - (8.0 if step == 5 else 0.0), 20.0 + sin(clock * 5.0 - step * 0.9 + i) * 3.0))
		flag.append(from + Vector2(0, 20))
		c.draw_line(from + Vector2(0, -4), from + Vector2(0, 40), Color("5a5478"), 4.0, true)
		c.draw_colored_polygon(flag, Color("d8433f"))
	for i: int in 5:
		var at := Vector2(drift(clock, 34.0, i * 61.0), 200.0 + 22.0 * sin(i * 2.0) + 12.0 * sin(clock + i))
		var flap := 6.0 * sin(clock * 9.0 + i)
		c.draw_polyline(PackedVector2Array([at + Vector2(-10, -flap), at, at + Vector2(10, -flap)]), Color("4a4468"), 3.0, true)
