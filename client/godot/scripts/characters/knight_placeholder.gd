class_name KnightPlaceholder
extends Node2D
## TEMPORARY ART: a vector knight animated in code. Replaced by illustrated, rigged characters in
## Milestone 7. The node's origin is the feet; poses are derived from the simulated body.

const STEEL := Color("b9c6dc")
const STEEL_DARK := Color("7d8cab")
const CAPE := Color("d8433f")
const SKIN := Color("ffd2a6")
const GOLD := Color("f6c445")
const LEATHER := Color("7a4a2b")

const TAKEOFF_TIME := 0.14
const LANDING_TIME := 0.18
const FLIP_TIME := 0.34
const RECOIL_TIME := 0.16
const HURT_TIME := 0.25

## Player color, worn on the tunic.
var tunic := Color("3f7fe0")

var _velocity := Vector2.ZERO
var _aim := 0.0
var _facing := 1.0
var _grounded := true
var _crouch := 0.0
var _stride := 0.0
var _clock := 0.0
var _takeoff := 0.0
var _landing := 0.0
var _flip := 0.0
var _recoil := 0.0
var _hurt := 0.0
var _armed := false
var _draw_strength := 0.0
var _full_speed := 240.0


func setup(config: MovementConfig) -> void:
	_full_speed = config.horizontal_speed


func release_bow() -> void:
	_recoil = RECOIL_TIME


func hurt() -> void:
	_hurt = HURT_TIME


func reset() -> void:
	_recoil = 0.0
	_hurt = 0.0
	_takeoff = 0.0
	_landing = 0.0
	_flip = 0.0
	_crouch = 0.0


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
	_recoil = maxf(_recoil - delta, 0.0)
	_hurt = maxf(_hurt - delta, 0.0)
	modulate = Color.WHITE.lerp(Color(1.0, 0.35, 0.35), _hurt / HURT_TIME)
	_velocity = Vector2(body.vx, body.vy)
	_aim = body.aim
	_grounded = body.grounded
	if absf(cos(_aim)) > 0.05:
		_facing = signf(cos(_aim))
	_crouch = move_toward(_crouch, 1.0 if body.crouching else 0.0, delta * 10.0)
	_clock += delta
	_stride += body.vx * _facing * delta * 0.055
	_takeoff = maxf(_takeoff - delta, 0.0)
	_landing = maxf(_landing - delta, 0.0)
	_flip = maxf(_flip - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var run := clampf(absf(_velocity.x) / _full_speed, 0.0, 1.4) if _grounded else 0.0
	var idle := 1.0 - minf(run, 1.0)
	var squash := 0.0
	squash -= 0.16 * _takeoff / TAKEOFF_TIME
	squash += 0.26 * _landing / LANDING_TIME
	if not _grounded:
		squash -= clampf(absf(_velocity.y) / 2600.0, 0.0, 0.14)
	var body_scale := Vector2((1.0 + squash * 0.7) * _facing, 1.0 - squash)
	var tilt := clampf(_velocity.x / _full_speed, -1.0, 1.0) * (0.09 if _grounded else 0.14)

	# The double jump spins the whole knight around the waist.
	var spin := 0.0
	if _flip > 0.0:
		spin = TAU * smoothstep(0.0, 1.0, 1.0 - _flip / FLIP_TIME) * signf(_velocity.x if absf(_velocity.x) > 5.0 else _facing)
	var pivot := Vector2(0.0, -30.0)
	var spin_transform := Transform2D(spin, pivot) * Transform2D(0.0, -pivot)
	draw_set_transform_matrix(spin_transform * Transform2D(tilt, body_scale, 0.0, Vector2.ZERO))

	var breath := sin(_clock * 3.0) * 0.9 * idle
	var bob := absf(sin(_stride)) * 3.0 * run
	var drop := 15.0 * _crouch
	var hip := Vector2(0.0, -17.0 - bob + drop * 0.55)
	var chest := Vector2(0.0, -25.0 - bob + breath * 0.5 + drop * 0.45)
	var head := Vector2(2.0, -46.0 - bob + breath + drop * 0.85)
	var swing := sin(_stride) * run

	_draw_cape(chest)
	if _draw_strength == 0.0:
		_draw_arm(chest + Vector2(-9.0, -3.0), -swing, STEEL_DARK)
	_draw_leg(hip + Vector2(-6.0, 0.0), -swing, cos(_stride) * run)
	_draw_leg(hip + Vector2(6.0, 0.0), swing, -cos(_stride) * run)

	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(chest + Vector2(-13.0, -9.0), Vector2(26.0, 22.0)), 9.0), tunic)
	draw_line(chest + Vector2(-11.0, 6.0), chest + Vector2(11.0, 6.0), LEATHER, 5.0)
	draw_circle(chest + Vector2(1.0, 6.0), 3.6, GOLD, true, -1.0, true)

	_draw_head(head)
	_draw_bow(Vector2(0.0, lerpf(-33.6, -21.6, _crouch) - bob))
	draw_set_transform_matrix(Transform2D.IDENTITY)


