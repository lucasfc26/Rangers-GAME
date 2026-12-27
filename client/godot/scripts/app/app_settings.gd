class_name AppSettings
extends Node
## Autoload "Settings": preferences stored on this computer, plus the interface language.

const PATH := "user://settings.cfg"
const SECTION := "player"
## The project keeps its first name, ARROW CHAOS, because the folder of saved settings follows it.
const WINDOW_TITLE := "RANGERS – Battle Arena"
const TRANSLATIONS := "res://assets/UI/translations.json"
const LOCAL_SERVER := "ws://localhost:2567"
const STORE_SERVER := "wss://games.maselcorp.com.br/rangers"
## A file with this name beside the game sets the address for people who never chose one.
const SERVER_FILE := "server.txt"
## Key in the file and property here, for everything stored as it is.
const SAVED: Dictionary[String, StringName] = {
	"name": &"player_name", "character": &"character", "fullscreen": &"fullscreen", "music_volume": &"music_volume",
	"effects_volume": &"effects_volume", "interface_volume": &"interface_volume", "music_on": &"music_on",
	"effects_on": &"effects_on", "frame_limit": &"frame_limit", "particles": &"particles", "screen_shake": &"screen_shake",
}
## What "Restore defaults" brings back: sound and graphics, not who you are or where you play.
const PREFERENCES: Dictionary[StringName, Variant] = {
	&"music_volume": 0.6, &"effects_volume": 0.8, &"interface_volume": 0.7, &"music_on": true, &"effects_on": true,
	&"fullscreen": false, &"frame_limit": 0, &"particles": true, &"screen_shake": true,
}

## Tests run with --sandbox: nothing is read from or written to this player's own files.
var sandboxed := "--sandbox" in OS.get_cmdline_user_args()
var player_name := ""
var character := "knight"
var server_url := default_server()
var language := ""
var fullscreen := false
## 0 to 1.
var music_volume := 0.6
var effects_volume := 0.8
var interface_volume := 0.7
var music_on := true
var effects_on := true
## Frames per second; 0 is as fast as the screen.
var frame_limit := 0
var particles := true
var screen_shake := true
## Address given with --server for this run only.
var _given_server := ""
## What the player had chosen before it.
var _chosen_server := ""


func _enter_tree() -> void:
	_load_translations()
	server_url = _packaged_server()
	load_from_disk()
	# Um localhost gravado antes nao pode ficar no jogo baixado da loja.
	if not OS.has_feature("editor") and is_local_server(server_url):
		server_url = default_server()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--server="):
			_given_server = argument.trim_prefix("--server=")
			_chosen_server = server_url
			server_url = _given_server
	if _given_server.is_empty() and not OS.get_environment("MASEL_LAUNCH_TOKEN").is_empty():
		server_url = STORE_SERVER


func _ready() -> void:
	apply()


func load_from_disk() -> void:
	var file := ConfigFile.new()
	if sandboxed or file.load(PATH) != OK:
		language = "pt_BR" if OS.get_locale_language() == "pt" else "en"
		return
	language = file.get_value(SECTION, "language", "en")
	server_url = file.get_value(SECTION, "server_url", server_url)
	for key: String in SAVED:
		set(SAVED[key], file.get_value(SECTION, key, get(SAVED[key])))


func save() -> void:
	if sandboxed:
		return
	var file := ConfigFile.new()
	file.set_value(SECTION, "language", language)
	var address := _chosen_server if server_url == _given_server else server_url
	if address != _packaged_server():
		file.set_value(SECTION, "server_url", address)
	for key: String in SAVED:
		file.set_value(SECTION, key, get(SAVED[key]))
	file.save(PATH)


func apply() -> void:
	TranslationServer.set_locale(language)
	Engine.max_fps = frame_limit
	if DisplayServer.get_name() != "headless":
		get_window().title = WINDOW_TITLE
		get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func restore_defaults() -> void:
	for property: StringName in PREFERENCES:
		set(property, PREFERENCES[property])
	apply()
	Sound.apply_volumes()
	save()


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save()


func _packaged_server() -> String:
	var path := OS.get_executable_path().get_base_dir().path_join(SERVER_FILE)
	return normalize_server_url(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else default_server()


## What the server needs to know about this player.
func profile() -> Dictionary:
	return {"name": player_name, "character": character}


## Accepts what people actually type: "example.com", "192.168.0.5:2567", "https://…".
static func normalize_server_url(text: String) -> String:
	var url := text.strip_edges().trim_suffix("/")
	if url.is_empty():
		return default_server()
	if url.begins_with("http://") or url.begins_with("https://"):
		return url.replace("http", "ws")
	if url.begins_with("ws://") or url.begins_with("wss://"):
		return url
	return ("ws://" if ":" in url or url.is_valid_ip_address() or url == "localhost" else "wss://") + url


## O editor fala com o servidor desta maquina. O jogo exportado entra pelo endereco da loja.
static func default_server() -> String:
	return LOCAL_SERVER if OS.has_feature("editor") else STORE_SERVER


static func is_local_server(url: String) -> bool:
	var host := url.get_slice("://", 1).get_slice("/", 0).get_slice(":", 0)
	return host == "localhost" or host == "127.0.0.1"


func _load_translations() -> void:
	var texts := GameData.read_json(TRANSLATIONS)
	for locale: String in texts:
		var translation := Translation.new()
		translation.locale = locale
		for key: String in texts[locale]:
			translation.add_message(key, texts[locale][key])
		TranslationServer.add_translation(translation)
