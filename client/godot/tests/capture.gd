extends Node
## Visual check: walks through every screen with seven scripted friends and saves screenshots.
## node tools/online.mjs res://tests/capture.tscn, plus "--out=<folder>" (default user://shots)
## and "--part=menus" or "--part=match" for one half.

var _out := "user://shots"
var _part := ""
var _friends: Array[NetworkSession] = []
var _seq := 0


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
		elif argument.begins_with("--part="):
			_part = argument.trim_prefix("--part=")
	DirAccess.make_dir_recursive_absolute(_out)
	Settings.player_name = "Lucas"
	Settings.language = "pt_BR"
	TranslationServer.set_locale("pt_BR")
	if _part != "match":
		await _menus()
	if _part != "menus":
		await _online()
	get_tree().quit()


func _menus() -> void:
	var title := _show(Scenes.TITLE)
	await _shoot("00_title", 0.8)
	title.free()
	var menu := _show(Scenes.MAIN_MENU)
	await _shoot("01_menu", 0.6)
	menu._open_rooms()
	await _rooms(menu._page)
	menu._page.leave()
	for page: Array in [
		["03_character", CharacterPage, []], ["04_achievements", AchievementsPage, []],
		["05_statistics", StatisticsPage, ["ranking", "recent"]], ["06_settings", SettingsPage, ["controls", "account"]],
	]:
		var shown: Page = page[1].new()
		menu._open_page(shown)
		await _shoot(page[0], 0.6)
		for tab: String in page[2]:
			shown._show(tab)
			await _shoot("%s_%s" % [page[0], tab], 0.15)
		shown.leave()
	menu.free()
	var practice := _show(Scenes.PRACTICE)
	await _shoot("07_practice", 0.6)
	practice.free()
	await _guest()


## The choice of the arena as seen by someone who is not the host.
func _guest() -> void:
	var host := NetworkSession.new()
	add_child(host)
	host.create_room(Settings.server_url, {"name": "Fernanda"}, {"map": "wildwood"})
	await _until(func() -> bool: return host.me() != null)
	Net.join_room(Settings.server_url, host.code(), {"name": "Lucas"})
	await _until(func() -> bool: return Net.me() != null)
	Net.send_ready(true)
	await _until(func() -> bool: return host.state().players.size() == 2 and host.state().players[Net.session_id()].ready)
	host.send_start()
	await _until(func() -> bool: return Net.state().phase == "maps")
	var arenas := _show(Scenes.MAP_SELECT)
	await _shoot("09g_maps_guest", 0.6)
	arenas.free()
	Net.leave()
	host.leave()
	host.queue_free()


## The list with other people's rooms, and the windows over it.
func _rooms(page: RoomsPage) -> void:
	await _shoot("02_rooms_empty", 0.8)
	var hosts: Array[NetworkSession] = []
	for room: Array in [
		["Bia", {"map": "neon_city", "mode": "chaos"}, {"title": "Só os brabos"}], ["Caio", {"map": "castle_ruins", "maxPlayers": 4}, {}],
		["Duda", {"map": "volcanic_crater", "mode": "team_battle"}, {"title": "Treino do clã", "password": "x"}],
		["Edu", {"map": "wildwood", "mode": "survival"}, {}], ["Gabi", {"map": "skyfall"}, {"title": "MMMMMMMMMMMMMMMMMMMMMMMMMMMM"}],
	]:
		var host := NetworkSession.new()
		add_child(host)
		host.create_room(Settings.server_url, {"name": room[0]}, room[1], room[2])
		await _until(func() -> bool: return host.me() != null)
		hosts.append(host)
	var guest := NetworkSession.new()
	add_child(guest)
	guest.join_room(Settings.server_url, hosts[0].code(), {"name": "Hugo"})
	await _until(func() -> bool: return guest.me() != null)
	guest.send_ready(true)
	await _until(func() -> bool: return hosts[0].state().players.has(guest.session_id()) and hosts[0].state().players[guest.session_id()].ready)
	hosts[0].send_start()
	await _until(func() -> bool: return hosts[0].state().phase == "maps")
	hosts[0].send_start()
	await page.refresh()
	await _shoot("02_rooms", 0.4)
	page._ask_new_room()
	await _shoot("02_rooms_new", 0.2)
	page._ask_password("X")
	await _shoot("02_rooms_password", 0.2)
	page._close_dialog()
	for session: NetworkSession in hosts + [guest]:
		session.leave()
		session.queue_free()


