class_name VolcanoScenery
extends Scenery
## Erupting crater over a sea of lava.

const LAVA := Color("ff8a2e")
const HOT := Color("ffd257")


func draw_still(c: CanvasItem) -> void:
	gradient(c, [Color("2c1f45"), Color("6b2f55"), Color("c04a45"), Color("ff9450"), Color("ffb75e")])
	mountains(c, 640.0, [Vector3(140, 300, 300), Vector3(1470, 340, 320)], Color("5d3453"), Color("4a2946"), Color(0, 0, 0, 0))
	glow(c, Vector2(800, 330), 380.0, Color(1.0, 0.62, 0.25, 0.75))
	_volcano(c)
	mountains(c, 720.0, [Vector3(330, 190, 190), Vector3(30, 240, 220), Vector3(1240, 200, 200), Vector3(1590, 260, 230)], Color("47283f"), Color("381f35"), Color(0, 0, 0, 0))
	gradient(c, [Color("ff7a2a"), Color("ffb03f"), Color("e2431e")], 775.0, 905.0)
	for i: int in 7:
		var x := 80.0 + i * 245.0 + 60.0 * hash_at(i)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x - 60, 842), Vector2(x - 36, 802), Vector2(x - 8, 818), Vector2(x + 12, 786), Vector2(x + 40, 816), Vector2(x + 66, 842)]), Color("381f35"))
		c.draw_line(Vector2(x - 58, 842), Vector2(x + 64, 842), HOT, 4.0, true)


func _volcano(c: CanvasItem) -> void:
	var cone := PackedVector2Array([Vector2(380, 800), Vector2(560, 560), Vector2(690, 330), Vector2(730, 344), Vector2(775, 332), Vector2(830, 346), Vector2(880, 330), Vector2(912, 336), Vector2(1040, 560), Vector2(1220, 800)])
	c.draw_colored_polygon(cone, Color("54304f"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(880, 330), Vector2(912, 336), Vector2(1040, 560), Vector2(1220, 800), Vector2(900, 800), Vector2(930, 600), Vector2(870, 480)]), Color("432542"))
	c.draw_colored_polygon(CartoonDraw.ellipse(Vector2(801, 340), Vector2(108, 13)), HOT)
	for stream: Array in [
		[Vector2(760, 340), Vector2(742, 420), Vector2(770, 500), Vector2(735, 600), Vector2(700, 700), Vector2(712, 800)],
		[Vector2(842, 340), Vector2(856, 440), Vector2(838, 530), Vector2(880, 640), Vector2(872, 800)],
		[Vector2(712, 344), Vector2(672, 450), Vector2(640, 560), Vector2(590, 660)],
	]:
		c.draw_polyline(PackedVector2Array(stream), Color("d8421f"), 24.0, true)
		c.draw_polyline(PackedVector2Array(stream), LAVA, 15.0, true)
		c.draw_polyline(PackedVector2Array(stream), HOT, 6.0, true)


func draw_moving(c: CanvasItem, clock: float) -> void:
	for i: int in 9:
		var age := fposmod(clock * 0.09 + i / 9.0, 1.0)
		var at := Vector2(800.0 + 40.0 * sin(i * 2.4) + 170.0 * age * sin(i * 1.7), 320.0 - 330.0 * age)
		c.draw_circle(at, 34.0 + 72.0 * age, Color(0.24, 0.15, 0.27, 0.75 * (1.0 - age)), true, -1.0, true)
	for i: int in 16:
		var age := fposmod(clock * 0.55 + hash_at(i), 1.0)
		var speed := Vector2((hash_at(i, 1) - 0.5) * 330.0, -330.0 - 150.0 * hash_at(i, 2))
		var at := Vector2(800, 334) + speed * age + Vector2(0, 430.0 * age * age)
		c.draw_circle(at, 7.0 * (1.0 - age) + 2.0, HOT if i % 2 == 0 else LAVA, true, -1.0, true)
	var surface := PackedVector2Array()
	for x: int in range(-20, 1641, 20):
		surface.append(Vector2(x, 850.0 + 5.0 * sin(x * 0.021 + clock * 1.6) + 3.0 * sin(x * 0.05 - clock * 2.1)))
	c.draw_polyline(surface, HOT, 6.0, true)
	for i: int in 7:
		var age := fposmod(clock * 0.5 + hash_at(i, 4), 1.0)
		var at := Vector2(hash_at(i + int(clock * 0.5 + hash_at(i, 4)) * 13, 5) * 1600.0, 868.0)
		c.draw_circle(at, 14.0 * age, Color(HOT, 0.9 * (1.0 - age * 0.4)), true, -1.0, true)
		c.draw_arc(at, 14.0 * age, 0.0, TAU, 18, Color("fff0b0"), 2.0, true)
	for i: int in 40:
		var rise := fposmod(hash_at(i, 6) * 900.0 + clock * (40.0 + 60.0 * hash_at(i, 7)), 900.0)
		var at := Vector2(hash_at(i, 8) * 1600.0 + 24.0 * sin(clock * 1.3 + i), 880.0 - rise)
		c.draw_circle(at, 1.6 + 2.0 * hash_at(i, 9), Color(1.0, 0.72, 0.3, 0.85 * (1.0 - rise / 900.0)), true, -1.0, true)
