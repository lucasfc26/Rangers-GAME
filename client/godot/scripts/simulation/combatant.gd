class_name Combatant
extends RefCounted
## A player inside the arena simulation. Mirrors server/src/entities/combatant.ts.

var id: int
var body: PlayerBody
## Set by the caller before each step.
var input_buttons: int = 0
var input_aim: float = 0.0
var charge_ticks: int = 0
var pickup_buffer_ticks: int = 0
## Carries a special weapon, which takes the place of the bow until it is thrown.
var hands_full: bool = false
## MovementSimulation.EVENT_* mask from the latest step.
var movement_events: int = 0


static func create(player_id: int, spawn: Vector2) -> Combatant:
	var player := Combatant.new()
	player.id = player_id
	player.body = PlayerBody.at(spawn)
	return player
