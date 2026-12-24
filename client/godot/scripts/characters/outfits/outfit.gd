class_name Outfit
extends RefCounted
## Looks of one character. Purely cosmetic: every character moves and fights the same.
## Subclasses override the parts that differ; the default torso is a belted tunic.

const LEATHER := Color("7a4a2b")
const GOLD := Color("f6c445")

var skin := Color("ffd2a6")
var sleeve := Color("8b99b8")
var hand := Color("ffd2a6")
var leg := Color("5d5470")
var boot := LEATHER


static func named(id: String) -> Outfit:
	match id:
		"archer":
			return ArcherOutfit.new()
		"barbarian":
			return BarbarianOutfit.new()
		"goblin":
			return GoblinOutfit.new()
		"mage":
			return MageOutfit.new()
		"skeleton":
			return SkeletonOutfit.new()
		"dwarf":
			return DwarfOutfit.new()
		"rogue":
			return RogueOutfit.new()
	return KnightOutfit.new()


## Capes, quivers and hair, behind everything else.
func back(_c: CanvasItem, _p: CharacterPose) -> void:
	pass


func torso(c: CanvasItem, p: CharacterPose) -> void:
	tunic(c, p, p.color)


func head(_c: CanvasItem, _p: CharacterPose) -> void:
	pass


func tunic(c: CanvasItem, p: CharacterPose, color: Color, width: float = 26.0) -> void:
	var box := Rect2(p.chest + Vector2(-width / 2.0, -9.0), Vector2(width, 22.0))
	part(c, CartoonDraw.rounded_rect(box, 9.0), color)
	c.draw_line(p.chest + Vector2(-width / 2.0 + 4, -5), p.chest + Vector2(-width / 2.0 + 4, 8), Color(1, 1, 1, 0.25), 4.0, true)
	c.draw_line(p.chest + Vector2(width / 2.0 - 4, -4), p.chest + Vector2(width / 2.0 - 4, 9), Color(0, 0, 0, 0.18), 4.0, true)
	c.draw_line(p.chest + Vector2(2 - width / 2.0, 6), p.chest + Vector2(width / 2.0 - 2, 6), LEATHER, 5.0)
	c.draw_circle(p.chest + Vector2(1, 6), 3.6, GOLD, true, -1.0, true)


func cape(c: CanvasItem, p: CharacterPose, color: Color, length: float = 22.0) -> void:
	var speed := absf(p.forward)
	var wave := sin(p.clock * 7.0) * (2.0 + 3.0 * speed)
	var tip := p.chest + Vector2(-13.0 - 15.0 * maxf(p.forward, 0.0) + wave * 0.4, length - 8.0 * speed + 12.0 * p.rise - 7.0 * p.crouch)
	part(c, PackedVector2Array([
		p.chest + Vector2(4, -8), p.chest + Vector2(-10, -9), p.chest + Vector2(-17, 4) + Vector2(wave * 0.3, 0),
		tip + Vector2(-7, wave * 0.4), tip + Vector2(6, 2), p.chest + Vector2(2, 10),
	]), color)


## An outlined shape.
func part(c: CanvasItem, points: PackedVector2Array, color: Color, outline: float = 3.0) -> void:
	CartoonDraw.shape(c, points, color, outline)


## Points relative to `at`.
func around(at: Vector2, offsets: Array[Vector2]) -> PackedVector2Array:
	var points := PackedVector2Array()
	for offset: Vector2 in offsets:
		points.append(at + offset)
	return points


func blob(at: Vector2, radius: Vector2) -> PackedVector2Array:
	return CartoonDraw.ellipse(at, radius)


## Soft highlight and cheek that keep faces from looking flat.
func face_light(c: CanvasItem, at: Vector2, radius: float) -> void:
	c.draw_arc(at, radius, PI * 1.05, PI * 1.45, 10, Color(1, 1, 1, 0.5), 3.0, true)
