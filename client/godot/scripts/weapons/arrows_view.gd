class_name ArrowsView
extends Node2D
## Draws every arrow that is not in someone's bow, plus the collect prompt for the local player.

const GLOW := Color("ffe98a")

var _simulation: ArenaSimulation
var _local_player: Combatant
var _previous_tips: Array[Vector2] = []
var _clock := 0.0


func setup(simulation: ArenaSimulation, local_player: Combatant) -> void:
	_simulation = simulation
	_local_player = local_player
	remember_positions()


## Call right before each simulation step; drawing interpolates from these positions.
func remember_positions() -> void:
	_previous_tips.clear()
	for arrow: ArenaArrow in _simulation.arrows:
		_previous_tips.append(arrow.tip())
	for player: Combatant in _simulation.players:
		var held := _simulation.arrow_held_by(player.id)
		if held != null:
			_previous_tips[held.id] = _simulation.launch_point(player)


## Skips interpolation for an arrow that jumped to a new place.
func snap(arrow: ArenaArrow) -> void:
	_previous_tips[arrow.id] = arrow.tip()


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	if _simulation == null:
		return
	var in_reach := _simulation.arrow_in_reach(_local_player)
	for arrow: ArenaArrow in _simulation.arrows:
		if arrow.phase == ArenaArrow.Phase.HELD or arrow.phase == ArenaArrow.Phase.LOST:
			continue
		var tip := _previous_tips[arrow.id].lerp(arrow.tip(), Engine.get_physics_interpolation_fraction())
		var heading := arrow.heading()
		if arrow.phase == ArenaArrow.Phase.FLYING:
			_draw_trail(tip, heading)
			if tip.y < 0.0:
				_draw_offscreen_marker(tip.x)
		else:
			_draw_glow(tip, heading)
		# A resting arrow sinks its head into the ground.
		var sink := 7.0 if arrow.phase == ArenaArrow.Phase.RESTING else 0.0
		if sink > 0.0 and absf(sin(heading)) < 0.1:
			tip.y -= 5.0
			sink = 0.0
		CartoonDraw.arrow(self, tip + Vector2.from_angle(heading) * sink, heading)
		if arrow == in_reach:
			_draw_prompt(tip)


func _draw_trail(tip: Vector2, heading: float) -> void:
	var along := Vector2.from_angle(heading)
	for i: int in 4:
		var from := tip - along * (38.0 + 18.0 * i)
		draw_line(from, from - along * 14.0, Color(1.0, 1.0, 1.0, 0.55 - 0.13 * i), 4.0 - 0.8 * i, true)


func _draw_glow(tip: Vector2, heading: float) -> void:
	var middle := tip - Vector2.from_angle(heading) * 19.0
	var pulse := 0.5 + 0.5 * sin(_clock * 5.0)
	draw_circle(middle, 25.0 + 3.0 * pulse, Color(GLOW, 0.16 + 0.1 * pulse), true, -1.0, true)
	draw_arc(middle, 25.0 + 3.0 * pulse, 0.0, TAU, 32, Color(GLOW, 0.75), 2.5, true)


func _draw_offscreen_marker(x: float) -> void:
	CartoonDraw.shape(self, PackedVector2Array([
		Vector2(x, 6), Vector2(x + 11, 24), Vector2(x - 11, 24)
	]), Color("e8504a"), 3.0)


func _draw_prompt(tip: Vector2) -> void:
	var center := tip + Vector2(0.0, -66.0 + 3.0 * sin(_clock * 5.0))
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(center - Vector2(14, 14), Vector2(28, 28)), 7.0), Color("fff6e4"))
	var font := ThemeDB.fallback_font
	draw_string(font, center + Vector2(-14, 7), "E", HORIZONTAL_ALIGNMENT_CENTER, 28.0, 20, CartoonDraw.INK)
