class_name ArcherOutfit
extends Outfit
## Elf with a pointed cap, a long feather and a quiver.

const HAIR := Color("f2cf6b")


func _init() -> void:
	sleeve = Color("f2e6cc")
	hand = LEATHER.lightened(0.12)
	leg = Color("6b5a3f")
	boot = Color("5a7a3c")


func back(c: CanvasItem, p: CharacterPose) -> void:
	var at := p.chest + Vector2(-13, -4)
	part(c, around(at, [Vector2(-9, -12), Vector2(1, -15), Vector2(8, 12), Vector2(-1, 15)]), LEATHER)
	c.draw_line(at + Vector2(-8, -9), at + Vector2(2, -12), GOLD, 3.0, true)
	var sway := p.sway(7.0)
	part(c, around(p.head, [
		Vector2(-6, -8), Vector2(-17, 0), Vector2(-23 - sway, 14), Vector2(-20 - sway * 1.4, 25 + 6 * p.rise), Vector2(-13 - sway * 0.6, 18), Vector2(-6, 14),
	]), HAIR)


func torso(c: CanvasItem, p: CharacterPose) -> void:
	tunic(c, p, p.color, 24.0)
	c.draw_line(p.chest + Vector2(-9, -8), p.chest + Vector2(9, 4), LEATHER, 4.0, true)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	part(c, around(h, [Vector2(-9, -3), Vector2(-27, -9), Vector2(-12, 7)]), skin, 2.5)
	part(c, blob(h, Vector2(18.5, 17.5)), skin)
	part(c, around(h, [Vector2(-18, -4), Vector2(-15, 6), Vector2(-9, -2), Vector2(-3, -5), Vector2(4, -3), Vector2(9, -7), Vector2(17, -5), Vector2(15, -14), Vector2(-10, -16)]), HAIR, 2.5)
	var sway := p.sway(5.0)
	part(c, around(h, [
		Vector2(23, -8), Vector2(12, -20), Vector2(-4, -27), Vector2(-24 - sway, -31), Vector2(-17, -18), Vector2(-20, -8),
	]), p.color.darkened(0.12))
	c.draw_line(h + Vector2(-19, -9), h + Vector2(21, -9), p.color.lightened(0.3), 4.0, true)
	part(c, around(h, [Vector2(-3, -17), Vector2(-12 - sway, -34), Vector2(-23 - sway * 1.6, -44), Vector2(-20 - sway, -30), Vector2(-9, -15)]), Color("f4f0e6"), 2.2)
	c.draw_circle(h + Vector2(4, 8), 2.6, Color(1, 0.5, 0.45, 0.35), true, -1.0, true)
	CharacterFace.eyes(c, p, h + Vector2(0, 1), 2.0, 12.0)
	CharacterFace.mouth(c, p, h + Vector2(8, 9.5))
