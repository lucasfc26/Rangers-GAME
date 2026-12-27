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
	var crouch_pressed := crouch_held and (body.previous_buttons & PlayerButtons.CROUCH) == 0
	var was_grounded := body.grounded
	var events := 0

	body.aim = aim
	body.previous_buttons = buttons

	if jump_pressed:
		body.jump_buffer_ticks = _config.jump_buffer_ticks

	# Pressing down drops to the platform below. With nothing below it only crouches, so nobody falls
	# out of the arena by accident. Whoever already holds it, after landing, adds a jump.
	var dropping := (
		was_grounded
		and (crouch_pressed or (crouch_held and body.jump_buffer_ticks > 0))
		and _has_platform_below(body.x, body.y, half_width)
	)
	body.crouching = crouch_held and was_grounded and not dropping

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

	# Jumping, double jumping and dropping.
	if dropping:
		body.jumps_used = 1
		body.coyote_ticks = 0
		body.jump_buffer_ticks = 0
	elif body.jump_buffer_ticks > 0:
		var max_jumps := 2 if _rules.double_jump else 1
		if was_grounded or body.coyote_ticks > 0:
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

	var swept_x := _sweep_x(body.x, body.y, half_width, body.vx * dt)
	var x := minf(maxf(swept_x, half_width), _map.width - half_width)
	if x != body.x + body.vx * dt:
		body.vx = 0.0
	body.x = x

	_sweep_y(body.x, body.y, half_width, dy, dropping)
	body.y = _swept_y
	if _swept_landed:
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


## Only what stands in the way of the feet is a wall: nothing ever stops a head.
func _sweep_x(x: float, y: float, half_width: float, dx: float) -> float:
	var target := x + dx
	for p: ArenaMap.Platform in _map.platforms:
		if not p.solid or y <= p.y or y > p.y + p.h:
			continue
		if dx > 0.0 and x + half_width <= p.x and target + half_width > p.x:
			target = p.x - half_width
		elif dx < 0.0 and x - half_width >= p.x + p.w and target - half_width < p.x + p.w:
			target = p.x + p.w + half_width
	return target


## Every platform is passed from below and holds from above, unless `dropping`.
func _sweep_y(x: float, y: float, half_width: float, dy: float, dropping: bool) -> void:
	_swept_y = y + dy
	_swept_landed = false
	if dy < 0.0 or dropping:
		return
	for p: ArenaMap.Platform in _map.platforms:
		if y <= p.y and _swept_y >= p.y and _spans_x(p, x - half_width, x + half_width):
			_swept_y = p.y
			_swept_landed = true


## True when something further down would catch a character who drops from here.
func _has_platform_below(x: float, y: float, half_width: float) -> bool:
	for p: ArenaMap.Platform in _map.platforms:
		if p.y > y and _spans_x(p, x - half_width, x + half_width):
			return true
	return false
