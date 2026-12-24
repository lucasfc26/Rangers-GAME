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


## `looks` has one digit per piece, as in ArenaState.terrain.
static func merge(platforms: Array[ArenaMap.Platform], pieces: Array[Cell], looks: String) -> Array[ArenaMap.Platform]:
	var merged: Array[ArenaMap.Platform] = []
	var open: Array[ArenaMap.Platform] = []
	var i := 0
	while i < pieces.size():
		var first := pieces[i]
		if first.row == 0:
			open = []
		var runs: Array[ArenaMap.Platform] = []
		var run: ArenaMap.Platform = null
		while i < pieces.size() and pieces[i].platform == first.platform and pieces[i].row == first.row:
			var cell := pieces[i]
			if looks.unicode_at(i) - 48 == Look.GONE:
				run = null
			elif run != null:
				run.w += cell.w
			else:
				run = platforms[cell.platform].part(cell.x, cell.y, cell.w, cell.h)
				runs.append(run)
			i += 1
		var next: Array[ArenaMap.Platform] = []
		for candidate: ArenaMap.Platform in runs:
			var above: ArenaMap.Platform = null
			for other: ArenaMap.Platform in open:
				if other.x == candidate.x and other.w == candidate.w:
					above = other
					break
			if above != null:
				above.h += candidate.h
				next.append(above)
			else:
				merged.append(candidate)
				next.append(candidate)
		open = next
	return merged
