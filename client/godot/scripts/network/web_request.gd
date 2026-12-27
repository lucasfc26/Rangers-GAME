class_name WebRequest
extends RefCounted
## One HTTP request with JSON in both directions.

class Reply:
	extends RefCounted
	## 0 when the server did not answer.
	var status := 0
	var body: Dictionary = {}

	func ok() -> bool:
		return status >= 200 and status < 300


## ws://… → http://…, wss://… → https://…
static func address(server_url: String) -> String:
	return server_url.replace("wss://", "https://").replace("ws://", "http://").trim_suffix("/")


## `owner` keeps the request alive: when it leaves the tree, the answer never comes.
static func send(
	owner: Node, method: HTTPClient.Method, url: String, timeout: float, body: Dictionary = {}, bearer: String = ""
) -> Reply:
	var http := HTTPRequest.new()
	http.timeout = timeout
	owner.add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not bearer.is_empty():
		headers.append("Authorization: Bearer " + bearer)
	var reply := Reply.new()
	var payload := "" if method == HTTPClient.METHOD_GET else JSON.stringify(body)
	if http.request(url, headers, method, payload) == OK:
		var result: Array = await http.request_completed
		if result[0] == HTTPRequest.RESULT_SUCCESS:
			var parsed: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
			if parsed is Dictionary:
				reply.status = result[1]
				reply.body = parsed
	http.queue_free()
	return reply
