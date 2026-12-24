class_name GameLogo
extends TextureRect
## The RANGERS logo, floating gently.

var _clock := randf() * 4.0
var _home := Vector2.ZERO


static func create(top_left: Vector2, width: float) -> GameLogo:
	var logo := GameLogo.new()
	logo.texture = load(ArtBox.FOLDER + "logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.size = Vector2(width, width * logo.texture.get_height() / logo.texture.get_width())
	logo.position = top_left
	logo._home = top_left
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return logo


func _process(delta: float) -> void:
	_clock += delta
	position.y = _home.y + size.x * 0.007 * sin(_clock * 1.6)
