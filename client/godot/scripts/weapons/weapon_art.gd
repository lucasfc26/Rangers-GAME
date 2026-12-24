class_name WeaponArt
extends RefCounted
## Illustrated special weapons and supply crates from assets/weapons. Weapons point along +x with the
## grip near the origin.

const STEEL := Color("cdd7e8")
const WOOD := Color("a4683a")
const FOLDER := "res://assets/weapons/%s.svg"
## Where each kind of drawing sits, in arena pixels: the viewBox of its SVG file.
const WEAPON_AREA := Rect2(-44, -28, 88, 56)
const CRATE_AREA := Rect2(-30, -52, 60, 56)
const PARACHUTE_AREA := Rect2(-54, -128, 108, 92)
const FUSE_END := Vector2(9, -25)

static var _textures: Dictionary[String, Texture2D] = {}


static func texture(id: String) -> Texture2D:
	if not _textures.has(id):
		_textures[id] = load(FOLDER % id)
	return _textures[id]


## A clock above zero burns the fuse of a bomb.
static func weapon(canvas: CanvasItem, id: String, at: Vector2, angle: float, size: float = 1.0, clock: float = 0.0) -> void:
	weapon_in(canvas, id, Transform2D(angle, Vector2.ONE * size, 0.0, at), clock)
	canvas.draw_set_transform(Vector2.ZERO)


## Like weapon(), under any transform. Leaves the canvas transform changed.
static func weapon_in(canvas: CanvasItem, id: String, where: Transform2D, clock: float = 0.0) -> void:
	canvas.draw_set_transform_matrix(where)
	canvas.draw_texture_rect(texture(id), WEAPON_AREA, false)
	if id == "bomb" and clock > 0.0:
		var spark := 5.0 + 2.5 * sin(clock * 45.0)
		CartoonDraw.disc(canvas, FUSE_END, spark, Color("ff8a3d"))
		CartoonDraw.disc(canvas, FUSE_END, spark * 0.5, Color("fff3a8"))


## Bottom centre at the given point.
static func crate(canvas: CanvasItem, at: Vector2, falling: bool, clock: float) -> void:
	canvas.draw_set_transform(at, sin(clock * 3.0) * 0.08 if falling else 0.0)
	if falling:
		canvas.draw_texture_rect(texture("parachute"), PARACHUTE_AREA, false)
	canvas.draw_texture_rect(texture("crate"), CRATE_AREA, false)
	canvas.draw_set_transform(Vector2.ZERO)
