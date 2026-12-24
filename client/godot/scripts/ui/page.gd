class_name Page
extends Control
## A full screen with the illustrated frame, a title ribbon and ways out. Content goes into `body`.

signal closed

const FRAME := Rect2(62, 92, 1476, 782)
## Room for content, inside the frame and below the ribbon.
const BODY := Rect2(100, 172, 1400, 676)

var body := Control.new()

var _title: String


func _init(title: String) -> void:
	_title = title
	theme = UiKit.theme()
	size = Vector2(1600, 900)
	add_child(backdrop())
	add_child(UiKit.place(UiKit.panel(ArtBox.frame(UiKit.CREAM)), FRAME))
	add_child(GameLogo.create(Vector2(18, 8), 210))
	var ribbon := UiKit.plate("title_ribbon", title, 46, Color("fbe3ae"), 150.0)
	add_child(ribbon)
	ribbon.size = Vector2(maxf(ribbon.get_combined_minimum_size().x, 640.0), 124)
	ribbon.position = Vector2(800.0 - ribbon.size.x / 2.0, 34)
	add_child(UiKit.place(body, BODY))
	var close := UiKit.picture_button("close", leave, "")
	close.position = Vector2(1496, 66)
	add_child(close)
	var back := UiKit.picture_button("back", leave, "")
	back.position = Vector2(94, 122)
	add_child(back)


## Blurred floating islands, behind panels.
static func backdrop() -> TextureRect:
	var result := TextureRect.new()
	result.texture = load(ArtBox.FOLDER + "backdrop.png")
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.size = Vector2(1600, 900)
	return result


## A character looking in from a bottom corner.
func add_mascot(id: String, at_left: bool) -> void:
	var mascot := CharacterPreview.new(Vector2(190, 200), 3.0)
	mascot.show_character(id, CharacterView.Gesture.TAUNT)
	mascot.faces_left = not at_left
	add_child(UiKit.place(mascot, Rect2(Vector2(-6 if at_left else 1416, 706), Vector2(190, 200))))


func leave() -> void:
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()
