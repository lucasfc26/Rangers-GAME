class_name ArenaView
extends Node2D
## TEMPORARY ART: draws the collision geometry of an ArenaMap as outlined stone and wood.

const STONE := Color("a9a3b8")
const STONE_SHADE := Color("8b849e")
const GRASS := Color("7fcf5b")
const WOOD := Color("c68a4e")
const WOOD_SHADE := Color("a56c38")

var _map: ArenaMap


func show_map(map: ArenaMap) -> void:
	_map = map
	queue_redraw()


func _draw() -> void:
	if _map == null:
		return
	for platform: ArenaMap.Platform in _map.platforms:
		if platform.material == "wood":
			_draw_wood(platform.rect())
		else:
			_draw_stone(platform.rect())
	_draw_elimination_boundary()


func _draw_stone(rect: Rect2) -> void:
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(rect, 9.0), STONE, 4.0)
	draw_rect(Rect2(rect.position + Vector2(4, rect.size.y - 14), Vector2(rect.size.x - 8, 10)), STONE_SHADE)
	var row := 0
	var y := rect.position.y + 26.0
	while y < rect.end.y - 8.0:
		draw_line(Vector2(rect.position.x + 8, y), Vector2(rect.end.x - 8, y), STONE_SHADE, 2.5, true)
		var x := rect.position.x + (34.0 if row % 2 == 0 else 62.0)
		while x < rect.end.x - 14.0:
			draw_line(Vector2(x, y), Vector2(x, minf(y + 22.0, rect.end.y - 8.0)), STONE_SHADE, 2.5, true)
			x += 58.0
		y += 22.0
		row += 1
	# The walkable edge is the brightest line in the arena so footing reads at a glance.
	var turf := PackedVector2Array([rect.position + Vector2(2, 10), rect.position + Vector2(2, 0), Vector2(rect.end.x - 2, rect.position.y), Vector2(rect.end.x - 2, rect.position.y + 10)])
	var tufts := int(rect.size.x / 15.0)
	for i: int in range(tufts, 0, -1):
		var tuft_x := rect.position.x + 2 + (rect.size.x - 4) * (i - 0.5) / tufts
		turf.append(Vector2(tuft_x, rect.position.y + (17.0 if i % 2 == 0 else 9.0)))
	CartoonDraw.shape(self, turf, GRASS, 3.0)


func _draw_wood(rect: Rect2) -> void:
	for x: float in [rect.position.x + 22.0, rect.end.x - 22.0]:
		CartoonDraw.shape(self, PackedVector2Array([
			Vector2(x - 6, rect.end.y - 4), Vector2(x + 6, rect.end.y - 4), Vector2(x + 3, rect.end.y + 15), Vector2(x - 3, rect.end.y + 15)
		]), WOOD_SHADE, 3.0)
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(rect, 6.0), WOOD, 4.0)
	draw_line(rect.position + Vector2(6, 5), Vector2(rect.end.x - 6, rect.position.y + 5), WOOD.lightened(0.35), 4.0, true)
	var planks := maxi(int(rect.size.x / 52.0), 1)
	for i: int in planks:
		var x := rect.position.x + rect.size.x * i / planks
		if i > 0:
			draw_line(Vector2(x, rect.position.y + 3), Vector2(x, rect.end.y - 3), WOOD_SHADE, 3.0, true)
		draw_circle(Vector2(x + 9, rect.position.y + 14), 2.2, WOOD_SHADE.darkened(0.3), true, -1.0, true)


func _draw_elimination_boundary() -> void:
	var top := _map.elimination_y - 45.0
	var clear := Color(0.35, 0.1, 0.4, 0.0)
	var deep := Color(0.35, 0.1, 0.4, 0.85)
	draw_polygon(
		PackedVector2Array([Vector2(0, top), Vector2(_map.width, top), Vector2(_map.width, _map.height), Vector2(0, _map.height)]),
		PackedColorArray([clear, clear, deep, deep])
	)
	draw_dashed_line(Vector2(0, _map.elimination_y), Vector2(_map.width, _map.elimination_y), Color("ff5d5d"), 4.0, 22.0, true, true)
