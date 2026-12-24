class_name SnapshotTrack
extends RefCounted
## Recent snapshots of a remote object: positions to interpolate plus whatever state came along.

const KEEP := 24
## A jump longer than this between two snapshots is a teleport (respawn, return), not motion.
const TELEPORT_DISTANCE := 160.0


class Snapshot:
	extends RefCounted
	var time: float
	var point: Vector2
	var data: Variant


var _snapshots: Array[Snapshot] = []


func add(time: float, point: Vector2, data: Variant = null) -> void:
	if not _snapshots.is_empty() and time <= _snapshots[-1].time:
		return
	var snapshot := Snapshot.new()
	snapshot.time = time
	snapshot.point = point
	snapshot.data = data
	_snapshots.append(snapshot)
	if _snapshots.size() > KEEP:
		_snapshots.pop_front()


func is_empty() -> bool:
	return _snapshots.is_empty()


func latest() -> Snapshot:
	return _snapshots[-1]


## Interpolated position, with the state of the snapshot at or before that time.
func at(time: float) -> Snapshot:
	for i: int in range(_snapshots.size() - 1, -1, -1):
		var from := _snapshots[i]
		if time < from.time:
			continue
		if i == _snapshots.size() - 1:
			return from
		var to := _snapshots[i + 1]
		var result := Snapshot.new()
		result.time = time
		result.data = from.data
		result.point = from.point
		if from.point.distance_to(to.point) <= TELEPORT_DISTANCE:
			result.point = from.point.lerp(to.point, (time - from.time) / (to.time - from.time))
		return result
	return _snapshots[0]
