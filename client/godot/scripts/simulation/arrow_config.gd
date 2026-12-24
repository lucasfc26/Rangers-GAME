class_name ArrowConfig
extends RefCounted
## Arrow tuning, loaded from the JSON shared with the server.

var max_charge_ticks: int
var min_speed: float
var max_speed: float
var gravity: float
var launch_height_factor: float
var hit_padding: float
var shooter_grace_ticks: int
var touch_reach: float
var drop_grace_ticks: int
var pickup_buffer_ticks: int
var return_ticks: int


static func from_dictionary(source: Dictionary) -> ArrowConfig:
	var config := ArrowConfig.new()
	config.max_charge_ticks = int(source["maxChargeTicks"])
	config.min_speed = source["minSpeed"]
	config.max_speed = source["maxSpeed"]
	config.gravity = source["gravity"]
	config.launch_height_factor = source["launchHeightFactor"]
	config.hit_padding = source["hitPadding"]
	config.shooter_grace_ticks = int(source["shooterGraceTicks"])
	config.touch_reach = source["touchReach"]
	config.drop_grace_ticks = int(source["dropGraceTicks"])
	config.pickup_buffer_ticks = int(source["pickupBufferTicks"])
	config.return_ticks = int(source["returnTicks"])
	return config


func launch_speed(charge_ticks: int) -> float:
	var charge := minf(float(charge_ticks) / max_charge_ticks, 1.0)
	return min_speed + (max_speed - min_speed) * charge
