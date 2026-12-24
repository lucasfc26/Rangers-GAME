class_name SettingsForm
extends VBoxContainer
## Preferences form, used by the main menu and the in-match menu.

signal closed
signal language_changed

const LANGUAGES: Dictionary[String, String] = {"en": "English", "pt_BR": "Português (Brasil)"}

## Hides options that make no sense during a match.
var in_match := false


func _ready() -> void:
	if not in_match:
		_add_server()
		_add_language()
	var fullscreen := CheckButton.new()
	fullscreen.text = tr("settings.fullscreen")
	fullscreen.button_pressed = Settings.fullscreen
	fullscreen.toggled.connect(func(_on: bool) -> void: Settings.toggle_fullscreen())
	add_child(fullscreen)
	var back := UiKit.tint(UiKit.button(tr("common.back"), _close), UiKit.GREEN)
	add_child(back)
	back.grab_focus.call_deferred()


func _add_server() -> void:
	add_child(UiKit.label(tr("settings.server")))
	var server := LineEdit.new()
	server.text = Settings.server_url
	server.text_changed.connect(func(text: String) -> void: Settings.server_url = AppSettings.normalize_server_url(text))
	add_child(server)


func _add_language() -> void:
	add_child(UiKit.label(tr("settings.language")))
	var language := OptionButton.new()
	for locale: String in LANGUAGES:
		language.add_item(LANGUAGES[locale])
		if locale == Settings.language:
			language.select(language.item_count - 1)
	language.item_selected.connect(func(index: int) -> void:
		Settings.language = LANGUAGES.keys()[index]
		Settings.apply()
		Settings.save()
		language_changed.emit()
	)
	add_child(language)


func _close() -> void:
	Settings.save()
	closed.emit()
