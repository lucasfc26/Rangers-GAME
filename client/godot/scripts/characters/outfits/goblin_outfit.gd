class_name GoblinOutfit
extends Outfit
## Huge ears, yellow eyes, one fang too many and a patched vest.


func _init() -> void:
	skin = Color("86c553")
	sleeve = skin
	hand = skin
	leg = Color("7a5b3a")
	boot = skin.darkened(0.12)


func torso(c: CanvasItem, p: CharacterPose) -> void:
	var at := p.chest
	part(c, CartoonDraw.rounded_rect(Rect2(at + Vector2(-13, -9), Vector2(26, 22)), 10.0), skin.lightened(0.25))
	part(c, around(at, [Vector2(-14, -9), Vector2(-3, -9), Vector2(-5, 14), Vector2(-10, 11), Vector2(-15, 15)]), p.color)
	part(c, around(at, [Vector2(6, -9), Vector2(14, -9), Vector2(15, 14), Vector2(11, 11), Vector2(7, 14)]), p.color)
	c.draw_rect(Rect2(at + Vector2(-12, 1), Vector2(6, 6)), p.color.lightened(0.35))
	c.draw_line(at + Vector2(-13, 7), at + Vector2(14, 7), LEATHER, 4.0)
	c.draw_circle(at + Vector2(1, 7), 3.4, Color("cdd7e8"), true, -1.0, true)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	var flap := p.sway(4.0, 6.0) + 7.0 * p.rise
	for side: float in [-1.0, 1.0]:
		var reach := 38.0 if side < 0.0 else 30.0
		part(c, around(h, [Vector2(12 * side, -9), Vector2(reach * side, -15 + flap), Vector2((reach - 8) * side, -3 + flap * 0.7), Vector2(14 * side, 7)]), skin)
		part(c, around(h, [Vector2(16 * side, -5), Vector2((reach - 7) * side, -11 + flap), Vector2(17 * side, 3)]), Color("e79a8c"), 0.0)
	part(c, blob(h + Vector2(0, 1), Vector2(20, 16.5)), skin)
	face_light(c, h, 14.0)
	part(c, around(h, [Vector2(-3, -15), Vector2(-6, -25), Vector2(0, -19), Vector2(3, -28), Vector2(6, -18), Vector2(12, -22), Vector2(10, -13)]), Color("3f3a2e"), 2.4)
	c.draw_circle(h + Vector2(-9, 5), 1.8, skin.darkened(0.25), true, -1.0, true)
	c.draw_circle(h + Vector2(-12, 0), 1.4, skin.darkened(0.25), true, -1.0, true)
	CharacterFace.eyes(c, p, h + Vector2(0, -2), 1.0, 13.0, 1.12, Color("ffe45c"))
	CharacterFace.brows(c, p, h + Vector2(0, -9.5), 1.0, 13.0, skin.darkened(0.45), 3.0)
	if p.mood in [CharacterPose.Mood.CALM, CharacterPose.Mood.FOCUSED, CharacterPose.Mood.HAPPY]:
		part(c, around(h, [Vector2(-5, 6), Vector2(19, 5), Vector2(15, 12), Vector2(6, 14), Vector2(-1, 12)]), Color("5b1f35"), 2.0)
		for x: float in [0.0, 6.0, 12.0]:
			c.draw_colored_polygon(around(h, [Vector2(x - 2.2, 6.4), Vector2(x + 2.6, 6.2), Vector2(x, 10.5)]), Color("fff9e0"))
	else:
		CharacterFace.mouth(c, p, h + Vector2(8, 9))
	part(c, around(h, [Vector2(5, 0), Vector2(17, 5), Vector2(6, 6)]), skin.lightened(0.1), 2.0)