## Drawn in aim space (x along the aim), so the bow always points where the arrow will go.
func _draw_bow(origin: Vector2) -> void:
	var kick := -5.0 * _recoil / RECOIL_TIME
	var tremble := sin(_clock * 70.0) * 0.8 if _draw_strength >= 1.0 else 0.0
	draw_set_transform_matrix(Transform2D(_aim, origin + Vector2(0.0, tremble)))
	var bend := 3.0 * _draw_strength
	var grip := Vector2(30.0 + kick, 0.0)
	var top := grip + Vector2(-9.0 - bend, -20.0 + bend)
	var bottom := grip + Vector2(-9.0 - bend, 20.0 - bend)
	var nock := Vector2(top.x - 13.0 * _draw_strength + sin(_recoil * 110.0) * 16.0 * _recoil, 0.0)

	draw_polyline(PackedVector2Array([top, nock, bottom]), Color("f4ecd8"), 1.8, true)
	var stave := PackedVector2Array()
	for i: int in 13:
		var along := i / 6.0 - 1.0
		stave.append(Vector2(lerpf(grip.x, top.x, along * along), top.y * -along))
	draw_polyline(stave, CartoonDraw.INK, 8.0, true)
	draw_polyline(stave, LEATHER.lightened(0.15), 4.0, true)
	if _armed:
		CartoonDraw.arrow(self, nock + Vector2(38.0, 0.0), 0.0)
	CartoonDraw.limb(self, Vector2(7.0, 4.0), grip + Vector2(-3.0, 1.0), 6.0, STEEL)
	CartoonDraw.shape(self, CartoonDraw.ellipse(grip, Vector2(5.0, 5.0), 14), STEEL, 2.5)
	if _draw_strength > 0.0:
		CartoonDraw.shape(self, CartoonDraw.ellipse(nock, Vector2(5.0, 5.0), 14), STEEL, 2.5)


func _draw_cape(chest: Vector2) -> void:
	var forward := _velocity.x * _facing / _full_speed
	var lift := clampf(-_velocity.y / 520.0, -1.0, 1.0)
	var wave := sin(_clock * 7.0) * (2.0 + 3.0 * absf(forward))
	var tip := chest + Vector2(-13.0 - 15.0 * maxf(forward, 0.0) + wave * 0.4, 22.0 - 8.0 * absf(forward) + 12.0 * lift - 7.0 * _crouch)
	CartoonDraw.shape(self, PackedVector2Array([
		chest + Vector2(4.0, -8.0),
		chest + Vector2(-10.0, -9.0),
		chest + Vector2(-17.0, 4.0) + Vector2(wave * 0.3, 0.0),
		tip + Vector2(-7.0, wave * 0.4),
		tip + Vector2(6.0, 2.0),
		chest + Vector2(2.0, 10.0),
	]), CAPE)


func _draw_leg(hip: Vector2, swing: float, lift: float) -> void:
	var foot := Vector2(hip.x + swing * 13.0, -5.0 - maxf(lift, 0.0) * 8.0)
	if not _grounded:
		# Tuck while rising, reach for the floor while falling.
		var fall := clampf(_velocity.y / 500.0, -1.0, 1.0)
		foot = hip + Vector2(signf(hip.x) * 4.0 - 3.0 * fall, 9.0 + 3.0 * fall)
	CartoonDraw.limb(self, hip, foot, 7.0, STEEL_DARK)
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(foot + Vector2(-6.0, -4.0), Vector2(15.0, 9.0)), 4.0), LEATHER, 2.5)


func _draw_arm(shoulder: Vector2, swing: float, color: Color) -> void:
	var hand := shoulder + Vector2(swing * 11.0 + 2.0, 12.0 - absf(swing) * 3.0)
	if not _grounded:
		hand = shoulder + Vector2(signf(shoulder.x) * 9.0, -6.0 if _velocity.y > 0.0 else 7.0)
	CartoonDraw.limb(self, shoulder, hand, 6.0, color)
	CartoonDraw.shape(self, CartoonDraw.ellipse(hand, Vector2(5.0, 5.0), 14), STEEL, 2.5)


func _draw_head(center: Vector2) -> void:
	# Plume, trailing behind the motion.
	var sway := clampf(_velocity.x * _facing / _full_speed, -1.0, 1.0) * 6.0 + sin(_clock * 5.0) * 1.5
	CartoonDraw.shape(self, PackedVector2Array([
		center + Vector2(2.0, -17.0),
		center + Vector2(-3.0 - sway * 0.4, -29.0),
		center + Vector2(-14.0 - sway, -31.0),
		center + Vector2(-22.0 - sway, -21.0),
		center + Vector2(-13.0 - sway * 0.4, -21.0),
		center + Vector2(-8.0, -14.0),
	]), CAPE)

	CartoonDraw.shape(self, CartoonDraw.ellipse(center, Vector2(20.0, 19.0)), STEEL)
	draw_arc(center, 15.0, PI * 1.05, PI * 1.45, 10, Color(1.0, 1.0, 1.0, 0.75), 3.0, true)
	CartoonDraw.shape(self, CartoonDraw.rounded_rect(Rect2(center + Vector2(-7.0, -7.0), Vector2(26.0, 18.0)), 8.0), SKIN, 2.5)
	draw_line(center + Vector2(-19.0, -8.0), center + Vector2(19.0, -8.0), GOLD, 4.5)

	# Eyes follow the aim; they widen while falling and blink at rest.
	var look := Vector2(cos(_aim) * _facing, sin(_aim)) * 2.2
	var blink := 0.12 if fmod(_clock, 3.4) > 3.27 else 1.0
	var wide := 1.25 if not _grounded and _velocity.y > 250.0 else 1.0
	for x: float in [2.0, 12.0]:
		var eye := center + Vector2(x, 0.5)
		CartoonDraw.shape(self, CartoonDraw.ellipse(eye, Vector2(3.9, 5.2 * blink) * wide, 16), Color.WHITE, 1.5)
		if blink == 1.0:
			draw_circle(eye + look, 2.1, CartoonDraw.INK, true, -1.0, true)
	if wide > 1.0:
		draw_circle(center + Vector2(8.0, 8.0), 2.4, CartoonDraw.INK, true, -1.0, true)
	else:
		draw_arc(center + Vector2(8.0, 5.0), 3.6, 0.3, PI - 0.3, 8, CartoonDraw.INK, 1.8, true)
