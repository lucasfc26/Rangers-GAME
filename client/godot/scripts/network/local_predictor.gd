class_name LocalPredictor
extends RefCounted
## Runs the local character ahead of the server and corrects it when authoritative state arrives.

## Corrections larger than this are shown at once instead of being smoothed.
const SNAP_DISTANCE := 140.0
const SMOOTHING_PER_SECOND := 12.0
const MAX_PENDING := 240


class PendingInput:
	extends RefCounted
	var seq: int
	var buttons: int
	var aim: float


var body := PlayerBody.new()
## Size of the latest correction in pixels; useful for tests and diagnostics.
var last_correction := 0.0

var _simulation: MovementSimulation
var _pending: Array[PendingInput] = []
var _next_seq := 1
var _visual_offset := Vector2.ZERO
var _previous_feet := Vector2.ZERO


## Records this tick's input, applies it if the match is running, and returns its sequence number.
func predict(buttons: int, aim: float, moving: bool) -> int:
	var input := PendingInput.new()
	input.seq = _next_seq
	input.buttons = buttons
	input.aim = aim
	_next_seq += 1
	_pending.append(input)
	if _pending.size() > MAX_PENDING:
		_pending.pop_front()
	_previous_feet = body.feet()
	if moving:
		_simulation.step(body, buttons, aim)
	else:
		body.aim = aim
	return input.seq


## Adopts the server's state and replays the inputs it has not seen yet.
func reconcile(state: ArenaState.PlayerState, moving: bool) -> void:
	var before := body.feet()
	var acknowledged: int = state.lastInputSeq
	while not _pending.is_empty() and _pending[0].seq <= acknowledged:
		_pending.pop_front()
	state.write_to(body)
	if moving:
		for input: PendingInput in _pending:
			_simulation.step(body, input.buttons, input.aim)
	if not _pending.is_empty():
		body.aim = _pending[-1].aim

	var correction := before - body.feet()
	last_correction = correction.length()
	if last_correction > SNAP_DISTANCE:
		_visual_offset = Vector2.ZERO
		_previous_feet = body.feet()
	else:
		_visual_offset += correction
		_previous_feet -= correction


## Where to draw the character's feet this frame.
func visual_feet(fraction: float, delta: float) -> Vector2:
	_visual_offset *= exp(-SMOOTHING_PER_SECOND * delta)
	return _previous_feet.lerp(body.feet(), fraction) + _visual_offset


func pending_count() -> int:
	return _pending.size()


## Buttons of the inputs the server has not processed yet, oldest first.
func pending_buttons() -> PackedInt32Array:
	var result := PackedInt32Array()
	for input: PendingInput in _pending:
		result.append(input.buttons)
	return result


## Starts over with the rules of a new round. Sequence numbers keep growing, as the server expects.
func restart(simulation: MovementSimulation) -> void:
	_simulation = simulation
	_pending.clear()
	_visual_offset = Vector2.ZERO
