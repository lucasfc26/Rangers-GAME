class_name RogueOutfit
extends Outfit
## Deep hood, masked face and a long scarf in the player's colour.

const CLOTH := Color("4a4160")
const CLOTH_DARK := Color("332c47")


func _init() -> void:
	sleeve = CLOTH
	hand = Color("2f2940")
	leg = CLOTH_DARK
	boot = Color("6b4a36")


func back(c: CanvasItem, p: CharacterPose) -> void:
	var at := p.chest + Vector2(-5, -8)
	var stretch := 14.0 + 22.0 * absf(p.forward)
	for i: int in 2:
		var wave := sin(p.clock * 8.0 + i * 1.3) * 5.0
		var tip := at + Vector2(-stretch - 6.0 * i, 7.0 + 9.0 * i + wave + 14.0 * p.rise)
		part(c, PackedVector2Array([at + Vector2(2, -4), at + Vector2(-stretch * 0.5, wave * -0.4 - 1 + 4 * i), tip + Vector2(0, -4), tip + Vector2(-3, 5), at + Vector2(-stretch * 0.5, wave * -0.4 + 8 + 4 * i), at + Vector2(2, 5)]), p.color.darkened(0.15 * i), 2.6)


func torso(c: CanvasItem, p: CharacterPose) -> void:
	tunic(c, p, CLOTH, 24.0)
	c.draw_line(p.chest + Vector2(-9, -7), p.chest + Vector2(9, 5), p.color, 4.0, true)
	c.draw_line(p.chest + Vector2(9, -7), p.chest + Vector2(-9, 5), p.color, 4.0, true)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	var sway := p.sway(4.0)
	part(c, around(h, [
		Vector2(16, -13), Vector2(5, -23), Vector2(-9, -24), Vector2(-24 - sway, -31), Vector2(-20, -14), Vector2(-22, 2), Vector2(-17, 15), Vector2(-2, 19), Vector2(14, 16), Vector2(21, 4), Vector2(21, -5),
	]), CLOTH)
	c.draw_line(h + Vector2(-15, -14), h + Vector2(-16, 4), CLOTH.lightened(0.18), 3.0, true)
	part(c, CartoonDraw.rounded_rect(Rect2(h + Vector2(-8, -9), Vector2(28, 23)), 9.0), CLOTH_DARK.darkened(0.45), 2.0)
	c.draw_colored_polygon(CartoonDraw.rounded_rect(Rect2(h + Vector2(-6, -5), Vector2(24.5, 11)), 5.0), skin)
	part(c, around(h, [Vector2(-7, 4), Vector2(6, 2), Vector2(19, 4), Vector2(16, 13), Vector2(6, 17), Vector2(-4, 13)]), p.color, 2.4)
	c.draw_line(h + Vector2(-3, 8), h + Vector2(7, 7), p.color.darkened(0.25), 2.0, true)
	c.draw_line(h + Vector2(14, -6), h + Vector2(17, 3), Color("d9786a"), 2.0, true)
	CharacterFace.eyes(c, p, h + Vector2(0, -0.5), 1.5, 12.0, 0.92)
	CharacterFace.brows(c, p, h + Vector2(0, -6.5), 1.5, 12.0, CLOTH_DARK, 3.0)
	part(c, blob(p.chest + Vector2(0, -9), Vector2(14, 5)), p.color, 2.6)
