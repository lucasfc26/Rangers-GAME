class_name AccountService
extends Node
## Autoload "Account": the guest account on the chosen server, for statistics and ranking.
## Optional everywhere: without the API people still play, only nothing is recorded.

const PATH := "user://accounts.cfg"
const SECTION := "tokens"
const TIMEOUT := 4.0

## The server only lets in people who came through its platform, and this game was opened without it.
var needs_platform := false

var _file: ConfigFile


## The API sits beside the game: same address in production, the next port on a local server.
static func api_url(server_url: String) -> String:
	var url := WebRequest.address(server_url)
	var host_start := url.find("://") + 3
	var colon := url.rfind(":")
	if colon > host_start and url.substr(colon + 1).is_valid_int():
		url = "%s:%d" % [url.substr(0, colon), int(url.substr(colon + 1)) + 1]
	return url + "/api"


## Token for the current server, creating the account the first time. Empty when unavailable.
func token() -> String:
	needs_platform = false
	var key := Settings.server_url.md5_text()
	var saved: String = _tokens().get_value(SECTION, key, "")
	if not saved.is_empty():
		return saved
	var launch := OS.get_environment("MASEL_LAUNCH_TOKEN").strip_edges()
	if not launch.is_empty():
		var entered := await request(HTTPClient.METHOD_POST, "/masel", {"token": launch, "character": Settings.character})
		if not entered.ok():
			needs_platform = entered.status in [401, 403]
			return ""
		_remember(key, entered.body["token"])
		var profile: Variant = entered.body.get("profile", {})
		if profile is Dictionary and Settings.player_name.is_empty():
			Settings.player_name = str(profile.get("name", ""))
		return str(entered.body["token"])
	var reply := await request(HTTPClient.METHOD_POST, "/accounts", Settings.profile())
	if not reply.ok():
		needs_platform = reply.status == 403
		return ""
	_remember(key, reply.body["token"])
	return reply.body["token"]


## Name and character of this player plus the account, as the game server expects them.
func join_options() -> Dictionary:
	var mine := await token()
	if not mine.is_empty():
		var known := await request(HTTPClient.METHOD_PATCH, "/me", Settings.profile(), mine)
		if known.status == 401:
			_forget()
			mine = await token()
	var options := Settings.profile()
	if not mine.is_empty():
		options["token"] = mine
	return options


## Profile, statistics and recent matches. Starts over if the server no longer knows the account.
func fetch_mine() -> WebRequest.Reply:
	var reply := await request(HTTPClient.METHOD_GET, "/me", {}, await token())
	if reply.status == 401:
		_forget()
		reply = await request(HTTPClient.METHOD_GET, "/me", {}, await token())
	return reply


## Wears the title of a completed achievement; empty takes it off.
func wear_title(id: String) -> WebRequest.Reply:
	return await request(HTTPClient.METHOD_PATCH, "/me", {"title": id}, await token())


## Whether the chosen server answers.
func is_server_up() -> bool:
	return (await request(HTTPClient.METHOD_GET, "/health")).ok()


func fetch_ranking() -> WebRequest.Reply:
	return await request(HTTPClient.METHOD_GET, "/ranking")


## Tokens by server. In a sandbox they only live in memory.
func _tokens() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		if not Settings.sandboxed:
			_file.load(PATH)
	return _file


func _remember(key: String, value: Variant) -> void:
	_tokens().set_value(SECTION, key, value)
	if not Settings.sandboxed:
		_file.save(PATH)


func _forget() -> void:
	_remember(Settings.server_url.md5_text(), null)


func request(method: HTTPClient.Method, path: String, body: Dictionary = {}, bearer: String = "") -> WebRequest.Reply:
	return await WebRequest.send(self, method, api_url(Settings.server_url) + path, TIMEOUT, body, bearer)
