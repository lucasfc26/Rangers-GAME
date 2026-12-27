class_name LoadingScreen
extends Control
## Between the room and the match: loads for real and shows how far everyone is.

const TIPS := 9
const TIP_SECONDS := 5.0
const TRACK := Rect2(390, 716, 820, 30)

var _loader: MatchLoader
var _progress := 0.0
var _sent := -1
var _opened := false
var _clock := 0.0
var _tip := randi() % TIPS
var _task := UiKit.banner("", 26)
var _tip_label := UiKit.label("", 22)
var _fill := TextureRect.new()
var _fill_clip := Control.new()
var _spark := UiKit.picture(UiKit.icon("spark"), Vector2(78, 78))
## Slot → label with that player's percentage.
var _percents: Dictionary[int, Label] = {}


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	Sound.set_mood(SoundDirector.Mood.CALM)
	Net.left.connect(_on_left)
	var state := Net.state()
	if state == null:
		_on_left("error.connection_lost")
		return
	var fighters: Array = state.players.values().filter(func(p: ArenaState.PlayerState) -> bool: return p.inMatch)
	fighters.sort_custom(func(a: ArenaState.PlayerState, b: ArenaState.PlayerState) -> bool: return a.slot < b.slot)
	_loader = MatchLoader.new(fighters.map(func(p: ArenaState.PlayerState) -> String: return p.character))
	var map: String = Net.settings()["map"]
	var backdrop := ArenaBackdrop.new()
	backdrop.alone = true
	backdrop.theme = GameData.arena_map(map).theme
	add_child(backdrop)
	_build_heroes(fighters)
	add_child(GameLogo.create(Vector2(28, 14), 250))
	add_child(UiKit.place(UiKit.banner(tr("loading.title"), 24), Rect2(28, 132, 250, 34)))
	add_child(UiKit.place(UiKit.plate("banner", tr("loading.map") % tr("map.%s" % map), 30, UiKit.INK, 80.0), Rect2(476, 26, 648, 74)))
	_build_bar()
	_build_tip()
	_build_teams(fighters)


func _build_heroes(fighters: Array) -> void:
	var width := minf(1500.0 / maxi(fighters.size(), 1), 330.0)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 0)
	add_child(UiKit.place(row, Rect2(50, 190, 1500, 440)))
	for i: int in fighters.size():
		var hero := CharacterPreview.new(Vector2(width, 440), 5.0)
		hero.show_character(fighters[i].character, CharacterView.Gesture.TAUNT if fighters[i].slot == Net.me().slot else CharacterView.Gesture.NONE)
		hero.faces_left = i >= fighters.size() / 2.0
		hero.casts_shadow = true
		row.add_child(hero)


func _build_bar() -> void:
	add_child(UiKit.place(_task, Rect2(300, 660, 1000, 40)))
	add_child(UiKit.place(UiKit.panel(ArtBox.of("loading_bar")), Rect2(TRACK.position.x - 26, TRACK.position.y - 8, TRACK.size.x + 52, 46)))
	var gradient := Gradient.new()
	gradient.set_color(0, Color("7fd8ff"))
	gradient.set_color(1, Color("2f86cf"))
	gradient.add_point(0.45, Color("4db4f0"))
	var paint := GradientTexture2D.new()
	paint.gradient = gradient
	paint.fill_to = Vector2(0, 1)
	_fill.texture = paint
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill.size = TRACK.size - Vector2(0, 6)
	_fill_clip.clip_contents = true
	_fill_clip.add_child(_fill)
	add_child(UiKit.place(_fill_clip, Rect2(TRACK.position + Vector2(0, 3), Vector2(0, TRACK.size.y - 6))))
	add_child(_spark)


func _build_tip() -> void:
	var scroll := UiKit.panel(ArtBox.of("scroll", 66.0, 14.0))
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(_tip_label)
	add_child(UiKit.place(scroll, Rect2(450, 786, 700, 108)))
	add_child(UiKit.place(UiKit.plate("scroll_title", tr("loading.tip"), 21, Color("f6dfae"), 40.0), Rect2(705, 766, 190, 38)))
	_show_tip()


