class_name CharacterPreview
extends Control
## An idle, animated character inside an interface.

var character_scale := 1.6

var _view := CharacterView.new()
var _body := PlayerBody.new()


func _init(size_in_pixels: Vector2 = Vector2(150, 128), scale_factor: float = 1.6) -> void:
	custom_minimum_size = size_in_pixels
	character_scale = scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.grounded = true
	add_child(_view)


func show_character(id: String, color: Color, gesture: CharacterView.Gesture = CharacterView.Gesture.NONE) -> void:
	_view.setup(id, color)
	_view.gesture = gesture


func _process(delta: float) -> void:
	_view.position = Vector2(size.x / 2.0, size.y - 6.0)
	_view.scale = Vector2.ONE * character_scale
	_view.pose(_body, true, 0.0, delta)
