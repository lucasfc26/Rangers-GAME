extends Node
## Plays through a real server: npm run test:online starts one and runs this scene.

const TIME_LIMIT := 60.0

var _failures: Array[String] = []
var _checks := 0
## Longest time between two frames while playing, in milliseconds.
var _longest_frame := 0
var _last_frame := 0


func _ready() -> void:
	get_tree().create_timer(TIME_LIMIT).timeout.connect(func() -> void:
		_check(false, "the online tests finished in time")
		_finish()
	)
	await get_tree().process_frame
	get_tree().root.size = Vector2i(1600, 900)
	await _run()
	_finish()


func _run() -> void:
	await _test_errors()
	await _test_room_for_eight()
	await _test_match_with_latency()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _last_frame > 0:
		_longest_frame = maxi(_longest_frame, now - _last_frame)
	_last_frame = now


func _finish() -> void:
	_check(_longest_frame < 1500, "the game never freezes (longest frame %d ms)" % _longest_frame)
	print("longest frame: %d ms" % _longest_frame)
	for failure: String in _failures:
		printerr("FAIL ", failure)
	print("%d online checks, %d failures" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
	return condition


func _until(what: String, condition: Callable, seconds: float = 8.0) -> bool:
	print("… ", what)
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			var state := Net.state()
			var seen := "phase %s, tick %d, countdown %d" % [state.phase, state.tick, state.countdown] if state != null else "no room"
			return _check(false, "waited for %s (%s, online %s)" % [what, seen, Net.is_online])
		await get_tree().process_frame
	return _check(true, what)


## The host's two clicks: from the room to the arenas, and into the match.
func _begin(host: NetworkSession) -> void:
	host.send_start()
	await _until("the choice of the arena", func() -> bool: return host.state().phase == "maps")
	host.send_start()


func _session() -> NetworkSession:
	var session := NetworkSession.new()
	add_child(session)
	return session


func _test_errors() -> void:
	var session := _session()
	var reasons: Array[String] = []
	session.join_failed.connect(func(reason: String) -> void: reasons.append(reason))
	session.join_room(Settings.server_url, "ZZZZZ", {"name": "Lost"})
	await _until("a wrong code to fail", func() -> bool: return reasons.size() == 1)
	_check(reasons == ["error.room_not_found"], "a wrong code is explained: %s" % str(reasons))
	session.queue_free()


func _test_room_for_eight() -> void:
	var host := _session()
	host.create_room(Settings.server_url, {"name": "Host", "character": "mage"})
	await _until("the host to join", func() -> bool: return host.me() != null)
	_check(host.code().length() == 5, "the room has a short code")
	_check(host.is_host(), "the creator is the host")
	_check(host.me().character == "mage", "the chosen character arrives")
	var guests: Array[NetworkSession] = []
	for i: int in 7:
		var guest := _session()
		guest.join_room(Settings.server_url, host.code().to_lower(), {"name": "Guest %d" % i})
		guests.append(guest)
	await _until("eight players to see each other", func() -> bool:
		return guests.all(func(g: NetworkSession) -> bool: return g.state() != null and g.state().players.size() == 8)
	)
	var ninth := _session()
	var reasons: Array[String] = []
	ninth.join_failed.connect(func(reason: String) -> void: reasons.append(reason))
	ninth.join_room(Settings.server_url, host.code(), {"name": "Ninth"})
	await _until("the ninth player to be refused", func() -> bool: return reasons.size() == 1)
	_check(reasons == ["error.room_full"], "a full room is explained: %s" % str(reasons))

	var heard: Array[Dictionary] = []
	guests[6].chat_received.connect(func(line: Dictionary) -> void: heard.append(line))
	host.send_chat("  hello   there ")
	await _until("the chat message", func() -> bool: return heard.size() == 1)
	_check(heard[0]["text"] == "hello there" and heard[0]["name"] == "Host", "chat says who wrote what: %s" % str(heard))

	host.send_settings({"sprint": true, "speedScale": 110, "map": "proving_grounds"})
	await _until("everyone to see the new rules", func() -> bool:
		return guests.all(func(g: NetworkSession) -> bool: return g.settings()["speedScale"] == 110 and g.settings()["sprint"])
	)
	for guest: NetworkSession in guests:
		guest.send_ready(true)
	await _until("everyone to be ready", func() -> bool:
		return host.state().players.values().filter(func(p: ArenaState.PlayerState) -> bool: return p.ready).size() == 7
	)
	await _begin(host)
	await _until("everyone to start loading", func() -> bool:
		return guests.all(func(g: NetworkSession) -> bool: return g.state().phase == "loading")
	)
	for session: NetworkSession in guests + [host]:
		session.send_loading(100)
	await _until("the match to run for all eight", func() -> bool:
		return guests.all(func(g: NetworkSession) -> bool: return g.state().phase == "playing")
	)
	for session: NetworkSession in guests + [host]:
		session.leave()
		session.queue_free()


## Plays in the real match scene with 120 ms of extra latency and a connection drop.
func _test_match_with_latency() -> void:
	Net.create_room(Settings.server_url, {"name": "Me", "character": "knight"}, {"map": "proving_grounds"})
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

	# Prediction: the character answers at once, and the server agrees with it later.
	var start_x := game.predictor.body.x
	Input.action_press(&"move_right")
	await _physics_ticks(4)
	_check(game.predictor.body.x > start_x + 1.0, "movement starts before the server can answer")
	var worst := 0.0
	for i: int in 50:
		await get_tree().physics_frame
		worst = maxf(worst, game.predictor.last_correction)
	Input.action_press(&"jump")
	await _physics_ticks(20)
	Input.action_release(&"jump")
	Input.action_release(&"move_right")
	for i: int in 60:
		await get_tree().physics_frame
		worst = maxf(worst, game.predictor.last_correction)
	print("largest correction with ~120 ms latency: %.4f px, pending inputs: %d, rtt: %.0f ms" % [worst, game.predictor.pending_count(), Net.rtt_ms])
	_check(worst < 40.0, "prediction stays close to the server (worst %.2f px)" % worst)
	_check(Net.rtt_ms > 90.0, "latency is measured (%.0f ms)" % Net.rtt_ms)
	await _until("both sides to agree on the position", func() -> bool:
		var seen: ArenaState.PlayerState = friend.state().players[Net.session_id()]
		return absf(seen.x - game.predictor.body.x) < 0.01 and absf(seen.y - game.predictor.body.y) < 0.01
	)

	await _test_shot(game, friend)

	# Reconnection.
	var seat: int = Net.me().slot
	Net.room().drop()
	await _until("the friend to notice the drop", func() -> bool:
		return not friend.state().players[Net.session_id()].connected
	)
	await _until("the automatic reconnection", func() -> bool:
		var seen: ArenaState.PlayerState = friend.state().players.get(Net.session_id())
		return seen != null and seen.connected and Net.is_online
	, 15.0)
	_check(Net.me() != null and Net.me().slot == seat, "the same seat after reconnecting")
	var before := game.predictor.body.x
	Input.action_press(&"move_left")
	await _physics_ticks(20)
	Input.action_release(&"move_left")
	await _until("the server to follow after reconnecting", func() -> bool:
		return friend.state().players[Net.session_id()].x < before - 20.0
	)
	friend.leave()
	await _until("the results after everyone else left", func() -> bool: return Net.state().phase == "results")
	Net.leave()
	game.queue_free()


## The shot flies at once, lands where the server says, and everyone sees it.
func _test_shot(game: MatchScene, friend: NetworkSession) -> void:
	_check(game.arrows.is_armed(), "the match starts with an arrow in hand")
	# Steep enough to land: off a wall the arrow would drop, which the server handles.
	var target := game.predictor.body.feet() + Vector2(150, -200)
	_mouse(target, true)
	await _physics_ticks(25)
	_check(game.arrows.charge() > 0.2, "the bow charges at once")
	_mouse(target, false)
	await _physics_ticks(3)
	_check(not game.arrows.is_armed(), "the arrow leaves at once")
	var id := game.arrows.shot_in_flight()
	_check(id >= 0, "the shot is predicted")
	var landing := Vector2.INF
	while game.arrows.shot_in_flight() >= 0:
		var arrow := game.arrows.arrow(id)
		if arrow.phase == ArenaArrow.Phase.RESTING and landing == Vector2.INF:
			landing = arrow.tip()
		await get_tree().physics_frame
	var seen: ArenaState.ArrowState = friend.state().arrows[id]
	_check(landing.distance_to(Vector2(seen.x, seen.y)) < 0.1, "the shot lands where the server says (%s, server %s, holder %d, me at %s)" % [landing, Vector2(seen.x, seen.y), seen.holder, game.predictor.body.feet()])


func _mouse(at: Vector2, pressed: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = at
	click.global_position = at
	Input.parse_input_event(click)


func _physics_ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
