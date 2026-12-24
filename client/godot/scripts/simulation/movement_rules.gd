class_name MovementRules
extends RefCounted
## Movement options the room host can change.

var double_jump: bool = true
var sprint: bool = false
## Multiplies running speed; 1 is normal.
var speed_scale: float = 1.0
## Temporary event effects: gravity multiplier and sideways push in pixels per second.
var gravity_scale: float = 1.0
var wind: float = 0.0


static func create(
	allow_double_jump: bool, allow_sprint: bool, speed: float = 1.0
) -> MovementRules:
	var rules := MovementRules.new()
	rules.double_jump = allow_double_jump
	rules.sprint = allow_sprint
	rules.speed_scale = speed
	return rules
