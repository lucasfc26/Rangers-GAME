class_name MovementRules
extends RefCounted
## Movement options the room host can change.

var double_jump: bool = true
var sprint: bool = false


static func create(allow_double_jump: bool, allow_sprint: bool) -> MovementRules:
	var rules := MovementRules.new()
	rules.double_jump = allow_double_jump
	rules.sprint = allow_sprint
	return rules
