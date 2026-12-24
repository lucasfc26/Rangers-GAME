class_name DwarfOutfit
extends Outfit
## Horned iron helmet and a beard as big as the rest.

const BEARD := Color("e8863a")
const IRON := Color("8f97a8")


func _init() -> void:
	skin = Color("f5bd92")
	hand = skin
	leg = Color("5a4a3a")
	boot = Color("4a3a30")


func torso(c: CanvasItem, p: CharacterPose) -> void:
	sleeve = p.color.darkened(0.1)
	tunic(c, p, p.color, 32.0)
	part(c, CartoonDraw.rounded_rect(Rect2(p.chest + Vector2(-4, 2), Vector2(10, 9)), 2.0), GOLD, 2.2)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	var sway := p.sway(4.0)
	for side: float in [-1.0, 1.0]:
		part(c, around(h, [Vector2(13 * side, -14), Vector2(26 * side, -17), Vector2(30 * side, -31), Vector2(21 * side, -24), Vector2(11 * side, -21)]), Color("f3ecd8"), 2.6)
	part(c, blob(h, Vector2(20, 17)), skin)
	part(c, around(h, [
		Vector2(-20, -4), Vector2(-12, 3), Vector2(-2, 5), Vector2(8, 6), Vector2(17, 3), Vector2(21, -3), Vector2(22, 12), Vector2(17, 25), Vector2(11 - sway, 33 + 4 * p.rise),
		Vector2(6 - sway * 0.5, 27), Vector2(-1 - sway, 35 + 4 * p.rise), Vector2(-7 - sway * 0.5, 27), Vector2(-15 - sway, 30), Vector2(-22, 13),
	]), BEARD)
	for x: float in [-8.0, 3.0, 13.0]:
		c.draw_line(h + Vector2(x, 11), h + Vector2(x - 1 - sway * 0.5, 23), BEARD.darkened(0.22), 2.4, true)
	for x: float in [-1.0, 11.0]:
		c.draw_circle(h + Vector2(x - sway * 0.7, 28), 3.0, GOLD, true, -1.0, true)
	part(c, around(h, [Vector2(-21, -6), Vector2(-18, -19), Vector2(-7, -27), Vector2(8, -27), Vector2(18, -19), Vector2(21, -6)]), IRON)
	c.draw_arc(h + Vector2(0, -7), 15.0, PI * 1.1, PI * 1.45, 8, Color(1, 1, 1, 0.55), 3.0, true)
	c.draw_line(h + Vector2(-21, -8), h + Vector2(21, -8), CartoonDraw.INK, 8.5)
	c.draw_line(h + Vector2(-20, -8), h + Vector2(20, -8), GOLD, 5.0)
	c.draw_line(h + Vector2(0, -26), h + Vector2(0, -10), IRON.darkened(0.25), 3.0, true)
	CharacterFace.eyes(c, p, h + Vector2(0, 0), 1.0, 13.0, 0.9)
	CharacterFace.mouth(c, p, h + Vector2(8, 13))
	part(c, blob(h + Vector2(8, 6), Vector2(6.4, 5.0)), Color("ee9a78"), 2.4)
	c.draw_circle(h + Vector2(6.5, 4.5), 1.6, Color(1, 1, 1, 0.7), true, -1.0, true)
