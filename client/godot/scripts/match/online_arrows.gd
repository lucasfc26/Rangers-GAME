class_name OnlineArrows
extends RefCounted
## Arrows of an online match. Everyone else's are interpolated; the local player's own shot is
## flown at once with the shared rules and handed back to the server when it lands.

## The local player as the shared arrow rules see them. `body` is the predicted one.
var me: Combatant
## A special weapon takes the place of the arrow: the attack button aims it and release throws it.
var aiming_throw := false

var _config: ArrowConfig
## Runs the shared rules on arrows mirrored from the server; index = arrow id.
var _mirror: ArenaSimulation
var _tracks: Array[SnapshotTrack] = []
var _my_shot := -1
var _my_shot_seq := 0
## Input that threw the special weapon; until the server has seen it, the hands count as free.
var _throw_seq := 0
var _was_attacking := false
## While the interpolated past still shows an arrow that already landed here, show the present.
var _live_until: Array[float] = []


func _init(map: ArenaMap, rules: MovementRules, slot: int, body: PlayerBody) -> void:
	_config = GameData.arrow_config()
	_mirror = ArenaSimulation.new(map, GameData.movement_config(), _config, rules)
	me = _mirror.add_player(slot, body.feet())
	me.body = body


func is_armed() -> bool:
	return _mirror.arrow_held_by(me.id) != null


## Id of the local shot the server has not finished yet, or -1.
func shot_in_flight() -> int:
	return _my_shot


func arrow(id: int) -> ArenaArrow:
	return _mirror.arrows[id]


func has_weapon() -> bool:
	return me.hands_full


func charge() -> float:
	return float(me.charge_ticks) / _config.max_charge_ticks


func preview() -> ArenaSimulation.ShotPreview:
	return _mirror.preview_shot(me)


func launch_point() -> Vector2:
	return _mirror.launch_point(me)


## Call after predicting movement for the same input. Returns true when the player fires.
func step(buttons: int, seq: int) -> bool:
	_step_throw(buttons, seq)
	if _my_shot >= 0:
		_mirror.step_arrow(_mirror.arrows[_my_shot])
	var held := _mirror.arrow_held_by(me.id)
	if held == null or me.hands_full or not me.body.alive:
		me.charge_ticks = 0
	elif buttons & PlayerButtons.ATTACK:
		me.charge_ticks = mini(me.charge_ticks + 1, _config.max_charge_ticks)
	elif me.charge_ticks > 0:
		_mirror.fire(me, held)
		me.charge_ticks = 0
		_my_shot = held.id
		_my_shot_seq = seq
		return true
	return false


## Same rule as the server's WeaponSystem: only a new press aims.
func _step_throw(buttons: int, seq: int) -> void:
	var attacking := buttons & (PlayerButtons.ATTACK | PlayerButtons.THROW) != 0
	var was_aiming := aiming_throw
	aiming_throw = me.hands_full and me.body.alive and attacking and (was_aiming or not _was_attacking)
	_was_attacking = attacking
	if was_aiming and not attacking and me.hands_full and me.body.alive:
		_throw_seq = seq
		me.hands_full = false


func receive(state: ArenaState, my_state: ArenaState.PlayerState, pending: PackedInt32Array) -> void:
	me.hands_full = my_state.weapon > 0 and my_state.lastInputSeq >= _throw_seq
	var time: float = state.tick * SnapshotClock.TICK
	while _mirror.arrows.size() < state.arrows.size():
		_mirror.add_arrow(Vector2.ZERO)
		_tracks.append(SnapshotTrack.new())
		_live_until.append(-INF)
	for id: int in state.arrows.size():
		var remote: ArenaState.ArrowState = state.arrows[id]
		var snapshot := ArenaArrow.create(id, Vector2.ZERO)
		remote.write_to(snapshot)
		_tracks[id].add(time, snapshot.tip(), snapshot)
		if id == _my_shot:
			var acknowledged: bool = my_state.lastInputSeq >= _my_shot_seq
			if not acknowledged or snapshot.phase == ArenaArrow.Phase.FLYING:
				continue
			_my_shot = -1
			_live_until[id] = time
		remote.write_to(_mirror.arrows[id])

	# The server may have seen the arrow in hand earlier or later than this client did.
	if my_state.alive and is_armed() and not me.hands_full:
		me.charge_ticks = my_state.chargeTicks
		for buttons: int in pending:
			me.charge_ticks = mini(me.charge_ticks + 1, _config.max_charge_ticks) if buttons & PlayerButtons.ATTACK else 0


func show_in(view: ArrowsView, render_time: float) -> void:
	view.entries.clear()
	for id: int in _tracks.size():
		var present := _mirror.arrows[id]
		if id == _my_shot or render_time < _live_until[id] or present.holder == me.id:
			view.add(present.tip(), present)
			continue
		var past := _tracks[id].at(render_time)
		view.add(past.point, past.data)
