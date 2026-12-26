class_name Scenery
extends RefCounted
## A biome's background: still layers from far to near, and moving clouds and particles.

const SIZE := Vector2(1600, 900)

static var _light: GradientTexture2D


## `whole` shows an illustrated arena complete, for screens without the arena itself.
static func named(theme: String, whole: bool = false) -> Scenery:
	var look := ArenaTheme.named(theme)
	if look.illustrated:
		var illustration := IllustratedScenery.new(look)
		illustration.whole = whole
		return illustration
	match theme:
		"forest":
			return ForestScenery.new()
		"volcano":
			return VolcanoScenery.new()
	return CastleScenery.new()


func draw_still(_c: CanvasItem) -> void:
	pass


func draw_moving(_c: CanvasItem, _clock: float) -> void:
	pass


## Vertical gradient through evenly spaced colours.
func gradient(c: CanvasItem, colors: Array[Color], top: float = 0.0, bottom: float = SIZE.y) -> void:
	var step := (bottom - top) / (colors.size() - 1)
	for i: int in colors.size() - 1:
		var from := top + step * i
		c.draw_polygon(
			PackedVector2Array([Vector2(-40, from), Vector2(SIZE.x + 40, from), Vector2(SIZE.x + 40, from + step), Vector2(-40, from + step)]),
			PackedColorArray([colors[i], colors[i], colors[i + 1], colors[i + 1]])
		)


static func _soft_light() -> GradientTexture2D:
	if _light == null:
		_light = GradientTexture2D.new()
		_light.width = 256
		_light.height = 256
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5, 0.5)
		_light.fill_to = Vector2(1.0, 0.5)
		_light.gradient = Gradient.new()
		_light.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
		_light.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	return _light


func glow(c: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	c.draw_texture_rect(_soft_light(), Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## A band of hills with a lighter rim and a gradient that fades into mist.
func hills(c: CanvasItem, base: float, amplitude: float, frequency: float, phase: float, color: Color, mist: Color) -> void:
	var ridge := PackedVector2Array()
	for x: int in range(-40, int(SIZE.x) + 41, 16):
		ridge.append(Vector2(x, height_at(x, base, amplitude, frequency, phase)))
	var points := ridge.duplicate()
	var colors := PackedColorArray()
	for i: int in ridge.size():
		colors.append(color)
	points.append(Vector2(SIZE.x + 40, SIZE.y + 40))
	points.append(Vector2(-40, SIZE.y + 40))
	colors.append(mist)
	colors.append(mist)
	c.draw_polygon(points, colors)
	c.draw_polyline(ridge, color.lightened(0.16), 4.0)


func height_at(x: float, base: float, amplitude: float, frequency: float, phase: float) -> float:
	return base + sin(x * frequency + phase) * amplitude + sin(x * frequency * 2.3 + phase * 1.7) * amplitude * 0.35


## Jagged mountains with a lit and a shaded side.
func mountains(c: CanvasItem, base: float, peaks: Array[Vector3], light: Color, shade: Color, snow: Color) -> void:
	for peak: Vector3 in peaks:
		var top := Vector2(peak.x, base - peak.y)
		var half := peak.z
		c.draw_colored_polygon(PackedVector2Array([top, Vector2(peak.x + half, base + 200), Vector2(peak.x - half, base + 200)]), light)
		c.draw_colored_polygon(PackedVector2Array([
			top, Vector2(peak.x + half, base + 200), Vector2(peak.x + half * 0.1, base + 200), Vector2(peak.x + half * 0.16, base - peak.y * 0.4), Vector2(peak.x - half * 0.04, base - peak.y * 0.7)
		]), shade)
		if snow.a > 0.0:
			var drop := peak.y * 0.26
			var spread := half * drop / (peak.y + 200.0)
			c.draw_colored_polygon(PackedVector2Array([
				top, top + Vector2(spread, drop), top + Vector2(spread * 0.4, drop * 0.72), top + Vector2(0, drop * 1.05), top + Vector2(-spread * 0.45, drop * 0.7), top + Vector2(-spread, drop)
			]), snow)


## Cartoon cumulus: flat base, lit crown.
func cloud(c: CanvasItem, at: Vector2, size: float, light: Color, shade: Color) -> void:
	var lobes: Array[Vector3] = [Vector3(-78, 6, 24), Vector3(-44, -10, 36), Vector3(0, -24, 46), Vector3(46, -8, 36), Vector3(80, 8, 22)]
	for lobe: Vector3 in lobes:
		c.draw_circle(at + Vector2(lobe.x, lobe.y + 7) * size, lobe.z * size, shade)
	for lobe: Vector3 in lobes:
		c.draw_circle(at + Vector2(lobe.x - 3, lobe.y - 1) * size, lobe.z * size * 0.92, light)


func drift(clock: float, speed: float, offset: float, margin: float = 160.0) -> float:
	return fposmod(offset + clock * speed, SIZE.x + margin * 2.0) - margin


func hash_at(i: int, salt: int = 0) -> float:
	return fposmod(sin(i * 127.1 + salt * 311.7) * 43758.5453, 1.0)


func pine(c: CanvasItem, foot: Vector2, height: float, color: Color) -> void:
	c.draw_rect(Rect2(foot + Vector2(-height * 0.04, -height * 0.2), Vector2(height * 0.08, height * 0.22)), color.darkened(0.3))
	for i: int in 3:
		var bottom := foot.y - height * (0.12 + 0.26 * i)
		var half := height * (0.27 - 0.06 * i)
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(foot.x, bottom - height * 0.42), Vector2(foot.x + half, bottom), Vector2(foot.x + half * 0.4, bottom - 4), Vector2(foot.x, bottom + 3), Vector2(foot.x - half * 0.4, bottom - 4), Vector2(foot.x - half, bottom)
		]), color.lightened(0.05 * i))
