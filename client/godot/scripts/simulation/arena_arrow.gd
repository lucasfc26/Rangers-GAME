class_name ArenaArrow
extends RefCounted
## One physical arrow. Mirrors server/src/weapons/arrow.ts. x and y are the tip.

enum Phase { HELD, FLYING, DROPPED, RESTING, LOST }

var id: int
var phase: Phase = Phase.RESTING
## Player carrying it, or -1. The only record of ownership.
var holder: int = -1
## Player who fired it last, or -1.
var shooter: int = -1
var x: float
var y: float
var vx: float = 0.0
var vy: float = 0.0
var angle: float = PI / 2.0
var phase_ticks: int = 0
var can_hit_shooter: bool = false


static func create(arrow_id: int, at: Vector2) -> ArenaArrow:
	var arrow := ArenaArrow.new()
	arrow.id = arrow_id
	arrow.x = at.x
	arrow.y = at.y
	return arrow


func is_collectible() -> bool:
	return phase == Phase.DROPPED or phase == Phase.RESTING


func tip() -> Vector2:
	return Vector2(x, y)


func heading() -> float:
	return atan2(vy, vx) if phase == Phase.FLYING else angle
