class_name ArenaBackdrop
extends Node2D
## Painted scenery behind the arena. Far layers are drawn once; clouds and particles move.

## Biome, see ArenaTheme.
var theme := "castle"
## Set on screens that show the scenery without an ArenaView.
var alone := false

var _scenery: Scenery
var _still := StillLayer.new(func(canvas: Node2D) -> void: _scenery.draw_still(canvas))
var _moving := Node2D.new()
var _clock := 0.0


func _ready() -> void:
	show_theme(theme)
	add_child(_still)
	_moving.draw.connect(func() -> void: _scenery.draw_moving(_moving, _clock))
	add_child(_moving)


func show_theme(id: String) -> void:
	theme = id
	_scenery = Scenery.named(id, alone)
	_still.repaint()


func _process(delta: float) -> void:
	_clock += delta
	_moving.queue_redraw()
