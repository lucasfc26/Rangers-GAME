class_name ArenaSimulation
extends RefCounted
## Movement plus arrow combat for everyone in one arena, advanced in fixed ticks.
##
## Port of server/src/simulation/arena-simulation.ts, which is authoritative. Change both
## together; tests/run_tests.gd replays the server's combat traces here.

const WALL_CLEARANCE := 4.0
## Acceleration of arrows per unit of wind speed.
const WIND_ON_ARROWS := 2.0
const RETURN_SPACING := 40.0
const MAX_PREVIEW_TICKS := 300

var players: Array[Combatant] = []
var arrows: Array[ArenaArrow] = []

var _map: ArenaMap
var _movement: MovementConfig
var _arrow: ArrowConfig
var _mover: MovementSimulation
var _rules: MovementRules
var _events: Array[ArenaEvent] = []


## The predicted path of a shot. Client only.
class ShotPreview:
	extends RefCounted
	var points := PackedVector2Array()
	## False when the arrow would leave the arena.
	var hits_platform: bool = false


func _init(map: ArenaMap, movement: MovementConfig, arrow: ArrowConfig, rules: MovementRules) -> void:
	_map = map
	_movement = movement
	_arrow = arrow
	_rules = rules
	_mover = MovementSimulation.new(map, movement, rules)


func add_player(id: int, spawn: Vector2) -> Combatant:
	var player := Combatant.create(id, spawn)
	players.append(player)
	return player


## Creates an arrow lying in the arena.
func add_arrow(at: Vector2) -> ArenaArrow:
	var arrow := ArenaArrow.create(arrows.size(), at)
	arrows.append(arrow)
	return arrow


## Creates the single arrow a player starts the match with.
func give_starting_arrow(player: Combatant) -> ArenaArrow:
	assert(arrow_held_by(player.id) == null, "Player already has an arrow")
	var arrow := add_arrow(player.body.feet())
	_hold(arrow, player)
	return arrow


func arrow_held_by(player_id: int) -> ArenaArrow:
	for arrow: ArenaArrow in arrows:
		if arrow.holder == player_id:
			return arrow
	return null


## The arrow this player would collect by pressing the button now, or null.
func arrow_in_reach(player: Combatant) -> ArenaArrow:
	if not player.body.alive or arrow_held_by(player.id) != null:
		return null
	var best: ArenaArrow = null
	var best_distance := _arrow.pickup_reach * _arrow.pickup_reach
	for arrow: ArenaArrow in arrows:
		if arrow.is_collectible() and _distance_squared(player, arrow) <= best_distance:
			best = arrow
			best_distance = _distance_squared(player, arrow)
	return best


func launch_point(player: Combatant) -> Vector2:
	return Vector2(player.body.x, _launch_y(player))


## Where a shot released now would go, computed with the same flight and collision steps as a real
## arrow. Players are not considered: the preview shows terrain only.
func preview_shot(player: Combatant) -> ShotPreview:
	var preview := ShotPreview.new()
	var dt := 1.0 / _movement.tick_rate
	var speed := _arrow.launch_speed(player.charge_ticks)
	var x := player.body.x
	var y := _launch_y(player)
	var vx := cos(player.body.aim) * speed
	var vy := sin(player.body.aim) * speed
	preview.points.append(Vector2(x, y))
	for tick: int in MAX_PREVIEW_TICKS:
		var next_vy := vy + _arrow.gravity * _rules.gravity_scale * dt
		var next_vx := vx + _rules.wind * WIND_ON_ARROWS * dt
		var x1 := x + ((vx + next_vx) / 2.0) * dt
		var y1 := y + ((vy + next_vy) / 2.0) * dt
		var contact := SegmentPhysics.first_platform_contact(_map.platforms, x, y, x1, y1)
		if contact != null:
			preview.points.append(Vector2(contact.x, contact.y))
			preview.hits_platform = true
			break
		x = x1
		y = y1
		vx = next_vx
		vy = next_vy
		preview.points.append(Vector2(x, y))
		if _is_outside(x, y):
			break
	return preview


## Advances one tick and returns what happened, in order.
func step() -> Array[ArenaEvent]:
	_events = []
	for player: Combatant in players:
		_step_player(player)
	_resolve_pickups()
	for arrow: ArenaArrow in arrows:
		step_arrow(arrow)
	return _events


func _emit(type: ArenaEvent.Type, player_id: int, arrow_id: int) -> void:
	_events.append(ArenaEvent.create(type, player_id, arrow_id))


