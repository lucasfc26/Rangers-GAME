class_name TrainingDummy
extends Node2D
## TEMPORARY ART: a straw target that shakes when an arrow hits it. The origin is its feet.

const SHAKE_TIME := 0.7
const STRAW := Color("eac46a")
const CLOTH := Color("c9824a")

var _shake := 0.0


func hit() -> void:
	_shake = SHAKE_TIME
	queue_redraw()


func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(_shake - delta, 0.0)
		queue_redraw()


func _draw() -> void:
	var strength := _shake / SHAKE_TIME
	draw_set_transform(Vector2.ZERO, sin(_shake * 34.0) * 0.28 * strength * strength)
	CartoonDraw.limb(self, Vector2(0, -3), Vector2(0, -20), 6.0, Color("7a4a2b"))
	CartoonDraw.limb(self, Vector2(-22, -30), Vector2(22, -30), 6.0, Color("7a4a2b"))
	for side: float in [-1.0, 1.0]:
		CartoonDraw.shape(self, PackedVector2Array([
			Vector2(18 * side, -34), Vector2(28 * side, -37), Vector2(26 * side, -30), Vector2(28 * side, -24), Vector2(18 * side, -26)
		]), STRAW, 2.0)
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(-14, -42, 28, 30), 10.0), CLOTH)
	for ring: Vector2 in [Vector2(9.5, 0), Vector2(6.0, 1), Vector2(2.6, 0)]:
		var color := Color("e8504a") if ring.y == 0.0 else Color("fff6e4")
		draw_circle(Vector2(0, -27), ring.x, color, true, -1.0, true)
	CartoonDraw.shape(self, CartoonDraw.ellipse(Vector2(0, -52), Vector2(14, 13)), STRAW)
	draw_line(Vector2(-13, -43), Vector2(13, -43), Color("8a3b2e"), 4.0, true)
	for x: float in [-5.0, 5.0]:
		if strength > 0.0:
			draw_line(Vector2(x - 3, -56), Vector2(x + 3, -50), CartoonDraw.INK, 2.0, true)
			draw_line(Vector2(x - 3, -50), Vector2(x + 3, -56), CartoonDraw.INK, 2.0, true)
		else:
			draw_circle(Vector2(x, -53), 2.4, CartoonDraw.INK, true, -1.0, true)
	draw_line(Vector2(-4, -46), Vector2(4, -46), CartoonDraw.INK, 1.8, true)
