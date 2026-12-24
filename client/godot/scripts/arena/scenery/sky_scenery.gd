class_name SkyScenery
extends Scenery
## Bright heights: distant floating islands with waterfalls above a sea of clouds.


func draw_still(c: CanvasItem) -> void:
	gradient(c, [Color("2f7edb"), Color("6cb8f0"), Color("bfe6fb"), Color("fdeed8")])
	glow(c, Vector2(320, 170), 300.0, Color(1.0, 0.98, 0.8, 0.7))
	c.draw_circle(Vector2(320, 170), 58.0, Color("fffbe0"), true, -1.0, true)
	for i: int in 3:
		c.draw_arc(Vector2(1180, 760), 560.0 - 16.0 * i, PI * 1.12, PI * 1.72, 60, Color([Color("ff9a9a"), Color("ffe08a"), Color("9ae0b8")][i], 0.38), 16.0, true)
	_island(c, Vector2(1290, 250), 0.62, Color("a9cfe8"))
	_island(c, Vector2(220, 420), 0.72, Color("9cc6e4"))
	_island(c, Vector2(800, 300), 1.0, Color("86b6dc"))
	_island(c, Vector2(1470, 520), 0.8, Color("8fbde0"))


func _island(c: CanvasItem, at: Vector2, size: float, tint: Color) -> void:
	var rock := PackedVector2Array()
	for offset: Vector2 in [
		Vector2(-150, 0), Vector2(150, 0), Vector2(128, 30), Vector2(92, 44), Vector2(74, 90), Vector2(36, 104), Vector2(14, 160), Vector2(-18, 118), Vector2(-52, 96), Vector2(-74, 52), Vector2(-124, 34)
	]:
		rock.append(at + offset * size)
	c.draw_colored_polygon(rock, tint.darkened(0.12))
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(30, 0) * size, at + Vector2(150, 0) * size, at + Vector2(128, 30) * size, at + Vector2(92, 44) * size, at + Vector2(74, 90) * size, at + Vector2(36, 104) * size]), tint.darkened(0.2))
	c.draw_colored_polygon(CartoonDraw.ellipse(at, Vector2(156, 15) * size), Color("a5dcae").lerp(tint, 0.35))
	for spot: Vector2 in [Vector2(-96, 0), Vector2(-62, 2), Vector2(98, 0)]:
		pine(c, at + spot * size, 74.0 * size, Color("7cbf9c").lerp(tint, 0.35))
	# A small temple.
	var stone := Color("f4ede0").lerp(tint, 0.25)
	c.draw_rect(Rect2(at + Vector2(-26, -10) * size, Vector2(84, 10) * size), stone)
	for i: int in 4:
		c.draw_rect(Rect2(at + Vector2(-20 + 21 * i, -54) * size, Vector2(9, 46) * size), stone.darkened(0.05 * (i % 2)))
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(-30, -54) * size, at + Vector2(62, -54) * size, at + Vector2(16, -82) * size]), stone.darkened(0.08))
	var fall := at + Vector2(-112, 4) * size
	c.draw_polygon(
		PackedVector2Array([fall, fall + Vector2(20, 0) * size, fall + Vector2(26, 230) * size, fall + Vector2(-8, 230) * size]),
		PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)])
	)


func draw_moving(c: CanvasItem, clock: float) -> void:
	for i: int in 7:
		cloud(c, Vector2(drift(clock, 7.0 + 3.0 * (i % 3), i * 277.0), 90.0 + 96.0 * (i % 5)), 0.5 + 0.17 * (i % 3), Color(1, 1, 1, 0.92), Color(0.78, 0.89, 0.98, 0.9))
	for i: int in 4:
		var at := Vector2(drift(clock, 46.0, i * 74.0), 330.0 + 30.0 * sin(i * 3.0) + 14.0 * sin(clock * 0.8 + i))
		var flap := 7.0 * sin(clock * 6.0 + i * 1.4)
		c.draw_polyline(PackedVector2Array([at + Vector2(-13, -flap), at + Vector2(-5, -2), at, at + Vector2(5, -2), at + Vector2(13, -flap)]), Color("fdfdff"), 4.0, true)
	for layer: int in 3:
		var tone := Color(1, 1, 1, 0.75 + 0.1 * layer).lerp(Color("cfe6f7"), 0.5 - 0.25 * layer)
		for i: int in 15:
			var x := drift(clock, 6.0 + 5.0 * layer, i * 128.0 + layer * 50.0)
			var size := 62.0 + 26.0 * hash_at(i, layer)
			c.draw_circle(Vector2(x, 846.0 + 26.0 * layer + 6.0 * sin(clock * 0.7 + i)), size, tone, true, -1.0, true)
