class_name PracticeHud
extends CanvasLayer
## Panel for the offline practice arena: host rules, live state and shooting results.

signal rules_changed(double_jump: bool, sprint: bool)

@onready var _double_jump: CheckButton = %DoubleJump
@onready var _sprint: CheckButton = %Sprint
@onready var _status: Label = %Status
@onready var _notice: Label = %Notice


func _ready() -> void:
	_double_jump.toggled.connect(_on_rule_toggled)
	_sprint.toggled.connect(_on_rule_toggled)


func show_rules(rules: MovementRules) -> void:
	_double_jump.set_pressed_no_signal(rules.double_jump)
	_sprint.set_pressed_no_signal(rules.sprint)


## charge is the bow's draw from 0 to 1.
func show_status(
	body: PlayerBody, rules: MovementRules, armed: bool, charge: float, shots: int, hits: int
) -> void:
	var state := "Airborne"
	if not body.alive:
		state = "Eliminated"
	elif body.crouching:
		state = "Crouching"
	elif body.grounded:
		state = "Grounded"
	var max_jumps := 2 if rules.double_jump else 1
	var jumps_left := maxi(max_jumps - body.jumps_used, 0) if body.alive else 0
	var arrow := "none, collect one"
	if armed:
		arrow = "drawing %d%%" % roundi(charge * 100.0) if charge > 0.0 else "ready"
	_status.text = "Arrow: %s\nShots %d   Hits %d\n%s, %d px/s\nJumps left %d of %d" % [
		arrow, shots, hits, state, roundi(absf(body.vx)), jumps_left, max_jumps
	]


func show_notice(text: String) -> void:
	_notice.text = text
	_notice.visible = not text.is_empty()


func _on_rule_toggled(_pressed: bool) -> void:
	rules_changed.emit(_double_jump.button_pressed, _sprint.button_pressed)
