class_name ArenaView
extends Node2D
## Draws the platforms piece by piece: outline around whatever still stands, material, cracks.
## Pieces about to fall shake on a separate canvas, so the rest is only redrawn when it changes.

const INK_WIDTH := 4.0
const CORNER := 9

var _map: ArenaMap
var _theme: ArenaTheme
var _original: Array[ArenaMap.Platform] = []
var _cells: Array[TerrainLayout.Cell] = []
var _looks := ""
## Cell index by platform, column and row, to find neighbours.
var _index: Dictionary[Vector3i, int] = {}
var _still := StillLayer.new(_draw_firm)
var _shaking := Node2D.new()
## Only for illustrated arenas; then the canvases above add just cracks and the fall line.
var _picture := ArenaPicture.new()
var _box := StyleBoxFlat.new()
var _clock := 0.0


func _ready() -> void:
	_box.anti_aliasing_size = 0.7
	add_child(_picture)
	add_child(_still)
	add_child(_shaking)
	_shaking.draw.connect(_draw_shaking)


func show_map(map: ArenaMap, looks: String = "") -> void:
	_map = map
	_theme = ArenaTheme.named(map.theme)
	_picture.visible = _theme.illustrated
	if _theme.illustrated:
		_picture.show_map(map, _theme)
	_looks = ""
	_original = map.original
	_cells = map.cells
	_index.clear()
	for i: int in _cells.size():
		_index[Vector3i(_cells[i].platform, _cells[i].column, _cells[i].row)] = i
	show_damage(looks if not looks.is_empty() else "0".repeat(_cells.size()))


func show_damage(looks: String) -> void:
	if looks == _looks and not looks.is_empty():
		return
	_looks = looks
	if _theme.illustrated:
		_picture.show_damage(looks)
	_still.repaint()
	_shaking.queue_redraw()


func theme_colors() -> ArenaTheme:
	return _theme


func _process(delta: float) -> void:
	_clock += delta
	if _looks.contains("3") and not _theme.illustrated:
		_shaking.queue_redraw()


func _look(i: int) -> int:
	return _looks.unicode_at(i) - 48


## Standing firm: crumbling pieces are drawn by the shaking canvas.
func _is_firm(i: int) -> bool:
	return i >= 0 and _look(i) < TerrainLayout.Look.CRUMBLING


func _neighbour(cell: TerrainLayout.Cell, dx: int, dy: int) -> int:
	return _index.get(Vector3i(cell.platform, cell.column + dx, cell.row + dy), -1)


func _draw_firm(canvas: Node2D) -> void:
	if _map == null:
		return
	if _theme.illustrated:
		for i: int in _cells.size():
			if _look(i) < TerrainLayout.Look.GONE:
				_draw_cracks(canvas, _cells[i], _look(i))
		_draw_boundary(canvas)
		return
	for i: int in _cells.size():
		if _is_firm(i):
			_draw_support(canvas, _cells[i])
	for i: int in _cells.size():
		if _is_firm(i):
			_draw_outline(canvas, _cells[i], false)
	for i: int in _cells.size():
		if _is_firm(i):
			_draw_body(canvas, i, false)
	for i: int in _cells.size():
		if _is_firm(i):
			_draw_cap(canvas, _cells[i], false)
	_draw_boundary(canvas)


func _draw_shaking() -> void:
	if _theme == null or _theme.illustrated:
		return
	for i: int in _cells.size():
		if _look(i) != TerrainLayout.Look.CRUMBLING:
			continue
		var phase := _clock * 47.0 + i * 1.7
		_shaking.draw_set_transform(Vector2(sin(phase) * 2.2, cos(phase * 1.3) * 1.6))
		_draw_outline(_shaking, _cells[i], true)
		_draw_body(_shaking, i, true)
		_draw_cap(_shaking, _cells[i], true)
		var glow := 0.25 + 0.2 * sin(_clock * 14.0)
		_shaking.draw_rect(_cells[i].rect(), Color(1.0, 0.25, 0.15, glow))
	_shaking.draw_set_transform(Vector2.ZERO)


