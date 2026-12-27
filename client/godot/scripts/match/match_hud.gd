class_name MatchHud
extends CanvasLayer
## Everything drawn over an online match: player cards, clock, feed, notices, menu and results.

signal leave_requested

const SECONDS_WARNING := 30

var phase := ""

var _root := Control.new()
var _plaques: Array[PlayerPlaque] = []
var _feed := EliminationFeed.new()
var _center: Label
var _notice: Label
var _clock: Label
var _latency: Label
var _throw_hint: Label
var _warning := HazardBanner.new()
var _menu: Control
var _results := ResultsPanel.new()
var _center_time := 0.0
var _online := true
var _duration := 0
var _max_lives := 1
## Slot → name, kept so the feed can name players who left.
var _names: Dictionary[int, String] = {}


func _ready() -> void:
	_root.theme = UiKit.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	for i: int in 8:
		var plaque := PlayerPlaque.new()
		plaque.position = Vector2(10 + i * 176 + (166 if i >= 4 else 0), 8)
		plaque.hide()
		_plaques.append(plaque)
		_root.add_child(plaque)
	_clock = _banner(38, 6)
	_center = _banner(130, 250, UiKit.GOLD)
	_notice = _banner(28, 84)
	_throw_hint = _banner(24, 846, UiKit.GOLD)
	_throw_hint.text = tr("match.throw_hint")
	_throw_hint.hide()
	_latency = UiKit.banner("", 15)
	_latency.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_latency.position = Vector2(1500, 872)
	_latency.size = Vector2(90, 20)
	_latency.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_latency)
	_feed.position = Vector2(1180, 74)
	_feed.custom_minimum_size.x = 408
	_root.add_child(_feed)
	_root.add_child(_warning)
	_results.hide()
	_results.leave_requested.connect(leave_requested.emit)
	Net.achievements_unlocked.connect(_results.show_unlocked)
	_root.add_child(_results)


func _banner(font_size: int, top: float, color: Color = Color("fff3d0")) -> Label:
	var label := UiKit.banner("", font_size, color)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	_root.add_child(label)
	return label


func start_round(settings: Dictionary) -> void:
	_duration = int(settings["durationMinutes"]) * 60
	_max_lives = 1 if settings["mode"] == "sudden_death" else int(settings["lives"])
	_names.clear()


func show_state(
	state: ArenaState, me: ArenaState.PlayerState, is_host: bool, holders: Dictionary, color_of: Callable
) -> void:
	_show_plaques(state, me, holders, color_of)
	if state.phase == "countdown":
		_center.text = str(ceili(state.countdown / 60.0))
		_center.add_theme_font_size_override(&"font_size", 130)
	elif state.phase == "playing" and phase == "countdown":
		announce(tr("match.go"), 0.8)
	elif state.phase == "results" and phase != "results":
		_center.text = ""
		_results.show_results(JSON.parse_string(state.results))
		close_menu()
	_results.visible = state.phase == "results"
	_results.set_host(is_host)
	phase = state.phase
	_warning.show_state(state)

	if not _online:
		_notice.text = tr("match.reconnecting")
	elif phase == "playing" and not me.inMatch:
		_notice.text = tr("match.watching")
	elif phase == "playing" and not me.alive:
		_notice.text = tr("match.eliminated")
	else:
		_notice.text = ""

	var remaining := maxi(_duration - state.elapsed, 0)
	_clock.text = "%d:%02d" % [remaining / 60, remaining % 60]
	var urgent: bool = remaining <= SECONDS_WARNING or state.overtime
	_clock.add_theme_color_override(&"font_color", Color("ff8a7a") if urgent else Color("fff3d0"))


func _show_plaques(state: ArenaState, me: ArenaState.PlayerState, holders: Dictionary, color_of: Callable) -> void:
	var fighters: Array = state.players.values().filter(func(p: ArenaState.PlayerState) -> bool: return p.inMatch)
	fighters.sort_custom(func(a: ArenaState.PlayerState, b: ArenaState.PlayerState) -> bool: return a.slot < b.slot)
	for i: int in _plaques.size():
		_plaques[i].visible = i < fighters.size()
		if i < fighters.size():
			var player: ArenaState.PlayerState = fighters[i]
			_names[int(player.slot)] = player.name
			_plaques[i].show_player(player, color_of.call(player), _max_lives, holders.has(int(player.slot)), player == me)


## Large text in the middle of the screen for a moment.
func announce(text: String, seconds: float = 2.0) -> void:
	_center.text = text
	_center.add_theme_font_size_override(&"font_size", 130 if text.length() < 8 else 64)
	_center_time = seconds


func announce_elimination(event: Dictionary) -> void:
	var victim: String = _names.get(int(event["player"]), "?")
	var attacker: String = _names.get(int(event.get("by", -1)), "")
	var cause: String = event["what"]
	if cause == "left":
		_feed.add_line(tr("feed.left") % victim)
	elif attacker.is_empty() or attacker == victim:
		_feed.add_line(tr("feed.fell" if cause == "fall" else "feed.alone") % victim)
	elif cause == "fall":
		_feed.add_line(tr("feed.knocked_off") % [attacker, victim])
	else:
		_feed.add_line(tr("feed.eliminated") % [attacker, victim, tr("weapon.%s" % cause)])


func warn(kind: String) -> void:
	_warning.warn(kind)


func announce_stage(stage: int) -> void:
	announce(tr("stage.%d" % stage), 2.2)


## How to use the weapon in hand, in place of the arrow.
func show_throw_hint(shown: bool) -> void:
	_throw_hint.visible = shown


func show_latency(rtt_ms: float) -> void:
	_latency.text = "%d ms" % roundi(rtt_ms)
	_latency.modulate = latency_color(rtt_ms)


static func latency_color(rtt_ms: float) -> Color:
	return Color("9df08a") if rtt_ms < 80.0 else (UiKit.GOLD if rtt_ms < 160.0 else Color("ff8a7a"))


func show_connection(online: bool) -> void:
	_online = online
	_notice.text = "" if online else tr("match.reconnecting")


func is_menu_open() -> bool:
	return _menu != null


func toggle_menu() -> void:
	if is_menu_open():
		close_menu()
		return
	if phase == "results":
		return
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(UiKit.place(UiKit.panel(ArtBox.frame(UiKit.CREAM)), Rect2(320, 150, 960, 610)))
	_menu.add_child(UiKit.place(UiKit.plate("header_navy", tr("match.menu"), 32), Rect2(590, 118, 420, 68)))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 16)
	_menu.add_child(UiKit.place(rows, Rect2(360, 196, 880, 530)))
	var note := UiKit.heading(tr("match.menu_note"), 21, UiKit.RED.darkened(0.15))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(note)
	var form := SettingsForm.new()
	form.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(form)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 24)
	rows.add_child(actions)
	for entry: Array in [["match.resume", close_menu, "pointed_green"], ["lobby.leave_match", leave_requested.emit, "button_red"]]:
		var button := UiKit.button(tr(entry[0]), entry[1], entry[2])
		button.custom_minimum_size = Vector2(330, 60)
		actions.add_child(button)
	_root.add_child(_menu)


func close_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null


func _process(delta: float) -> void:
	if _center_time > 0.0:
		_center_time -= delta
		if _center_time <= 0.0:
			_center.text = ""
