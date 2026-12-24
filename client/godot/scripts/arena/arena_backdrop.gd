class_name ArenaBackdrop
extends Node2D
## TEMPORARY ART: static sky, hills and distant castle behind the graybox arena.

const SIZE := Vector2(1600, 900)


func _draw() -> void:
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(SIZE.x, 0), SIZE, Vector2(0, SIZE.y)]),
		PackedColorArray([Color("4b7fd1"), Color("5c8fdc"), Color("ffe3b8"), Color("ffd6a8")])
	)
	draw_circle(Vector2(1230, 190), 120.0, Color(1.0, 0.95, 0.75, 0.25), true, -1.0, true)
	draw_circle(Vector2(1230, 190), 72.0, Color("fff3c4"), true, -1.0, true)
	for cloud: Vector3 in [Vector3(230, 150, 1.0), Vector3(700, 95, 0.7), Vector3(1010, 260, 0.6), Vector3(1450, 330, 0.9)]:
		_cloud(Vector2(cloud.x, cloud.y), cloud.z)
	_hills(620.0, 70.0, 0.0045, 0.4, Color("9db8de"))
	_castle(Vector2(800, 640), Color("8ea6d2"))
	_hills(700.0, 48.0, 0.0072, 2.1, Color("8cc0a4"))
	_hills(790.0, 30.0, 0.011, 4.0, Color("6fa987"))


func _cloud(at: Vector2, scale_factor: float) -> void:
	for lobe: Vector3 in [Vector3(-55, 8, 30), Vector3(-15, -10, 42), Vector3(35, 0, 36), Vector3(75, 12, 24)]:
		draw_circle(at + Vector2(lobe.x, lobe.y) * scale_factor, lobe.z * scale_factor, Color(1, 1, 1, 0.9), true, -1.0, true)


func _hills(base: float, amplitude: float, frequency: float, phase: float, color: Color) -> void:
	var points := PackedVector2Array()
	for x: int in range(0, int(SIZE.x) + 1, 20):
		points.append(Vector2(x, base + sin(x * frequency + phase) * amplitude + sin(x * frequency * 2.3) * amplitude * 0.3))
	points.append(SIZE)
	points.append(Vector2(0, SIZE.y))
	draw_colored_polygon(points, color)


func _castle(at: Vector2, color: Color) -> void:
	draw_rect(Rect2(at + Vector2(-190, -170), Vector2(380, 400)), color)
	for tower: Vector3 in [Vector3(-210, 280, 70), Vector3(-60, 390, 120), Vector3(140, 310, 70)]:
		var top := at + Vector2(tower.x, -tower.y)
		draw_rect(Rect2(top, Vector2(tower.z, tower.y + 200)), color)
		draw_colored_polygon(PackedVector2Array([
			top + Vector2(-12, 4), top + Vector2(tower.z / 2.0, -80), top + Vector2(tower.z + 12, 4)
		]), color.darkened(0.08))
		draw_rect(Rect2(top + Vector2(tower.z / 2.0 - 7, 40), Vector2(14, 28)), color.lightened(0.35))
