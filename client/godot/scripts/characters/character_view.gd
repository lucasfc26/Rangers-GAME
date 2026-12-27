class_name CharacterView
extends Node2D
## An animated character put together from illustrated parts. The node's origin is the feet; poses come
## from the simulated body plus short reactions (jump, landing, shot, throw, pickup, hit, death) on top.

const TAKEOFF_TIME := 0.16
const LANDING_TIME := 0.2
const FLIP_TIME := 0.36
const RECOIL_TIME := 0.16
const HURT_TIME := 0.28
const THROW_TIME := 0.24
const PICKUP_TIME := 0.26
const DEATH_TIME := 1.1

## Joints at rest, from the feet, facing right.
const HIP := Vector2(0, -17)
const CHEST := Vector2(0, -25)
const HEAD := Vector2(2, -46)
const NECK := Vector2(0, -36)
const BACK_SHOULDER := Vector2(-10, -5)
const FRONT_SHOULDER := Vector2(8, -6)

enum Gesture { NONE, TAUNT, VICTORY }

## Seconds between redraws. Drawing is the expensive part, and other people's characters look the same
## at half the rate because their position still changes every frame.
var redraw_interval := 0.0
var gesture := Gesture.NONE
## Id of the carried special weapon, or empty.
var weapon := ""
var aiming_throw := false

var _art: CharacterArt
var _since_redraw := randf() * 0.03
var _pose := CharacterPose.new()
var _full_speed := 240.0
var _velocity := Vector2.ZERO
var _aim := 0.0
var _facing := 1.0
var _stride := 0.0
var _takeoff := 0.0
var _landing := 0.0
var _flip := 0.0
var _recoil := 0.0
var _hurt := 0.0
var _throw := 0.0
var _pickup := 0.0
var _death := 0.0
var _armed := false
var _draw_strength := 0.0
## Blend from bow in hand to free hands, for gestures.
var _free_hands := 0.0


func setup(character: String, color: Color) -> void:
	_full_speed = GameData.movement_config().horizontal_speed
	_art = CharacterArt.named(character)
	_pose.color = color


func release_bow() -> void:
	_recoil = RECOIL_TIME


func throw_item() -> void:
	_throw = THROW_TIME


func pick_up() -> void:
	_pickup = PICKUP_TIME


func hurt() -> void:
	_hurt = HURT_TIME


func die() -> void:
	_death = DEATH_TIME


func is_dying() -> bool:
	return _death > 0.0


func reset() -> void:
	for timer: StringName in [&"_recoil", &"_hurt", &"_takeoff", &"_landing", &"_flip", &"_throw", &"_pickup", &"_death"]:
		set(timer, 0.0)
	_pose.crouch = 0.0
	gesture = Gesture.NONE


func react(events: int) -> void:
	if events & (MovementSimulation.EVENT_JUMPED | MovementSimulation.EVENT_DOUBLE_JUMPED):
		_takeoff = TAKEOFF_TIME
		_landing = 0.0
	if events & MovementSimulation.EVENT_DOUBLE_JUMPED:
		_flip = FLIP_TIME
	if events & MovementSimulation.EVENT_LANDED:
		_landing = LANDING_TIME
		_flip = 0.0


## draw_strength is the bow's charge from 0 to 1.
func pose(body: PlayerBody, armed: bool, draw_strength: float, delta: float) -> void:
	_armed = armed
	_draw_strength = draw_strength
	for timer: StringName in [&"_recoil", &"_hurt", &"_takeoff", &"_landing", &"_flip", &"_throw", &"_pickup", &"_death"]:
		set(timer, maxf(float(get(timer)) - delta, 0.0))
	modulate = Color.WHITE.lerp(Color(1.0, 0.35, 0.35), _hurt / HURT_TIME)
	_velocity = Vector2(body.vx, body.vy)
	_aim = body.aim
	if absf(cos(_aim)) > 0.05:
		_facing = signf(cos(_aim))
	_stride += body.vx * _facing * delta * 0.055
	_free_hands = move_toward(_free_hands, 1.0 if gesture != Gesture.NONE else 0.0, delta * 8.0)
	_update_pose(body, delta)
	_since_redraw += delta
	if _since_redraw >= redraw_interval:
		_since_redraw = 0.0
		queue_redraw()


