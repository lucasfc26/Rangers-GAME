class_name PlayerView
extends Node2D
## One character in an online match: drawing, name tag and movement effects.

var track := PositionTrack.new()
var body := PlayerBody.new()

var _knight: KnightPlaceholder
var _name: Label
var _puffs: PuffLayer
var _last_jumps := 0
var _last_grounded := true


func setup(player: ArenaState.PlayerState, puffs: PuffLayer, is_me: bool) -> void:
	_puffs = puffs
	_knight = KnightPlaceholder.new()
	_knight.setup(GameData.movement_config())
	_knight.tunic = GameData.player_color(player.slot)
	add_child(_knight)
	_name = UiKit.banner(player.name, 15, GameData.player_color(player.slot).lightened(0.55))
	_name.theme = UiKit.theme()
	_name.size = Vector2(200, 22)
	_name.position = Vector2(-100, -112)
	add_child(_name)
	if is_me:
		z_index = 1
	player.write_to(body)


## Places the character and derives effects from how its state changed since the last call.
func show_at(feet: Vector2, armed: bool, charge: float, delta: float) -> void:
	position = feet
	visible = body.alive
	if not body.alive:
		return
	if body.jumps_used > _last_jumps and not body.grounded and body.vy < 0.0:
		var second := body.jumps_used == 2
		_knight.react(MovementSimulation.EVENT_DOUBLE_JUMPED if second else MovementSimulation.EVENT_JUMPED)
		if second:
			_puffs.ring(feet)
		else:
			_puffs.dust(feet, 0.6)
	elif body.grounded and not _last_grounded:
		_knight.react(MovementSimulation.EVENT_LANDED)
		_puffs.dust(feet, 0.7)
	_last_jumps = body.jumps_used
	_last_grounded = body.grounded
	_knight.pose(body, armed, charge, delta)


func set_connected(connected: bool) -> void:
	modulate.a = 1.0 if connected else 0.45
