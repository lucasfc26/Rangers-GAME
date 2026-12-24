class_name AccountService
extends Node
## Autoload "Account": the guest account on the chosen server, for statistics and ranking.
## Optional everywhere: without the API people still play, only nothing is recorded.

const PATH := "user://accounts.cfg"
const SECTION := "tokens"
const TIMEOUT := 4.0


class Reply:
	extends RefCounted
	## 0 when the server did not answer.
	var status := 0
	var body: Dictionary = {}

	func ok() -> bool:
		return status >= 200 and status < 300


## The API sits beside the game: same address in production, the next port on a local server.
static func api_url(server_url: String) -> String:
	var url := server_url.replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/")
	var host_start := url.find("://") + 3
	var colon := url.rfind(":")
	if colon > host_start and url.substr(colon + 1).is_valid_int():
		url = "%s:%d" % [url.substr(0, colon), int(url.substr(colon + 1)) + 1]
	return url + "/api"


## Token for the current server, creating the account the first time. Empty when unavailable.
func token() -> String:
	var file := ConfigFile.new()
	file.load(PATH)
	var server := Settings.server_url
	var saved: String = file.get_value(SECTION, server.md5_text(), "")
	if not saved.is_empty():
		return saved
	var reply := await request(HTTPClient.METHOD_POST, "/accounts", Settings.profile())
	if not reply.ok():
		return ""
	file.set_value(SECTION, server.md5_text(), reply.body["token"])
	file.save(PATH)
	return reply.body["token"]


## Name and character of this player plus the account, as the game server expects them.
func join_options() -> Dictionary:
	var options := Settings.profile()
	var mine := await token()
	if not mine.is_empty():
		options["token"] = mine
		request(HTTPClient.METHOD_PATCH, "/me", Settings.profile(), mine)
	return options


## Profile, statistics and recent matches. Starts over if the server no longer knows the account.
func fetch_mine() -> Reply:
	var reply := await request(HTTPClient.METHOD_GET, "/me", {}, await token())
	if reply.status == 401:
		_forget()
		reply = await request(HTTPClient.METHOD_GET, "/me", {}, await token())
	return reply


func fetch_ranking() -> Reply:
	return await request(HTTPClient.METHOD_GET, "/ranking")


func _forget() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value(SECTION, Settings.server_url.md5_text(), null)
	file.save(PATH)


func request(method: HTTPClient.Method, path: String, body: Dictionary = {}, bearer: String = "") -> Reply:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not bearer.is_empty():
		headers.append("Authorization: Bearer " + bearer)
	var reply := Reply.new()
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	if http.request(api_url(Settings.server_url) + path, headers, method, payload) == OK:
		var result: Array = await http.request_completed
		if result[0] == HTTPRequest.RESULT_SUCCESS:
			var parsed: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
			if parsed is Dictionary:
				reply.status = result[1]
				reply.body = parsed
	http.queue_free()
	return reply
