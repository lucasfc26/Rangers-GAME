class_name RulesPanel
extends VBoxContainer
## Match rules built from the shared setting definitions, so every server setting has a control.
## Only the arena is missing: it has its own screen, MapSelect.

signal changed(patch: Dictionary)

var _controls: Dictionary[String, Control] = {}


func _ready() -> void:
	var group := ""
	for definition: Dictionary in GameData.match_config()["settings"]:
		if definition["key"] == "map":
			continue
		if definition["group"] != group:
			group = definition["group"]
			var heading := UiKit.heading(tr("group.%s" % group), 24, UiKit.RED.darkened(0.15))
			add_child(heading)
		add_child(_row(definition))


func _row(definition: Dictionary) -> Control:
	var key: String = definition["key"]
	var row := HBoxContainer.new()
	var title := UiKit.label(tr("setting.%s" % key), 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var control: Control
	match definition["type"]:
		"bool":
			var toggle := CheckButton.new()
			toggle.toggled.connect(func(on: bool) -> void: changed.emit({key: on}))
			control = toggle
		"enum":
			var options := OptionButton.new()
			options.add_theme_font_size_override(&"font_size", 19)
			for option: String in definition["options"]:
				options.add_item(tr("%s.%s" % [key, option]))
			options.item_selected.connect(func(index: int) -> void:
				changed.emit({key: definition["options"][index]})
			)
			control = options
		"int":
			control = _stepper(key, definition)
	_controls[key] = control
	row.add_child(control)
	return row


func _stepper(key: String, definition: Dictionary) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	var value := UiKit.heading("", 21)
	value.custom_minimum_size.x = 56
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for direction: int in [-1, 1]:
		var step := UiKit.button("−" if direction < 0 else "+", func() -> void:
			var next := clampi(
				int(box.get_meta(&"value", 0)) + direction * int(definition["step"]),
				int(definition["min"]), int(definition["max"])
			)
			changed.emit({key: next})
		)
		step.custom_minimum_size = Vector2(44, 40)
		if direction > 0:
			box.add_child(value)
		box.add_child(step)
	box.set_meta(&"label", value)
	return box


func show_settings(settings: Dictionary, editable: bool) -> void:
	for definition: Dictionary in GameData.match_config()["settings"]:
		var key: String = definition["key"]
		if not settings.has(key) or not _controls.has(key):
			continue
		var control := _controls[key]
		match definition["type"]:
			"bool":
				(control as CheckButton).set_pressed_no_signal(settings[key])
				(control as CheckButton).disabled = not editable
			"enum":
				(control as OptionButton).select((definition["options"] as Array).find(settings[key]))
				(control as OptionButton).disabled = not editable
			"int":
				control.set_meta(&"value", int(settings[key]))
				(control.get_meta(&"label") as Label).text = str(int(settings[key]))
				for child: Node in control.get_children():
					if child is Button:
						(child as Button).disabled = not editable
