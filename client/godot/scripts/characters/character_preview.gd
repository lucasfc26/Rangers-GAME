class_name CharacterPreview
extends Control
## A character's full illustration inside an interface, breathing, dancing or cheering.

var character_scale := 1.6
var faces_left := false

var _art: CharacterArt
var _gesture := CharacterView.Gesture.NONE
var _clock := randf() * 2.0


func _init(size_in_pixels: Vector2 = Vector2(150, 128), scale_factor: float = 1.6) -> void:
	custom_minimum_size = size_in_pixels
	character_scale = scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_character(id: String, gesture: CharacterView.Gesture = CharacterView.Gesture.NONE) -> void:
	_art = CharacterArt.named(id)
	_gesture = gesture


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


func _draw() -> void:
	if _art == null:
		return
	# Never taller or wider than the space given.
	var drawn := _art.portrait_rect
	var fit := minf(character_scale, minf(size.x / drawn.size.x, (size.y - 6.0) / drawn.size.y))
	var side := -1.0 if faces_left else 1.0
	var feet := Vector2(size.x / 2.0 - drawn.get_center().x * fit * side, size.y - 4.0)
	var stretch := 0.012 * sin(_clock * 3.0)
	var tilt := 0.0
	if _gesture != CharacterView.Gesture.NONE:
		var beat := absf(sin(_clock * 6.0))
		var height := 9.0 if _gesture == CharacterView.Gesture.VICTORY else 4.0
		feet.y -= height * beat
		stretch = 0.05 * (beat - 0.5)
		tilt = 0.05 * sin(_clock * 6.0)
	draw_set_transform(feet, tilt, Vector2((1.0 - stretch) * side, 1.0 + stretch) * fit)
	draw_texture_rect(_art.portrait, drawn, false)
