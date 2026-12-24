class_name MageOutfit
extends Outfit
## Tall crooked hat, long beard and a robe down to the shoes.

const BEARD := Color("eef1f8")


func _init() -> void:
	boot = Color("8a5cc9")
	leg = Color("4d3b78")


func torso(c: CanvasItem, p: CharacterPose) -> void:
	var at := p.chest
	var sway := p.sway(5.0) + p.swing * 3.0
	var hem := 23.0 - 4.0 * p.crouch
	part(c, around(at, [
		Vector2(-10, -9), Vector2(10, -9), Vector2(14, 4), Vector2(17 - sway, hem), Vector2(6 - sway, hem - 3), Vector2(-5 - sway, hem), Vector2(-18 - sway, hem - 2), Vector2(-14, 4),
	]), p.color)
	c.draw_line(at + Vector2(-16 - sway, hem - 5), at + Vector2(15 - sway, hem - 4), GOLD, 3.0, true)
	c.draw_line(at + Vector2(-9, -5), at + Vector2(-13, 9), Color(1, 1, 1, 0.22), 4.0, true)
	_star(c, at + Vector2(-7, 7), 3.6)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	sleeve = p.color.lightened(0.12)
	var sway := p.sway(5.0)
	part(c, blob(h, Vector2(18, 17)), skin)
	part(c, around(h, [
		Vector2(-17, 0), Vector2(-6, 6), Vector2(3, 5), Vector2(8, 7), Vector2(13, 5), Vector2(18, 3), Vector2(16, 15), Vector2(9 - sway * 0.6, 27 + 5 * p.rise),
		Vector2(4 - sway, 35 + 7 * p.rise), Vector2(-2 - sway * 0.6, 25 + 5 * p.rise), Vector2(-12, 16),
	]), BEARD, 2.6)
	c.draw_line(h + Vector2(2, 14), h + Vector2(3 - sway * 0.6, 27), Color("c3cbe0"), 2.0, true)
	c.draw_line(h + Vector2(9, 13), h + Vector2(8 - sway * 0.4, 21), Color("c3cbe0"), 2.0, true)
	CharacterFace.eyes(c, p, h + Vector2(0, -1), 2.0, 12.0, 0.95, Color.WHITE, Color("2d4fa8"))
	CharacterFace.brows(c, p, h + Vector2(0, -8), 2.0, 12.0, BEARD, 4.0)
	CharacterFace.mouth(c, p, h + Vector2(8, 11))
	part(c, blob(h + Vector2(9, 5), Vector2(4.6, 3.4)), Color("f5b48f"), 2.0)
	var hat := p.color.darkened(0.18)
	part(c, around(h, [
		Vector2(-13, -13), Vector2(-10, -28), Vector2(-9 - sway * 0.6, -40), Vector2(-20 - sway * 1.4, -49), Vector2(-3 - sway, -51), Vector2(6 - sway * 0.4, -39), Vector2(14, -13),
	]), hat)
	c.draw_line(h + Vector2(-12, -19), h + Vector2(13, -19), GOLD, 4.0, true)
	part(c, blob(h + Vector2(0, -12), Vector2(27, 5.5)), hat.lightened(0.08))
	_star(c, h + Vector2(0, -29), 5.0)


func _star(c: CanvasItem, at: Vector2, size: float) -> void:
	var points := PackedVector2Array()
	for i: int in 10:
		points.append(at + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * (size if i % 2 == 0 else size * 0.45))
	c.draw_colored_polygon(points, GOLD)
