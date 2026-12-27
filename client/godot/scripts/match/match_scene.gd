class_name MatchScene
extends Node2D
## An online match: predicts the local character and shot, interpolates everything else, and shows
## the server's events at the right moment.

var predictor := LocalPredictor.new()
var arrows: OnlineArrows

var _input := PlayerInput.new()
var _clock := SnapshotClock.new()
var _events := MatchEvents.new()
var _views: Dictionary[int, PlayerView] = {}
var _teams := false
var _arena := ArenaView.new()
var _players := Node2D.new()
var _arrows_view := ArrowsView.new()
var _items := ItemsView.new()
var _preview := AimPreview.new()
var _throw_preview := AimPreview.new()
var _backdrop := ArenaBackdrop.new()
## Everything that shakes with the ground.
var _world := Node2D.new()
var _hazards := HazardView.new()
var _map: ArenaMap
var _rules: MovementRules
var _terrain := ""
var _countdown_shown := 0
var _puffs := PuffLayer.new()
var _hud := MatchHud.new()


func _ready() -> void:
	PlayerInput.register_actions()
	Engine.physics_ticks_per_second = int(GameData.movement_config().tick_rate)
	add_child(_backdrop)
	for child: Node in [_arena, _items, _arrows_view, _players, _hazards, _puffs, _preview, _throw_preview]:
		_world.add_child(child)
	add_child(_world)
	add_child(_hud)
	_preview.hide()
	_throw_preview.hide()
	_hud.leave_requested.connect(_leave)
	Net.state_changed.connect(_on_state_changed)
	Net.events_received.connect(_on_events)
	Net.left.connect(_on_left)
	Net.connection_dropped.connect(_hud.show_connection.bind(false))
	Net.connection_restored.connect(_hud.show_connection.bind(true))
	_start_round()
	_on_state_changed()


## Reads the rules of this match. Runs again for a rematch, which may use other settings.
func _start_round() -> void:
	var settings := Net.settings()
	var map := GameData.arena_map(settings["map"])
	_map = map
	_backdrop.show_theme(map.theme)
	_items.clear()
	var rules := MovementRules.create(settings["doubleJump"], settings["sprint"], float(settings["speedScale"]) / 100.0)
	_rules = rules
	_terrain = ""
	_teams = settings["mode"] == "team_battle"
	predictor.restart(MovementSimulation.new(map, GameData.movement_config(), rules))
	arrows = OnlineArrows.new(map, rules, Net.me().slot, predictor.body)
	_arena.show_map(map)
	for view: PlayerView in _views.values():
		view.queue_free()
	_views.clear()
	_hud.start_round(settings)


func _on_state_changed() -> void:
	var state := Net.state()
	var me := Net.me()
	if state == null or me == null:
		return
	if state.phase == "lobby":
		Scenes.open(self, Scenes.LOBBY)
		return
	if state.phase == "loading":
		# A rematch: other settings, characters and players.
		Scenes.open(self, Scenes.LOADING)
		return
	if state.phase == "countdown" and _hud.phase == "results":
		_start_round()
	_clock.observe(state.tick)
	_apply_environment(state)
	var holders := {}
	for arrow: ArenaState.ArrowState in state.arrows:
		holders[int(arrow.holder)] = true
	var max_charge := float(GameData.arrow_config().max_charge_ticks)
	var present := {}
	for player: ArenaState.PlayerState in state.players.values():
		if not player.inMatch:
			continue
		present[int(player.slot)] = true
		if not _views.has(player.slot):
			var view := PlayerView.new()
			_players.add_child(view)
			view.setup(player, color_of(player), _puffs, player == me)
			_views[player.slot] = view
		_views[player.slot].receive(player, state.tick, holders.has(int(player.slot)), max_charge)
	for slot: int in _views.keys():
		if not present.has(slot):
			_views[slot].queue_free()
			_views.erase(slot)
	if me.inMatch:
		predictor.reconcile(me, state.phase == "playing")
	arrows.receive(state, me, predictor.pending_buttons())
	_items.receive(state, int(me.slot))
	_update_phase(state, me)
	_hud.show_state(state, me, Net.is_host(), holders, color_of)


## Countdown beeps, music and the winners' cheer.
func _update_phase(state: ArenaState, me: ArenaState.PlayerState) -> void:
	if state.phase == "countdown":
		var seconds := ceili(state.countdown / 60.0)
		if seconds != _countdown_shown:
			_countdown_shown = seconds
			Sound.play_interface("countdown")
	elif state.phase == "playing" and _hud.phase == "countdown":
		_countdown_shown = 0
		Sound.play_interface("go")
	if state.phase == "results" and _hud.phase != "results":
		var winners: Array = JSON.parse_string(state.results)["winners"]
		Sound.play_ending(winners.has(float(me.slot)) or not me.inMatch)
		for slot: int in _views:
			_views[slot].celebrating = winners.has(float(slot))
	elif state.phase != "results":
		Sound.set_mood(MatchSounds.mood_for(state, _teams))


## The ground, gravity and wind the server simulates with, needed before replaying inputs.
func _apply_environment(state: ArenaState) -> void:
	_rules.gravity_scale = state.gravityScale
	_rules.wind = state.wind
	_hazards.receive(state)
	var looks: String = state.terrain
	if looks == _terrain or looks.length() != _map.cells.size():
		return
	_terrain = looks
	_map.apply_damage(looks)
	_arena.show_damage(looks)


