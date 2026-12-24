class_name ArrowsView
extends Node2D
## Draws every arrow that is not in someone's bow, plus the collect prompt for the local player.

const GLOW := Color("ffe98a")


class Entry:
	extends RefCounted
	var tip: Vector2
	var heading: float
	var flying: bool
	## Stuck in the ground rather than falling.
	var resting: bool
	## The local player can collect it now.
	var in_reach: bool


## What to draw; the owner refills it every frame.
var entries: Array[Entry] = []

var _clock := 0.0


func add(tip: Vector2, arrow: ArenaArrow, in_reach: bool) -> void:
	if arrow.phase == ArenaArrow.Phase.HELD or arrow.phase == ArenaArrow.Phase.LOST:
		return
	var entry := Entry.new()
	entry.tip = tip
	entry.heading = arrow.heading()
	entry.flying = arrow.phase == ArenaArrow.Phase.FLYING
	entry.resting = arrow.phase == ArenaArrow.Phase.RESTING
	entry.in_reach = in_reach
	entries.append(entry)


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	for entry: Entry in entries:
		var tip := entry.tip
		if entry.flying:
			_draw_trail(tip, entry.heading)
			if tip.y < 0.0:
				_draw_offscreen_marker(tip.x)
		else:
			_draw_glow(tip, entry.heading)
		# A resting arrow sinks its head into the ground.
		var sink := 7.0 if entry.resting else 0.0
		if entry.resting and absf(sin(entry.heading)) < 0.1:
			tip.y -= 5.0
			sink = 0.0
		CartoonDraw.arrow(self, tip + Vector2.from_angle(entry.heading) * sink, entry.heading)
		if entry.in_reach:
			CartoonDraw.key_prompt(self, tip + Vector2(0.0, -66.0 + 3.0 * sin(_clock * 5.0)), "E")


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
