class_name AppSettings
extends Node
## Autoload "Settings": preferences stored on this computer, plus the interface language.

const PATH := "user://settings.cfg"
const SECTION := "player"
const TRANSLATIONS := "res://assets/UI/translations.json"
const DEFAULT_SERVER := "ws://localhost:2567"
## A file with this name beside the game sets the address for people who never chose one.
const SERVER_FILE := "server.txt"

var player_name := ""
var character := "knight"
var server_url := DEFAULT_SERVER
var language := ""
var fullscreen := false
## 0 to 1.
var music_volume := 0.6
var effects_volume := 0.8
var interface_volume := 0.7


func _enter_tree() -> void:
	_load_translations()
	server_url = _packaged_server()
	load_from_disk()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--server="):
			server_url = argument.trim_prefix("--server=")


func _ready() -> void:
	apply()


func load_from_disk() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		language = "pt_BR" if OS.get_locale_language() == "pt" else "en"
		return
	player_name = file.get_value(SECTION, "name", player_name)
	character = file.get_value(SECTION, "character", character)
	server_url = file.get_value(SECTION, "server_url", server_url)
	language = file.get_value(SECTION, "language", "en")
	fullscreen = file.get_value(SECTION, "fullscreen", fullscreen)
	music_volume = file.get_value(SECTION, "music_volume", music_volume)
	effects_volume = file.get_value(SECTION, "effects_volume", effects_volume)
	interface_volume = file.get_value(SECTION, "interface_volume", interface_volume)


func save() -> void:
	var file := ConfigFile.new()
	file.set_value(SECTION, "name", player_name)
	file.set_value(SECTION, "character", character)
	if server_url != _packaged_server():
		file.set_value(SECTION, "server_url", server_url)
	file.set_value(SECTION, "language", language)
	file.set_value(SECTION, "fullscreen", fullscreen)
	file.set_value(SECTION, "music_volume", music_volume)
	file.set_value(SECTION, "effects_volume", effects_volume)
	file.set_value(SECTION, "interface_volume", interface_volume)
	file.save(PATH)


func apply() -> void:
	TranslationServer.set_locale(language)
	if DisplayServer.get_name() != "headless":
		get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save()


func _packaged_server() -> String:
	var path := OS.get_executable_path().get_base_dir().path_join(SERVER_FILE)
	return normalize_server_url(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else DEFAULT_SERVER


## What the server needs to know about this player.
func profile() -> Dictionary:
	return {"name": player_name, "character": character}


## Accepts what people actually type: "example.com", "192.168.0.5:2567", "https://…".
static func normalize_server_url(text: String) -> String:
	var url := text.strip_edges().trim_suffix("/")
	if url.is_empty():
		return DEFAULT_SERVER
	if url.begins_with("http://") or url.begins_with("https://"):
		return url.replace("http", "ws")
	if url.begins_with("ws://") or url.begins_with("wss://"):
		return url
	return ("ws://" if ":" in url or url.is_valid_ip_address() or url == "localhost" else "wss://") + url


func _load_translations() -> void:
	var texts := GameData.read_json(TRANSLATIONS)
	for locale: String in texts:
		var translation := Translation.new()
		translation.locale = locale
		for key: String in texts[locale]:
			translation.add_message(key, texts[locale][key])
		TranslationServer.add_translation(translation)
