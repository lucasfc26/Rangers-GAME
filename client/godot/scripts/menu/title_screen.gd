class_name TitleScreen
extends Control
## First screen: the illustration and a button to start. Any key or click works too.

const CHECK_INTERVAL := 6.0
## Controls sit exactly over the ones drawn in the illustration, in mockup pixels.
const START := Rect2(488, 568, 368, 88)
const LEFT := Rect2(339, 671, 130, 49)
const SERVER := Rect2(482, 671, 380, 49)
const RIGHT := Rect2(875, 671, 129, 49)
const ICONS := [Rect2(1272, 43, 55, 55), Rect2(1272, 109, 55, 55), Rect2(1272, 175, 55, 55)]

var _start: BigButton
var _server: Label
var _effects: Button
var _music: Button
var _page: Page
var _clock := 0.0
var _since_check := CHECK_INTERVAL


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	var art := UiKit.picture(load(ArtBox.FOLDER + "title.webp"), Vector2(1600, 900))
	add_child(art)

	_start = BigButton.create(tr("title.start"), tr("title.any_key"), _begin, 38)
	_add(_start, START)
	_start.pivot_offset = _start.size / 2.0
	_add(UiKit.button(tr("menu.practice"), func() -> void: Scenes.open(self, Scenes.PRACTICE), "button_framed"), LEFT)
	_add(UiKit.button(tr("menu.quit"), func() -> void: get_tree().quit(), "button_framed"), RIGHT)
	var bar := UiKit.panel(ArtBox.of("bar_brown", 22.0, 4.0))
	_server = UiKit.heading("", 20, UiKit.LIGHT)
	_server.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_server.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_server.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(_server)
	_add(bar, SERVER)

	_add(UiKit.icon_button("gear", _open_settings, tr("menu.settings")), ICONS[0])
	_effects = UiKit.icon_button("sound", _toggle.bind(&"effects_on"), tr("settings.effects"))
	_add(_effects, ICONS[1])
	_music = UiKit.icon_button("music", _toggle.bind(&"music_on"), tr("settings.music"))
	_add(_music, ICONS[2])
	var version := UiKit.banner("v%s" % ProjectSettings.get_setting("application/config/version"), 18)
	_add(version, Rect2(1262, 8, 74, 28))

	Sound.set_mood(SoundDirector.Mood.CALM)
	_show_sound()
	_show_server("title.checking", UiKit.LIGHT)
	_start.grab_focus.call_deferred()


func _add(control: Control, mockup: Rect2) -> void:
	control.custom_minimum_size = Vector2.ZERO
	add_child(control)
	UiKit.place(control, Rect2(mockup.position * ArtBox.SCALE, mockup.size * ArtBox.SCALE))


func _process(delta: float) -> void:
	_clock += delta
	_start.scale = Vector2.ONE * (1.015 + 0.015 * sin(_clock * 3.0))
	_since_check += delta
	if _since_check >= CHECK_INTERVAL:
		_since_check = 0.0
		_check_server()


func _check_server() -> void:
	var up := await Account.is_server_up()
	if is_inside_tree():
		_show_server("title.online" if up else "title.offline", Color("a8e07a") if up else Color("ffb09a"))


func _show_server(status: String, color: Color) -> void:
	var address := Settings.server_url.get_slice("://", 1)
	_server.text = "%s: %s (%s)" % [tr("title.server"), address, tr(status)]
	_server.add_theme_color_override(&"font_color", color)


func _show_sound() -> void:
	_effects.icon = UiKit.icon("sound" if Settings.effects_on else "sound_off")
	_music.icon = UiKit.icon("music" if Settings.music_on else "music_off")


func _toggle(property: StringName) -> void:
	Settings.set(property, not Settings.get(property))
	Settings.save()
	Sound.apply_volumes()
	_show_sound()


func _open_settings() -> void:
	_page = SettingsPage.new()
	_page.closed.connect(func() -> void:
		_page.queue_free()
		_page = null
		_since_check = CHECK_INTERVAL
		_show_sound()
		_start.grab_focus()
	)
	add_child(_page)


func _begin() -> void:
	Scenes.open(self, Scenes.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif _page == null and not event.is_action(&"pause") and event.is_pressed() and not event.is_echo():
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
			_begin()