func _update_pose(body: PlayerBody, delta: float) -> void:
	var p := _pose
	p.clock += delta
	p.grounded = body.grounded
	p.crouch = move_toward(p.crouch, 1.0 if body.crouching else 0.0, delta * 10.0)
	p.run = clampf(absf(_velocity.x) / _full_speed, 0.0, 1.4) if p.grounded else 0.0
	p.forward = _velocity.x * _facing / _full_speed
	p.rise = clampf(-_velocity.y / 520.0, -1.0, 1.0)
	p.gaze = Vector2(cos(_aim) * _facing, sin(_aim))
	p.swing = sin(_stride) * p.run
	p.lift = cos(_stride) * p.run

	var breath := sin(p.clock * 3.0) * 0.9 * (1.0 - minf(p.run, 1.0))
	# Walking barely bounces; running does.
	var bob := absf(sin(_stride)) * 3.6 * p.run * p.run
	var drop := 18.0 * p.crouch
	var reach := sin(PI * (1.0 - _pickup / PICKUP_TIME)) if _pickup > 0.0 else 0.0
	var dance := sin(p.clock * 9.0) * 3.0 * _free_hands
	p.hip = Vector2(dance * 0.5, -17.0 - bob + drop * 0.55)
	p.chest = Vector2(dance * 0.8 + 5.0 * reach, -25.0 - bob + breath * 0.5 + drop * 0.45 + 4.0 * reach)
	p.head = Vector2(2.0 + dance + 8.0 * reach, -46.0 - bob + breath + drop * 0.85 + 9.0 * reach)
	p.head += Vector2(-3.0 * _recoil / RECOIL_TIME - 4.0 * _hurt / HURT_TIME, 0.0)

	if _death > 0.0:
		p.mood = CharacterPose.Mood.DEAD
	elif _hurt > 0.0:
		p.mood = CharacterPose.Mood.HURT
	elif gesture != Gesture.NONE:
		p.mood = CharacterPose.Mood.HAPPY
	elif _draw_strength > 0.0 or aiming_throw or _recoil > 0.0:
		p.mood = CharacterPose.Mood.FOCUSED
	elif not p.grounded and _velocity.y > 330.0:
		p.mood = CharacterPose.Mood.SCARED
	else:
		p.mood = CharacterPose.Mood.CALM


## Squash and stretch: down before take-off and on landing, long while in the air.
func _squash() -> float:
	var squash := 0.0
	if _takeoff > 0.0:
		var progress := 1.0 - _takeoff / TAKEOFF_TIME
		squash += 0.2 * (1.0 - progress / 0.3) if progress < 0.3 else -0.2 * sin(PI * (progress - 0.3) / 0.7)
	squash += 0.26 * _landing / LANDING_TIME
	if not _pose.grounded:
		squash -= clampf(absf(_velocity.y) / 2600.0, 0.0, 0.14)
	return squash


