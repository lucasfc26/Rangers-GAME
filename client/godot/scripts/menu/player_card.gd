class_name PlayerCard
extends PanelContainer
## One lobby seat: character preview, name, host mark and readiness. The own seat can change character.

signal character_changed(id: String)

const SIZE := Vector2(208, 236)

var _preview := CharacterPreview.new(Vector2(120, 128), 1.6)
var _arrows: Array[Button] = []
var _name: Label
var _status: Label
var _character := ""


func _ready() -> void:
	custom_minimum_size = SIZE
	var rows := VBoxContainer.new()
	add_child(rows)
	var stage := HBoxContainer.new()
	stage.add_theme_constant_override(&"separation", 0)
	rows.add_child(stage)
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.add_child(_arrow_button("‹", -1))
	stage.add_child(_preview)
	stage.add_child(_arrow_button("›", 1))
	_name = UiKit.label("", 20)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.clip_text = true
	rows.add_child(_name)
	_status = UiKit.label("", 16)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_status)
	show_empty()


func _arrow_button(text: String, step: int) -> Button:
	var button := UiKit.button(text, func() -> void:
		var ids: Array = GameData.match_config()["characters"]
		character_changed.emit(ids[posmod(ids.find(_character) + step, ids.size())])
	)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var style := UiKit.box(UiKit.WOOD.lightened(0.15 if state == &"hover" else 0.0), UiKit.INK, 8, 2, 4)
		button.add_theme_stylebox_override(state, style)
	button.custom_minimum_size = Vector2(28, 40)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_arrows.append(button)
	return button


func _show_arrows(shown: bool) -> void:
	for button: Button in _arrows:
		button.modulate.a = 1.0 if shown else 0.0
		button.disabled = not shown
		button.focus_mode = Control.FOCUS_ALL if shown else Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_STOP if shown else Control.MOUSE_FILTER_IGNORE


func show_empty() -> void:
	_preview.modulate.a = 0.0
	_show_arrows(false)
	_name.text = tr("lobby.empty")
	_name.add_theme_font_size_override(&"font_size", 15)
	_name.modulate.a = 0.6
	_status.text = ""
	add_theme_stylebox_override(&"panel", UiKit.box(Color(UiKit.PARCHMENT_DARK, 0.65), Color(UiKit.WOOD_DARK, 0.5), 16, 3, 10))


func show_player(player: ArenaState.PlayerState, color: Color, is_host: bool, is_me: bool) -> void:
	_character = player.character
	_show_arrows(is_me)
	# Ready players dance.
	var gesture := CharacterView.Gesture.TAUNT if player.ready else CharacterView.Gesture.NONE
	_preview.show_character(player.character, color, gesture)
	_preview.modulate = Color.WHITE if player.connected else Color(1, 1, 1, 0.4)
	_name.text = player.name
	_name.add_theme_font_size_override(&"font_size", 20)
	_name.modulate.a = 1.0
	if not player.connected:
		_status.text = tr("lobby.offline")
		_set_status_color(UiKit.RED)
	elif is_host:
		_status.text = "★ " + tr("lobby.host")
		_set_status_color(Color("b07a10"))
	else:
		_status.text = tr("lobby.ready") if player.ready else tr("lobby.not_ready")
		_set_status_color(UiKit.GREEN.darkened(0.2) if player.ready else Color(UiKit.INK, 0.7))
	var border := color if is_me else UiKit.WOOD_DARK
	add_theme_stylebox_override(&"panel", UiKit.box(UiKit.PARCHMENT, border, 16, 5 if is_me else 3, 10))


func _set_status_color(color: Color) -> void:
	_status.add_theme_color_override(&"font_color", color)
