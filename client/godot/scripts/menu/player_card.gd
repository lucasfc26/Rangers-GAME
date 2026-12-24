class_name PlayerCard
extends PanelContainer
## One lobby seat: character preview, name, host mark and readiness.

const SIZE := Vector2(208, 236)

var _knight: KnightPlaceholder
var _body := PlayerBody.new()
var _name: Label
var _status: Label
var _occupied := false


func _ready() -> void:
	custom_minimum_size = SIZE
	var rows := VBoxContainer.new()
	add_child(rows)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, 128)
	rows.add_child(stage)
	_knight = KnightPlaceholder.new()
	_knight.setup(GameData.movement_config())
	_knight.position = Vector2(76, 124)
	_knight.scale = Vector2.ONE * 1.6
	stage.add_child(_knight)
	_name = UiKit.label("", 20)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.clip_text = true
	rows.add_child(_name)
	_status = UiKit.label("", 16)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_status)
	show_empty()


func show_empty() -> void:
	_occupied = false
	_knight.hide()
	_name.text = tr("lobby.empty")
	_name.add_theme_font_size_override(&"font_size", 15)
	_name.modulate.a = 0.6
	_status.text = ""
	add_theme_stylebox_override(&"panel", UiKit.box(Color(UiKit.PARCHMENT_DARK, 0.65), Color(UiKit.WOOD_DARK, 0.5), 16, 3, 10))


func show_player(player: ArenaState.PlayerState, is_host: bool, is_me: bool) -> void:
	_occupied = true
	_knight.show()
	_knight.tunic = GameData.player_color(player.slot)
	_knight.modulate = Color.WHITE if player.connected else Color(1, 1, 1, 0.4)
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
	var border := GameData.player_color(player.slot) if is_me else UiKit.WOOD_DARK
	add_theme_stylebox_override(&"panel", UiKit.box(UiKit.PARCHMENT, border, 16, 5 if is_me else 3, 10))


func _set_status_color(color: Color) -> void:
	_status.add_theme_color_override(&"font_color", color)


func _process(delta: float) -> void:
	if _occupied:
		_knight.pose(_body, true, 0.0, delta)
