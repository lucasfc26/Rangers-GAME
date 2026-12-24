class_name EliminationFeed
extends VBoxContainer
## Short messages about who was eliminated, how and by whom.

const LIFETIME := 5.0
const MAX_LINES := 5


func _init() -> void:
	add_theme_constant_override(&"separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add_line(text: String) -> void:
	var line := UiKit.banner(text, 18)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(line)
	if get_child_count() > MAX_LINES:
		get_child(0).queue_free()
	var tween := line.create_tween()
	tween.tween_interval(LIFETIME)
	tween.tween_property(line, "modulate:a", 0.0, 0.5)
	tween.tween_callback(line.queue_free)
