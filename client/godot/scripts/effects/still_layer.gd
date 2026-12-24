class_name StillLayer
extends Node2D
## A drawing kept as one image the size of the arena and repainted only on request. Hundreds of shapes
## then cost one draw call per frame. Sharp at every window size, because it is painted at that size.

const SIZE := Vector2i(1600, 900)

## Receives the canvas to paint on.
var _paint: Callable
var _viewport := SubViewport.new()
var _canvas := Node2D.new()


func _init(paint: Callable) -> void:
	_paint = paint


func _ready() -> void:
	_viewport.disable_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_2d = get_viewport().msaa_2d
	_viewport.size_2d_override = SIZE
	_viewport.size_2d_override_stretch = true
	_canvas.draw.connect(func() -> void: _paint.call(_canvas))
	_viewport.add_child(_canvas)
	add_child(_viewport)
	# Colours in a transparent viewport are already multiplied by their alpha.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend
	get_window().size_changed.connect(_fit_window)
	_fit_window()


func repaint() -> void:
	_canvas.queue_redraw()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _fit_window() -> void:
	var zoom := maxf(get_window().get_final_transform().get_scale().x, 0.1)
	_viewport.size = Vector2i((Vector2(SIZE) * zoom).ceil())
	repaint()


func _draw() -> void:
	draw_texture_rect(_viewport.get_texture(), Rect2(Vector2.ZERO, SIZE), false)