func _online() -> void:
	Net.create_room(Settings.server_url, await Account.join_options())
	await _until(func() -> bool: return Net.me() != null)
	var lobby := _show(Scenes.LOBBY)
	var names := ["Bia", "Caio", "Duda", "Edu", "Fernanda", "Gabi", "Hugo"]
	var characters: Array = GameData.match_config()["characters"]
	for i: int in 7:
		var friend := NetworkSession.new()
		add_child(friend)
		friend.join_room(Settings.server_url, Net.code(), {"name": names[i], "character": characters[i + 1]})
		_friends.append(friend)
		await _until(func() -> bool: return friend.me() != null)
		if i == 2:
			await _shoot("08_room_filling", 0.2)
	for friend: NetworkSession in _friends:
		friend.send_ready(friend != _friends[2])
	_friends[0].send_chat("Bora começar!")
	_friends[1].send_chat("[b]Vamos[/b] lá, quem falta?")
	await _shoot("09_room", 0.6)
	Net.send_start()
	await _shoot("09b_room_notice", 0.4)
	Net.send_settings({"mode": "team_battle"})
	await _shoot("09c_room_teams", 0.4)
	lobby._toggle_rules()
	await _shoot("09d_rules", 0.3)
	Net.send_settings({"mode": "last_standing"})
	lobby.free()
	_friends[2].send_ready(true)
	await _wait(0.3)
	Net.send_start()
	await _until(func() -> bool: return Net.state().phase == "maps")
	var arenas := _show(Scenes.MAP_SELECT)
	_friends[1].send_chat("Castelo!")
	await _shoot("09e_maps", 0.6)
	arenas._choose("neon_city")
	await _shoot("09f_maps_other", 0.4)
	arenas._choose("skyfall")
	await _until(func() -> bool: return Net.settings()["map"] == "skyfall")
	arenas.free()
	Net.send_start()
	await _until(func() -> bool: return Net.state().phase == "loading")
	var loading := _show(Scenes.LOADING)
	for i: int in _friends.size():
		_friends[i].send_loading(40 + 9 * i)
	await _shoot("10_loading", 0.4)
	await _shoot("10b_loading_done", 1.0)
	loading.free()
	for friend: NetworkSession in _friends:
		friend.send_loading(100)
	await _until(func() -> bool: return Net.state().phase == "countdown")
	var game := _show(Scenes.MATCH)
	await _shoot("11_countdown", 0.8)
	await _until(func() -> bool: return Net.state().phase == "playing")
	await _play(game)


func _play(game: Node) -> void:
	Input.action_press(&"move_right")
	await _shoot("12_match", 1.2)
	Input.action_release(&"move_right")
	await _shoot("13_fight", 1.5)
	await _measure_frames()
	Input.action_press(&"throw")
	await _shoot("14_throw_aim", 0.4)
	Input.action_release(&"throw")
	await _shoot("15_thrown", 0.25)
	await _shoot("16_crates", 2.0)
	game._hud.toggle_menu()
	await _shoot("18_pause", 0.3)
	game._hud.toggle_menu()
	_attack(true)
	await _shoot("17_aim", 0.9)
	_attack(false)
	for friend: NetworkSession in _friends:
		friend.leave()
	await _until(func() -> bool: return Net.state().phase == "results")
	await _shoot("19_results", 0.4)
	game.free()
	await Account.wear_title("full_house")
	for entry: Array in [["20_achievements_done", AchievementsPage.new()], ["21_statistics_played", StatisticsPage.new()]]:
		add_child(entry[1])
		await _shoot(entry[0], 0.6)
		entry[1].free()
	Net.leave()
	Net.create_room(Settings.server_url, await Account.join_options())
	await _until(func() -> bool: return Net.me() != null)
	_show(Scenes.LOBBY)
	await _shoot("22_room_title", 0.6)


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
