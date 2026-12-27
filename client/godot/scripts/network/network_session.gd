class_name NetworkSession
extends Node
## Connection to one online room. The only script that talks to the Colyseus SDK.

signal joined
## reason is a translation key.
signal join_failed(reason: String)
signal left(reason: String)
signal state_changed
signal notice(reason: String)
## Things that happened during one server tick, for effects. See MatchEvent in shared/types.
signal events_received(tick: int, events: Array)
## A line of room chat: slot, name and text.
signal chat_received(line: Dictionary)
## Ids of achievements completed by the match that just ended.
signal achievements_unlocked(ids: Array)
signal connection_dropped
signal connection_restored

const ROOM := "arena"
const JOIN_TIMEOUT := 8.0
const PING_INTERVAL := 1.0
const RELEASE_DELAY := 5.0
## Colyseus closes with this code after an intentional leave.
const CONSENTED := 4000
## Its code for people without a valid account, on servers that ask for one.
const AUTH_FAILED := 525

var rtt_ms := 0.0
## Tracked here because Room.connected of SDK 0.18.10 collides with Object.is_connected in Godot 4.8.
var is_online := false

## One per address, kept until the game closes: freeing a client of SDK 0.18.10 sometimes blocks the
## whole game for two seconds.
static var _clients: Dictionary[String, Colyseus.Client] = {}

var _room: Colyseus.Room
var _joining := false
## Counts attempts, so an answer that comes after giving up is ignored.
var _attempt := 0
var _join_elapsed := 0.0
var _ping_elapsed := 0.0
var _protocol := GameData.protocol()


## `room` may hold a title and a password.
func create_room(server_url: String, profile: Dictionary, settings: Dictionary = {}, room_options: Dictionary = {}) -> void:
	var options := profile.merged(room_options)
	options["settings"] = settings
	_enter(server_url, "create/" + ROOM, options)


func join_room(server_url: String, code: String, profile: Dictionary, password: String = "") -> void:
	var options := profile.duplicate()
	if not password.is_empty():
		options["password"] = password
	_enter(server_url, "joinById/" + code.strip_edges().to_upper().uri_encode(), options)


## Rooms open on a server: {"version", "rooms"}, see server/src/rooms/room-list.ts.
func fetch_rooms(server_url: String) -> WebRequest.Reply:
	return await WebRequest.send(self, HTTPClient.METHOD_GET, WebRequest.address(server_url) + "/rooms", JOIN_TIMEOUT)


func leave() -> void:
	if _room != null:
		_room.leave()
	_close()


func room() -> Colyseus.Room:
	return _room


func code() -> String:
	return _room.get_id() if _room != null else ""


func session_id() -> String:
	return _room.get_session_id() if _room != null else ""


## Null until the first state arrives. Fetch it again instead of keeping entities around: they are
## replaced after a reconnection.
func state() -> ArenaState:
	return _room.state as ArenaState if _room != null else null


func me() -> ArenaState.PlayerState:
	var current := state()
	return current.players.get(session_id()) if current != null else null


func is_host() -> bool:
	var current := state()
	return current != null and current.hostId == session_id()


func settings() -> Dictionary:
	var current := state()
	if current == null or current.settings.is_empty():
		return {}
	return JSON.parse_string(current.settings)


func send_input(seq: int, buttons: int, aim: float) -> void:
	_send("input", {"seq": seq, "buttons": buttons, "aim": aim})


func send_profile(profile: Dictionary) -> void:
	_send("profile", profile)


func send_ready(ready_to_play: bool) -> void:
	_send("ready", ready_to_play)


func send_team(team: int) -> void:
	_send("team", team)


func send_settings(patch: Dictionary) -> void:
	_send("settings", patch)


func send_start() -> void:
	_send("start")


func send_chat(text: String) -> void:
	_send("chat", text)


## How much of the match this client has loaded, from 0 to 100.
func send_loading(percent: int) -> void:
	_send("loading", percent)


func send_return_to_lobby() -> void:
	_send("lobby")


## Asks for a seat and takes it. SDK 0.18.10 could do both at once, but it drops the path of the address
## (wss://host/rangers) and would ask the wrong site.
func _enter(server_url: String, request: String, options: Dictionary) -> void:
	leave()
	_joining = true
	_join_elapsed = 0.0
	_attempt += 1
	var attempt := _attempt
	var url := "%s/matchmake/%s" % [WebRequest.address(server_url), request]
	var seat := await WebRequest.send(self, HTTPClient.METHOD_POST, url, JOIN_TIMEOUT, options)
	if attempt != _attempt or not _joining:
		return
	if not seat.body.has("sessionId"):
		_fail_join(_reason(int(seat.body.get("code", 0)), str(seat.body.get("error", ""))))
		return
	if not _clients.has(server_url):
		_clients[server_url] = Colyseus.Client.new(server_url)
	seat.body["publicAddress"] = server_url.get_slice("://", 1).trim_suffix("/")
	_attach(_clients[server_url].consume_seat_reservation(seat.body))