func _step_player(player: Combatant) -> void:
	var body := player.body
	player.movement_events = 0
	if not body.alive:
		return

	var pressed := player.input_buttons & ~body.previous_buttons
	player.movement_events = _mover.step(body, player.input_buttons, player.input_aim)
	var arrow := arrow_held_by(player.id)
	if not body.alive:
		player.charge_ticks = 0
		player.pickup_buffer_ticks = 0
		if arrow != null:
			arrow.x = body.x
			arrow.y = body.y
			_drop(arrow)
		return

	if pressed & PlayerButtons.INTERACT:
		player.pickup_buffer_ticks = _arrow.pickup_buffer_ticks
	elif player.pickup_buffer_ticks > 0:
		player.pickup_buffer_ticks -= 1

	if arrow == null:
		player.charge_ticks = 0
	elif player.input_buttons & PlayerButtons.ATTACK:
		player.charge_ticks = mini(player.charge_ticks + 1, _arrow.max_charge_ticks)
	elif player.charge_ticks > 0:
		fire(player, arrow)
		player.charge_ticks = 0


func _height(player: Combatant) -> float:
	return _movement.crouch_height if player.body.crouching else _movement.stand_height


func _launch_y(player: Combatant) -> float:
	return player.body.y - _height(player) * _arrow.launch_height_factor


func _is_outside(x: float, y: float) -> bool:
	return x < 0.0 or x > _map.width or y > _map.elimination_y


func _hold(arrow: ArenaArrow, player: Combatant) -> void:
	arrow.phase = ArenaArrow.Phase.HELD
	arrow.holder = player.id
	arrow.shooter = -1
	arrow.vx = 0.0
	arrow.vy = 0.0
	arrow.phase_ticks = 0


func fire(player: Combatant, arrow: ArenaArrow) -> void:
	var speed := _arrow.launch_speed(player.charge_ticks)
	arrow.phase = ArenaArrow.Phase.FLYING
	arrow.holder = -1
	arrow.shooter = player.id
	arrow.x = player.body.x
	arrow.y = _launch_y(player)
	arrow.vx = cos(player.body.aim) * speed
	arrow.vy = sin(player.body.aim) * speed
	arrow.phase_ticks = 0
	arrow.can_hit_shooter = false
	_emit(ArenaEvent.Type.FIRED, player.id, arrow.id)


## Lets go of an arrow at its current position; it falls straight down.
func _drop(arrow: ArenaArrow) -> void:
	arrow.phase = ArenaArrow.Phase.DROPPED
	arrow.holder = -1
	arrow.angle = PI if arrow.vx < 0.0 else 0.0
	arrow.vx = 0.0
	arrow.vy = 0.0
	arrow.phase_ticks = 0


## The closest player-arrow pair wins, so join order never decides a contested arrow.
func _resolve_pickups() -> void:
	var reach_squared := _arrow.pickup_reach * _arrow.pickup_reach
	while true:
		var best_player: Combatant = null
		var best_arrow: ArenaArrow = null
		var best_distance := INF
		for player: Combatant in players:
			if (
				not player.body.alive
				or player.pickup_buffer_ticks == 0
				or arrow_held_by(player.id) != null
			):
				continue
			for arrow: ArenaArrow in arrows:
				if not arrow.is_collectible():
					continue
				var distance := _distance_squared(player, arrow)
				if distance <= reach_squared and distance < best_distance:
					best_player = player
					best_arrow = arrow
					best_distance = distance
		if best_player == null:
			return
		_hold(best_arrow, best_player)
		best_player.pickup_buffer_ticks = 0
		_emit(ArenaEvent.Type.COLLECTED, best_player.id, best_arrow.id)


## Squared gap between an arrow and the nearest point of a player's hitbox.
func _distance_squared(player: Combatant, arrow: ArenaArrow) -> float:
	var body := player.body
	var dx := maxf(absf(arrow.x - body.x) - _movement.width / 2.0, 0.0)
	var dy := maxf(maxf(body.y - _height(player) - arrow.y, arrow.y - body.y), 0.0)
	return dx * dx + dy * dy


func step_arrow(arrow: ArenaArrow) -> void:
	arrow.phase_ticks += 1
	if arrow.phase == ArenaArrow.Phase.FLYING or arrow.phase == ArenaArrow.Phase.DROPPED:
		_move_arrow(arrow)
	elif arrow.phase == ArenaArrow.Phase.LOST and arrow.phase_ticks >= _arrow.return_ticks:
		_return_arrow(arrow)


