class_name ArtBox
extends StyleBox
## A stretchable piece of the illustrated interface, see tools/make-interface.mjs.

const FOLDER := "res://assets/UI/art/"
## Textures have twice the resolution of the mockups they were cut from.
const DENSITY := 2.0
## Interface pixels per mockup pixel.
const SCALE := 1600.0 / 1344.0

var piece: String
var tint := Color.WHITE
## Drawn inside a frame, which is empty itself.
var fill := Color.TRANSPARENT

var _texture: Texture2D
var _size: Vector2
## Left, top, right and bottom parts that keep their shape, in mockup pixels.
var _ends: Vector4
var _inner := StyleBoxFlat.new()


static func of(id: String, margin_x: float = 18.0, margin_y: float = 8.0, tint_color: Color = Color.WHITE) -> ArtBox:
	var box := ArtBox.new()
	var data: Dictionary = GameData.read_json(FOLDER + "pieces.json")[id]
	box.piece = id
	box.tint = tint_color
	box._texture = load(FOLDER + id + ".png")
	box._size = Vector2(data["width"], data["height"])
	box._ends = Vector4(data.get("left", 0), data.get("top", 0), data.get("right", 0), data.get("bottom", 0))
	box.content_margin_left = margin_x
	box.content_margin_right = margin_x
	box.content_margin_top = margin_y
	box.content_margin_bottom = margin_y
	return box


static func frame(fill_color: Color, margin: float = 28.0) -> ArtBox:
	var box := of("frame", margin, margin)
	box.fill = fill_color
	return box


## Size of the piece as drawn in the mockup, for controls that show it unstretched.
static func natural_size(id: String) -> Vector2:
	var data: Dictionary = GameData.read_json(FOLDER + "pieces.json")[id]
	return Vector2(data["width"], data["height"]) * SCALE


func _draw(canvas: RID, rect: Rect2) -> void:
	if fill.a > 0.0:
		_inner.bg_color = fill
		_inner.set_corner_radius_all(8)
		_inner.draw(canvas, rect.grow(-5.0))
	# Pieces without a fixed top and bottom keep their proportions by scaling with the height.
	var zoom := (SCALE if _ends.y > 0.0 else rect.size.y / _size.y) / DENSITY
	RenderingServer.canvas_item_add_set_transform(canvas, Transform2D(0.0, Vector2.ONE * zoom, 0.0, rect.position))
	RenderingServer.canvas_item_add_nine_patch(
		canvas, Rect2(Vector2.ZERO, rect.size / zoom), Rect2(Vector2.ZERO, _texture.get_size()), _texture.get_rid(),
		Vector2(_ends.x, _ends.y) * DENSITY, Vector2(_ends.z, _ends.w) * DENSITY,
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, tint
	)
	RenderingServer.canvas_item_add_set_transform(canvas, Transform2D.IDENTITY)