## The SDK may still be inside one of the room's callbacks, or closing its socket on another
## thread, so rooms are released a little later instead of being freed here.
func _close() -> void:
	if _room != null:
		var keep: Array = [_room]
		get_tree().create_timer(RELEASE_DELAY).timeout.connect(keep.clear)
	_room = null
	_joining = false
	is_online = false
	rtt_ms = 0.0


func _attach(room_handle: Colyseus.Room) -> void:
	if room_handle == null:
		_fail_join("error.unreachable")
		return
	_room = room_handle
	_room.set_state_type(ArenaState)
	# Bound to the room so late signals from a room we already left are ignored.
	_room.joined.connect(_on_joined.bind(_room))
	_room.state_changed.connect(_on_state_changed.bind(_room))
	_room.message_received.connect(_on_message.bind(_room))
	_room.error.connect(_on_error.bind(_room))
	_room.left.connect(_on_left.bind(_room))
	_room.dropped.connect(_on_dropped.bind(_room))
	_room.reconnected.connect(_on_reconnected.bind(_room))


func _process(delta: float) -> void:
	if _joining:
		_join_elapsed += delta
		if _join_elapsed > JOIN_TIMEOUT:
			_fail_join("error.unreachable")
	elif is_online:
		_ping_elapsed += delta
		if _ping_elapsed >= PING_INTERVAL:
			_ping_elapsed = 0.0
			_send("ping", Time.get_ticks_msec())


func _send(message: String, payload: Variant = null) -> void:
	if is_online:
		_room.send_message(_protocol["messages"][message], payload)


func _fail_join(reason: String) -> void:
	if not _joining:
		return
	_close()
	join_failed.emit(reason)


func _on_joined(source: Colyseus.Room) -> void:
	if source == _room:
		is_online = true
		_ping_elapsed = PING_INTERVAL


func _on_state_changed(source: Colyseus.Room) -> void:
	if source != _room:
		return
	if _joining:
		if state().protocolVersion != int(_protocol["version"]):
			var outdated := _room
			_fail_join("error.version")
			outdated.leave()
			return
		_joining = false
		joined.emit()
	state_changed.emit()


func _on_message(type: Variant, data: Variant, source: Colyseus.Room) -> void:
	if source != _room:
		return
	if type == _protocol["serverMessages"]["pong"]:
		var sample := float(Time.get_ticks_msec() - int(data))
		rtt_ms = sample if rtt_ms == 0.0 else lerpf(rtt_ms, sample, 0.3)
	elif type == _protocol["serverMessages"]["notice"]:
		notice.emit("notice.%s" % data)
	elif type == _protocol["serverMessages"]["events"]:
		events_received.emit(int(data["tick"]), data["events"])
	elif type == _protocol["serverMessages"]["chat"]:
		chat_received.emit(data)
	elif type == _protocol["serverMessages"]["unlocked"]:
		achievements_unlocked.emit(data)


func _on_error(code_number: int, message: String, source: Colyseus.Room) -> void:
	if source == _room and _joining:
		_fail_join(_reason(code_number, message))


## Translation key for a refusal of the server.
static func _reason(code_number: int, message: String) -> String:
	var text := message.to_lower()
	if code_number == AUTH_FAILED:
		return "error.login"
	if "password" in text:
		return "error.password"
	if "not found" in text or "invalid" in text:
		return "error.room_not_found"
	if "locked" in text or "full" in text:
		return "error.room_full"
	return "error.unreachable"


func _on_left(code_number: int, _reason: String, source: Colyseus.Room) -> void:
	if source != _room:
		return
	if _joining:
		_fail_join("error.unreachable")
		return
	_close()
	left.emit("" if code_number == CONSENTED else "error.connection_lost")


func _on_dropped(_code: int, _reason: String, source: Colyseus.Room) -> void:
	if source == _room:
		is_online = false
		connection_dropped.emit()


func _on_reconnected(source: Colyseus.Room) -> void:
	if source == _room:
		is_online = true
		connection_restored.emit()
