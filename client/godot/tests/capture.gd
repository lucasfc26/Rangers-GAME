extends Node
## Visual check: walks through every screen with seven scripted friends and saves screenshots.
## node tools/online.mjs res://tests/capture.tscn, plus "--out=<folder>" (default user://shots).

var _out := "user://shots"
var _friends: Array[NetworkSession] = []
var _seq := 0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	Settings.player_name = "Lucas"
	TranslationServer.set_locale("pt_BR")
	await _screens()
	get_tree().quit()


func _screens() -> void:
	var menu := _show(Scenes.MAIN_MENU)
	await _shoot("01_menu", 0.6)
	menu._show_play()
	await _shoot("01b_play", 0.2)
	menu._show_characters()
	await _shoot("01c_characters", 0.3)
	menu._show_statistics()
	await _shoot("01d_statistics", 0.8)
	menu._show_join()
	await _shoot("02_join", 0.3)
	menu._show_settings()
	await _shoot("03_settings", 0.3)
	menu.free()
	var practice := _show(Scenes.PRACTICE)
	await _shoot("03b_practice", 0.6)
	practice.free()

	Net.create_room(Settings.server_url, Settings.profile())
	await _until(func() -> bool: return Net.me() != null)
	var names := ["Bia", "Caio", "Duda", "Edu", "Fernanda", "Gabi", "Hugo"]
	var characters: Array = GameData.match_config()["characters"]
	for i: int in 7:
		var friend := NetworkSession.new()
		add_child(friend)
		friend.join_room(Settings.server_url, Net.code(), {"name": names[i], "character": characters[i + 1]})
		_friends.append(friend)
		await _until(func() -> bool: return friend.me() != null)
	for friend: NetworkSession in _friends:
		friend.send_ready(friend != _friends[2])
	var lobby := _show(Scenes.LOBBY)
	await _shoot("04_lobby", 0.6)
	lobby.free()
	_friends[2].send_ready(true)
	await _wait(0.3)
	Net.send_start()
	await _until(func() -> bool: return Net.state().phase == "countdown")
	var game := _show(Scenes.MATCH)
	await _shoot("05_countdown", 0.8)
	await _until(func() -> bool: return Net.state().phase == "playing")
	await _play(game)


func _play(_game: Node) -> void:
	Input.action_press(&"move_right")
	await _shoot("06_match", 1.2)
	Input.action_release(&"move_right")
	await _shoot("07_fight", 1.5)
	await _measure_frames()
	Input.action_press(&"throw")
	await _shoot("07b_throw_aim", 0.4)
	Input.action_release(&"throw")
	await _shoot("07c_thrown", 0.25)
	await _shoot("07d_crates", 2.0)
	_attack(true)
	await _shoot("08_aim", 0.9)
	_attack(false)
	for friend: NetworkSession in _friends:
		friend.leave()
	await _until(func() -> bool: return Net.state().phase == "results")
	await _shoot("09_results", 0.4)


func _physics_process(_delta: float) -> void:
	_seq += 1
	for i: int in _friends.size():
		if _friends[i].is_online:
			var buttons := (1 if (_seq / 40 + i) % 3 == 0 else 2) if (_seq / 40 + i) % 2 == 0 else 0
			if (_seq + i * 13) % 50 < 12:
				buttons |= 4
			if (_seq + i * 37) % 160 < 60:
				buttons |= PlayerButtons.ATTACK
			if _seq % 20 == i:
				buttons |= PlayerButtons.INTERACT
			if (_seq + i * 23) % 110 < 20:
				buttons |= PlayerButtons.THROW
			_friends[i].send_input(_seq, buttons, sin(_seq * 0.02 + i) * 3.0)


## How fast eight fighters are drawn when nothing limits the frame rate.
func _measure_frames() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var worst := 0.0
	var frames := 0
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec() - start < 2_000_000:
		await get_tree().process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
		frames += 1
	print("frame time: mean %.2f ms, worst %.2f ms" % [2000.0 / frames, worst])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)


func _attack(pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = Vector2(700, 300)
	click.global_position = click.position
	Input.parse_input_event(click)


func _show(path: String) -> Node:
	var scene := (load(path) as PackedScene).instantiate()
	add_child(scene)
	return scene


func _shoot(title: String, delay: float) -> void:
	await _wait(delay)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, title])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _until(condition: Callable) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			printerr("capture: gave up waiting")
			get_tree().quit(1)
			return
		await get_tree().process_frame
