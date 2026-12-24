class_name PlayerBody
extends RefCounted
## Movement state of one character. Mirrors server/src/entities/player-body.ts.
## x is the horizontal centre and y the feet; both are 64-bit floats like the server's.

var x: float
var y: float
var vx: float = 0.0
var vy: float = 0.0
var grounded: bool = true
var crouching: bool = false
var jumps_used: int = 0
var coyote_ticks: int = 0
var jump_buffer_ticks: int = 0
var previous_buttons: int = 0
var aim: float = 0.0
var alive: bool = true


static func at(spawn: Vector2) -> PlayerBody:
	var body := PlayerBody.new()
	body.x = spawn.x
	body.y = spawn.y
	return body


func feet() -> Vector2:
	return Vector2(x, y)
