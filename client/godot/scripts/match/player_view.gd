class_name PlayerView
extends Node2D
## One character in an online match: drawing, name tag and movement effects.

const BLINK_HZ := 9.0


## Everything shown about a character at one moment.
class Look:
	extends RefCounted
	var body := PlayerBody.new()
	var armed := false
	var charge := 0.0
	var invulnerable := false
	var taunting := false
	## Index of the carried weapon kind, or -1.
	var weapon := -1
	var aiming_throw := false


var track := SnapshotTrack.new()

var _knight: KnightPlaceholder
var _name: Label
var _puffs: PuffLayer
var _last_jumps := 0
var _last_grounded := true
var _was_alive := true
var _connected := true
var _clock := 0.0
var _look: Look


func setup(player: ArenaState.PlayerState, color: Color, puffs: PuffLayer, is_me: bool) -> void:
	_puffs = puffs
	_knight = KnightPlaceholder.new()
	_knight.setup(GameData.movement_config())
	_knight.tunic = color
	add_child(_knight)
	_name = UiKit.banner(player.name, 15, color.lightened(0.55))
	_name.theme = UiKit.theme()
	_name.size = Vector2(200, 22)
	_name.position = Vector2(-100, -112)
	add_child(_name)
	z_index = 1 if is_me else 0


func receive(player: ArenaState.PlayerState, tick: int, armed: bool, max_charge: float) -> void:
	var look := Look.new()
	player.write_to(look.body)
	look.armed = armed
	look.charge = player.chargeTicks / max_charge
	look.invulnerable = player.invulnerable
	look.taunting = player.taunting
	look.weapon = int(player.weapon) - 1
	look.aiming_throw = player.aimingThrow
	track.add(tick * SnapshotClock.TICK, Vector2(player.x, player.y), look)
	_connected = player.connected


## Places the character and derives effects from how its state changed since the last call.
func show_at(feet: Vector2, look: Look, delta: float) -> void:
	var body := look.body
	_clock += delta
	position = feet
	if _was_alive and not body.alive:
		_puffs.burst(feet + Vector2(0, -30))
	_was_alive = body.alive
	visible = body.alive
	if not body.alive:
		return
	modulate.a = 1.0
	if not _connected:
		modulate.a = 0.45
	elif look.invulnerable and fmod(_clock * BLINK_HZ, 1.0) < 0.5:
		modulate.a = 0.5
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
	_look = look
	queue_redraw()
	_knight.pose(body, look.armed, look.charge, delta)


func shoot() -> void:
	_knight.release_bow()


func hurt() -> void:
	_knight.hurt()


## The carried weapon rides on the back, or is raised in the aim direction before a throw.
func _draw() -> void:
	if _look == null or _look.weapon < 0:
		return
	var id: String = GameData.weapon_kind(_look.weapon)["id"]
	if _look.aiming_throw:
		WeaponArt.weapon(self, id, Vector2(0, -34) - Vector2.from_angle(_look.body.aim) * 26.0, _look.body.aim, 0.9)
	else:
		var side := -1.0 if cos(_look.body.aim) >= 0.0 else 1.0
		WeaponArt.weapon(self, id, Vector2(side * 14.0, -38.0), -PI / 2.0 + side * 0.5, 0.8)
