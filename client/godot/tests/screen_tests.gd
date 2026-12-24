extends "res://tests/online_tests.gd"
## Goes through the real screens, from the first one to a rematch, with a friend on the same server.

var _friend: NetworkSession


func _run() -> void:
	# From here on scenes change under the test instead of replacing it.
	var title: Node = (load(Scenes.TITLE) as PackedScene).instantiate()
	get_tree().root.add_child(title)
	get_tree().current_scene = title
	await get_tree().create_timer(0.3).timeout
	var key := InputEventKey.new()
	key.keycode = KEY_G
	key.pressed = true
	Input.parse_input_event(key)
	await _until("a key to open the menu", func() -> bool: return _screen() is MainMenu)

	(_screen() as MainMenu)._create_room()
	await _until("the room", func() -> bool: return _screen() is Lobby)
	_friend = _session()
	_friend.join_room(Settings.server_url, Net.code(), {"name": "Friend"})
	await _until("the friend", func() -> bool: return _friend.me() != null)
	Net.send_settings({"map": "proving_grounds"})
	var lobby := _screen() as Lobby
	lobby._characters._cards["mage"].pressed.emit()
	await _until("the friend to see the chosen character", func() -> bool:
		return _friend.state().players[Net.session_id()].character == "mage"
	)
	_friend.send_ready(true)
	await _until("readiness", func() -> bool: return Net.state().players[_friend.session_id()].ready)
	lobby._act()
	await _load_match()
	await _lose()
	await _until("the results", func() -> bool: return Net.state().phase == "results")
	var mine := await Account.fetch_mine()
	_check(mine.ok() and mine.body["achievements"].size() == GameData.achievements().size(), "the account lists every achievement")
	_check(int(mine.body["statistics"]["wins"]) == 1, "the win is saved")
	_check((await Account.wear_title("first_win")).ok(), "a completed achievement gives its title")
	_check(not (await Account.wear_title("champion")).ok(), "an open one does not")

	Net.send_start()
	await _load_match()
	_friend.leave()
	await _until("the results of the rematch", func() -> bool: return Net.state().phase == "results")
	Net.send_return_to_lobby()
	await _until("the room again", func() -> bool: return _screen() is Lobby)
	(_screen() as Lobby)._leave()
	await _until("the menu again", func() -> bool: return _screen() is MainMenu)


func _screen() -> Node:
	return get_tree().current_scene


func _load_match() -> void:
	await _until("the loading screen", func() -> bool: return _screen() is LoadingScreen)
	_check(_friend.state().players[Net.session_id()].loading < 100, "loading starts from the beginning")
	await _until("the friend to see that loading finished", func() -> bool:
		return _friend.state().players[Net.session_id()].loading == 100
	)
	_check(_screen() is LoadingScreen, "nobody starts before everyone has loaded")
	_friend.send_loading(100)
	await _until("the match", func() -> bool: return _screen() is MatchScene and Net.state().phase == "playing")


## The friend walks off the arena.
func _lose() -> void:
	var seq := 0
	while Net.state().phase == "playing" and seq < 600:
		seq += 1
		_friend.send_input(seq, PlayerButtons.RIGHT, 0.0)
		await get_tree().physics_frame