## Which sides have nothing next to them: left, right, top, bottom.
func _open_sides(cell: TerrainLayout.Cell, alone: bool) -> Array[bool]:
	if alone:
		return [true, true, true, true]
	return [
		not _is_firm(_neighbour(cell, -1, 0)), not _is_firm(_neighbour(cell, 1, 0)),
		not _is_firm(_neighbour(cell, 0, -1)), not _is_firm(_neighbour(cell, 0, 1)),
	]


func _round_corners(open: Array[bool], radius: int) -> void:
	_box.corner_radius_top_left = radius if open[0] and open[2] else 0
	_box.corner_radius_top_right = radius if open[1] and open[2] else 0
	_box.corner_radius_bottom_left = radius if open[0] and open[3] else 0
	_box.corner_radius_bottom_right = radius if open[1] and open[3] else 0


func _draw_outline(canvas: Node2D, cell: TerrainLayout.Cell, alone: bool) -> void:
	_round_corners(_open_sides(cell, alone), CORNER + 3)
	_box.bg_color = CartoonDraw.INK
	canvas.draw_style_box(_box, cell.rect().grow(INK_WIDTH))
	_draw_teeth(canvas, cell, alone, INK_WIDTH, CartoonDraw.INK)


## Jagged edges where a neighbour broke off.
func _draw_teeth(canvas: Node2D, cell: TerrainLayout.Cell, alone: bool, grow: float, color: Color) -> void:
	for side: int in [-1, 1]:
		var other := _neighbour(cell, side, 0)
		if other < 0 or (_is_firm(other) and not alone):
			continue
		var x := cell.x if side < 0 else cell.x + cell.w
		var count := maxi(1, int(cell.h / 13.0))
		for i: int in count:
			var y := cell.y + cell.h * (i + 0.5) / count
			var reach := (4.0 + 5.0 * _noise(cell, i)) * side
			var half := cell.h / count * 0.42
			canvas.draw_colored_polygon(PackedVector2Array([
				Vector2(x - side, y - half - grow * 0.6), Vector2(x + reach + grow * side, y), Vector2(x - side, y + half + grow * 0.6)
			]), color)


func _noise(cell: TerrainLayout.Cell, salt: int) -> float:
	return fposmod(sin(cell.x * 12.9898 + cell.y * 78.233 + salt * 37.719) * 43758.5453, 1.0)


func _draw_body(canvas: Node2D, i: int, alone: bool) -> void:
	var cell := _cells[i]
	var material := _original[cell.platform].material
	var open := _open_sides(cell, alone)
	var base := _theme.material_color(material)
	var shade := _theme.material_shade(material)
	_round_corners(open, CORNER)
	_box.bg_color = base
	canvas.draw_style_box(_box, cell.rect())
	_draw_teeth(canvas, cell, alone, 0.0, base)
	match material:
		"wood":
			_draw_planks(canvas, cell, open, base, shade)
		"fragile":
			_draw_slab(canvas, cell, open, base, shade)
		_:
			_draw_masonry(canvas, cell, open, base, shade)
	_draw_cracks(canvas, cell, _look(i) if not alone else TerrainLayout.Look.BROKEN)


func _draw_masonry(canvas: Node2D, cell: TerrainLayout.Cell, open: Array[bool], base: Color, shade: Color) -> void:
	var platform := _original[cell.platform]
	# Bricks follow the platform, not the piece, so pieces do not show until they break.
	var row_height := 21.0
	var first := int((cell.y - platform.y) / row_height)
	for row: int in range(first, first + 4):
		var top := platform.y + row * row_height
		var from_y := maxf(top, cell.y)
		var to_y := minf(top + row_height, cell.y + cell.h)
		if to_y <= from_y:
			continue
		var brick := 48.0
		var offset := brick / 2.0 if row % 2 == 1 else 0.0
		var column := int((cell.x - platform.x + offset) / brick)
		while platform.x + column * brick - offset < cell.x + cell.w:
			var left := platform.x + column * brick - offset
			var from_x := maxf(left, cell.x)
			var to_x := minf(left + brick, cell.x + cell.w)
			var tone := fposmod(sin(row * 91.7 + column * 53.3 + cell.platform * 17.0) * 4375.85, 1.0)
			if to_x > from_x and tone > 0.55:
				var tint := base.lightened(0.13) if tone > 0.8 else base.darkened(0.07)
				canvas.draw_rect(Rect2(from_x, from_y, to_x - from_x, to_y - from_y), tint)
			if left > cell.x + 1.0 and left < cell.x + cell.w - 1.0:
				canvas.draw_line(Vector2(left, from_y), Vector2(left, to_y), shade, 2.0)
			column += 1
		if top > cell.y + 1.0:
			canvas.draw_line(Vector2(cell.x, top), Vector2(cell.x + cell.w, top), shade, 2.0)
	if open[3]:
		var inset_left := 5.0 if open[0] else 0.0
		var inset_right := 5.0 if open[1] else 0.0
		canvas.draw_rect(Rect2(cell.x + inset_left, cell.y + cell.h - 8, cell.w - inset_left - inset_right, 7), Color(shade, 0.75))
	if open[0]:
		canvas.draw_rect(Rect2(cell.x + 1, cell.y + 8, 4, cell.h - 16), Color(1, 1, 1, 0.16))
	if open[1]:
		canvas.draw_rect(Rect2(cell.x + cell.w - 6, cell.y + 8, 5, cell.h - 16), Color(shade, 0.6))


