class_name SkeletonOutfit
extends Outfit
## Grinning skull, ribs under a torn sash.

const BONE := Color("f3ecd8")
const HOLLOW := Color("2b2140")


func _init() -> void:
	skin = BONE
	sleeve = BONE
	hand = BONE
	leg = BONE
	boot = BONE.darkened(0.1)


func back(c: CanvasItem, p: CharacterPose) -> void:
	cape(c, p, p.color.darkened(0.45), 17.0)


func torso(c: CanvasItem, p: CharacterPose) -> void:
	var at := p.chest
	part(c, CartoonDraw.rounded_rect(Rect2(at + Vector2(-12, -9), Vector2(24, 21)), 9.0), HOLLOW)
	c.draw_line(at + Vector2(1, -8), at + Vector2(1, 11), BONE, 4.0, true)
	for i: int in 3:
		var y := -5.0 + 5.0 * i
		c.draw_arc(at + Vector2(1, y - 3), 9.5 - i, 0.25, PI - 0.25, 10, BONE, 3.0, true)
	part(c, around(at, [Vector2(-13, 7), Vector2(13, 7), Vector2(15, 17), Vector2(8, 13), Vector2(3, 19), Vector2(-3, 13), Vector2(-9, 18), Vector2(-15, 15)]), p.color, 2.6)


func head(c: CanvasItem, p: CharacterPose) -> void:
	var h := p.head
	var chatter := absf(sin(p.clock * 16.0)) * 3.0 if p.mood in [CharacterPose.Mood.HAPPY, CharacterPose.Mood.SCARED] else 0.0
	part(c, CartoonDraw.rounded_rect(Rect2(h + Vector2(-6, 8 + chatter), Vector2(21, 10)), 4.0), BONE.darkened(0.06), 2.6)
	part(c, blob(h + Vector2(-1, -3), Vector2(20.5, 18)), BONE)
	part(c, CartoonDraw.rounded_rect(Rect2(h + Vector2(-5, 5), Vector2(21, 8)), 3.0), BONE, 2.4)
	c.draw_rect(Rect2(h + Vector2(-6, 2), Vector2(20, 6)), BONE)
	for x: float in [-0.5, 4.5, 9.5]:
		c.draw_line(h + Vector2(x, 8), h + Vector2(x, 13), CartoonDraw.INK, 1.6, true)
	face_light(c, h + Vector2(-1, -3), 15.0)
	c.draw_polyline(around(h, [Vector2(-12, -17), Vector2(-8, -11), Vector2(-11, -7), Vector2(-7, -3)]), CartoonDraw.INK, 1.8, true)
	for x: float in [1.0, 12.0]:
		var socket := h + Vector2(x, -1)
		c.draw_colored_polygon(blob(socket, Vector2(5.6, 6.4)), HOLLOW)
		match p.mood:
			CharacterPose.Mood.DEAD:
				pass
			CharacterPose.Mood.HURT:
				c.draw_line(socket + Vector2(-3, 0), socket + Vector2(3, 0), Color("ff8a5c"), 2.4, true)
			_:
				if not p.is_blinking():
					var glow := socket + p.gaze * Vector2(2.2, 2.6)
					var size := 3.0 if p.mood == CharacterPose.Mood.SCARED else 2.4
					c.draw_circle(glow, size + 1.6, Color(p.color.lightened(0.3), 0.45), true, -1.0, true)
					c.draw_circle(glow, size, p.color.lightened(0.6), true, -1.0, true)
	c.draw_colored_polygon(around(h, [Vector2(6.5, 3), Vector2(9, 7), Vector2(4.5, 7)]), HOLLOW)
