class_name PuffLayer
extends Node2D
## Short-lived dust and double-jump rings. Purely visual.

const LIFETIME := 0.4


class Puff:
	extends RefCounted
	var origin: Vector2
	var velocity: Vector2
	var size: float
	var ring: bool
	var age: float = 0.0


var _puffs: Array[Puff] = []


func dust(origin: Vector2, strength: float) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			_add(origin, Vector2(side * (40.0 + 35.0 * i), -22.0 * i) * strength, 9.0 - 2.0 * i, false)


func ring(origin: Vector2) -> void:
	_add(origin, Vector2.ZERO, 30.0, true)
	for i: int in 5:
		_add(origin, Vector2.from_angle(PI * (i + 0.5) / 5.0) * 90.0, 6.0, false)


## Radial burst for an arrow hitting a player.
func burst(origin: Vector2) -> void:
	_add(origin, Vector2.ZERO, 26.0, true)
	for i: int in 8:
		_add(origin, Vector2.from_angle(TAU * i / 8.0) * 130.0, 6.0, false)


func _add(origin: Vector2, velocity: Vector2, size: float, is_ring: bool) -> void:
	var puff := Puff.new()
	puff.origin = origin
	puff.velocity = velocity
	puff.size = size
	puff.ring = is_ring
	_puffs.append(puff)


func _process(delta: float) -> void:
	if _puffs.is_empty():
		return
	for puff: Puff in _puffs:
		puff.age += delta
	_puffs.assign(_puffs.filter(func(puff: Puff) -> bool: return puff.age < LIFETIME))
	queue_redraw()


func _draw() -> void:
	for puff: Puff in _puffs:
		var progress := puff.age / LIFETIME
		var eased := 1.0 - pow(1.0 - progress, 3.0)
		var fade := 1.0 - progress
		if puff.ring:
			var radius := Vector2(puff.size, puff.size * 0.35) * (0.4 + eased)
			var points := CartoonDraw.ellipse(puff.origin, radius)
			points.append(points[0])
			draw_polyline(points, Color(0.7, 0.95, 1.0, fade), 5.0 * fade + 1.0, true)
		else:
			var center := puff.origin + puff.velocity * eased * LIFETIME
			draw_circle(center, puff.size * (0.6 + 0.6 * eased), Color(1.0, 0.97, 0.88, fade * 0.85), true, -1.0, true)
