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
## Set for the winners once the match is over.
var celebrating := false

var _character: CharacterView
var _name: Label
var _puffs: PuffLayer
var _last_jumps := 0
var _last_grounded := true
var _was_alive := true
var _drawing := false
var _connected := true
var _clock := 0.0


func setup(player: ArenaState.PlayerState, color: Color, puffs: PuffLayer, is_me: bool) -> void:
	_puffs = puffs
	_character = CharacterView.new()
	_character.setup(player.character, color)
	if not is_me:
		_character.redraw_interval = 1.0 / 45.0
	add_child(_character)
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
		_character.die()
	elif body.alive and not _was_alive:
		_character.reset()
	_was_alive = body.alive
	visible = body.alive or _character.is_dying()
	if not visible:
		return
	_name.visible = body.alive
	modulate.a = 1.0
	if not _connected:
		modulate.a = 0.45
	elif look.invulnerable and fmod(_clock * BLINK_HZ, 1.0) < 0.5:
		modulate.a = 0.5
	if body.jumps_used > _last_jumps and not body.grounded and body.vy < 0.0:
		var second := body.jumps_used == 2
		_character.react(MovementSimulation.EVENT_DOUBLE_JUMPED if second else MovementSimulation.EVENT_JUMPED)
		Sound.play("double_jump" if second else "jump", feet, -8.0)
		if second:
			_puffs.ring(feet)
		else:
			_puffs.dust(feet, 0.6)
	elif body.grounded and not _last_grounded:
		_character.react(MovementSimulation.EVENT_LANDED)
		_puffs.dust(feet, 0.7)
		Sound.play("land", feet, -9.0)
	_last_jumps = body.jumps_used
	_last_grounded = body.grounded
	_character.weapon = GameData.weapon_kind(look.weapon)["id"] if look.weapon >= 0 else ""
	_character.aiming_throw = look.aiming_throw
	if celebrating:
		_character.gesture = CharacterView.Gesture.VICTORY
	else:
		_character.gesture = CharacterView.Gesture.TAUNT if look.taunting else CharacterView.Gesture.NONE
	if look.charge > 0.0 and not _drawing:
		Sound.play("bow_draw", feet, -4.0)
	_drawing = look.charge > 0.0
	_character.pose(body, look.armed, look.charge, delta)


func shoot() -> void:
	_character.release_bow()


func hurt() -> void:
	_character.hurt()


func throw_item() -> void:
	_character.throw_item()


func pick_up() -> void:
	_character.pick_up()
