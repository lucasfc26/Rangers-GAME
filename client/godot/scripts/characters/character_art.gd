class_name CharacterArt
extends RefCounted
## The illustrated parts of one character, made by tools/make-characters.mjs. Part positions are in
## pixels of the illustration, measured from the feet (or the grip, wrist and shoulder for bow, hand, arm).

const FOLDER := "res://assets/characters/"
## Game pixels per illustration pixel.
const SCALE := 0.285
## Length of the arm part between its two joints, in game pixels.
const ARM_LENGTH := 72.0 * SCALE

static var _loaded: Dictionary[String, CharacterArt] = {}

var portrait: Texture2D
## Where the portrait goes around the feet, in game pixels.
var portrait_rect: Rect2
## Whether hair or cape hangs from the "head" or the "chest".
var back_follows: String

var _atlas: Texture2D
var _frames: Dictionary[StringName, Rect2] = {}
var _places: Dictionary[StringName, Rect2] = {}
var _pivots: Dictionary[StringName, Vector2] = {}


static func named(id: String) -> CharacterArt:
	if not _loaded.has(id):
		var all := GameData.read_json(FOLDER + "characters.json")
		_loaded[id] = CharacterArt.new(id if all.has(id) else "knight", all)
	return _loaded[id]


func _init(id: String, all: Dictionary) -> void:
	var data: Dictionary = all[id]
	_atlas = load(FOLDER + id + ".png")
	portrait = load(FOLDER + id + "_portrait.png")
	portrait_rect = Rect2(data["portrait"][0], data["portrait"][1], data["portrait"][2], data["portrait"][3])
	portrait_rect = Rect2(portrait_rect.position * SCALE, portrait_rect.size * SCALE)
	back_follows = data["back_follows"]
	for part: String in data["parts"]:
		var frame: Array = data["parts"][part]["frame"]
		var at: Array = data["parts"][part]["at"]
		_frames[part] = Rect2(frame[0], frame[1], frame[2], frame[3])
		_places[part] = Rect2(Vector2(at[0], at[1]) * SCALE, _frames[part].size * SCALE)
	for part: String in data["pivots"]:
		_pivots[part] = Vector2(data["pivots"][part][0], data["pivots"][part][1]) * SCALE


func has(part: StringName) -> bool:
	return _frames.has(part)


## The joint a part turns around, from the feet.
func pivot(part: StringName) -> Vector2:
	return _pivots.get(part, Vector2.ZERO)


## Draws with the canvas item's current transform.
func draw(canvas: CanvasItem, part: StringName, tint: Color = Color.WHITE) -> void:
	canvas.draw_texture_rect_region(_atlas, _places[part], _frames[part], tint)
