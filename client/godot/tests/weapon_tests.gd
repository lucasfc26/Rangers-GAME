extends "res://tests/online_tests.gd"
## Throws a special weapon and drops through a platform with the real controls and 120 ms of latency.
## npm run test:weapons uses a server that starts every match with a weapon in hand.


func _run() -> void:
	Net.create_room(Settings.server_url, {"name": "Me", "character": "knight"}, {"map": "proving_grounds", "impactDestruction": false, "timeDestruction": false, "environmentalEvents": false})
	await _until("the room", func() -> bool: return Net.me() != null)
	Net.room().set_latency(120, 20)
	var friend := _session()
	friend.join_room(Settings.server_url, Net.code(), {"name": "Friend"})
	await _until("the friend", func() -> bool: return friend.me() != null)
	friend.send_ready(true)
	await _until("readiness", func() -> bool: return Net.state().players.has(friend.session_id()) and Net.state().players[friend.session_id()].ready)
	await _begin(Net)
	await _until("loading", func() -> bool: return Net.state().phase == "loading" and friend.state().phase == "loading")
	Net.send_loading(100)
	friend.send_loading(100)
	await _until("the countdown", func() -> bool: return Net.state().phase == "countdown")
	var game: MatchScene = (load(Scenes.MATCH) as PackedScene).instantiate()
	add_child(game)
	await _until("the start", func() -> bool: return Net.state().phase == "playing")

	var arrows := game.arrows
	_check(arrows.has_weapon() and arrows.is_armed(), "the match starts with a weapon and an arrow")
	await _until("the screen to say how to throw", func() -> bool: return game._hud._throw_hint.visible)
	var target := game.predictor.body.feet() + Vector2(100, -250)
	_mouse(target, true)
	await _physics_ticks(15)
	_check(arrows.aiming_throw and arrows.charge() == 0.0, "the attack button aims the weapon, not the bow")
	_check(game._throw_preview.visible and not game._preview.visible, "the path of the weapon is shown")
	_mouse(target, false)
	await _physics_ticks(2)
	_check(not arrows.has_weapon() and arrows.is_armed(), "the weapon leaves at once and the arrow stays")
	_mouse(target, true)
	await _physics_ticks(4)
	_check(arrows.charge() > 0.0, "the bow draws right after, before the server answers")
	await _until("the server to throw it", func() -> bool: return Net.me().weapon == 0)
	await _physics_ticks(20)
	_check(arrows.charge() > 0.2 and not arrows.has_weapon(), "the bow is still drawn afterwards")
	_mouse(target, false)
	await _until("the arrow to fly", func() -> bool:
		return friend.state().arrows.all(func(a: ArenaState.ArrowState) -> bool: return a.holder != Net.me().slot)
	)

	Net.leave()
	friend.leave()
	game.queue_free()
