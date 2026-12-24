class_name CharacterPose
extends RefCounted
## Where the parts of a character are this frame, in feet-origin space facing right.
## CharacterView computes it and draws the parts accordingly.

enum Mood { CALM, FOCUSED, SCARED, HURT, DEAD, HAPPY }

var hip := Vector2.ZERO
var chest := Vector2.ZERO
var head := Vector2.ZERO
## Leg swing from -1 to 1 and how high each foot is lifted.
var swing := 0.0
var lift := 0.0
## 0 standing to 1.4 sprinting.
var run := 0.0
## Speed along the facing direction and vertical speed, both about -1 to 1.
var forward := 0.0
var rise := 0.0
var grounded := true
var crouch := 0.0
var clock := 0.0
## Direction of the eyes, already mirrored to the facing direction.
var gaze := Vector2.RIGHT
var mood := Mood.CALM
## Player colour.
var color := Color("3f7fe0")


func is_blinking() -> bool:
	return mood == Mood.CALM and fmod(clock, 3.4) > 3.27
