class_name MatchEvents
extends RefCounted
## Holds server events until the moment the rest of the world on screen reaches them.


class Pending:
	extends RefCounted
	var time: float
	var event: Dictionary


var _queue: Array[Pending] = []


## Events about the local player are returned right away: their character is drawn in the present.
func receive(tick: int, events: Array, my_slot: int) -> Array[Dictionary]:
	var immediate: Array[Dictionary] = []
	for event: Dictionary in events:
		if int(event.get("player", -1)) == my_slot and my_slot >= 0:
			immediate.append(event)
			continue
		var pending := Pending.new()
		pending.time = tick * SnapshotClock.TICK
		pending.event = event
		_queue.append(pending)
	return immediate


func due(render_time: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	while not _queue.is_empty() and _queue[0].time <= render_time:
		result.append(_queue.pop_front().event)
	return result
