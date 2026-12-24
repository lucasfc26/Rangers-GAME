class_name SnapshotClock
extends RefCounted
## Estimates server time from the ticks in arriving states, so remote things can be drawn slightly
## in the past, where there are always two snapshots to interpolate between.

const INTERPOLATION_DELAY := 0.1
const TICK := 1.0 / 60.0

var _offset := INF


func observe(tick: int) -> void:
	var sample := tick * TICK - _now()
	if _offset == INF or absf(sample - _offset) > 0.5:
		_offset = sample
	else:
		# Late packets show up as low samples; trust early ones more.
		_offset = lerpf(_offset, sample, 0.2 if sample > _offset else 0.02)


func render_time() -> float:
	return _now() + _offset - INTERPOLATION_DELAY if _offset != INF else 0.0


static func _now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0
