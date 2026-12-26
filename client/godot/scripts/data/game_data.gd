class_name GameData
extends RefCounted
## Reads the JSON files that "npm run sync" copies from the shared package into res://data.

static var _cache: Dictionary = {}


static func movement_config() -> MovementConfig:
	return MovementConfig.from_dictionary(read_json("res://data/movement.json"))


static func arrow_config() -> ArrowConfig:
	return ArrowConfig.from_dictionary(read_json("res://data/arrow.json"))


static func protocol() -> Dictionary:
	return read_json("res://data/protocol.json")


static func arena_map(map_id: String) -> ArenaMap:
	return ArenaMap.from_dictionary(read_json("res://data/maps/%s.json" % map_id))


## Every arena that can be chosen, in menu order.
static func map_ids() -> Array:
	for setting: Dictionary in match_config()["settings"]:
		if setting["key"] == "map":
			return setting["options"]
	return []


static func read_json(path: String) -> Dictionary:
	if not _cache.has(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(parsed is Dictionary, "Missing or invalid JSON: %s" % path)
		_cache[path] = parsed
	return _cache[path]


## Lobby settings, characters and player colors.
static func match_config() -> Dictionary:
	return read_json("res://data/match.json")


static func player_color(slot: int) -> Color:
	return Color(str(match_config()["playerColors"][slot]))


static func team_color(team: int) -> Color:
	return Color(str(match_config()["teamColors"][team]))


static func weapons_config() -> Dictionary:
	return read_json("res://data/weapons.json")


## Tuning of a special weapon by its index in the shared list.
static func weapon_kind(index: int) -> Dictionary:
	return weapons_config()["kinds"][index]


static func terrain_config() -> Dictionary:
	return read_json("res://data/terrain.json")


## The list of achievement definitions, in display order.
static func achievements() -> Array:
	return read_json("res://data/achievements.json")["list"]


static func hazards_config() -> Dictionary:
	return read_json("res://data/hazards.json")
