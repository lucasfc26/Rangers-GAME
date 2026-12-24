class_name MovementConfig
extends RefCounted
## Movement tuning, loaded from the JSON shared with the server.

var tick_rate: float
var width: float
var stand_height: float
var crouch_height: float
var horizontal_speed: float
var acceleration: float
var air_control: float
var crouch_speed_multiplier: float
var sprint_speed_multiplier: float
var jump_velocity: float
var gravity: float
var max_fall_speed: float
var coyote_ticks: int
var jump_buffer_ticks: int


static func from_dictionary(source: Dictionary) -> MovementConfig:
	var config := MovementConfig.new()
	var hitbox: Dictionary = source["hitbox"]
	config.tick_rate = source["tickRate"]
	config.width = hitbox["width"]
	config.stand_height = hitbox["standHeight"]
	config.crouch_height = hitbox["crouchHeight"]
	config.horizontal_speed = source["horizontalSpeed"]
	config.acceleration = source["acceleration"]
	config.air_control = source["airControl"]
	config.crouch_speed_multiplier = source["crouchSpeedMultiplier"]
	config.sprint_speed_multiplier = source["sprintSpeedMultiplier"]
	config.jump_velocity = source["jumpVelocity"]
	config.gravity = source["gravity"]
	config.max_fall_speed = source["maxFallSpeed"]
	config.coyote_ticks = int(source["coyoteTicks"])
	config.jump_buffer_ticks = int(source["jumpBufferTicks"])
	return config
