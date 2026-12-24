class_name MovementSimulation
extends RefCounted
## Fixed-tick character movement, used offline and later for client prediction.
##
## Line-by-line port of server/src/simulation/movement.ts and server/src/physics/sweep.ts, which
## are authoritative. Change both together; tests/run_tests.gd replays the server's traces here.

const EVENT_JUMPED := 1
const EVENT_DOUBLE_JUMPED := 2
const EVENT_LANDED := 4
const EVENT_ELIMINATED := 8

var _map: ArenaMap
var _config: MovementConfig
var _rules: MovementRules

# Results of the latest _sweep_y call.
var _swept_y: float
var _swept_landed: bool
var _swept_bumped_head: bool


func _init(map: ArenaMap, config: MovementConfig, rules: MovementRules) -> void:
	_map = map
	_config = config
	_rules = rules


## Advances the body by exactly one tick and returns a mask of EVENT_* flags.
func step(body: PlayerBody, buttons: int, aim: float) -> int:
	if not body.alive:
		return 0

	var dt := 1.0 / _config.tick_rate
	var half_width := _config.width / 2.0
	var crouch_held := (buttons & PlayerButtons.CROUCH) != 0
	var jump_pressed := (
		(buttons & PlayerButtons.JUMP) != 0
		and (body.previous_buttons & PlayerButtons.JUMP) == 0
	)
	var was_grounded := body.grounded
	var events := 0

	body.aim = aim
	body.previous_buttons = buttons

	# Crouch: only starts on the ground, and persists while there is no headroom to stand.
	body.crouching = (
		(crouch_held and was_grounded)
		or (body.crouching and _overlaps_solid(body.x, body.y, half_width, _config.stand_height))
	)
	var height := _config.crouch_height if body.crouching else _config.stand_height

	# Horizontal velocity.
	var direction := 0.0
	if buttons & PlayerButtons.RIGHT:
		direction += 1.0
	if buttons & PlayerButtons.LEFT:
		direction -= 1.0
	var speed := _config.horizontal_speed * _rules.speed_scale
	if body.crouching:
		speed *= _config.crouch_speed_multiplier
	elif _rules.sprint and (buttons & PlayerButtons.SPRINT) != 0:
		speed *= _config.sprint_speed_multiplier
	var acceleration := _config.acceleration * (1.0 if was_grounded else _config.air_control)
	# Wind carries airborne characters fully, planted feet less, and crouching braces against it.
	var push := _rules.wind * ((0.0 if body.crouching else 0.4) if was_grounded else 1.0)
	body.vx = _move_toward(body.vx, direction * speed + push, acceleration * dt)

	# Jumping, double jumping and dropping through one-way platforms.
	if jump_pressed:
		body.jump_buffer_ticks = _config.jump_buffer_ticks
	var dropping := false
	if body.jump_buffer_ticks > 0:
		var max_jumps := 2 if _rules.double_jump else 1
		if was_grounded and crouch_held and _stands_only_on_one_way(body.x, body.y, half_width):
			dropping = true
			body.jumps_used = 1
			body.coyote_ticks = 0
			body.jump_buffer_ticks = 0
		elif was_grounded or body.coyote_ticks > 0:
			body.vy = -_config.jump_velocity
			body.jumps_used = 1
			body.coyote_ticks = 0
			body.jump_buffer_ticks = 0
			events |= EVENT_JUMPED
		elif body.jumps_used < max_jumps:
			body.vy = -_config.jump_velocity
			body.jumps_used += 1
			body.jump_buffer_ticks = 0
			events |= EVENT_DOUBLE_JUMPED
		else:
			body.jump_buffer_ticks -= 1

	# Trapezoidal integration keeps jump height equal to v^2 / 2g at any tick rate.
	var next_vy := minf(body.vy + _config.gravity * _rules.gravity_scale * dt, _config.max_fall_speed)
	var dy := ((body.vy + next_vy) / 2.0) * dt
	body.vy = next_vy

	var swept_x := _sweep_x(body.x, body.y, half_width, height, body.vx * dt)
	var x := minf(maxf(swept_x, half_width), _map.width - half_width)
	if x != body.x + body.vx * dt:
		body.vx = 0.0
	body.x = x

	_sweep_y(body.x, body.y, half_width, height, dy, dropping)
	body.y = _swept_y
	if _swept_landed or _swept_bumped_head:
		body.vy = 0.0
	body.grounded = _swept_landed

	if body.grounded:
		if not was_grounded:
			events |= EVENT_LANDED
		body.jumps_used = 0
		body.coyote_ticks = 0
	else:
		if was_grounded and body.jumps_used == 0:
			body.coyote_ticks = _config.coyote_ticks
		elif body.coyote_ticks > 0:
			body.coyote_ticks -= 1
		# Walking off a ledge forfeits the ground jump once the grace period ends.
		if body.coyote_ticks == 0 and body.jumps_used == 0:
			body.jumps_used = 1

	if body.y > _map.elimination_y:
		body.alive = false
		events |= EVENT_ELIMINATED
	return events


static func _move_toward(value: float, target: float, max_delta: float) -> float:
	if absf(target - value) <= max_delta:
		return target
	return value + signf(target - value) * max_delta


static func _spans_x(p: ArenaMap.Platform, left: float, right: float) -> bool:
	return right > p.x and left < p.x + p.w


static func _spans_y(p: ArenaMap.Platform, top: float, bottom: float) -> bool:
	return bottom > p.y and top < p.y + p.h


func _sweep_x(x: float, y: float, half_width: float, height: float, dx: float) -> float:
	var target := x + dx
	for p: ArenaMap.Platform in _map.platforms:
		if not p.solid or not _spans_y(p, y - height, y):
			continue
		if dx > 0.0 and x + half_width <= p.x and target + half_width > p.x:
			target = p.x - half_width
		elif dx < 0.0 and x - half_width >= p.x + p.w and target - half_width < p.x + p.w:
			target = p.x + p.w + half_width
	return target


func _sweep_y(
	x: float, y: float, half_width: float, height: float, dy: float, ignore_one_way: bool
) -> void:
	_swept_y = y + dy
	_swept_landed = false
	_swept_bumped_head = false
	for p: ArenaMap.Platform in _map.platforms:
		if not _spans_x(p, x - half_width, x + half_width):
			continue
		if dy >= 0.0:
			if not p.solid and ignore_one_way:
				continue
			if y <= p.y and _swept_y >= p.y:
				_swept_y = p.y
				_swept_landed = true
		elif p.solid:
			var underside := p.y + p.h
			if y - height >= underside and _swept_y - height < underside:
				_swept_y = underside + height
				_swept_bumped_head = true


func _overlaps_solid(x: float, y: float, half_width: float, height: float) -> bool:
	for p: ArenaMap.Platform in _map.platforms:
		if (
			p.solid
			and _spans_x(p, x - half_width, x + half_width)
			and _spans_y(p, y - height, y)
		):
			return true
	return false


func _stands_only_on_one_way(x: float, y: float, half_width: float) -> bool:
	var one_way := false
	for p: ArenaMap.Platform in _map.platforms:
		if p.y != y or not _spans_x(p, x - half_width, x + half_width):
			continue
		if p.solid:
			return false
		one_way = true
	return one_way
