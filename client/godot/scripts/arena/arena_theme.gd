class_name ArenaTheme
extends RefCounted
## Colours and surface style of a biome.

enum Cap { TURF, MOSS, EMBER, CLOUD }

var id: String
var stone: Color
var stone_shade: Color
var cap: Cap
var cap_color: Color
var wood: Color
var wood_shade: Color
var fragile: Color
var fragile_shade: Color
var sky: Array[Color]
## Tint of the danger zone below the arena.
var abyss: Color
## Whether the arena is an illustration (tools/make-maps.mjs) instead of being drawn in code.
var illustrated := false


static func named(theme_id: String) -> ArenaTheme:
	match theme_id:
		"forest":
			return _make(theme_id, ["8a6a50", "6d4f3d"], Cap.MOSS, "6fbf4a", ["96643a", "6f4526"], ["d9b26a", "b0884a"], ["5fb4c9", "a7dcb0", "e9f2c0"], "173a35")
		"volcano":
			return _make(theme_id, ["6a5a6c", "4d3f52"], Cap.EMBER, "ff8b3d", ["8a5846", "633a30"], ["a8a0a8", "7c7480"], ["3a2347", "a33b43", "ff9b54"], "e2431e")
		"sky":
			return _illustrated(theme_id, "a5825f", "b98a52", "eef6ff", "bfe6ff")
	return _make("castle", ["a9a3b8", "857e9c"], Cap.TURF, "7fcf5b", ["c68a4e", "9c6434"], ["d8c79a", "ab9668"], ["4a7bd0", "a59ec4", "f3c9a0"], "4a2060")


## Only the colours of debris and depth are needed; the rest is in the picture.
static func _illustrated(theme_id: String, stones: String, woods: String, fragiles: String, deep: String) -> ArenaTheme:
	var theme := ArenaTheme.new()
	theme.id = theme_id
	theme.illustrated = true
	theme.stone = Color(stones)
	theme.wood = Color(woods)
	theme.fragile = Color(fragiles)
	theme.abyss = Color(deep)
	return theme


## Parts of the illustration: scene, back or pieces.
func picture(part: String) -> Texture2D:
	return load("res://assets/environments/%s/%s.%s" % [id, part, "png" if part == "pieces" else "webp"])


static func _make(
	theme_id: String, stones: Array, cap_style: Cap, cap_tint: String, woods: Array, fragiles: Array, skies: Array, deep: String
) -> ArenaTheme:
	var theme := ArenaTheme.new()
	theme.id = theme_id
	theme.stone = Color(str(stones[0]))
	theme.stone_shade = Color(str(stones[1]))
	theme.cap = cap_style
	theme.cap_color = Color(cap_tint)
	theme.wood = Color(str(woods[0]))
	theme.wood_shade = Color(str(woods[1]))
	theme.fragile = Color(str(fragiles[0]))
	theme.fragile_shade = Color(str(fragiles[1]))
	for color: String in skies:
		theme.sky.append(Color(color))
	theme.abyss = Color(deep)
	return theme


func material_color(material: String) -> Color:
	return {"wood": wood, "fragile": fragile}.get(material, stone)


func material_shade(material: String) -> Color:
	return {"wood": wood_shade, "fragile": fragile_shade}.get(material, stone_shade)
