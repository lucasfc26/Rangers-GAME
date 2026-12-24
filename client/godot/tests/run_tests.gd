extends Node
## Headless client tests: npm run test:client. Exits non-zero when anything fails.

const TOLERANCE := 1e-6
const TIME_LIMIT := 120.0

var _failures: Array[String] = []
var _checks := 0


func _ready() -> void:
	get_tree().create_timer(TIME_LIMIT).timeout.connect(func() -> void:
		printerr("FAIL the tests did not finish; a script error above usually explains why")
		get_tree().quit(1)
	)
	# Headless windows become 64x64 on the first frame, which would distort mouse positions.
	await get_tree().process_frame
	get_tree().root.size = Vector2i(1600, 900)
	_test_protocol_buttons()
	_test_movement_matches_server()
	_test_combat_matches_server()
	_test_terrain_matches_server()
	_test_preview_matches_flight()
	_test_character_art()
	_check(await _test_practice_scene() == true, "the practice scene test ran to the end")
	for failure: String in _failures:
		printerr("FAIL ", failure)
	print("%d checks, %d failures" % [_checks, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() and _checks > 0 else 1)


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
	return condition


func _test_protocol_buttons() -> void:
	var expected := {
		"left": PlayerButtons.LEFT,
		"right": PlayerButtons.RIGHT,
		"jump": PlayerButtons.JUMP,
		"crouch": PlayerButtons.CROUCH,
		"sprint": PlayerButtons.SPRINT,
		"attack": PlayerButtons.ATTACK,
		"interact": PlayerButtons.INTERACT,
		"throw": PlayerButtons.THROW,
		"discard": PlayerButtons.DISCARD,
		"taunt": PlayerButtons.TAUNT,
	}
	var buttons: Dictionary = GameData.protocol()["buttons"]
	_check(buttons.size() == expected.size(), "button count matches the protocol")
	for button: String in expected:
		_check(int(buttons.get(button, -1)) == expected[button], "button '%s' matches the protocol" % button)


## Replays every input recorded by the authoritative server simulation.
func _test_movement_matches_server() -> void:
	var fixture := GameData.read_json("res://tests/fixtures/movement_traces.json")
	var map := GameData.arena_map(fixture["mapId"])
	var config := GameData.movement_config()
	for trace: Dictionary in fixture["traces"]:
		_replay(trace, map, config)


func _replay(trace: Dictionary, map: ArenaMap, config: MovementConfig) -> void:
	var rules := MovementRules.create(
		trace["rules"]["doubleJump"], trace["rules"]["sprint"], trace["rules"]["speedScale"]
	)
	rules.gravity_scale = trace["rules"]["gravityScale"]
	rules.wind = trace["rules"]["wind"]
	var simulation := MovementSimulation.new(map, config, rules)
	var body := PlayerBody.at(map.spawns[int(trace["spawn"])])
	var samples: Array = trace["samples"]
	var expected_events: Array = trace["events"]
	var events: Array = []
	var next_sample := 0
	var tick := 0
	for run: Array in trace["inputs"]:
		for i: int in int(run[1]):
			tick += 1
			var mask := simulation.step(body, int(run[0]), 0.0)
			if mask != 0:
				events.append([float(tick), float(mask)])
			if next_sample < samples.size() and tick == int(samples[next_sample][0]):
				if not _check(_matches(body, samples[next_sample]), "trace '%s' diverges from the server at tick %d" % [trace["name"], tick]):
					return
				next_sample += 1
	_check(next_sample == samples.size(), "trace '%s' compared every sample" % trace["name"])
	_check(events == expected_events, "trace '%s' has the server's events" % trace["name"])


func _matches(body: PlayerBody, sample: Array) -> bool:
	var actual: Array[float] = [
		sample[0], body.x, body.y, body.vx, body.vy,
		float(body.grounded), float(body.crouching), float(body.jumps_used), float(body.alive),
	]
	return _nearly_equal(actual, sample)


func _nearly_equal(actual: Array[float], expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for i: int in actual.size():
		if absf(actual[i] - float(expected[i])) > TOLERANCE:
			return false
	return true


## Replays the server's four-player fights: positions, charge, arrow ownership and every event.
func _test_combat_matches_server() -> void:
	var fixture := GameData.read_json("res://tests/fixtures/combat_traces.json")
	var spawns: Array[Vector2] = []
	for spawn: Dictionary in fixture["spawns"]:
		spawns.append(Vector2(spawn["x"], spawn["y"]))
	for trace: Dictionary in fixture["traces"]:
		_replay_combat(trace, fixture, spawns)


func _replay_combat(trace: Dictionary, fixture: Dictionary, spawns: Array[Vector2]) -> void:
	var rules := MovementRules.create(trace["doubleJump"], false)
	rules.gravity_scale = trace["gravityScale"]
	rules.wind = trace["wind"]
	var simulation := ArenaSimulation.new(
		GameData.arena_map(fixture["mapId"]), GameData.movement_config(), GameData.arrow_config(), rules
	)
	var timelines: Array[Array] = []
	for id: int in spawns.size():
		simulation.give_starting_arrow(simulation.add_player(id, spawns[id]))
		var timeline: Array = []
		for run: Array in trace["inputs"][id]:
			for i: int in int(run[2]):
				timeline.append(run)
		timelines.append(timeline)

	var respawn_every := int(fixture["respawnEvery"])
	var sample_every := int(fixture["sampleEvery"])
	var samples: Array = trace["samples"]
	var events: Array = []
	for tick: int in range(1, samples.size() * sample_every + 1):
		for player: Combatant in simulation.players:
			if not player.body.alive and tick % respawn_every == 0:
				player.body = PlayerBody.at(spawns[player.id])
			player.input_buttons = int(timelines[player.id][tick - 1][0])
			player.input_aim = timelines[player.id][tick - 1][1]
		for event: ArenaEvent in simulation.step():
			events.append([float(tick), float(event.type), float(event.player), float(event.arrow)])
		if tick % sample_every == 0:
			var actual: Array[float] = []
			for player: Combatant in simulation.players:
				actual.append_array([player.body.x, player.body.y, float(player.charge_ticks)])
			for arrow: ArenaArrow in simulation.arrows:
				actual.append_array([float(arrow.phase), float(arrow.holder), arrow.x, arrow.y, arrow.vx, arrow.vy])
			if not _check(_nearly_equal(actual, samples[tick / sample_every - 1]), "combat trace %d diverges by tick %d" % [trace["seed"], tick]):
				return
	_check(events == trace["events"], "combat trace %d has the server's events" % trace["seed"])


## Damaged arenas must collide exactly like the server's.
func _test_terrain_matches_server() -> void:
	var fixture := GameData.read_json("res://tests/fixtures/terrain_traces.json")
	for entry: Dictionary in fixture["cases"]:
		var map := GameData.arena_map(entry["mapId"])
		_check(map.cells.size() == str(entry["terrain"]).length(), "%s breaks into the server's pieces" % map.id)
		map.apply_damage(entry["terrain"])
		var actual: Array = map.platforms.map(func(p: ArenaMap.Platform) -> Array:
			return [p.x, p.y, p.w, p.h, "solid" if p.solid else "oneway", p.material])
		_check(actual == entry["platforms"], "%s collides like the server when damaged" % map.id)


## The preview must end exactly where a real arrow with the same aim and charge ends.
func _test_preview_matches_flight() -> void:
	var map := GameData.arena_map("proving_grounds")
	for charge: int in [1, 30, 72]:
		for degrees: int in range(-180, 180, 10):
			var simulation := ArenaSimulation.new(
				map, GameData.movement_config(), GameData.arrow_config(), MovementRules.new()
			)
			var player := simulation.add_player(0, map.spawns[4])
			var arrow := simulation.give_starting_arrow(player)
			# Out of the way of the shooter's own arrow, so only terrain matters.
			player.input_aim = deg_to_rad(degrees)
			player.input_buttons = PlayerButtons.ATTACK
			for i: int in charge:
				simulation.step()
			var preview := simulation.preview_shot(player)
			player.input_buttons = 0
			simulation.step()
			player.body = PlayerBody.at(Vector2(1500, 760))
			var types: Array[int] = []
			var path := PackedVector2Array([arrow.tip()])
			while arrow.phase == ArenaArrow.Phase.FLYING:
				for event: ArenaEvent in simulation.step():
					types.append(event.type)
				path.append(arrow.tip())
			var label := "preview at %d degrees with charge %d" % [degrees, charge]
			var struck := types.has(ArenaEvent.Type.STRUCK_PLATFORM)
			if types.has(ArenaEvent.Type.STRUCK_PLAYER):
				continue
			_check(preview.hits_platform == struck, label + " predicts whether terrain is hit")
			_check(preview.points.size() == path.size() + 1, label + " has the flight's length")
			var end := preview.points[-1]
			_check(end.distance_to(path[-1]) <= ArenaSimulation.WALL_CLEARANCE + 0.01, label + " ends at the impact")


## Plays the real practice scene through the input map.
func _test_practice_scene() -> bool:
	var scene: PackedScene = load("res://scenes/prototype/practice_arena.tscn")
	var game: PracticeArena = scene.instantiate()
	add_child(game)
	await _ticks(5)
	await _test_scene_movement(game)
	if not await _test_scene_combat(game):
		return false

	game.player.body.x = 620.0
	game.player.body.y = 800.0
	game.player.body.grounded = false
	await _ticks(30)
	_check(not game.player.body.alive, "falling past the boundary eliminates")
	_check(game.simulation.arrow_held_by(0) == null, "falling gives up the arrow")
	await _ticks(90)
	_check(game.player.body.alive and game.player.body.grounded, "the player respawns")
	game.queue_free()
	await get_tree().process_frame
	return true


func _test_scene_movement(game: PracticeArena) -> void:
	var start_x := game.player.body.x
	Input.action_press(&"move_right")
	await _ticks(20)
	Input.action_release(&"move_right")
	_check(game.player.body.x > start_x + 40.0, "holding move_right moves the character right")
	await _ticks(15)
	_check(game.player.body.vx == 0.0, "the character stops when input is released")

	_check(await _count_jumps(game) == 2, "two jumps with double jump enabled")
	(game.get_node("Hud") as PracticeHud)._double_jump.button_pressed = false
	_check(not game.rules.double_jump, "the HUD switch changes the rule")
	_check(await _count_jumps(game) == 1, "one jump with double jump disabled")


func _test_scene_combat(game: PracticeArena) -> bool:
	var preview: AimPreview = game.get_node("AimPreview")
	game.player.body = PlayerBody.at(Vector2(1300, 670))
	_mouse_button(true, Vector2(150, 120))
	await _ticks(10)
	_check(game.player.charge_ticks == 0, "clicking the HUD panel does not draw the bow")
	_mouse_button(false, Vector2(150, 120))
	await _ticks(3)

	# The target stands on the ground to the right of this ledge.
	_mouse_button(true, Vector2(1470, 690))
	await _ticks(40)
	_check(game.player.charge_ticks > 30, "holding the mouse button charges the bow")
	_check(absf(game.player.body.aim - Vector2(170.0, 53.6).angle()) < 0.01, "the bow aims at the mouse")
	_check(preview.visible, "the trajectory is shown while charging")
	var own := game.simulation.arrow_held_by(0)
	_mouse_button(false, Vector2(1470, 690))
	await _ticks(3)
	_check(game.shots == 1 and own.phase == ArenaArrow.Phase.FLYING, "releasing the button fires the arrow")
	_check(not preview.visible, "the trajectory disappears after the shot")
	await _ticks(60)
	_check(game.hits == 1, "the arrow hits the target")
	_check(own.phase == ArenaArrow.Phase.RESTING, "the arrow falls next to the target")

	_mouse_button(true, Vector2(800, 100))
	await _ticks(10)
	_mouse_button(false, Vector2(800, 100))
	await _ticks(3)
	_check(game.shots == 1, "nothing is fired without an arrow")

	game.player.body = PlayerBody.at(Vector2(own.x, own.y))
	await _ticks(5)
	_check(own.holder == -1, "touching an arrow does not collect it")
	await _tap_interact()
	_check(own.holder == 0, "the interact key collects the arrow")

	var spare := game.simulation.arrows[1]
	game.player.body = PlayerBody.at(Vector2(spare.x, spare.y))
	await _tap_interact()
	_check(spare.holder == -1 and own.holder == 0, "a second arrow cannot be collected")

	# Shooting the ground plays the sound of what was hit.
	game.player.body = PlayerBody.at(Vector2(1300, 670))
	await _ticks(3)
	_mouse_button(true, Vector2(1300, 890))
	await _ticks(5)
	_mouse_button(false, Vector2(1300, 890))
	await _ticks(20)
	_check(game.shots == 2 and own.phase == ArenaArrow.Phase.RESTING, "an arrow shot at the ground stays there")
	return true


## Every character that can be chosen has all the parts its animations use.
func _test_character_art() -> void:
	for id: String in GameData.match_config()["characters"]:
		var art := CharacterArt.named(id)
		for part: StringName in [&"head", &"body", &"leg_back", &"leg_front", &"arm", &"hand", &"bow"]:
			_check(art.has(part) and art.has(StringName(part + "_rim")), "%s has %s" % [id, part])
		for part: StringName in [&"eyes_shut", &"eyes_hurt", &"eyes_out"]:
			_check(art.has(part), "%s has %s" % [id, part])
		_check(art.portrait != null, "%s has a portrait" % id)


func _tap_interact() -> void:
	Input.action_press(&"interact")
	await _ticks(3)
	Input.action_release(&"interact")
	await _ticks(3)


func _mouse_button(pressed: bool, at: Vector2) -> void:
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


func _count_jumps(game: PracticeArena) -> int:
	var jumps := 0
	for attempt: int in 3:
		var before := game.player.body.vy
		Input.action_press(&"jump")
		await _ticks(2)
		if game.player.body.vy < before - 100.0:
			jumps += 1
		Input.action_release(&"jump")
		await _ticks(12)
	await _ticks(90)
	return jumps


func _ticks(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame
