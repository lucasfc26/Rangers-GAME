class_name MatchScene
extends Node2D
## An online match: predicts the local character, interpolates everyone else and shows the HUD.

var predictor: LocalPredictor

var _map: ArenaMap
var _simulation: MovementSimulation
var _input := PlayerInput.new()
var _clock := SnapshotClock.new()
var _views: Dictionary[String, PlayerView] = {}
var _arena := ArenaView.new()
var _players := Node2D.new()
var _puffs := PuffLayer.new()
var _hud := MatchHud.new()


func _ready() -> void:
	PlayerInput.register_actions()
	Engine.physics_ticks_per_second = int(GameData.movement_config().tick_rate)
	for child: Node in [ArenaBackdrop.new(), _arena, _players, _puffs, _hud]:
		add_child(child)
	_hud.leave_requested.connect(_leave)
	Net.state_changed.connect(_on_state_changed)
	Net.left.connect(_on_left)
	Net.connection_dropped.connect(func() -> void: _hud.show_connection(false))
	Net.connection_restored.connect(_on_restored)
	_start_round()
	_on_state_changed()


## Reads the rules of this match. Runs again for a rematch, which may use other settings.
func _start_round() -> void:
	var settings := Net.settings()
	_map = GameData.arena_map(settings["map"])
	var rules := MovementRules.create(settings["doubleJump"], settings["sprint"], float(settings["speedScale"]) / 100.0)
	_simulation = MovementSimulation.new(_map, GameData.movement_config(), rules)
	predictor = LocalPredictor.new(_simulation) if predictor == null else predictor.restart(_simulation)
	_arena.show_map(_map)
	for view: PlayerView in _views.values():
		view.queue_free()
	_views.clear()


func _on_state_changed() -> void:
	var state := Net.state()
	if state == null or Net.me() == null:
		return
	if state.phase == "lobby":
		Scenes.open(self, Scenes.LOBBY)
		return
	if state.phase == "countdown" and _hud.phase == "results":
		_start_round()
	_clock.observe(state.tick)
	for id: String in _views.keys():
		if not state.players.has(id):
			_views[id].queue_free()
			_views.erase(id)
	for id: String in state.players:
		var player: ArenaState.PlayerState = state.players[id]
		if not player.inMatch:
			continue
		if not _views.has(id):
			var view := PlayerView.new()
			_players.add_child(view)
			view.setup(player, _puffs, id == Net.session_id())
			_views[id] = view
		_views[id].set_connected(player.connected)
		_views[id].track.add(state.tick * SnapshotClock.TICK, Vector2(player.x, player.y))
		if id != Net.session_id():
			player.write_to(_views[id].body)
	if _is_playing_character():
		predictor.reconcile(Net.me(), state.phase == "playing")
	_hud.show_state(state, Net.me(), Net.is_host())


func _is_playing_character() -> bool:
	return Net.me() != null and Net.me().inMatch


func _physics_process(_delta: float) -> void:
	var state := Net.state()
	if state == null or not Net.is_online or not _is_playing_character():
		return
	var origin := predictor.body.feet() + Vector2(0, -34)
	var aim := _input.aim_from(origin, get_global_mouse_position())
	var buttons := 0 if _hud.is_menu_open() else _input.buttons()
	Net.send_input(predictor.predict(buttons, aim, state.phase == "playing"), buttons, aim)


func _process(delta: float) -> void:
	var state := Net.state()
	if state == null:
		return
	var fraction := Engine.get_physics_interpolation_fraction()
	for id: String in _views:
		var view := _views[id]
		if id == Net.session_id():
			view.body = predictor.body
			view.show_at(predictor.visual_feet(fraction, delta), false, 0.0, delta)
		else:
			view.show_at(view.track.at(_clock.render_time()), false, 0.0, delta)
	_hud.show_latency(Net.rtt_ms)


func _unhandled_input(event: InputEvent) -> void:
	_input.handle_event(event)
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause"):
		_hud.toggle_menu()


func _on_restored() -> void:
	_hud.show_connection(true)


func _on_left(reason: String) -> void:
	Scenes.pending_message = reason
	Scenes.open(self, Scenes.MAIN_MENU)


func _leave() -> void:
	Net.leave()
	Scenes.open(self, Scenes.MAIN_MENU)
