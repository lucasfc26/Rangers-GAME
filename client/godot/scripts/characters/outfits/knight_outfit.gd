class_name KnightOutfit
extends Outfit
## Open steel helmet with a plume and a cape.

const STEEL := Color("b9c6dc")
const STEEL_DARK := Color("7d8cab")
const RED := Color("d8433f")


func _init() -> void:
	sleeve = STEEL
	hand = STEEL
	leg = STEEL_DARK


func back(c: CanvasItem, p: CharacterPose) -> void:
	cape(c, p, RED)


func torso(c: CanvasItem, p: CharacterPose) -> void:
	tunic(c, p, p.color)
	for x: float in [-13.0, 13.0]:
		part(c, blob(p.chest + Vector2(x, -5), Vector2(6, 5)), STEEL, 2.5)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	var sway := p.sway(6.0)
	part(c, around(h, [
		Vector2(3, -17), Vector2(-1 - sway * 0.4, -31), Vector2(-12 - sway, -34), Vector2(-24 - sway, -24), Vector2(-26 - sway, -13),
		Vector2(-15 - sway * 0.5, -19), Vector2(-8, -13),
	]), RED)
	part(c, blob(h, Vector2(20.5, 19.5)), STEEL)
	c.draw_arc(h, 16.0, PI * 0.12, PI * 0.5, 10, STEEL_DARK, 4.0, true)
	face_light(c, h, 15.0)
	part(c, CartoonDraw.rounded_rect(Rect2(h + Vector2(-7, -7), Vector2(26, 19)), 8.0), skin, 2.5)
	c.draw_line(h + Vector2(-19, -8), h + Vector2(19.5, -8), CartoonDraw.INK, 7.5)
	c.draw_line(h + Vector2(-18, -8), h + Vector2(18.5, -8), GOLD, 4.0)
	c.draw_circle(h + Vector2(-13, 4), 2.0, STEEL_DARK, true, -1.0, true)
	CharacterFace.eyes(c, p, h + Vector2(0, 0.5), 2.0, 12.0)
	CharacterFace.mouth(c, p, h + Vector2(8, 8.0))