func _move_arrow(arrow: ArenaArrow) -> void:
	var dt := 1.0 / _movement.tick_rate
	var x0 := arrow.x
	var y0 := arrow.y
	var next_vy := arrow.vy + _arrow.gravity * _rules.gravity_scale * dt
	var next_vx := arrow.vx + _rules.wind * WIND_ON_ARROWS * dt
	var x1 := x0 + ((arrow.vx + next_vx) / 2.0) * dt
	var y1 := y0 + ((arrow.vy + next_vy) / 2.0) * dt
	var contact := SegmentPhysics.first_platform_contact(_map.platforms, x0, y0, x1, y1)
	var was_flying := arrow.phase == ArenaArrow.Phase.FLYING

	if was_flying:
		var victim: Combatant = null
		var victim_t := contact.t if contact != null else 1.0
		for player: Combatant in players:
			if not player.body.alive or (player.id == arrow.shooter and not arrow.can_hit_shooter):
				continue
			var t := _player_entry(player, x0, y0, x1, y1)
			if t >= 0.0 and (t < victim_t if victim != null else t <= victim_t):
				victim = player
				victim_t = t
		if victim != null:
			arrow.x = x0 + (x1 - x0) * victim_t
			arrow.y = y0 + (y1 - y0) * victim_t
			_drop(arrow)
			_emit(ArenaEvent.Type.STRUCK_PLAYER, victim.id, arrow.id)
			return

	if contact != null:
		arrow.x = contact.x + contact.away_x * WALL_CLEARANCE
		arrow.y = contact.y
		if contact.landed:
			if was_flying:
				arrow.angle = atan2(next_vy, next_vx)
			arrow.phase = ArenaArrow.Phase.RESTING
			arrow.vx = 0.0
			arrow.vy = 0.0
			arrow.phase_ticks = 0
		else:
			# Walls and undersides can be out of everyone's reach, so the arrow falls off them.
			_drop(arrow)
		if was_flying:
			_emit(ArenaEvent.Type.STRUCK_PLATFORM, -1, arrow.id)
			_events[-1].material = contact.material
		return

	arrow.x = x1
	arrow.y = y1
	arrow.vx = next_vx
	arrow.vy = next_vy
	if _is_outside(x1, y1):
		arrow.phase = ArenaArrow.Phase.LOST
		arrow.phase_ticks = 0
		_emit(ArenaEvent.Type.LOST, -1, arrow.id)
		return
	if was_flying and not arrow.can_hit_shooter:
		# The arrow starts inside its shooter; it may hit them only once it has really left.
		var clear := true
		for player: Combatant in players:
			if player.id == arrow.shooter and _player_entry(player, x0, y0, x1, y1) >= 0.0:
				clear = false
		arrow.can_hit_shooter = arrow.phase_ticks >= _arrow.shooter_grace_ticks and clear


## Fraction of the segment at which it reaches a player's hitbox, or -1.
func _player_entry(player: Combatant, x0: float, y0: float, x1: float, y1: float) -> float:
	var body := player.body
	var pad := _arrow.hit_padding
	var half_width := _movement.width / 2.0 + pad
	var top := body.y - _height(player) - pad
	var entry := SegmentPhysics.box_entry(
		x0, y0, x1, y1, body.x - half_width, top, body.x + half_width, body.y + pad
	)
	return maxf(entry.t, 0.0) if entry != null else -1.0


## Brings a lost arrow back to the free spawn point farthest from every living player.
func _return_arrow(arrow: ArenaArrow) -> void:
	var best := _map.spawns[0]
	var best_score := -INF
	for spawn: Vector2 in _map.spawns:
		var score := INF
		for player: Combatant in players:
			if player.body.alive:
				var dx := player.body.x - spawn.x
				var dy := player.body.y - spawn.y
				score = minf(score, dx * dx + dy * dy)
		for other: ArenaArrow in arrows:
			if (
				other.is_collectible()
				and absf(other.x - spawn.x) < RETURN_SPACING
				and absf(other.y - spawn.y) < RETURN_SPACING
			):
				score = -1.0
		if score > best_score:
			best = spawn
			best_score = score
	arrow.phase = ArenaArrow.Phase.RESTING
	arrow.shooter = -1
	arrow.x = best.x
	arrow.y = best.y
	arrow.vx = 0.0
	arrow.vy = 0.0
	arrow.angle = PI / 2.0
	arrow.phase_ticks = 0
	_emit(ArenaEvent.Type.RETURNED, -1, arrow.id)
