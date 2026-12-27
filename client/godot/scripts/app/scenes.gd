class_name Scenes
extends RefCounted
## Paths of the top-level screens.

const TITLE := "res://scenes/menu/title_screen.tscn"
const MAIN_MENU := "res://scenes/menu/main_menu.tscn"
const LOBBY := "res://scenes/menu/lobby.tscn"
const MAP_SELECT := "res://scenes/menu/map_select.tscn"
const LOADING := "res://scenes/match/loading.tscn"
const MATCH := "res://scenes/match/match.tscn"
const PRACTICE := "res://scenes/prototype/practice_arena.tscn"

## Shown once by the main menu, for example after losing the connection. A translation key.
static var pending_message := ""
## The main menu opens the list of rooms at once, after leaving one.
static var back_to_rooms := false


static func open(from: Node, path: String) -> void:
	from.get_tree().change_scene_to_file.call_deferred(path)