func _base_transform() -> Transform2D:
	var squash := _squash()
	var tilt := clampf(_velocity.x / _full_speed, -1.0, 1.0) * (0.1 * minf(_pose.run, 1.0) if _pose.grounded else 0.14)
	var lifted := Vector2.ZERO
	if gesture == Gesture.VICTORY and _pose.grounded:
		lifted.y = -14.0 * absf(sin(_pose.clock * 6.0))
	# The double jump spins the whole character around the waist.
	var spin := 0.0
	if _flip > 0.0:
		var way := signf(_velocity.x) if absf(_velocity.x) > 5.0 else _facing
		spin = TAU * smoothstep(0.0, 1.0, 1.0 - _flip / FLIP_TIME) * way
	if _death > 0.0:
		var progress := 1.0 - _death / DEATH_TIME
		spin = -_facing * PI / 2.0 * minf(progress * 3.5, 1.0)
		lifted.y = -38.0 * sin(minf(progress * 2.2, 1.0) * PI) + 12.0 * minf(progress * 2.2, 1.0)
	var pivot := Vector2(0.0, -30.0)
	var turned := Transform2D(spin, pivot + lifted) * Transform2D(0.0, -pivot)
	return turned * Transform2D(tilt, Vector2((1.0 + squash * 0.7) * _facing, 1.0 - squash), 0.0, Vector2.ZERO)


## One part of the picture: a character part, or the carried weapon when `part` is empty.
class Piece:
	extends RefCounted
	var part: StringName
	var transform: Transform2D

	func _init(new_part: StringName, new_transform: Transform2D) -> void:
		part = new_part
		transform = new_transform


func _draw() -> void:
	if _art == null:
		return
	self_modulate.a = clampf(_death / DEATH_TIME * 3.0, 0.0, 1.0) if _death > 0.0 else 1.0
	var pieces := _body_pieces(_base_transform())
	var arms := _arm_pieces(_base_transform())
	# All rims first, so together they outline the whole figure in the player's colour.
	for piece: Piece in pieces + arms:
		var outline := StringName(piece.part + "_rim")
		if _art.has(outline):
			draw_set_transform_matrix(piece.transform)
			_art.draw(self, outline, _pose.color)
	for piece: Piece in pieces:
		_draw_piece(piece)
	if _shows_bow():
		_draw_string()
	for piece: Piece in arms:
		_draw_piece(piece)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _death > 0.0:
		_draw_soul()


func _draw_piece(piece: Piece) -> void:
	draw_set_transform_matrix(piece.transform)
	if piece.part.is_empty():
		WeaponArt.weapon_in(self, weapon, piece.transform)
	else:
		_art.draw(self, piece.part)


## A turn around a joint, plus a shift.
func _around(joint: Vector2, angle: float, shift: Vector2, stretch: Vector2 = Vector2.ONE) -> Transform2D:
	return Transform2D(angle, stretch, 0.0, joint + shift) * Transform2D(0.0, -joint)


func _body_pieces(base: Transform2D) -> Array[Piece]:
	var p := _pose
	var pieces: Array[Piece] = []
	var chest := base * _around(CHEST, 0.03 * sin(p.clock * 3.0) * (1.0 - minf(p.run, 1.0)), p.chest - CHEST)
	var look := clampf(p.gaze.y, -1.0, 1.0) * 0.14 - 0.12 * _recoil / RECOIL_TIME - 0.2 * _hurt / HURT_TIME
	var head := base * _around(NECK, look, p.head - HEAD)
	if not weapon.is_empty() and _death <= 0.0:
		# The bow waits on the back while a weapon is in hand.
		pieces.append(Piece.new(&"bow", base * Transform2D(PI + 0.35, Vector2(0.9, 0.9), 0.0, p.chest + Vector2(-9.0, -4.0))))
	if _art.has(&"back"):
		# Cloth and hair trail behind the motion and lift while falling.
		var trail := clampf(p.forward, -1.0, 1.2) * 0.28 + maxf(-p.rise, 0.0) * 0.35 + sin(p.clock * 6.0) * (0.03 + 0.05 * minf(p.run, 1.0))
		var follows := head if _art.back_follows == "head" else chest
		var joint := _art.pivot(&"back")
		pieces.append(Piece.new(&"back", follows * _around(joint, trail, Vector2.ZERO)))
	if not _shows_bow() or _draw_strength <= 0.0:
		_add_arm(pieces, base, base * (p.chest + BACK_SHOULDER), base * _back_hand())
	_add_leg(pieces, base, &"leg_back", -p.swing, p.lift)
	_add_leg(pieces, base, &"leg_front", p.swing, -p.lift)
	pieces.append(Piece.new(&"body", chest))
	pieces.append(Piece.new(&"head", head))
	var eyes := _eyes()
	if not eyes.is_empty():
		pieces.append(Piece.new(eyes, head))
	return pieces


