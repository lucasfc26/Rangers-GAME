class_name SettingsForm
extends HBoxContainer
## Sound and graphics, used by the settings page and the in-match menu. Changes apply at once.

const FRAME_LIMITS: Dictionary[int, String] = {30: "30", 60: "60", 120: "120", 0: "settings.unlimited"}


func _ready() -> void:
	add_theme_constant_override(&"separation", 18)
	var audio := section(self, "settings.audio")
	for bus: String in ["master", "music", "effects", "interface"]:
		_add_volume(audio, bus)
	var graphics := section(self, "settings.graphics")
	graphics.add_child(UiKit.label(tr("settings.frame_rate"), 20))
	graphics.add_child(_frame_limits())
	_add_toggle(graphics, "settings.fullscreen", Settings.fullscreen, func(_on: bool) -> void: Settings.toggle_fullscreen())
	for property: StringName in [&"particles", &"screen_shake"]:
		_add_toggle(graphics, "settings.%s" % property, Settings.get(property), func(on: bool) -> void:
			Settings.set(property, on)
			Settings.save()
		)


## A sand-colored box with a heading; returns the column to fill.
static func section(parent: Node, title: String) -> VBoxContainer:
	var panel := UiKit.panel(UiKit.box(UiKit.SAND, UiKit.SAND_DARK, 12, 2, 18))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 10)
	panel.add_child(rows)
	rows.add_child(UiKit.heading(TranslationServer.translate(title), 25))
	return rows


func _add_volume(rows: VBoxContainer, bus: String) -> void:
	var property := "%s_volume" % bus
	var header := HBoxContainer.new()
	var title := UiKit.label(tr("settings.%s" % bus), 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var percent := UiKit.heading("%d%%" % roundi(100.0 * Settings.get(property)), 20)
	header.add_child(percent)
	rows.add_child(header)
	var row := HBoxContainer.new()
	var picture := UiKit.picture(UiKit.icon("music" if bus == "music" else "sound"), Vector2(32, 32))
	picture.modulate = UiKit.BROWN
	row.add_child(picture)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.get(property)
	slider.custom_minimum_size.y = 34
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void:
		Settings.set(property, value)
		# Moving the slider of something switched off on the first screen switches it on again.
		if bus in ["music", "effects"]:
			Settings.set("%s_on" % bus, true)
		percent.text = "%d%%" % roundi(100.0 * value)
		Sound.apply_volumes()
		if bus == "effects":
			Sound.play("arrow_wood")
		elif bus in ["master", "interface"]:
			Sound.play_interface("click")
	)
	slider.drag_ended.connect(func(_changed: bool) -> void: Settings.save())
	row.add_child(slider)
	rows.add_child(row)


func _frame_limits() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var chips: Dictionary[int, Button] = {}
	var mark := func() -> void:
		for limit: int in chips:
			var on := limit == Settings.frame_limit
			var style := UiKit.box(Color("ffe08a") if on else Color("dcc49c"), UiKit.GOLD.darkened(0.1) if on else UiKit.SAND_DARK.darkened(0.1), 8, 3, 7)
			for state: StringName in [&"normal", &"hover", &"pressed"]:
				chips[limit].add_theme_stylebox_override(state, style)
	for limit: int in FRAME_LIMITS:
		var chip := Button.new()
		chip.text = tr(FRAME_LIMITS[limit])
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_font_size_override(&"font_size", 19)
		chip.add_theme_constant_override(&"outline_size", 0)
		for color: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
			chip.add_theme_color_override(color, UiKit.INK)
		chip.pressed.connect(func() -> void:
			Settings.frame_limit = limit
			Settings.apply()
			Settings.save()
			mark.call()
		)
		chips[limit] = chip
		row.add_child(chip)
	mark.call()
	return row


func _add_toggle(rows: VBoxContainer, key: String, on: bool, change: Callable) -> void:
	var toggle := CheckButton.new()
	toggle.text = tr(key)
	toggle.button_pressed = on
	toggle.toggled.connect(change)
	rows.add_child(toggle)
