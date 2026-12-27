class_name MapSelect
extends Control
## After everyone chose a character: the host picks the arena and the others watch the choice and talk.

const GRID := Vector2(29, 142)
const GAP := 18.0
const COLUMNS := 4

var _cards: Dictionary[String, MapCard] = {}
var _start := BigButton.create("", "", func() -> void: Net.send_start(), 38)
var _back := UiKit.button(tr("maps.back"), func() -> void: Net.send_return_to_lobby(), "button_blue", 22)
var _note := UiKit.banner("", 26)
var _toast := Toast.new()
var _shown := ""


func _ready() -> void:
	theme = UiKit.theme()
	PlayerInput.register_actions()
	add_child(Page.backdrop())
	add_child(GameLogo.create(Vector2(28, 10), 196))
	add_child(UiKit.place(UiKit.plate("header_navy", tr("maps.title"), 32), Rect2(550, 34, 500, 74)))
	add_child(UiKit.place(UiKit.button(tr("lobby.leave"), _leave, "button_red", 22), Rect2(1423, 46, 148, 46)))
	var ids := GameData.map_ids()
	for i: int in ids.size():
		var card := MapCard.new(ids[i])
		card.pressed.connect(_choose.bind(ids[i]))
		_cards[ids[i]] = card
		add_child(UiKit.place(card, Rect2(_place_of(i), MapCard.SIZE)))
	# The chat takes the place after the last arena.
	var chat := RoomChat.new()
	chat.greeting = "maps.chat"
	add_child(UiKit.place(chat, Rect2(_place_of(ids.size()), MapCard.SIZE)))
	add_child(UiKit.place(_back, Rect2(29, 768, 260, 58)))
	add_child(UiKit.place(_note, Rect2(310, 776, 780, 44)))
	add_child(UiKit.place(_start, Rect2(1178, 738, 393, 122)))
	add_child(_toast)

	Net.state_changed.connect(_refresh)
	Net.notice.connect(func(reason: String) -> void: _toast.say(tr(reason)))
	Net.left.connect(_on_left)
	Sound.set_mood(SoundDirector.Mood.CALM)
	_refresh()
	if Net.is_host() and _cards.has(_chosen()):
		_cards[_chosen()].grab_focus.call_deferred()


func _place_of(index: int) -> Vector2:
	return GRID + Vector2(index % COLUMNS, index / COLUMNS) * (MapCard.SIZE + Vector2(GAP, GAP))


func _chosen() -> String:
	return Net.settings().get("map", "")


func _choose(id: String) -> void:
	Sound.play_interface("click")
	Net.send_settings({"map": id})


func _refresh() -> void:
	var state := Net.state()
	if state == null or Net.me() == null:
		return
	if state.phase != "maps":
		Scenes.open(self, Scenes.LOBBY if state.phase == "lobby" else Scenes.LOADING)
		return
	var host: ArenaState.PlayerState = state.players.get(state.hostId)
	var look := "%s|%s" % [state.settings, state.hostId]
	if look == _shown:
		return
	_shown = look
	var mine := Net.is_host()
	for id: String in _cards:
		_cards[id].show_choice(id == _chosen(), mine)
	_start.visible = mine
	_start.write(tr("maps.start"), tr("map.%s" % _chosen()))
	_back.visible = mine
	_note.text = tr("maps.your_turn") if mine else tr("maps.waiting") % (host.name if host != null else "")


func _leave() -> void:
	Net.leave()
	_on_left("")


func _on_left(reason: String) -> void:
	Scenes.pending_message = reason
	Scenes.back_to_rooms = true
	Scenes.open(self, Scenes.MAIN_MENU)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause") and Net.is_host():
		Net.send_return_to_lobby()
