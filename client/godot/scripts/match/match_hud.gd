class_name MatchHud
extends CanvasLayer
## Everything drawn over an online match: countdown, clock, latency, notices, menu and results.

signal leave_requested

var phase := ""

var _root := Control.new()
var _center: Label
var _notice: Label
var _clock: Label
var _latency: Label
var _menu: PanelContainer
var _results: ResultsPanel
var _go_time := 0.0


func _ready() -> void:
	_root.theme = UiKit.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_center = _banner(150, 250, UiKit.GOLD)
	_notice = _banner(30, 150)
	_clock = _banner(34, 8)
	_latency = UiKit.banner("", 16)
	_latency.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_latency.offset_left = -120
	_latency.offset_right = -16
	_latency.offset_top = 10
	_latency.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_latency)
	_results = ResultsPanel.new()
	_results.hide()
	_results.leave_requested.connect(leave_requested.emit)
	_root.add_child(_results)


func _banner(font_size: int, top: float, color: Color = Color("fff3d0")) -> Label:
	var label := UiKit.banner("", font_size, color)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	_root.add_child(label)
	return label


func show_state(state: ArenaState, me: ArenaState.PlayerState, is_host: bool) -> void:
	if state.phase == "countdown":
		_center.text = str(ceili(state.countdown / 60.0))
	elif state.phase == "playing" and phase == "countdown":
		_center.text = tr("match.go")
		_go_time = 0.8
	elif state.phase == "results" or phase == "":
		_center.text = ""
	if state.phase == "playing" and not me.inMatch:
		_notice.text = tr("match.watching")
	elif state.phase == "playing" and not me.alive:
		_notice.text = tr("match.eliminated")
	else:
		_notice.text = ""
	_clock.text = "%d:%02d" % [state.elapsed / 60, state.elapsed % 60]
	if state.phase == "results" and phase != "results":
		_results.show_results(JSON.parse_string(state.results))
		close_menu()
	_results.visible = state.phase == "results"
	_results.set_host(is_host)
	phase = state.phase


func show_latency(rtt_ms: float) -> void:
	_latency.text = "%d ms" % roundi(rtt_ms)
	_latency.modulate = Color("9df08a") if rtt_ms < 80.0 else (UiKit.GOLD if rtt_ms < 160.0 else Color("ff8a7a"))


func show_connection(online: bool) -> void:
	_notice.text = "" if online else tr("match.reconnecting")


func is_menu_open() -> bool:
	return _menu != null


func toggle_menu() -> void:
	if is_menu_open():
		close_menu()
		return
	if phase == "results":
		return
	_menu = PanelContainer.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.custom_minimum_size.x = 400
	var rows := VBoxContainer.new()
	_menu.add_child(rows)
	rows.add_child(UiKit.label(tr("match.menu"), 34))
	rows.add_child(UiKit.label(tr("match.menu_note"), 18))
	var form := SettingsForm.new()
	form.in_match = true
	form.closed.connect(close_menu)
	rows.add_child(form)
	rows.add_child(UiKit.tint(UiKit.button(tr("lobby.leave"), leave_requested.emit), UiKit.RED))
	_root.add_child(_menu)


func close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null


func _process(delta: float) -> void:
	if _go_time > 0.0:
		_go_time -= delta
		if _go_time <= 0.0:
			_center.text = ""
