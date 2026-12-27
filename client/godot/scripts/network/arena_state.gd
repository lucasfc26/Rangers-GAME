class_name ArenaState
extends Colyseus.Schema
## Synchronized room state. Field order mirrors server/src/rooms/arena-state.ts.


class PlayerState:
	extends Colyseus.Schema

	static func definition() -> Array:
		return [
			Field.new("slot", UINT8),
			Field.new("name", STRING),
			Field.new("character", STRING),
			Field.new("title", STRING),
			Field.new("team", UINT8),
			Field.new("ready", BOOLEAN),
			Field.new("connected", BOOLEAN),
			Field.new("loading", UINT8),
			Field.new("inMatch", BOOLEAN),
			Field.new("alive", BOOLEAN),
			Field.new("lives", UINT8),
			Field.new("invulnerable", BOOLEAN),
			Field.new("eliminations", UINT8),
			Field.new("chargeTicks", UINT8),
			Field.new("taunting", BOOLEAN),
			Field.new("weapon", UINT8),
			Field.new("aimingThrow", BOOLEAN),
			Field.new("x", FLOAT64),
			Field.new("y", FLOAT64),
			Field.new("vx", FLOAT64),
			Field.new("vy", FLOAT64),
			Field.new("aim", FLOAT32),
			Field.new("grounded", BOOLEAN),
			Field.new("crouching", BOOLEAN),
			Field.new("jumpsUsed", UINT8),
			Field.new("coyoteTicks", UINT8),
			Field.new("jumpBufferTicks", UINT8),
			Field.new("buttons", UINT16),
			Field.new("lastInputSeq", UINT32),
		]

	## Copies the simulated state into a body the movement rules can run on.
	func write_to(body: PlayerBody) -> void:
		body.x = self.x
		body.y = self.y
		body.vx = self.vx
		body.vy = self.vy
		body.aim = self.aim
		body.grounded = self.grounded
		body.crouching = self.crouching
		body.jumps_used = self.jumpsUsed
		body.coyote_ticks = self.coyoteTicks
		body.jump_buffer_ticks = self.jumpBufferTicks
		body.previous_buttons = self.buttons
		body.alive = self.alive


class ArrowState:
	extends Colyseus.Schema

	static func definition() -> Array:
		return [
			Field.new("phase", UINT8),
			Field.new("holder", INT8),
			Field.new("shooter", INT8),
			Field.new("x", FLOAT32),
			Field.new("y", FLOAT32),
			Field.new("vx", FLOAT32),
			Field.new("vy", FLOAT32),
			Field.new("angle", FLOAT32),
		]

	func write_to(arrow: ArenaArrow) -> void:
		arrow.phase = int(self.phase) as ArenaArrow.Phase
		arrow.holder = self.holder
		arrow.shooter = self.shooter
		arrow.x = self.x
		arrow.y = self.y
		arrow.vx = self.vx
		arrow.vy = self.vy
		arrow.angle = self.angle


## A special weapon that nobody carries.
class WeaponState:
	extends Colyseus.Schema

	enum Phase { HELD, FLYING, DROPPED, RESTING }

	static func definition() -> Array:
		return [
			Field.new("kind", UINT8),
			Field.new("phase", UINT8),
			Field.new("thrower", INT8),
			Field.new("x", FLOAT32),
			Field.new("y", FLOAT32),
			Field.new("vx", FLOAT32),
			Field.new("vy", FLOAT32),
			Field.new("lit", BOOLEAN),
		]


class CrateState:
	extends Colyseus.Schema

	enum Phase { ANNOUNCED, FALLING, LANDED }

	static func definition() -> Array:
		return [
			Field.new("phase", UINT8),
			Field.new("x", FLOAT32),
			Field.new("y", FLOAT32),
		]


class MeteorState:
	extends Colyseus.Schema

	static func definition() -> Array:
		return [
			Field.new("x", FLOAT32),
			Field.new("y", FLOAT32),
			Field.new("slant", FLOAT32),
			Field.new("ticksLeft", UINT8),
		]


static func definition() -> Array:
	return [
		Field.new("protocolVersion", UINT16),
		Field.new("phase", STRING),
		Field.new("hostId", STRING),
		Field.new("title", STRING),
		Field.new("hasPassword", BOOLEAN),
		Field.new("settings", STRING),
		Field.new("tick", UINT32),
		Field.new("countdown", UINT16),
		Field.new("elapsed", UINT16),
		Field.new("results", STRING),
		Field.new("overtime", BOOLEAN),
		Field.new("players", MAP, PlayerState),
		Field.new("arrows", ARRAY, ArrowState),
		Field.new("weapons", MAP, WeaponState),
		Field.new("crates", MAP, CrateState),
		Field.new("terrain", STRING),
		Field.new("stage", UINT8),
		Field.new("hazard", STRING),
		Field.new("hazardActive", BOOLEAN),
		Field.new("hazardTicks", UINT16),
		Field.new("hazardDirection", INT8),
		Field.new("gravityScale", FLOAT64),
		Field.new("wind", FLOAT64),
		Field.new("meteors", MAP, MeteorState),
	]