func _eyes() -> StringName:
	match _pose.mood:
		CharacterPose.Mood.DEAD:
			return &"eyes_out"
		CharacterPose.Mood.HURT:
			return &"eyes_hurt"
		CharacterPose.Mood.HAPPY:
			return &"eyes_shut"
	return &"eyes_shut" if _pose.is_blinking() else &""


func _add_leg(pieces: Array[Piece], base: Transform2D, part: StringName, swing: float, lift: float) -> void:
	var hip := _art.pivot(part)
	var drop := _pose.hip.y - HIP.y
	var angle := -swing * 0.6
	# The feet stay on the floor when the hips sink.
	var length := clampf((-hip.y - drop) / -hip.y, 0.3, 1.2) - maxf(lift, 0.0) * 0.28
	if not _pose.grounded:
		# Tuck while rising, reach for the floor while falling.
		var fall := clampf(_velocity.y / 500.0, -1.0, 1.0)
		length = 0.84 + 0.16 * fall
		angle = (0.35 if part == &"leg_back" else -0.5) * (0.6 - 0.4 * fall)
	pieces.append(Piece.new(part, base * _around(hip, angle, Vector2(_pose.hip.x, drop), Vector2(1.0, length))))


## Shoulder and hand are in the node's space; the light stays on top whichever way the arm points.
func _add_arm(pieces: Array[Piece], base: Transform2D, shoulder: Vector2, hand: Vector2) -> void:
	var reach := hand - shoulder
	var flip := signf(base.x.x) if absf(base.x.x) > 0.01 else _facing
	pieces.append(Piece.new(&"arm", Transform2D(reach.angle(), Vector2(reach.length() / CharacterArt.ARM_LENGTH, 0.95 * flip), 0.0, shoulder)))
	pieces.append(Piece.new(&"hand", Transform2D(reach.angle() if flip > 0.0 else reach.angle() + PI, Vector2(flip, 1.0), 0.0, hand)))


func _shows_bow() -> bool:
	return _death <= 0.0 and _free_hands <= 0.5 and weapon.is_empty() and _throw <= 0.0 and _pickup <= 0.0


func _back_hand() -> Vector2:
	var p := _pose
	var shoulder := p.chest + BACK_SHOULDER
	if _free_hands > 0.5 and _death <= 0.0:
		return _raised_hand(shoulder, -1.0)
	if not p.grounded:
		return shoulder + Vector2(-13.0, -7.0 if _velocity.y > 0.0 else 7.0)
	return shoulder + Vector2(-p.swing * 12.0 - 5.0, 13.0 - absf(p.swing) * 3.0)


## Cheering or waving, one arm each side.
func _raised_hand(shoulder: Vector2, side: float) -> Vector2:
	if gesture == Gesture.TAUNT and side < 0.0:
		return shoulder + Vector2(-10.0, 9.0)
	return shoulder + Vector2(side * 14.0 + sin(_pose.clock * 11.0 + side) * 4.0, -17.0)


