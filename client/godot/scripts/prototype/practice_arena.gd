class_name PracticeArena
extends Node2D
## Offline practice: movement and arrow combat against targets on the shared rules. The simulation advances in fixed ticks; rendering interpolates between the last two.

const MAP_ID := "proving_grounds"
const RESPAWN_DELAY := 1.2
## Indices into the map's spawn points.
const PLAYER_SPAWNS: Array[int] = [0, 3, 4, 6, 7]
const DUMMY_SPAWNS: Array[int] = [2, 1, 5]
const SPARE_ARROW_SPAWN := 3
const PLAYER_ID := 0

var simulation: ArenaSimulation
var player: Combatant
var rules := MovementRules.new()
var shots := 0
var hits := 0

var _map: ArenaMap
var _arrow_config: ArrowConfig
var _input := PlayerInput.new()
var _dummies: Dictionary[int, TrainingDummy] = {}
var _previous_feet: Vector2
var _previous_tips: Array[Vector2] = []
var _next_spawn := 0
var _respawn_in := 0.0

@onready var _arena: ArenaView = $ArenaView
@onready var _targets: Node2D = $Targets
@onready var _arrows: ArrowsView = $ArrowsView
@onready var _puffs: PuffLayer = $PuffLayer
@onready var _knight: CharacterView = $Knight
@onready var _preview: AimPreview = $AimPreview
@onready var _hud: PracticeHud = $Hud


func _ready() -> void:
	PlayerInput.register_actions()
	var movement := GameData.movement_config()
	Engine.physics_ticks_per_second = int(movement.tick_rate)
	_arrow_config = GameData.arrow_config()
	_map = GameData.arena_map(MAP_ID)
	simulation = ArenaSimulation.new(_map, movement, _arrow_config, rules)
	_arena.show_map(_map)
	_knight.setup(Settings.character, GameData.player_color(0))
	_hud.show_rules(rules)
	_hud.rules_changed.connect(_on_rules_changed)

	player = simulation.add_player(PLAYER_ID, _map.spawns[PLAYER_SPAWNS[0]])
	simulation.give_starting_arrow(player)
	simulation.add_arrow(_map.spawns[SPARE_ARROW_SPAWN])
	for spawn: int in DUMMY_SPAWNS:
		_add_dummy(_map.spawns[spawn])
	_remember_arrows()
	_respawn()


## Targets are ordinary players without input. Holding an arrow keeps them from collecting yours.
func _add_dummy(at: Vector2) -> void:
	var target := simulation.add_player(simulation.players.size(), at)
	simulation.give_starting_arrow(target)
	var view := TrainingDummy.new()
	view.position = at
	_targets.add_child(view)
	_dummies[target.id] = view


func _physics_process(delta: float) -> void:
	if not player.body.alive:
		_respawn_in -= delta
		if _respawn_in <= 0.0:
			_respawn()

	_previous_feet = player.body.feet()
	var fall_speed := player.body.vy
	player.input_aim = _input.aim_from(simulation.launch_point(player), get_global_mouse_position())
	player.input_buttons = _input.buttons()
	_remember_arrows()
	var events := simulation.step()
	_show_movement(player.movement_events, fall_speed)
	for event: ArenaEvent in events:
		_show_event(event)


func _show_movement(events: int, fall_speed: float) -> void:
	_knight.react(events)
	if events & MovementSimulation.EVENT_JUMPED:
		_puffs.dust(_previous_feet, 0.6)
		Sound.play("jump", _previous_feet, -8.0)
	if events & MovementSimulation.EVENT_DOUBLE_JUMPED:
		_puffs.ring(_previous_feet)
		Sound.play("double_jump", _previous_feet, -8.0)
	if events & MovementSimulation.EVENT_LANDED:
		_puffs.dust(player.body.feet(), clampf(fall_speed / 500.0, 0.3, 1.4))
	if events & MovementSimulation.EVENT_ELIMINATED:
		_respawn_in = RESPAWN_DELAY
		_knight.hide()
		_hud.show_notice(tr("practice.fell"))


func _show_event(event: ArenaEvent) -> void:
	var arrow := simulation.arrows[event.arrow]
	match event.type:
		ArenaEvent.Type.FIRED:
			shots += 1
			_knight.release_bow()
			Sound.play("arrow_shot", arrow.tip())
		ArenaEvent.Type.STRUCK_PLATFORM:
			_puffs.dust(arrow.tip(), 0.5)
			Sound.play("arrow_stone" if event.material == "stone" else "arrow_wood", arrow.tip())
		ArenaEvent.Type.STRUCK_PLAYER:
			_puffs.burst(arrow.tip())
			Sound.play("arrow_player", arrow.tip())
			if event.player == PLAYER_ID:
				_knight.hurt()
			else:
				hits += 1
				_dummies[event.player].hit()
		ArenaEvent.Type.COLLECTED:
			_puffs.ring(player.body.feet())
			Sound.play("arrow_pickup", arrow.tip())
		ArenaEvent.Type.RETURNED:
			_previous_tips[arrow.id] = arrow.tip()
			_puffs.ring(arrow.tip())


## Call right before each simulation step; drawing interpolates from these positions.
func _remember_arrows() -> void:
	_previous_tips.clear()
	for arrow: ArenaArrow in simulation.arrows:
		var held_by_player := arrow.holder == PLAYER_ID
		_previous_tips.append(simulation.launch_point(player) if held_by_player else arrow.tip())


func _process(delta: float) -> void:
	_arrows.entries.clear()
	for arrow: ArenaArrow in simulation.arrows:
		var tip := _previous_tips[arrow.id].lerp(arrow.tip(), Engine.get_physics_interpolation_fraction())
		_arrows.add(tip, arrow)
	var body := player.body
	var feet := _previous_feet.lerp(body.feet(), Engine.get_physics_interpolation_fraction())
	var armed := simulation.arrow_held_by(PLAYER_ID) != null
	var charge := float(player.charge_ticks) / _arrow_config.max_charge_ticks
	_knight.position = feet
	if body.alive:
		_knight.pose(body, armed, charge, delta)
	if player.charge_ticks > 0:
		_preview.show_shot(simulation.preview_shot(player), charge, feet)
	else:
		_preview.hide()
	_hud.show_status(armed, charge, shots, hits)


func _unhandled_input(event: InputEvent) -> void:
	_input.handle_event(event)
	if event.is_action_pressed(&"toggle_fullscreen"):
		Settings.toggle_fullscreen()
	elif event.is_action_pressed(&"pause"):
		Scenes.open(self, Scenes.MAIN_MENU)


func _respawn() -> void:
	player.body = PlayerBody.at(_map.spawns[PLAYER_SPAWNS[_next_spawn]])
	_next_spawn = (_next_spawn + 1) % PLAYER_SPAWNS.size()
	_previous_feet = player.body.feet()
	_knight.reset()
	_knight.show()
	_hud.show_notice("")


func _on_rules_changed(double_jump: bool, sprint: bool) -> void:
	rules.double_jump = double_jump
	rules.sprint = sprint
