class_name HazardView
extends Node2D
## Environmental events: meteors with their strike markers, wind, low gravity, screen shake.

const METEOR_HEIGHT := 760.0

var _state: ArenaState
var _tick_time := 0.0
var _clock := 0.0
var _shake := 0.0
## 0 to 1, fades wind streaks and gravity motes in and out.
var _strength := 0.0
var _shown := ""
var _direction := 1.0


func receive(state: ArenaState) -> void:
	_state = state
	_tick_time = 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Offset for the whole world this frame.
func shake_offset() -> Vector2:
	return Vector2(sin(_clock * 71.0), cos(_clock * 59.0)) * _shake


func _process(delta: float) -> void:
	_clock += delta
	_tick_time += delta
	_shake = maxf(_shake - delta * 22.0, 0.0)
	var visible_kind := ""
	if _state != null and _state.phase == "playing" and _state.hazard in ["wind", "gravity"]:
		visible_kind = _state.hazard
		_shown = visible_kind
		_direction = float(_state.hazardDirection)
	var target := 0.0
	if not visible_kind.is_empty():
		target = 1.0 if _state.hazardActive else 0.35
	_strength = move_toward(_strength, target, delta * 1.5)
	queue_redraw()


func _draw() -> void:
	if _state == null:
		return
	for meteor: ArenaState.MeteorState in _state.meteors.values():
		_draw_meteor(meteor)
	if _strength > 0.0:
		if _shown == "wind":
			_draw_wind()
		else:
			_draw_low_gravity()


func _draw_meteor(meteor: ArenaState.MeteorState) -> void:
	var total := float(GameData.hazards_config()["meteors"]["fallTicks"])
	var left := clampf((meteor.ticksLeft - _tick_time * 60.0) / total, 0.0, 1.0)
	var target := Vector2(meteor.x, meteor.y)
	var radius := float(GameData.hazards_config()["meteors"]["blastRadius"])
	var pulse := 0.5 + 0.5 * sin(_clock * 18.0)
	draw_circle(target, radius, Color(1.0, 0.25, 0.1, 0.16 + 0.12 * pulse), true, -1.0, true)
	draw_arc(target, radius, 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.9), 3.5, true)
	draw_arc(target, radius * left, 0.0, TAU, 40, Color(1.0, 0.85, 0.4, 0.9), 3.0, true)
	var travel := Vector2(meteor.slant, -METEOR_HEIGHT)
	var at := target + travel * left
	var back := travel.normalized()
	for i: int in 6:
		var size := 23.0 - 3.2 * i
		var tint := Color("ffd257") if i < 2 else Color("ff7a35")
		draw_circle(at + back * (15.0 + 17.0 * i), size, Color(tint, 0.85 - 0.12 * i), true, -1.0, true)
	draw_set_transform(at, _clock * 7.0)
	var rock := PackedVector2Array()
	for i: int in 9:
		rock.append(Vector2.from_angle(TAU * i / 9.0) * (22.0 if i % 2 == 0 else 18.0))
	CartoonDraw.shape(self, rock, Color("6b4a52"), 3.5)
	draw_circle(Vector2(-6, -4), 4.5, Color("ff9a4a"), true, -1.0, true)
	draw_circle(Vector2(7, 6), 3.5, Color("ff9a4a"), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_wind() -> void:
	for i: int in 26:
		var speed := 700.0 + 260.0 * fposmod(i * 0.37, 1.0)
		var x := fposmod(i * 211.0 + _clock * speed, 1900.0) - 150.0
		var y := 90.0 + fposmod(i * 137.0, 720.0) + 10.0 * sin(_clock * 3.0 + i)
		if _direction < 0.0:
			x = 1600.0 - x
		var length := 90.0 + 60.0 * fposmod(i * 0.61, 1.0)
		var points := PackedVector2Array()
		for step: int in 7:
			points.append(Vector2(x - _direction * length * step / 6.0, y + 5.0 * sin(step * 0.9 + i)))
		draw_polyline(points, Color(1, 1, 1, 0.55 * _strength), 3.0, true)
		if i % 3 == 0:
			draw_circle(Vector2(x, y + 24), 4.0, Color(0.75, 0.9, 0.5, 0.8 * _strength), true, -1.0, true)


func _draw_low_gravity() -> void:
	draw_rect(Rect2(-40, -40, 1680, 980), Color(0.55, 0.4, 1.0, 0.13 * _strength))
	for i: int in 34:
		var x := fposmod(i * 173.0, 1600.0) + 14.0 * sin(_clock * 1.4 + i)
		var y := 900.0 - fposmod(i * 97.0 + _clock * (55.0 + 9.0 * (i % 5)), 940.0)
		var size := 4.0 + 5.0 * fposmod(i * 0.43, 1.0)
		draw_circle(Vector2(x, y), size, Color(0.8, 0.7, 1.0, 0.45 * _strength), true, -1.0, true)
		draw_arc(Vector2(x, y), size, 0.0, TAU, 16, Color(1, 1, 1, 0.7 * _strength), 1.5, true)
