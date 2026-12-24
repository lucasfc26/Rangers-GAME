class_name PositionTrack
extends RefCounted
## Recent positions of a remote object, sampled at any render time.

const KEEP := 24
## A jump longer than this between two snapshots is a teleport (respawn, return), not motion.
const TELEPORT_DISTANCE := 160.0

var _times: PackedFloat64Array = []
var _points: PackedVector2Array = []


func add(time: float, point: Vector2) -> void:
	if not _times.is_empty() and time <= _times[-1]:
		return
	_times.append(time)
	_points.append(point)
	if _times.size() > KEEP:
		_times.remove_at(0)
		_points.remove_at(0)


func clear() -> void:
	_times.clear()
	_points.clear()


func latest() -> Vector2:
	return _points[-1] if not _points.is_empty() else Vector2.ZERO


func at(time: float) -> Vector2:
	if _times.is_empty():
		return Vector2.ZERO
	if time <= _times[0]:
		return _points[0]
	for i: int in range(_times.size() - 1, 0, -1):
		if time < _times[i - 1]:
			continue
		if time >= _times[i]:
			return _points[i]
		if _points[i].distance_to(_points[i - 1]) > TELEPORT_DISTANCE:
			return _points[i - 1]
		return _points[i - 1].lerp(_points[i], (time - _times[i - 1]) / (_times[i] - _times[i - 1]))
	return _points[-1]