func _draw_planks(canvas: Node2D, cell: TerrainLayout.Cell, open: Array[bool], base: Color, shade: Color) -> void:
	var left := cell.x + (5.0 if open[0] else 0.0)
	var right := cell.x + cell.w - (5.0 if open[1] else 0.0)
	canvas.draw_rect(Rect2(left, cell.y + 3, right - left, 4), base.lightened(0.32))
	canvas.draw_rect(Rect2(left, cell.y + cell.h - 6, right - left, 5), shade)
	var middle := cell.y + cell.h * 0.52
	canvas.draw_line(Vector2(left + 3, middle), Vector2(left + cell.w * (0.35 + 0.25 * _noise(cell, 1)), middle), Color(shade, 0.7), 1.8)
	canvas.draw_line(Vector2(right - cell.w * 0.4, middle + 4), Vector2(right - 3, middle + 4), Color(shade, 0.7), 1.8)
	if not open[0]:
		canvas.draw_line(Vector2(cell.x, cell.y + 1), Vector2(cell.x, cell.y + cell.h - 1), shade.darkened(0.15), 2.5)
	for x: float in [cell.x + 6.0, cell.x + cell.w - 6.0]:
		canvas.draw_circle(Vector2(x, cell.y + 12), 1.9, shade.darkened(0.4))


func _draw_slab(canvas: Node2D, cell: TerrainLayout.Cell, open: Array[bool], base: Color, shade: Color) -> void:
	canvas.draw_rect(Rect2(cell.x + (5.0 if open[0] else 0.0), cell.y + 2, cell.w - (5.0 if open[0] else 0.0) - (5.0 if open[1] else 0.0), 4), base.lightened(0.45))
	for i: int in 3:
		var x := cell.x + cell.w * (0.2 + 0.3 * i)
		canvas.draw_polyline(PackedVector2Array([
			Vector2(x, cell.y + 5), Vector2(x + 6.0 * (_noise(cell, i) - 0.5), cell.y + cell.h * 0.5), Vector2(x + 9.0 * (_noise(cell, i + 5) - 0.5), cell.y + cell.h - 2)
		]), shade, 1.8)


func _draw_cracks(canvas: Node2D, cell: TerrainLayout.Cell, look: int) -> void:
	if look == TerrainLayout.Look.INTACT:
		return
	var center := cell.center() + Vector2(_noise(cell, 20) - 0.5, _noise(cell, 21) - 0.5) * 10.0
	var arms := 3 if look == TerrainLayout.Look.CRACKED else 6
	for arm: int in arms:
		var direction := Vector2.from_angle(TAU * (arm + _noise(cell, arm) * 0.6) / arms)
		var reach := Vector2(cell.w, cell.h) * (0.46 if look > TerrainLayout.Look.CRACKED else 0.36)
		var points := PackedVector2Array([center])
		for step: int in range(1, 4):
			var bend := direction.orthogonal() * (_noise(cell, arm * 7 + step) - 0.5) * 9.0
			points.append((center + direction * reach * step / 3.0 + bend).clamp(cell.rect().position, cell.rect().end))
		canvas.draw_polyline(points, CartoonDraw.INK, 3.2 if look > TerrainLayout.Look.CRACKED else 2.4)
	if look > TerrainLayout.Look.CRACKED:
		canvas.draw_circle(center, 4.0, CartoonDraw.INK)


