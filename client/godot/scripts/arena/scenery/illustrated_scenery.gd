class_name IllustratedScenery
extends Scenery
## The picture behind an illustrated arena, with something small that moves in each biome.

## Drawn by itself, such as on the loading screen, the whole illustration is shown.
var whole := false
var _theme: ArenaTheme
## Held here because canvases do not keep the textures they draw.
var _picture: Texture2D


func _init(theme: ArenaTheme) -> void:
	_theme = theme


func draw_still(c: CanvasItem) -> void:
	_picture = _theme.picture("scene" if whole else "back")
	c.draw_texture_rect(_picture, Rect2(Vector2.ZERO, SIZE), false)


func draw_moving(c: CanvasItem, clock: float) -> void:
	match _theme.id:
		"sky":
			_petals(c, clock)
		"forest":
			_fireflies(c, clock)
		"volcano":
			_embers(c, clock)
		"neon":
			_traffic(c, clock)
		"clockwork":
			_snow(c, clock)
		"ruins":
			_braziers(c, clock)


func _petals(c: CanvasItem, clock: float) -> void:
	for i: int in 14:
		var fall := fposmod(clock * (14.0 + 9.0 * hash_at(i)) + hash_at(i, 1) * 940.0, 940.0) - 20.0
		var at := Vector2(drift(clock, 26.0, hash_at(i, 2) * 1900.0) + 18.0 * sin(clock * 0.9 + i), fall)
		c.draw_set_transform(at, clock * (0.6 + hash_at(i, 3)) + i, Vector2(1.0, 0.55 + 0.35 * sin(clock * 1.7 + i)))
		c.draw_circle(Vector2.ZERO, 4.5, Color(1.0, 0.72, 0.82, 0.85))
	c.draw_set_transform(Vector2.ZERO)


func _fireflies(c: CanvasItem, clock: float) -> void:
	for i: int in 26:
		var home := Vector2(hash_at(i) * SIZE.x, 120.0 + 700.0 * hash_at(i, 1))
		var at := home + Vector2(sin(clock * 0.35 + i * 1.9) * 46.0, cos(clock * 0.47 + i * 2.7) * 30.0)
		var shine := 0.35 + 0.65 * absf(sin(clock * (0.6 + hash_at(i, 2)) + i))
		glow(c, at, 13.0, Color(0.85, 1.0, 0.45, 0.5 * shine))
		c.draw_circle(at, 2.0, Color(1.0, 1.0, 0.8, shine))


## Sparks from the lava and the volcanoes, and gulls over the bay.
func _embers(c: CanvasItem, clock: float) -> void:
	for i: int in 24:
		var source: Vector2 = [Vector2(1250, 378), Vector2(1548, 612), Vector2(1470, 780), Vector2(860, 740), Vector2(1200, 230)][i % 5]
		var age := fposmod(clock * (0.22 + 0.14 * hash_at(i)) + hash_at(i, 1), 1.0)
		var at := source + Vector2((hash_at(i, 2) - 0.5) * 60.0 + 16.0 * sin(clock * 1.3 + i), -150.0 * age)
		c.draw_circle(at, 2.8 * (1.0 - age) + 0.6, Color(1.0, 0.75 - 0.4 * age, 0.25, 1.0 - age))
	for i: int in 3:
		var at := Vector2(drift(clock, 34.0, i * 610.0), 150.0 + 45.0 * i + 12.0 * sin(clock * 0.8 + i))
		var flap := 7.0 * sin(clock * 5.0 + i * 1.4)
		c.draw_polyline(PackedVector2Array([at + Vector2(-13, -flap), at + Vector2(-5, -2), at, at + Vector2(5, -2), at + Vector2(13, -flap)]), Color("fff4e6"), 3.5)


## Flying cars as streaks of light between the towers, and blinking antennas.
func _traffic(c: CanvasItem, clock: float) -> void:
	for i: int in 9:
		var forward := i % 2 == 0
		var x := drift(clock, 55.0 + 60.0 * hash_at(i), hash_at(i, 1) * 1900.0)
		var at := Vector2(x if forward else SIZE.x - x, 60.0 + 260.0 * hash_at(i, 2))
		var tail := Vector2(-46.0 if forward else 46.0, 0.0)
		var tint := Color("ff7ad9") if i % 3 == 0 else Color("7fe9ff")
		c.draw_line(at + tail, at, Color(tint, 0.3), 2.5)
		c.draw_line(at + tail * 0.4, at, Color(tint, 0.7), 3.0)
		glow(c, at, 9.0, Color(tint, 0.6))
	for at: Vector2 in [Vector2(125, 44), Vector2(533, 58), Vector2(1099, 61), Vector2(1469, 60)]:
		glow(c, at, 16.0, Color(1.0, 0.35, 0.45, 0.7 * maxf(0.0, sin(clock * 2.4 + at.x))))


func _snow(c: CanvasItem, clock: float) -> void:
	for i: int in 60:
		var near := 0.5 + 0.5 * hash_at(i)
		var fall := fposmod(clock * 48.0 * near + hash_at(i, 1) * 920.0, 920.0) - 10.0
		var at := Vector2(drift(clock, -14.0 * near, hash_at(i, 2) * 1900.0) + 14.0 * sin(clock * 0.8 + i), fall)
		c.draw_circle(at, 3.4 * near, Color(1.0, 1.0, 1.0, 0.75 * near))


## Flickering fires in the courtyard and crows over the hills.
func _braziers(c: CanvasItem, clock: float) -> void:
	for at: Vector2 in [Vector2(488, 548), Vector2(1108, 546)]:
		glow(c, at, 34.0 + 5.0 * sin(clock * 9.0 + at.x) + 3.0 * sin(clock * 23.0), Color(1.0, 0.65, 0.25, 0.55))
		for i: int in 5:
			var age := fposmod(clock * (0.5 + 0.3 * hash_at(i)) + hash_at(i, int(at.x)), 1.0)
			c.draw_circle(at + Vector2(9.0 * sin(clock * 2.0 + i * 2.1), -46.0 * age), 1.9 * (1.0 - age) + 0.4, Color(1.0, 0.72, 0.3, 1.0 - age))
	for i: int in 5:
		var at := Vector2(drift(clock, 30.0 + 6.0 * hash_at(i), i * 370.0), 90.0 + 34.0 * i + 10.0 * sin(clock * 0.9 + i))
		var flap := 5.0 * sin(clock * 7.0 + i * 1.7)
		c.draw_polyline(PackedVector2Array([at + Vector2(-9, -flap), at + Vector2(-3, -1), at, at + Vector2(3, -1), at + Vector2(9, -flap)]), Color("3b2f45"), 2.5)