func color_of(player: ArenaState.PlayerState) -> Color:
	return GameData.team_color(player.team) if _teams else GameData.player_color(player.slot)


func _physics_process(_delta: float) -> void:
	var state := Net.state()
	var me := Net.me()
	if state == null or me == null or not me.inMatch or not Net.is_online:
		return
	var playing: bool = state.phase == "playing"
	var aim := _input.aim_from(arrows.launch_point(), get_global_mouse_position())
	var buttons := 0 if _hud.is_menu_open() else _input.buttons()
	var seq := predictor.predict(buttons, aim, playing)
	Net.send_input(seq, buttons, aim)
	if playing and arrows.step(buttons, seq):
		_views[me.slot].shoot()
		Sound.play("arrow_shot", predictor.body.feet())


func _process(delta: float) -> void:
	var state := Net.state()
	var me := Net.me()
	if state == null or me == null:
		return
	var render_time := _clock.render_time()
	for event: Dictionary in _events.due(render_time):
		_show_event(event)
	for slot: int in _views:
		var view := _views[slot]
		if slot == int(me.slot):
			var look: PlayerView.Look = view.track.latest().data
			look.body = predictor.body
			look.armed = arrows.is_armed()
			look.charge = arrows.charge()
			look.aiming_throw = _is_aiming_throw(me)
			view.show_at(predictor.visual_feet(Engine.get_physics_interpolation_fraction(), delta), look, delta)
		else:
			var past := view.track.at(render_time)
			view.show_at(past.point, past.data, delta)
	var can_act: bool = me.inMatch and me.alive and state.phase == "playing"
	arrows.show_in(_arrows_view, render_time)
	_preview.visible = can_act and arrows.charge() > 0.0
	if _preview.visible:
		_preview.show_shot(arrows.preview(), arrows.charge(), predictor.body.feet())
	_items.show_at(
		render_time, predictor.body.feet() + Vector2(0, -28) if can_act else Vector2.INF, me.weapon == 0, delta
	)
	_throw_preview.visible = can_act and _is_aiming_throw(me)
	if _throw_preview.visible:
		var from := predictor.body.feet() + Vector2(0, -34)
		_throw_preview.show_shot(ItemsView.preview(_map, int(me.weapon) - 1, from, predictor.body.aim))
	_world.position = _hazards.shake_offset()
	_hud.show_latency(Net.rtt_ms)


func _is_aiming_throw(me: ArenaState.PlayerState) -> bool:
	return me.weapon > 0 and predictor.body.previous_buttons & PlayerButtons.THROW != 0


func _on_events(tick: int, events: Array) -> void:
	var me := Net.me()
	for event: Dictionary in _events.receive(tick, events, int(me.slot) if me != null else -1):
		_show_event(event)


func _show_event(event: Dictionary) -> void:
	var at := Vector2(event["x"], event["y"])
	if event["type"] != "shot" or int(event["player"]) != int(Net.me().slot):
		MatchSounds.play_event(event, at)
	var view: PlayerView = _views.get(int(event.get("player", -1)))
	match event["type"]:
		"shot":
			# The local player's own shot was already shown when they released the button.
			if view != null and int(event["player"]) != int(Net.me().slot):
				view.shoot()
		"thud":
			_puffs.dust(at, 0.5)
		"hit":
			_puffs.burst(at)
			if view != null:
				view.hurt()
		"block":
			_puffs.ring(at)
		"boom":
			_puffs.explosion(at, 90.0)
			_hazards.shake(9.0)
		"shatter":
			_puffs.burst(at)
			_puffs.debris(at, WeaponArt.STEEL, 5)
		"crate_open":
			_puffs.debris(at + Vector2(0, -20), WeaponArt.WOOD, 9)
			_puffs.ring(at)
		"crack":
			_puffs.debris(at, _arena.theme_colors().material_color(event["what"]), 2, 12.0, 90.0)
		"break":
			_puffs.debris(at, _arena.theme_colors().material_color(event["what"]), 6)
			_puffs.dust(at, 0.7)
		"quake":
			_hazards.shake(12.0)
		"hazard_warning":
			_hud.warn(event["what"])
		"stage":
			_hud.announce_stage(int(str(event["what"])))
		"clang", "crate_land":
			_puffs.dust(at, 0.8)
		"throw":
			if view != null:
				view.throw_item()
		"pickup":
			_puffs.ring(at)
			if view != null:
				view.pick_up()
		"returned":
			_puffs.ring(at)
		"out":
			_hud.announce_elimination(event)
		"overtime":
			_hud.announce(tr("match.overtime"))


func _unhandled_input(event: InputEvent) -> void:
	_input.handle_event(event)
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause"):
		_hud.toggle_menu()


func _on_left(reason: String) -> void:
	Scenes.pending_message = reason
	Scenes.back_to_rooms = true
	Scenes.open(self, Scenes.MAIN_MENU)


func _leave() -> void:
	Net.leave()
	Scenes.back_to_rooms = true
	Scenes.open(self, Scenes.MAIN_MENU)