## The walkable edge is the brightest line in the arena, so footing reads at a glance.
func _draw_cap(canvas: Node2D, cell: TerrainLayout.Cell, alone: bool) -> void:
	if _original[cell.platform].material != "stone" or cell.row > 0:
		return
	var open := _open_sides(cell, alone)
	var left := cell.x - (3.0 if open[0] else 0.0)
	var right := cell.x + cell.w + (3.0 if open[1] else 0.0)
	var edge := PackedVector2Array()
	var tufts := maxi(2, int((right - left) / 11.0))
	for i: int in tufts + 1:
		var drop := 7.0 + 9.0 * _noise(cell, i + 40) if i % 2 == 1 else 6.0
		if _theme.cap == ArenaTheme.Cap.CLOUD:
			drop = 8.0 + 4.0 * _noise(cell, i + 40)
		edge.append(Vector2(lerpf(right, left, float(i) / tufts), cell.y + drop))
	var fill := PackedVector2Array([Vector2(left, cell.y - 1), Vector2(right, cell.y - 1)])
	fill.append_array(edge)
	var color := _theme.cap_color
	canvas.draw_colored_polygon(fill, color.darkened(0.12))
	canvas.draw_polyline(edge, CartoonDraw.INK, 2.6)
	canvas.draw_rect(Rect2(left, cell.y - 1, right - left, 5), color.lightened(0.28))
	match _theme.cap:
		ArenaTheme.Cap.TURF, ArenaTheme.Cap.MOSS:
			for i: int in 3:
				var x := cell.x + cell.w * (0.15 + 0.32 * i) + 5.0 * _noise(cell, i + 60)
				var height := 5.0 + 5.0 * _noise(cell, i + 70)
				canvas.draw_line(Vector2(x, cell.y), Vector2(x - 2, cell.y - height), color.darkened(0.2), 2.4)
				canvas.draw_line(Vector2(x + 3, cell.y), Vector2(x + 5, cell.y - height * 0.8), color, 2.4)
		ArenaTheme.Cap.EMBER:
			canvas.draw_rect(Rect2(left, cell.y - 1, right - left, 3), Color("ffe08a"))


## Struts under wood, roots or rock under stone. Decoration only, so kept short.
func _draw_support(canvas: Node2D, cell: TerrainLayout.Cell) -> void:
	var platform := _original[cell.platform]
	var bottom := cell.y + cell.h
	if platform.material == "wood":
		var last_column := _neighbour(cell, 1, 0) < 0
		if cell.column == 0 or last_column:
			var x := cell.x + (18.0 if cell.column == 0 else cell.w - 18.0)
			CartoonDraw.shape(canvas, PackedVector2Array([Vector2(x - 6, bottom - 4), Vector2(x + 6, bottom - 4), Vector2(x + 3, bottom + 15), Vector2(x - 3, bottom + 15)]), _theme.wood_shade, 3.0)
	elif platform.material == "stone" and _neighbour(cell, 0, 1) < 0 and _theme.cap != ArenaTheme.Cap.TURF:
		var depth := 9.0 + 12.0 * _noise(cell, 80)
		CartoonDraw.shape(canvas, PackedVector2Array([
			Vector2(cell.x + 2, bottom - 4), Vector2(cell.x + cell.w - 2, bottom - 4), Vector2(cell.x + cell.w * 0.65, bottom + depth * 0.6), Vector2(cell.x + cell.w * 0.45, bottom + depth)
		]), _theme.stone_shade, 3.0)


func _draw_boundary(canvas: Node2D) -> void:
	var top := _map.elimination_y - 45.0
	var deep := Color(_theme.abyss, 0.88)
	canvas.draw_polygon(
		PackedVector2Array([Vector2(0, top), Vector2(_map.width, top), Vector2(_map.width, _map.height), Vector2(0, _map.height)]),
		PackedColorArray([Color(deep, 0.0), Color(deep, 0.0), deep, deep])
	)
	var from := Vector2(0, _map.elimination_y)
	var to := Vector2(_map.width, _map.elimination_y)
	canvas.draw_line(from, to, Color(CartoonDraw.INK, 0.75), 9.0)
	canvas.draw_dashed_line(from, to, Color("ff5d5d"), 4.0, 22.0)
