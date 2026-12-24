class_name PracticeHud
extends CanvasLayer
## Panel of the offline practice arena: rules to try, controls and shooting results.

signal rules_changed(double_jump: bool, sprint: bool)

var _double_jump := _toggle("setting.doubleJump")
var _sprint := _toggle("setting.sprint")
var _status := UiKit.label("", 17)
var _notice := UiKit.banner("", 34)


func _ready() -> void:
	var root := Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := PanelContainer.new()
	panel.position = Vector2(14, 14)
	panel.add_theme_stylebox_override(&"panel", UiKit.box(Color(UiKit.PARCHMENT, 0.94), UiKit.WOOD_DARK, 14, 3, 14))
	root.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 4)
	panel.add_child(rows)
	rows.add_child(UiKit.label(tr("menu.practice"), 24))
	for toggle: CheckButton in [_double_jump, _sprint]:
		toggle.toggled.connect(func(_on: bool) -> void: rules_changed.emit(_double_jump.button_pressed, _sprint.button_pressed))
		rows.add_child(toggle)
	rows.add_child(_status)
	var help := UiKit.banner(tr("practice.controls"), 17)
	help.position = Vector2(1130, 16)
	help.size.x = 454
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(help)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_top = 240
	root.add_child(_notice)


## Space and Enter belong to the game here, so the toggles never take the focus.
func _toggle(key: String) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = tr(key)
	toggle.focus_mode = Control.FOCUS_NONE
	return toggle


func show_rules(rules: MovementRules) -> void:
	_double_jump.set_pressed_no_signal(rules.double_jump)
	_sprint.set_pressed_no_signal(rules.sprint)


## charge is the bow's draw from 0 to 1.
func show_status(armed: bool, charge: float, shots: int, hits: int) -> void:
	var arrow := tr("practice.no_arrow")
	if armed:
		arrow = tr("practice.drawing") % roundi(charge * 100.0) if charge > 0.0 else tr("practice.ready")
	_status.text = "%s\n%s" % [arrow, tr("practice.score") % [shots, hits]]


func show_notice(text: String) -> void:
	_notice.text = text
