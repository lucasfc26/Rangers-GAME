class_name BarbarianOutfit
extends Outfit
## Wild mane, headband, fur collar and bare arms.

const HAIR := Color("b5482a")
const FUR := Color("d9c3a0")


func _init() -> void:
	skin = Color("e8a877")
	sleeve = skin
	hand = skin
	leg = skin
	boot = Color("6b4a36")


func back(c: CanvasItem, p: CharacterPose) -> void:
	var sway := p.sway(8.0, 4.0)
	part(c, around(p.head, [
		Vector2(4, -20), Vector2(-9, -29), Vector2(-13, -22), Vector2(-26 - sway * 0.5, -22), Vector2(-22, -12), Vector2(-33 - sway, -5),
		Vector2(-25, 0), Vector2(-34 - sway, 13), Vector2(-22, 12), Vector2(-24 - sway * 0.6, 26), Vector2(-9, 18), Vector2(4, 10),
	]), HAIR)


func torso(c: CanvasItem, p: CharacterPose) -> void:
	var at := p.chest
	part(c, CartoonDraw.rounded_rect(Rect2(at + Vector2(-15, -9), Vector2(30, 21)), 9.0), skin)
	c.draw_arc(at + Vector2(5, -1), 5.0, 0.3, PI - 0.3, 8, skin.darkened(0.3), 2.0, true)
	c.draw_line(at + Vector2(-12, -6), at + Vector2(11, 7), LEATHER, 5.0, true)
	part(c, around(at, [Vector2(-15, 4), Vector2(15, 4), Vector2(17, 16), Vector2(9, 12), Vector2(5, 18), Vector2(-1, 12), Vector2(-7, 18), Vector2(-17, 15)]), p.color)
	var collar: Array[Vector2] = []
	for i: int in 9:
		collar.append(Vector2(-18 + 4.5 * i, -11.0 if i % 2 == 0 else -14.0))
	for i: int in 9:
		collar.append(Vector2(18 - 4.5 * i, -1.0 if i % 2 == 0 else -5.0))
	part(c, around(at, collar), FUR, 2.5)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	part(c, blob(h, Vector2(19, 18)), skin)
	part(c, around(h, [Vector2(-19, -4), Vector2(-20, -16), Vector2(-9, -26), Vector2(-4, -19), Vector2(6, -28), Vector2(9, -19), Vector2(20, -20), Vector2(19, -7)]), HAIR)
	c.draw_line(h + Vector2(-19, -8), h + Vector2(19, -8), CartoonDraw.INK, 9.0, true)
	c.draw_line(h + Vector2(-19, -8), h + Vector2(19, -8), p.color.lightened(0.15), 5.5, true)
	part(c, around(h, [Vector2(-17, 1), Vector2(-9, 5), Vector2(0, 5), Vector2(8, 7), Vector2(17, 4), Vector2(17, 12), Vector2(11, 20), Vector2(6, 17), Vector2(1, 23), Vector2(-4, 18), Vector2(-11, 18)]), HAIR, 2.6)
	CharacterFace.eyes(c, p, h + Vector2(0, 0), 2.0, 12.0, 0.95)
	CharacterFace.brows(c, p, h + Vector2(0, -6), 2.0, 12.0, HAIR.darkened(0.35), 4.0)
	CharacterFace.mouth(c, p, h + Vector2(8, 11.0))
	part(c, blob(h + Vector2(8.5, 5.0), Vector2(4.0, 3.0)), skin.darkened(0.08), 2.0)
	c.draw_line(h + Vector2(-8, -3), h + Vector2(-3, 3), Color("c96f55"), 2.0, true)
