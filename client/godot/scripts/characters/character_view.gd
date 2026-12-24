class_name CharacterView
extends Node2D
## An animated character. The node's origin is the feet; poses come from the simulated body plus
## short reactions (jump, landing, shot, throw, pickup, hit, death) blended on top.

const TAKEOFF_TIME := 0.16
const LANDING_TIME := 0.2
const FLIP_TIME := 0.36
const RECOIL_TIME := 0.16
const HURT_TIME := 0.28
const THROW_TIME := 0.24
const PICKUP_TIME := 0.26
const DEATH_TIME := 1.1

enum Gesture { NONE, TAUNT, VICTORY }

## Seconds between redraws. Drawing is the expensive part, and other people's characters look the same
## at half the rate because their position still changes every frame.
var redraw_interval := 0.0
var gesture := Gesture.NONE
## Id of the carried special weapon, or empty.
var weapon := ""
var aiming_throw := false

var _outfit: Outfit = KnightOutfit.new()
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
	_outfit = Outfit.named(character)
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
	var drop := 15.0 * p.crouch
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


func _draw() -> void:
	var p := _pose
	var base := _base_transform()
	self_modulate.a = clampf(_death / DEATH_TIME * 3.0, 0.0, 1.0) if _death > 0.0 else 1.0
	draw_set_transform_matrix(base)
	if not weapon.is_empty() and not aiming_throw:
		var on_back := Transform2D(-PI / 2.0 - 0.5, Vector2(0.8, 0.8), 0.0, p.chest + Vector2(-13.0, -10.0))
		WeaponArt.weapon_in(self, weapon, base * on_back)
		draw_set_transform_matrix(base)
	_outfit.back(self, p)
	_draw_back_arm()
	_draw_leg(p.hip + Vector2(-6.0, 0.0), -p.swing, p.lift)
	_draw_leg(p.hip + Vector2(6.0, 0.0), p.swing, -p.lift)
	_outfit.torso(self, p)
	_outfit.head(self, p)
	if _death > 0.0:
		pass
	elif _free_hands > 0.5:
		_draw_raised_arm(p.chest + Vector2(9.0, -4.0), 1.0)
	elif aiming_throw or _throw > 0.0:
		_draw_throwing_arm()
	elif _pickup > 0.0:
		_draw_limb(p.chest + Vector2(9.0, -2.0), Vector2(20.0, -6.0))
	else:
		_draw_bow(Vector2(0.0, lerpf(-33.6, -21.6, p.crouch) - absf(sin(_stride)) * 3.6 * p.run * p.run))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _death > 0.0:
		_draw_soul()


func _draw_limb(shoulder: Vector2, hand: Vector2) -> void:
	CartoonDraw.limb(self, shoulder, hand, 6.0, _outfit.sleeve)
	CartoonDraw.oval(self, hand, Vector2(5.0, 5.0), _outfit.hand, 2.5)


func _draw_back_arm() -> void:
	var p := _pose
	var shoulder := p.chest + Vector2(-9.0, -3.0)
	if _free_hands > 0.5 and _death <= 0.0:
		_draw_raised_arm(shoulder, -1.0)
		return
	if _draw_strength > 0.0:
		return
	var hand := shoulder + Vector2(-p.swing * 12.0 + 2.0, 12.0 - absf(p.swing) * 3.0)
	if not p.grounded:
		hand = shoulder + Vector2(-9.0, -7.0 if _velocity.y > 0.0 else 7.0)
	_draw_limb(shoulder, hand)


## Cheering or waving, one arm each side.
func _draw_raised_arm(shoulder: Vector2, side: float) -> void:
	var wave := sin(_pose.clock * 11.0 + side) * 5.0
	var hand := shoulder + Vector2(side * 11.0 + wave, -19.0)
	if gesture == Gesture.TAUNT and side < 0.0:
		hand = shoulder + Vector2(-9.0, 7.0)
	_draw_limb(shoulder, hand)


func _draw_leg(hip: Vector2, swing: float, lift: float) -> void:
	var foot := Vector2(hip.x + swing * 13.0, -5.0 - maxf(lift, 0.0) * 8.0)
	if not _pose.grounded:
		# Tuck while rising, reach for the floor while falling.
		var fall := clampf(_velocity.y / 500.0, -1.0, 1.0)
		foot = hip + Vector2(signf(hip.x) * 4.0 - 3.0 * fall, 9.0 + 3.0 * fall)
	CartoonDraw.limb(self, hip, foot, 7.0, _outfit.leg)
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(foot + Vector2(-6.0, -4.0), Vector2(15.0, 9.0)), 4.0), _outfit.boot, 2.5)


## Drawn in aim space (x along the aim), so the bow always points where the arrow will go.
func _draw_bow(origin: Vector2) -> void:
	var kick := -5.0 * _recoil / RECOIL_TIME
	var tremble := sin(_pose.clock * 70.0) * 0.8 if _draw_strength >= 1.0 else 0.0
	draw_set_transform_matrix(Transform2D(_aim, origin + Vector2(0.0, tremble)))
	var bend := 3.0 * _draw_strength
	var grip := Vector2(30.0 + kick, 0.0)
	var top := grip + Vector2(-9.0 - bend, -20.0 + bend)
	var bottom := grip + Vector2(-9.0 - bend, 20.0 - bend)
	var nock := Vector2(top.x - 13.0 * _draw_strength + sin(_recoil * 110.0) * 16.0 * _recoil, 0.0)
	draw_polyline(PackedVector2Array([top, nock, bottom]), Color("f4ecd8"), 1.8)
	var stave := PackedVector2Array()
	for i: int in 13:
		var along := i / 6.0 - 1.0
		stave.append(Vector2(lerpf(grip.x, top.x, along * along), top.y * -along))
	draw_polyline(stave, CartoonDraw.INK, 8.0)
	draw_polyline(stave, Outfit.LEATHER.lightened(0.15), 4.0)
	if _armed:
		CartoonDraw.arrow(self, nock + Vector2(38.0, 0.0), 0.0)
	_draw_limb(Vector2(7.0, 4.0), grip + Vector2(-3.0, 1.0))
	if _draw_strength > 0.0:
		CartoonDraw.oval(self, nock, Vector2(5.0, 5.0), _outfit.hand, 2.5)


## Winds up behind the head, then swings along the aim.
func _draw_throwing_arm() -> void:
	var origin := Vector2(0.0, lerpf(-33.6, -21.6, _pose.crouch))
	var swing := 1.0 - _throw / THROW_TIME if _throw > 0.0 else 0.0
	var angle := _aim - _facing * lerpf(2.3, -0.4, sqrt(swing))
	var hand := origin + Vector2.from_angle(angle) * 25.0
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if aiming_throw and not weapon.is_empty():
		var held := Transform2D(_aim - _facing * 0.5, hand)
		WeaponArt.weapon_in(self, weapon, held)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_limb(origin + Vector2(5.0 * _facing, 4.0), hand)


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
