class_name TerrainLayout
extends RefCounted
## Splits platforms into breakable pieces and rebuilds collision geometry from those left.
## Port of server/src/maps/cells.ts; both must agree on the order of pieces.

enum Look { INTACT, CRACKED, BROKEN, CRUMBLING, GONE }


class Cell:
	extends RefCounted
	## Index of its platform in the map.
	var platform: int
	var column: int
	var row: int
	var x: float
	var y: float
	var w: float
	var h: float

	func rect() -> Rect2:
		return Rect2(x, y, w, h)

	func center() -> Vector2:
		return Vector2(x + w / 2.0, y + h / 2.0)


static func cells(platforms: Array[ArenaMap.Platform], cell_size: float) -> Array[Cell]:
	var result: Array[Cell] = []
	for index: int in platforms.size():
		var p := platforms[index]
		var columns := _pieces(p.w, cell_size)
		var rows := _pieces(p.h, cell_size) if p.solid else 1
		for row: int in rows:
			for column: int in columns:
				var cell := Cell.new()
				cell.platform = index
				cell.column = column
				cell.row = row
				cell.x = p.x + floorf(p.w * column / columns)
				cell.y = p.y + floorf(p.h * row / rows)
				cell.w = p.x + floorf(p.w * (column + 1) / columns) - cell.x
				cell.h = p.y + floorf(p.h * (row + 1) / rows) - cell.y
				result.append(cell)
	return result


static func _pieces(length: float, cell_size: float) -> int:
	return maxi(1, floori(length / cell_size + 0.5))


## `looks` has one digit per piece, as in ArenaState.terrain. Pieces are joined downwards first and
## then with equal neighbours, so nobody dropping through a platform lands inside it.
static func merge(platforms: Array[ArenaMap.Platform], pieces: Array[Cell], looks: String) -> Array[ArenaMap.Platform]:
	var merged: Array[ArenaMap.Platform] = []
	var start := 0
	for index: int in platforms.size():
		var end := start
		while end < pieces.size() and pieces[end].platform == index:
			end += 1
		var columns := pieces[end - 1].column + 1
		# Stacks of the previous column that may still grow to the right.
		var open: Array[ArenaMap.Platform] = []
		for column: int in columns:
			var stacks: Array[ArenaMap.Platform] = []
			var stack: ArenaMap.Platform = null
			for i: int in range(start + column, end, columns):
				var cell := pieces[i]
				if looks.unicode_at(i) - 48 == Look.GONE:
					stack = null
				elif stack != null:
					stack.h += cell.h
				else:
					stack = platforms[index].part(cell.x, cell.y, cell.w, cell.h)
					stacks.append(stack)
			var next: Array[ArenaMap.Platform] = []
			for candidate: ArenaMap.Platform in stacks:
				var left: ArenaMap.Platform = null
				for other: ArenaMap.Platform in open:
					if other.y == candidate.y and other.h == candidate.h:
						left = other
						break
				if left != null:
					left.w += candidate.w
					next.append(left)
				else:
					merged.append(candidate)
					next.append(candidate)
			open = next
		start = end
	return merged
