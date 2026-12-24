class_name PuffLayer
extends Node2D
## Short-lived particles: dust, rings, sparks, debris and explosions. Purely visual.

const MAX_PARTICLES := 420

enum Kind { CLOUD, RING, CHUNK, SPARK, FLASH }


class Puff:
	extends RefCounted
	var kind: Kind
	var origin: Vector2
	var velocity: Vector2
	var size: float
	var color := Color(1.0, 0.97, 0.88)
	var life := 0.4
	var gravity := 0.0
	var spin := 0.0
	var age := 0.0


var _puffs: Array[Puff] = []


func dust(origin: Vector2, strength: float, color: Color = Color(1.0, 0.97, 0.88)) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			_add(Kind.CLOUD, origin, Vector2(side * (40.0 + 35.0 * i), -22.0 * i) * strength, 9.0 - 2.0 * i, color)


func ring(origin: Vector2) -> void:
	_add(Kind.RING, origin, Vector2.ZERO, 30.0, Color(0.7, 0.95, 1.0))
	for i: int in 5:
		_add(Kind.CLOUD, origin, Vector2.from_angle(PI * (i + 0.5) / 5.0) * 90.0, 6.0)


## Radial burst for a hit.
func burst(origin: Vector2, color: Color = Color("ffd257")) -> void:
	_add(Kind.FLASH, origin, Vector2.ZERO, 30.0, Color.WHITE, 0.14)
	for i: int in 9:
		var direction := Vector2.from_angle(TAU * (i + randf() * 0.6) / 9.0)
		_add(Kind.SPARK, origin + direction * 8.0, direction * randf_range(190.0, 340.0), 5.0, color, 0.3)


## Broken pieces that tumble down.
func debris(origin: Vector2, color: Color, count: int, spread: float = 18.0, speed: float = 170.0) -> void:
	for i: int in count:
		var from := origin + Vector2(randf_range(-spread, spread), randf_range(-spread, spread) * 0.5)
		var velocity := Vector2(randf_range(-1.0, 1.0) * speed, randf_range(-1.5, 0.1) * speed)
		var puff := _add(Kind.CHUNK, from, velocity, randf_range(4.0, 9.0), color.lightened(randf() * 0.2), randf_range(0.7, 1.1))
		if puff != null:
			puff.gravity = 900.0
			puff.spin = randf_range(-9.0, 9.0)


func explosion(origin: Vector2, radius: float) -> void:
	_add(Kind.FLASH, origin, Vector2.ZERO, radius, Color("fff3c0"), 0.22)
	_add(Kind.RING, origin, Vector2.ZERO, radius, Color("ffd257"), 0.45)
	for i: int in 16:
		var direction := Vector2.from_angle(TAU * i / 16.0 + randf() * 0.3)
		var hot := Color("ff8a3d") if i % 2 == 0 else Color("ffd257")
		_add(Kind.CLOUD, origin + direction * radius * 0.25, direction * radius * randf_range(1.2, 2.2), radius * 0.2, hot, 0.45)
	for i: int in 9:
		var drift := Vector2(randf_range(-60.0, 60.0), randf_range(-90.0, -20.0))
		var at := origin + Vector2.from_angle(randf() * TAU) * radius * 0.4
		_add(Kind.CLOUD, at, drift, radius * 0.24, Color(0.32, 0.28, 0.36), randf_range(0.7, 1.1))
	debris(origin, Color("5b5265"), 8, radius * 0.3, 260.0)


func _add(
	kind: Kind, origin: Vector2, velocity: Vector2, size: float, color: Color = Color(1.0, 0.97, 0.88), life: float = 0.4
) -> Puff:
	if _puffs.size() >= MAX_PARTICLES:
		return null
	var puff := Puff.new()
	puff.kind = kind
	puff.origin = origin
	puff.velocity = velocity
	puff.size = size
	puff.color = color
	puff.life = life
	_puffs.append(puff)
	return puff


func _process(delta: float) -> void:
	if _puffs.is_empty():
		return
	for puff: Puff in _puffs:
		puff.age += delta
	_puffs.assign(_puffs.filter(func(puff: Puff) -> bool: return puff.age < puff.life))
	queue_redraw()


func _draw() -> void:
	for puff: Puff in _puffs:
		var progress := puff.age / puff.life
		var eased := 1.0 - pow(1.0 - progress, 3.0)
		var fade := 1.0 - progress
		match puff.kind:
			Kind.RING:
				var points := CartoonDraw.ellipse(puff.origin, Vector2(puff.size, puff.size * 0.35) * (0.4 + eased))
				points.append(points[0])
				draw_polyline(points, Color(puff.color, fade), 5.0 * fade + 1.0, true)
			Kind.CLOUD:
				var center := puff.origin + puff.velocity * eased * puff.life
				draw_circle(center, puff.size * (0.6 + 0.6 * eased), Color(puff.color, fade * 0.85), true, -1.0, true)
			Kind.SPARK:
				var tip := puff.origin + puff.velocity * eased * puff.life
				draw_line(tip - puff.velocity * 0.05 * fade, tip, CartoonDraw.INK, puff.size * fade + 4.0, true)
				draw_line(tip - puff.velocity * 0.05 * fade, tip, puff.color, puff.size * fade + 1.0, true)
			Kind.FLASH:
				draw_circle(puff.origin, puff.size * (0.6 + 0.5 * eased), Color(puff.color, fade * 0.9), true, -1.0, true)
			Kind.CHUNK:
				var at := puff.origin + puff.velocity * puff.age + Vector2(0, puff.gravity * puff.age * puff.age / 2.0)
				var alpha := minf(fade * 3.0, 1.0)
				draw_set_transform(at, puff.spin * puff.age)
				var s := puff.size
				var shape := PackedVector2Array([Vector2(-s, -s * 0.6), Vector2(s * 0.4, -s), Vector2(s, s * 0.3), Vector2(-s * 0.3, s * 0.9)])
				draw_colored_polygon(shape, Color(puff.color, alpha))
				shape.append(shape[0])
				draw_polyline(shape, Color(CartoonDraw.INK, alpha), 2.0, true)
				draw_set_transform(Vector2.ZERO)
