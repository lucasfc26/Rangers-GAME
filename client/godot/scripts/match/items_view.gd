class_name ItemsView
extends Node2D
## Special weapons and supply crates of an online match.

const SPINNING: Array[String] = ["hammer", "axe", "boomerang", "bomb"]
const PREVIEW_TICKS := 150
const TICK := SnapshotClock.TICK

var _weapon_tracks: Dictionary[String, SnapshotTrack] = {}
var _crate_tracks: Dictionary[String, SnapshotTrack] = {}
var _my_slot := -1
var _render_time := 0.0
var _clock := 0.0
## Hitbox centre of the local player when they can act, otherwise infinitely far.
var _reach_from := Vector2.INF
var _hands_free := false


class WeaponLook:
	extends RefCounted
	var kind: int
	var phase: int
	var mine: bool
	var velocity: Vector2
	var lit: bool


func clear() -> void:
	_weapon_tracks.clear()
	_crate_tracks.clear()


func receive(state: ArenaState, my_slot: int) -> void:
	_my_slot = my_slot
	var time: float = state.tick * TICK
	_forget_missing(_weapon_tracks, state.weapons)
	_forget_missing(_crate_tracks, state.crates)
	for id: String in state.weapons:
		var weapon: ArenaState.WeaponState = state.weapons[id]
		var look := WeaponLook.new()
		look.kind = weapon.kind
		look.phase = weapon.phase
		look.mine = weapon.thrower == my_slot and weapon.phase == ArenaState.WeaponState.Phase.FLYING
		look.velocity = Vector2(weapon.vx, weapon.vy)
		look.lit = weapon.lit
		_track(_weapon_tracks, id).add(time, Vector2(weapon.x, weapon.y), look)
	for id: String in state.crates:
		var crate: ArenaState.CrateState = state.crates[id]
		_track(_crate_tracks, id).add(time, Vector2(crate.x, crate.y), int(crate.phase))


func _track(tracks: Dictionary[String, SnapshotTrack], id: String) -> SnapshotTrack:
	if not tracks.has(id):
		tracks[id] = SnapshotTrack.new()
	return tracks[id]


func _forget_missing(tracks: Dictionary[String, SnapshotTrack], present: Dictionary) -> void:
	for id: String in tracks.keys():
		if not present.has(id):
			tracks.erase(id)


func show_at(render_time: float, reach_from: Vector2, hands_free: bool, delta: float) -> void:
	_render_time = render_time
	_reach_from = reach_from
	_hands_free = hands_free
	_clock += delta
	queue_redraw()


func _draw() -> void:
	var reach := float(GameData.weapons_config()["pickupReach"]) + 34.0
	for track: SnapshotTrack in _crate_tracks.values():
		var crate := track.at(_render_time)
		if crate.data == ArenaState.CrateState.Phase.ANNOUNCED:
			_draw_arrival(crate.point.x)
			continue
		WeaponArt.crate(self, crate.point, crate.data == ArenaState.CrateState.Phase.FALLING, _clock)
		if crate.data == ArenaState.CrateState.Phase.LANDED and crate.point.distance_to(_reach_from + Vector2(0, 22)) < reach:
			CartoonDraw.key_prompt(self, crate.point + Vector2(0, -68.0 + 3.0 * sin(_clock * 5.0)), "E")
	for track: SnapshotTrack in _weapon_tracks.values():
		_draw_weapon(track, reach)


func _draw_weapon(track: SnapshotTrack, reach: float) -> void:
	var snapshot := track.at(_render_time)
	var at := snapshot.point
	# The local player's own throw is shown in the present, like their character.
	if (track.latest().data as WeaponLook).mine:
		snapshot = track.latest()
		var ahead := clampf(_render_time + SnapshotClock.INTERPOLATION_DELAY - snapshot.time, 0.0, 0.15)
		at = snapshot.point + (snapshot.data as WeaponLook).velocity * ahead
	var look: WeaponLook = snapshot.data
	var id: String = GameData.weapon_kind(look.kind)["id"]
	var burning := _clock if look.lit else 0.0
	if look.phase == ArenaState.WeaponState.Phase.FLYING:
		var angle := look.velocity.angle()
		if id in SPINNING:
			angle = _clock * (16.0 if look.velocity.x >= 0.0 else -16.0)
		var back := look.velocity.normalized()
		for i: int in 3:
			draw_circle(at - back * (16.0 + 13.0 * i), 7.0 - 2.0 * i, Color(1, 1, 1, 0.35 - 0.1 * i), true, -1.0, true)
		WeaponArt.weapon(self, id, at, angle, 1.0, burning)
		return
	var lying := at + Vector2(0, -13.0)
	if look.lit:
		WeaponArt.weapon(self, id, lying, 0.0, 1.0 + 0.08 * sin(_clock * 30.0), burning)
		return
	var pulse := 0.5 + 0.5 * sin(_clock * 5.0)
	draw_circle(lying, 27.0 + 3.0 * pulse, Color(1.0, 0.66, 0.3, 0.2 + 0.1 * pulse), true, -1.0, true)
	draw_arc(lying, 27.0 + 3.0 * pulse, 0.0, TAU, 32, Color(1.0, 0.72, 0.35, 0.85), 2.5, true)
	WeaponArt.weapon(self, id, lying, -0.5)
	if _hands_free and at.distance_to(_reach_from) < reach:
		CartoonDraw.key_prompt(self, lying + Vector2(0, -44.0 + 3.0 * sin(_clock * 5.0)), "E")


## Marker at the top of the screen where a crate is about to drop.
func _draw_arrival(x: float) -> void:
	var bob := 6.0 * absf(sin(_clock * 6.0))
	draw_dashed_line(Vector2(x, 130), Vector2(x, 260), Color(1.0, 0.85, 0.4, 0.55), 4.0, 14.0, true, true)
	WeaponArt.crate(self, Vector2(x, 122.0 + bob), false, _clock)
	CartoonDraw.shape(self, PackedVector2Array([Vector2(x - 14, 130 + bob), Vector2(x + 14, 130 + bob), Vector2(x, 148 + bob)]), UiKit.GOLD, 3.0)


## Where a weapon thrown now would fly, up to the first platform.
static func preview(map: ArenaMap, kind_index: int, from: Vector2, aim: float) -> ArenaSimulation.ShotPreview:
	var kind := GameData.weapon_kind(kind_index)
	var result := ArenaSimulation.ShotPreview.new()
	var at := from
	var velocity := Vector2.from_angle(aim) * float(kind["speed"])
	var out_ticks := int(kind.get("outTicks", 0))
	result.points.append(at)
	for tick: int in out_ticks if out_ticks > 0 else PREVIEW_TICKS:
		var next_velocity := velocity + Vector2(0, float(kind["gravity"]) * TICK)
		if out_ticks > 0:
			var progress := (tick + 1.0) / out_ticks
			var side := -1.0 if cos(aim) >= 0.0 else 1.0
			velocity = Vector2(float(kind["speed"]) * cos(progress * PI / 2.0), float(kind["curve"]) * sin(progress * PI) * side).rotated(aim)
			next_velocity = velocity
		var next := at + (velocity + next_velocity) / 2.0 * TICK
		var contact := SegmentPhysics.first_platform_contact(map.platforms, at.x, at.y, next.x, next.y)
		if contact != null:
			result.points.append(Vector2(contact.x, contact.y))
			result.hits_platform = true
			break
		at = next
		velocity = next_velocity
		result.points.append(at)
		if at.y > map.elimination_y:
			break
	return result
