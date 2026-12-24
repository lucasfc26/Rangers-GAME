class_name ArenaMap
extends RefCounted
## Arena geometry, loaded from the JSON shared with the server.


class Platform:
	extends RefCounted
	# Plain floats (64-bit) instead of Rect2 (32-bit) so results match the server.
	var id: String
	var x: float
	var y: float
	var w: float
	var h: float
	var solid: bool
	var material: String
	## Position in the map file; pieces keep the index of the platform they belong to.
	var index: int

	func rect() -> Rect2:
		return Rect2(x, y, w, h)

	## The same platform with another extent.
	func part(new_x: float, new_y: float, new_w: float, new_h: float) -> Platform:
		var result := Platform.new()
		result.id = id
		result.x = new_x
		result.y = new_y
		result.w = new_w
		result.h = new_h
		result.solid = solid
		result.material = material
		result.index = index
		return result


var id: String
var display_name: String
## Biome, see ArenaTheme.
var theme: String
var width: float
var height: float
var elimination_y: float
## What characters and arrows collide with now. Shrinks as the arena breaks.
var platforms: Array[Platform] = []
## The undamaged platforms and the pieces they break into.
var original: Array[Platform] = []
var cells: Array[TerrainLayout.Cell] = []
var spawns: Array[Vector2] = []


static func from_dictionary(source: Dictionary) -> ArenaMap:
	var map := ArenaMap.new()
	map.id = source["id"]
	map.display_name = source["name"]
	map.theme = source["theme"]
	map.width = source["width"]
	map.height = source["height"]
	map.elimination_y = source["eliminationY"]
	for entry: Dictionary in source["platforms"]:
		var platform := Platform.new()
		platform.id = entry["id"]
		platform.x = entry["x"]
		platform.y = entry["y"]
		platform.w = entry["w"]
		platform.h = entry["h"]
		platform.solid = entry["kind"] == "solid"
		platform.index = map.platforms.size()
		platform.material = entry["material"]
		map.platforms.append(platform)
	for entry: Dictionary in source["spawns"]:
		map.spawns.append(Vector2(entry["x"], entry["y"]))
	map.original = map.platforms
	map.cells = TerrainLayout.cells(map.original, float(GameData.terrain_config()["cellSize"]))
	return map


## Rebuilds collision after damage. `looks` has one digit per piece, as in ArenaState.terrain.
func apply_damage(looks: String) -> void:
	platforms = TerrainLayout.merge(original, cells, looks)
