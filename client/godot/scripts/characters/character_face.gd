class_name CharacterFace
extends RefCounted
## Eyes, brows and mouths shared by the characters.

const INK := CartoonDraw.INK


## Two eyes at `at + (left, 0)` and `at + (right, 0)`.
static func eyes(
	c: CanvasItem, p: CharacterPose, at: Vector2, left: float, right: float, size: float = 1.0,
	white: Color = Color.WHITE, pupil: Color = INK
) -> void:
	for x: float in [left, right]:
		var eye := at + Vector2(x, 0.0)
		match p.mood:
			CharacterPose.Mood.DEAD:
				c.draw_line(eye + Vector2(-3.4, -3.4), eye + Vector2(3.4, 3.4), INK, 2.6, true)
				c.draw_line(eye + Vector2(-3.4, 3.4), eye + Vector2(3.4, -3.4), INK, 2.6, true)
			CharacterPose.Mood.HURT:
				var tip := 3.6 if x == left else -3.6
				c.draw_polyline(PackedVector2Array([eye + Vector2(-tip, -3.6), eye + Vector2(tip, 0), eye + Vector2(-tip, 3.6)]), INK, 2.4, true)
			CharacterPose.Mood.HAPPY:
				c.draw_arc(eye + Vector2(0, 2), 3.8, PI * 1.1, PI * 1.9, 8, INK, 2.6, true)
			_:
				var open := 0.12 if p.is_blinking() else 1.0
				var wide := 1.25 if p.mood == CharacterPose.Mood.SCARED else 1.0
				CartoonDraw.shape(c, CartoonDraw.ellipse(eye, Vector2(4.1, 5.4 * open) * wide * size, 16), white, 1.6)
				if open == 1.0:
					var look := eye + p.gaze * Vector2(2.0, 2.4) * size
					c.draw_circle(look, 2.3 * size, pupil, true, -1.0, true)
					c.draw_circle(look + Vector2(-0.8, -0.9) * size, 0.8 * size, Color(1, 1, 1, 0.9), true, -1.0, true)


static func brows(c: CanvasItem, p: CharacterPose, at: Vector2, left: float, right: float, color: Color, width: float = 3.0) -> void:
	var tilt := 0.0
	match p.mood:
		CharacterPose.Mood.FOCUSED:
			tilt = 2.4
		CharacterPose.Mood.SCARED, CharacterPose.Mood.HURT:
			tilt = -2.2
		CharacterPose.Mood.DEAD:
			return
	var rise := -2.0 if p.mood == CharacterPose.Mood.HAPPY else 0.0
	c.draw_line(at + Vector2(left - 4, rise - tilt * 0.6), at + Vector2(left + 4, rise + tilt), color, width, true)
	c.draw_line(at + Vector2(right - 4, rise + tilt), at + Vector2(right + 4, rise - tilt * 0.6), color, width, true)


static func mouth(c: CanvasItem, p: CharacterPose, at: Vector2) -> void:
	match p.mood:
		CharacterPose.Mood.SCARED, CharacterPose.Mood.HURT:
			CartoonDraw.shape(c, CartoonDraw.ellipse(at + Vector2(0, 1), Vector2(3.4, 4.2), 14), Color("7d2438"), 1.8)
		CharacterPose.Mood.HAPPY:
			var smile := PackedVector2Array([at + Vector2(-6, -2), at + Vector2(6, -2), at + Vector2(4, 3), at + Vector2(0, 5), at + Vector2(-4, 3)])
			CartoonDraw.shape(c, smile, Color("7d2438"), 1.8)
			c.draw_line(at + Vector2(-4.5, -1), at + Vector2(4.5, -1), Color.WHITE, 2.0, true)
		CharacterPose.Mood.DEAD:
			c.draw_line(at + Vector2(-4, 1), at + Vector2(4, 1), INK, 2.0, true)
			CartoonDraw.shape(c, CartoonDraw.ellipse(at + Vector2(3, 4), Vector2(2.4, 3.4), 10), Color("ef7f8f"), 1.4)
		CharacterPose.Mood.FOCUSED:
			c.draw_line(at + Vector2(-3.5, 0.5), at + Vector2(3.5, -0.5), INK, 2.2, true)
		_:
			c.draw_arc(at + Vector2(0, -2), 4.0, 0.3, PI - 0.3, 8, INK, 2.0, true)
