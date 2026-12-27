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

	_friend = _session()
	(_screen() as MainMenu)._open_rooms()
	var rooms := (_screen() as MainMenu)._page as RoomsPage
	await _until("an empty list", func() -> bool: return rooms._message.text == tr("rooms.none"))
	_friend.create_room(Settings.server_url, {"name": "Friend"}, {}, {"title": "Locked", "password": "secret"})
	await _until("the friend's room in the list", func() -> bool: return rooms._rows.get_child_count() == 1)
	(rooms._rows.get_child(0) as RoomCard).button.pressed.emit()
	_check(rooms._dialog != null, "a room with a password asks for it")
	rooms._dialog.confirmed.emit("", "wrong")
	await _until("the refusal", func() -> bool: return rooms._toast._label.text == tr("error.password"))
	_friend.leave()
	await _until("the empty list again", func() -> bool: return rooms._rows.get_child_count() == 0)

	rooms._ask_new_room()
	rooms._dialog._title.text = "Test room"
	rooms._dialog._confirm()
	await _until("the room", func() -> bool: return _screen() is Lobby)
	_check((_screen() as Lobby)._title.text == "Test room", "the room shows its name")
	var list := await Net.fetch_rooms(Settings.server_url)
	_check(list.ok() and list.body["rooms"].size() == 1, "the new room is in the list")
	_friend.join_room(Settings.server_url, list.body["rooms"][0]["code"], {"name": "Friend"})
	await _until("the friend", func() -> bool: return _friend.me() != null)
	var lobby := _screen() as Lobby
	lobby._characters._cards["mage"].pressed.emit()
	await _until("the friend to see the chosen character", func() -> bool:
		return _friend.state().players[Net.session_id()].character == "mage"
	)
	_friend.send_ready(true)
	await _until("readiness", func() -> bool: return Net.state().players[_friend.session_id()].ready)
	lobby._act()
	await _choose_map()
	_check(Sound.mood() == SoundDirector.Mood.CALM, "the menus play the calm music")
	await _load_match()
	await _until("the fight music", func() -> bool: return Sound.mood() == SoundDirector.Mood.COMBAT and Sound._fight.playing)
	await _lose()
	await _until("the results", func() -> bool: return Net.state().phase == "results")
	var mine := await Account.fetch_mine()
	_check(mine.ok() and mine.body["achievements"].size() == GameData.achievements().size(), "the account lists every achievement")
	_check(int(mine.body["statistics"]["wins"]) == 1, "the win is saved")
	_check((await Account.wear_title("first_win")).ok(), "a completed achievement gives its title")
	_check(not (await Account.wear_title("champion")).ok(), "an open one does not")

	Net.send_start()
	await _load_match()
	await _until("the fight music again", func() -> bool: return Sound.mood() == SoundDirector.Mood.COMBAT and Sound._fight.playing)
	await _walk("the rematch")
	_friend.leave()
	await _until("the results of the rematch", func() -> bool: return Net.state().phase == "results")
	Net.send_return_to_lobby()
	await _until("the room again", func() -> bool: return _screen() is Lobby)
	(_screen() as Lobby)._leave()
	await _until("the list of rooms again", func() -> bool: return _screen() is MainMenu and (_screen() as MainMenu)._page is RoomsPage)
	rooms = (_screen() as MainMenu)._page
	rooms._enter_quickly()
	await _until("a new room, because none was open", func() -> bool: return _screen() is Lobby and Net.is_host())
	Net.leave()


func _screen() -> Node:
	return get_tree().current_scene


func _choose_map() -> void:
	await _until("the choice of the arena", func() -> bool: return _screen() is MapSelect)
	(_screen() as MapSelect)._back.pressed.emit()
	await _until("the characters again", func() -> bool: return _screen() is Lobby and Net.state().phase == "lobby")
	(_screen() as Lobby)._act()
	await _until("the arenas again", func() -> bool: return _screen() is MapSelect)
	var arenas := _screen() as MapSelect
	arenas._cards["proving_grounds"].pressed.emit()
	await _until("the friend to see the chosen arena", func() -> bool: return _friend.settings()["map"] == "proving_grounds")
	await _until("the mark on the card", func() -> bool: return arenas._cards["proving_grounds"]._check.visible and not arenas._cards["skyfall"]._check.visible)
	arenas._start.pressed.emit()


func _load_match() -> void:
	await _until("the loading screen", func() -> bool: return _screen() is LoadingScreen)
	_check(_friend.state().players[Net.session_id()].loading < 100, "loading starts from the beginning")
	await _until("the friend to see that loading finished", func() -> bool:
		return _friend.state().players[Net.session_id()].loading == 100
	)
	_check(_screen() is LoadingScreen, "nobody starts before everyone has loaded")
	_friend.send_loading(100)
	await _until("the match", func() -> bool: return _screen() is MatchScene and Net.state().phase == "playing")


## The server must follow the keys, not only the local prediction.
func _walk(when: String) -> void:
	var game := _screen() as MatchScene
	var from: float = _friend.state().players[Net.session_id()].x
	Input.action_press(&"move_left" if from > 800.0 else &"move_right")
	await _until("the server to move the character in " + when, func() -> bool:
		return absf(_friend.state().players[Net.session_id()].x - from) > 40.0
	, 3.0)
	_check(game.predictor.last_correction < 5.0, "the character does not shake in %s (%.1f px)" % [when, game.predictor.last_correction])
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")


## The friend walks off the arena.
func _lose() -> void:
	var seq := 0
	while Net.state().phase == "playing" and seq < 600:
		seq += 1
		_friend.send_input(seq, PlayerButtons.RIGHT, 0.0)
		await get_tree().physics_frame
