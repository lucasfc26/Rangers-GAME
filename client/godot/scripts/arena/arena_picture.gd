class_name ArenaPicture
extends Sprite2D
## The breakable part of an illustrated arena. Every pixel knows its piece (pieces.png); the shader
## leaves out pieces that are gone, inks the edges of what is left and shakes what is about to fall.
## Rock and walls next to a gap crumble with it, so what is left hangs down like a wedge.

const SHADER := preload("res://scripts/arena/arena_picture.gdshader")
const MAX_PIECES := 256

## Per piece: its look, and whether the pieces left and right of it are gone.
var _states := Image.create_empty(MAX_PIECES, 1, false, Image.FORMAT_RGB8)
var _texture: ImageTexture
var _cells: Array[TerrainLayout.Cell] = []


func show_map(map: ArenaMap, theme: ArenaTheme) -> void:
	_cells = map.cells
	texture = theme.picture("scene")
	centered = false
	scale = Vector2(map.width, map.height) / texture.get_size()
	_texture = ImageTexture.create_from_image(_states)
	var shading := ShaderMaterial.new()
	shading.shader = SHADER
	shading.set_shader_parameter(&"pieces", theme.picture("pieces"))
	shading.set_shader_parameter(&"states", _texture)
	material = shading


## `looks` has one digit per piece, as in ArenaState.terrain.
func show_damage(looks: String) -> void:
	for i: int in looks.length():
		var left := 255 if _is_gone(looks, i, -1) else 0
		var right := 255 if _is_gone(looks, i, 1) else 0
		_states.set_pixel(i + 1, 0, Color8((looks.unicode_at(i) - 48) * 50, left, right))
	_texture.update(_states)


func _is_gone(looks: String, i: int, side: int) -> bool:
	var other := i + side
	if other < 0 or other >= _cells.size() or _cells[other].platform != _cells[i].platform or _cells[other].row != _cells[i].row:
		return false
	return looks.unicode_at(other) - 48 == TerrainLayout.Look.GONE
