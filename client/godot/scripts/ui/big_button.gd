class_name BigButton
extends Button
## A large drawn button with a title and a smaller line below it.

var _title: Label
var _subtitle: Label


static func create(title: String, subtitle: String, action: Callable, title_size: int = 36) -> BigButton:
	var result := BigButton.new()
	UiKit.dress(result, "button_start")
	result._title = UiKit.banner("", title_size)
	result._subtitle = UiKit.heading("", int(title_size * 0.52), Color("6b3d10"))
	result._subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result._subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override(&"separation", -4)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.add_child(result._title)
	rows.add_child(result._subtitle)
	result.add_child(rows)
	result.write(title, subtitle)
	result.pressed.connect(func() -> void: Sound.play_interface("ready"))
	result.pressed.connect(action)
	return result


func write(title: String, subtitle: String) -> void:
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = not subtitle.is_empty()