## Arms in front of the body, with whatever they hold.
func _arm_pieces(base: Transform2D) -> Array[Piece]:
	var pieces: Array[Piece] = []
	var shoulder := base * (_pose.chest + FRONT_SHOULDER)
	if _death > 0.0:
		return pieces
	if _free_hands > 0.5:
		_add_arm(pieces, base, shoulder, base * _raised_hand(_pose.chest + FRONT_SHOULDER, 1.0))
	elif aiming_throw or _throw > 0.0:
		var hand := _throwing_hand()
		if aiming_throw and not weapon.is_empty():
			pieces.append(Piece.new(&"", Transform2D(_aim - _facing * 0.5, hand)))
		_add_arm(pieces, base, shoulder, hand)
	elif _pickup > 0.0:
		_add_arm(pieces, base, shoulder, shoulder + Vector2(17.0 * _facing, 14.0))
	elif not weapon.is_empty():
		var held := _aim_transform() * Vector2(19.0, 5.0)
		pieces.append(Piece.new(&"", Transform2D(_aim - _facing * 0.6, held)))
		_add_arm(pieces, base, shoulder, held)
	else:
		var aim := _aim_transform()
		var bend := Vector2(1.0 + 0.35 * _draw_strength, 1.0 - 0.08 * _draw_strength)
		pieces.append(Piece.new(&"bow", aim * Transform2D(0.0, bend, 0.0, Vector2(_grip(), 0.0))))
		_add_arm(pieces, base, shoulder, aim * Vector2(_grip(), 0.0))
		if _draw_strength > 0.0:
			_add_arm(pieces, base, base * (_pose.chest + BACK_SHOULDER), aim * Vector2(_nock(), 0.0))
	return pieces


## Aim space has x along the aim, so the bow always points where the arrow will go. It is mirrored
## rather than turned over when facing left.
func _aim_transform() -> Transform2D:
	var bounce := absf(sin(_stride)) * 3.6 * _pose.run * _pose.run
	var tremble := sin(_pose.clock * 70.0) * 0.8 if _draw_strength >= 1.0 else 0.0
	return Transform2D(_aim, Vector2(1.0, _facing), 0.0, Vector2(0.0, _hand_height() - bounce + tremble))


## Where shots start: 60% of the hitbox.
func _hand_height() -> float:
	return lerpf(-33.6, -21.6, _pose.crouch)


func _grip() -> float:
	return 27.0 - 5.0 * _recoil / RECOIL_TIME


## Where the string is held, along the aim.
func _nock() -> float:
	return _grip() - 9.0 - 14.0 * _draw_strength + sin(_recoil * 110.0) * 16.0 * _recoil


func _draw_string() -> void:
	draw_set_transform_matrix(_aim_transform())
	var tip := Vector2(_grip() - 8.7 * (1.0 + 0.35 * _draw_strength), 26.0 * (1.0 - 0.08 * _draw_strength))
	var nock := Vector2(_nock(), 0.0)
	draw_polyline(PackedVector2Array([tip * Vector2(1, -1), nock, tip]), Color("f4ecd8"), 1.4)
	if _armed:
		CartoonDraw.arrow(self, nock + Vector2(36.0, 0.0), 0.0, 36.0)


## Winds up behind the head, then swings along the aim.
func _throwing_hand() -> Vector2:
	var swing := 1.0 - _throw / THROW_TIME if _throw > 0.0 else 0.0
	var angle := _aim - _facing * lerpf(2.3, -0.4, sqrt(swing))
	return Vector2(0.0, _hand_height()) + Vector2.from_angle(angle) * 27.0


## A little ghost leaves the fallen body.
func _draw_soul() -> void:
	var progress := 1.0 - _death / DEATH_TIME
	var at := Vector2(sin(progress * 12.0) * 6.0, -30.0 - 70.0 * progress)
	var ghost := PackedVector2Array()
	for i: int in 9:
		ghost.append(at + Vector2.from_angle(PI + PI * i / 8.0) * 13.0)
	for i: int in 5:
		ghost.append(at + Vector2(13.0 - 6.5 * i, 17.0 if i % 2 == 0 else 11.0))
	CartoonDraw.shape(self, ghost, Color(1, 1, 1, 0.9), 2.5)
	for x: float in [-4.0, 4.0]:
		CartoonDraw.disc(self, at + Vector2(x, -1), 2.2, CartoonDraw.INK)