func _show_tip() -> void:
	_tip_label.text = tr("tip.%d" % (_tip + 1))


## Both teams, or everyone split over the two corners.
func _build_teams(fighters: Array) -> void:
	var teams: bool = Net.settings()["mode"] == "team_battle"
	for side: int in 2:
		var members: Array = []
		for i: int in fighters.size():
			if (int(fighters[i].team) if teams else int(i >= ceili(fighters.size() / 2.0))) == side:
				members.append(fighters[i])
		if members.is_empty():
			continue
		var color := GameData.team_color(side) if teams else UiKit.NAVY
		var width := maxf(members.size() * 82.0 + 24.0, 190.0)
		var panel := UiKit.panel(UiKit.box(Color(color.lerp(UiKit.NAVY_DARK, 0.4), 0.94), color.lightened(0.4), 14, 3, 10))
		add_child(UiKit.place(panel, Rect2(-4.0 if side == 0 else 1604.0 - width, 722, width, 184)))
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override(&"separation", 4)
		panel.add_child(rows)
		var title := UiKit.heading(tr("team.%d" % side) if teams else tr("lobby.players"), 21, UiKit.LIGHT)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(title)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override(&"separation", 6)
		rows.add_child(row)
		for player: ArenaState.PlayerState in members:
			row.add_child(_member(player, color if teams else GameData.player_color(player.slot)))


func _member(player: ArenaState.PlayerState, color: Color) -> Control:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 76
	column.add_theme_constant_override(&"separation", 0)
	var frame := UiKit.panel(UiKit.box(color.lerp(UiKit.NAVY_DARK, 0.15), color.lightened(0.45), 8, 3, 3))
	var face := CharacterPreview.new(Vector2(66, 60), 1.0)
	face.zoom = 1.4
	face.show_character(player.character)
	frame.add_child(face)
	column.add_child(frame)
	var title := UiKit.heading(player.name, 16, UiKit.LIGHT)
	title.clip_text = true
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var percent := UiKit.label("0%", 16, Color("ffe08a"))
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(percent)
	_percents[int(player.slot)] = percent
	return column


func _process(delta: float) -> void:
	if _loader == null or _opened:
		return
	_clock += delta
	if _clock > TIP_SECONDS:
		_clock = 0.0
		_tip = (_tip + 1) % TIPS
		_show_tip()
	var real := _loader.progress()
	# The bar glides to the real value, which often jumps.
	_progress = move_toward(_progress, real, delta * 1.4)
	_fill_clip.size.x = TRACK.size.x * _progress
	_spark.position = TRACK.position + Vector2(TRACK.size.x * _progress, TRACK.size.y / 2.0) - _spark.size / 2.0
	var percent := int(_progress * 100.0)
	_task.text = tr("loading.progress") % percent if percent < 100 else tr("loading.waiting")
	if percent != _sent and (percent == 100 or percent >= _sent + 5):
		_sent = percent
		Net.send_loading(percent)
	_follow(percent)


func _follow(percent: int) -> void:
	var state := Net.state()
	if state == null:
		return
	for player: ArenaState.PlayerState in state.players.values():
		if _percents.has(int(player.slot)):
			var known: int = percent if player == Net.me() else int(player.loading)
			_percents[int(player.slot)].text = "%d%%" % known
	if state.phase in ["lobby", "maps"]:
		_open(Scenes.LOBBY)
	elif state.phase != "loading" and percent == 100:
		_open(Scenes.MATCH)


func _open(scene: String) -> void:
	_opened = true
	Scenes.open(self, scene)


func _on_left(reason: String) -> void:
	_opened = true
	Scenes.pending_message = reason
	Scenes.back_to_rooms = true
	Scenes.open(self, Scenes.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
