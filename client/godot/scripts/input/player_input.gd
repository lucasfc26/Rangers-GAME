class_name PlayerInput
extends RefCounted
## Turns keyboard, mouse and gamepad state into the button mask and aim angle used by the
## simulation. The right stick takes over aiming until the mouse moves again.

const MOVE_DEADZONE := 0.35
const AIM_DEADZONE := 0.4
## Down drops through platforms, so a stick held sideways must not reach it by accident.
const DOWN_DEADZONE := 0.7

## Actions where a quick tap between two ticks must still count.
const _TAPPED: Dictionary[StringName, int] = {
	&"interact": PlayerButtons.INTERACT,
	&"throw": PlayerButtons.THROW,
	&"discard": PlayerButtons.DISCARD,
	&"taunt": PlayerButtons.TAUNT,
}

var _aim: float = 0.0
var _last_mouse := Vector2.INF
var _attack_held := false
var _attack_latched := false


static func register_actions() -> void:
	_bind(&"move_left", [_key(KEY_A), _key(KEY_LEFT), _pad(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_bind(&"move_right", [_key(KEY_D), _key(KEY_RIGHT), _pad(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_bind(&"jump", [_key(KEY_W), _key(KEY_SPACE), _key(KEY_UP), _pad(JOY_BUTTON_A)])
	_bind(&"crouch", [_key(KEY_S), _key(KEY_DOWN), _pad(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	InputMap.action_set_deadzone(&"crouch", DOWN_DEADZONE)
	_bind(&"sprint", [_key(KEY_SHIFT), _pad(JOY_BUTTON_LEFT_SHOULDER)])
	_bind(&"attack", [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_bind(&"interact", [_key(KEY_E), _pad(JOY_BUTTON_X)])
	_bind(&"throw", [_mouse(MOUSE_BUTTON_RIGHT), _key(KEY_F), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0), _pad(JOY_BUTTON_RIGHT_SHOULDER)])
	_bind(&"discard", [_key(KEY_Q), _pad(JOY_BUTTON_B)])
	_bind(&"taunt", [_key(KEY_T), _pad(JOY_BUTTON_Y)])
	_bind(&"aim_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_bind(&"aim_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_bind(&"aim_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_bind(&"aim_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_bind(&"toggle_fullscreen", [_key(KEY_F11)])
	_bind(&"pause", [_key(KEY_ESCAPE), _pad(JOY_BUTTON_START)])


## Feed this from _unhandled_input, so clicks on the interface never draw the bow.
func handle_event(event: InputEvent) -> void:
	if event.is_action_pressed(&"attack") and not _attack_held:
		_attack_held = true
		_attack_latched = true


## Call once per simulation tick. A press and release between two ticks still counts for one.
func buttons() -> int:
	var mask := 0
	if Input.is_action_pressed(&"move_left"):
		mask |= PlayerButtons.LEFT
	if Input.is_action_pressed(&"move_right"):
		mask |= PlayerButtons.RIGHT
	if Input.is_action_pressed(&"jump") or Input.is_action_just_pressed(&"jump"):
		mask |= PlayerButtons.JUMP
	if Input.is_action_pressed(&"crouch"):
		mask |= PlayerButtons.CROUCH
	if Input.is_action_pressed(&"sprint"):
		mask |= PlayerButtons.SPRINT
	for action: StringName in _TAPPED:
		if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
			mask |= _TAPPED[action]
	if not Input.is_action_pressed(&"attack"):
		_attack_held = false
	if _attack_held or _attack_latched:
		mask |= PlayerButtons.ATTACK
	_attack_latched = false
	return mask


## Aim angle in radians from the given world position (0 = right, positive = down).
func aim_from(origin: Vector2, mouse_position: Vector2) -> float:
	var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down", AIM_DEADZONE)
	if stick != Vector2.ZERO:
		_aim = stick.angle()
		_last_mouse = mouse_position
	elif mouse_position != _last_mouse:
		_last_mouse = Vector2.INF
		if not mouse_position.is_equal_approx(origin):
			_aim = (mouse_position - origin).angle()
	return _aim


static func _bind(action: StringName, events: Array[InputEvent]) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, MOVE_DEADZONE)
	for event: InputEvent in events:
		event.device = -1
		InputMap.action_add_event(action, event)


# Physical keys keep WASD in place on every keyboard layout.
static func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	return event


static func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	return event


static func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event
