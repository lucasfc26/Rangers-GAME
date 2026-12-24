class_name ArenaEvent
extends RefCounted
## Something that happened during one arena tick. Mirrors ArenaEvent in arena-simulation.ts.

enum Type { FIRED, STRUCK_PLATFORM, STRUCK_PLAYER, COLLECTED, LOST, RETURNED }

var type: Type
## -1 when no player is involved.
var player: int
var arrow: int
## Only for STRUCK_PLATFORM: "stone", "wood" or "fragile".
var material := ""


static func create(event_type: Type, player_id: int, arrow_id: int) -> ArenaEvent:
	var event := ArenaEvent.new()
	event.type = event_type
	event.player = player_id
	event.arrow = arrow_id
	return event
