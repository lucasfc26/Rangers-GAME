class_name SegmentPhysics
extends RefCounted
## Swept point tests for projectiles. Port of server/src/physics/segment.ts.


class BoxEntry:
	extends RefCounted
	## Fraction of the segment where it enters the box; negative when it starts inside.
	var t: float
	var through_side: bool


class PlatformContact:
	extends RefCounted
	var t: float
	var x: float
	var y: float
	## Hit the top surface.
	var landed: bool
	## Direction away from a side that was hit; 0 for tops and undersides.
	var away_x: float
	var material: String


## Where a segment enters a box, or null when it misses. Touching an edge is a miss.
static func box_entry(
	x0: float, y0: float, x1: float, y1: float,
	left: float, top: float, right: float, bottom: float
) -> BoxEntry:
	var dx := x1 - x0
	var dy := y1 - y0
	var enter := -INF
	var exit := INF
	var through_side := false

	if dx == 0.0:
		if x0 <= left or x0 >= right:
			return null
	else:
		var a := (left - x0) / dx
		var b := (right - x0) / dx
		enter = minf(a, b)
		exit = maxf(a, b)
		through_side = true
	if dy == 0.0:
		if y0 <= top or y0 >= bottom:
			return null
	else:
		var a := (top - y0) / dy
		var b := (bottom - y0) / dy
		if minf(a, b) > enter:
			enter = minf(a, b)
			through_side = false
		exit = minf(exit, maxf(a, b))
	if enter >= exit or enter > 1.0 or exit <= 0.0:
		return null
	var entry := BoxEntry.new()
	entry.t = enter
	entry.through_side = through_side
	return entry


## First platform a point crosses on its way. Every platform blocks from every direction. One the
## point already starts inside is ignored, so a character passing through a plank can still shoot.
static func first_platform_contact(
	platforms: Array[ArenaMap.Platform], x0: float, y0: float, x1: float, y1: float
) -> PlatformContact:
	var best: PlatformContact = null
	for p: ArenaMap.Platform in platforms:
		var entry := box_entry(x0, y0, x1, y1, p.x, p.y, p.x + p.w, p.y + p.h)
		if entry == null or entry.t < 0.0 or (best != null and entry.t >= best.t):
			continue
		best = PlatformContact.new()
		best.t = entry.t
		best.material = p.material
		if entry.through_side:
			var from_left := x1 > x0
			best.x = p.x if from_left else p.x + p.w
			best.y = y0 + (y1 - y0) * entry.t
			best.landed = false
			best.away_x = -1.0 if from_left else 1.0
		else:
			var from_above := y1 > y0
			best.x = x0 + (x1 - x0) * entry.t
			best.y = p.y if from_above else p.y + p.h
			best.landed = from_above
			best.away_x = 0.0
	return best
