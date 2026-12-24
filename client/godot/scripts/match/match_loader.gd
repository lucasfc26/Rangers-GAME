class_name MatchLoader
extends RefCounted
## Loads what a match needs in the background and knows how far it is.

const WEAPONS := "res://assets/weapons/%s.svg"
const SOUNDS: Array[String] = [
	"arrow_pickup", "arrow_player", "arrow_shot", "arrow_stone", "arrow_wood", "bow_draw", "collapse", "crack", "crate_land",
	"crate_open", "eliminated", "explosion", "hazard", "hurt", "jump", "land", "quake", "shatter", "weapon_pickup",
	"music_combat", "music_drama", "music_victory", "music_defeat",
]

## Keeps the files in memory for the match, and for the next one.
static var _kept: Dictionary[String, Resource] = {}

var _paths: Array[String] = []


func _init(characters: Array) -> void:
	_paths.append(Scenes.MATCH)
	for id: String in characters:
		_paths.append(CharacterArt.FOLDER + id + ".png")
		_paths.append(CharacterArt.FOLDER + id + "_portrait.png")
	for kind: Dictionary in GameData.weapons_config()["kinds"]:
		_paths.append(WEAPONS % kind["id"])
	for id: String in ["crate", "parachute"]:
		_paths.append(WEAPONS % id)
	for id: String in SOUNDS:
		_paths.append(SoundDirector.FOLDER % id)
	for path: String in _paths:
		if not _kept.has(path):
			ResourceLoader.load_threaded_request(path)


## From 0 to 1. Call every frame: it also collects what has finished.
func progress() -> float:
	var done := 0.0
	for path: String in _paths:
		if _kept.has(path):
			done += 1.0
			continue
		var part: Array = []
		match ResourceLoader.load_threaded_get_status(path, part):
			ResourceLoader.THREAD_LOAD_LOADED:
				_kept[path] = ResourceLoader.load_threaded_get(path)
				done += 1.0
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				done += float(part[0]) * 0.99
			_:
				# The match loads it again when needed and reports the problem there.
				push_error("Could not load %s ahead of the match" % path)
				_kept[path] = null
	return done / _paths.size()
