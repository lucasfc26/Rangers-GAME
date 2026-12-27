extends "res://tests/online_tests.gd"
## The way people really play: from the platform, on an address with a path, where an account is required.

const LAUNCH_TOKEN := "launch-token-for-tests-only"

var _reasons: Array[String] = []


func _run() -> void:
	Net.join_failed.connect(func(reason: String) -> void: _reasons.append(reason))
	OS.unset_environment("MASEL_LAUNCH_TOKEN")
	await Account.join_options()
	_check(Account.needs_platform, "opened directly, the game knows it has to come from the platform")
	Net.create_room(Settings.server_url, {"name": "Stranger"})
	await _until("the server to refuse a stranger", func() -> bool: return _reasons.size() == 1)
	_check(_reasons == ["error.login"], "the refusal is explained: %s" % str(_reasons))

	OS.set_environment("MASEL_LAUNCH_TOKEN", "a-launch-token-that-expired")
	await Account.join_options()
	_check(Account.needs_platform, "an expired launch token is noticed")

	OS.set_environment("MASEL_LAUNCH_TOKEN", LAUNCH_TOKEN)
	var profile := await Account.join_options()
	_check(not Account.needs_platform and profile.has("token"), "the platform's token opens an account")
	Net.create_room(Settings.server_url, profile, {}, {"title": "Sala da Ana", "password": "segredo"})
	await _until("the room", func() -> bool: return Net.me() != null)
	_check(Net.state().title == "Sala da Ana" and Net.state().hasPassword, "the room has its name and password")
	var listed := await Net.fetch_rooms(Settings.server_url)
	_check(listed.ok() and listed.body["rooms"].size() == 1 and listed.body["rooms"][0]["code"] == Net.code(), "everyone sees the room: %s" % str(listed.body))

	var friend := _session()
	friend.join_failed.connect(func(reason: String) -> void: _reasons.append(reason))
	friend.join_room(Settings.server_url, Net.code(), profile, "chute")
	await _until("a wrong password to fail", func() -> bool: return _reasons.size() == 2)
	_check(_reasons[1] == "error.password", "a wrong password is explained: %s" % str(_reasons))
	friend.join_room(Settings.server_url, Net.code(), profile, "segredo")
	await _until("the friend", func() -> bool: return friend.me() != null)

	# The SDK only reconnects connections that lasted a while.
	await get_tree().create_timer(5.5).timeout
	Net.room().drop()
	await _until("the friend to notice the drop", func() -> bool: return not friend.state().players[Net.session_id()].connected)
	await _until("the reconnection on the same address", func() -> bool:
		return Net.is_online and friend.state().players[Net.session_id()].connected
	, 15.0)
	friend.leave()
	Net.leave()
