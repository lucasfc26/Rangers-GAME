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

	func rect() -> Rect2:
		return Rect2(x, y, w, h)


var id: String
var display_name: String
var width: float
var height: float
var elimination_y: float
var platforms: Array[Platform] = []
var spawns: Array[Vector2] = []


static func from_dictionary(source: Dictionary) -> ArenaMap:
	var map := ArenaMap.new()
	map.id = source["id"]
	map.display_name = source["name"]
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
		platform.material = entry["material"]
		map.platforms.append(platform)
	for entry: Dictionary in source["spawns"]:
		map.spawns.append(Vector2(entry["x"], entry["y"]))
	return map
