class_name PlayerPlaque
extends Control
## HUD card of one player: name, color, lives, arrow and eliminations.

const SIZE := Vector2(172, 56)
const MAX_HEARTS := 5

var _name := ""
var _color := Color.WHITE
var _border := UiKit.INK
var _lives := 0
var _max_lives := 1
var _armed := false
var _alive := true
var _eliminations := 0
var _weapon := -1
var _flash := 0.0
var _is_me := false


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_player(player: ArenaState.PlayerState, color: Color, max_lives: int, armed: bool, is_me: bool) -> void:
	if player.lives < _lives:
		_flash = 1.0
	_name = player.name
	_color = color
	_lives = player.lives
	_max_lives = max_lives
	_alive = player.alive
	_armed = armed
	_eliminations = player.eliminations
	_weapon = int(player.weapon) - 1
	_is_me = is_me
	modulate.a = 1.0 if player.alive and player.connected else 0.55
	queue_redraw()


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 2.5, 0.0)
		queue_redraw()


func _draw() -> void:
	var fill := UiKit.CREAM.lerp(Color("ff9c8a"), _flash)
	draw_style_box(UiKit.box(Color(fill, 0.92), UiKit.GOLD if _is_me else _border, 12, 3, 0), Rect2(Vector2.ZERO, SIZE))
	CartoonDraw.disc(self, Vector2(18, 18), 9.0, UiKit.INK)
	CartoonDraw.disc(self, Vector2(18, 18), 6.5, _color)
	var font := UiKit.font(16)
	draw_string(font, Vector2(33, 24), _name, HORIZONTAL_ALIGNMENT_LEFT, 104, 15, UiKit.INK)
	if not _alive:
		draw_line(Vector2(12, 40), Vector2(SIZE.x - 12, 40), UiKit.RED, 4.0)
		return
	if _max_lives <= MAX_HEARTS:
		for i: int in _max_lives:
			CartoonDraw.heart(self, Vector2(19 + i * 19, 40), 15.0, UiKit.RED if i < _lives else Color("c9b48c"))
	else:
		CartoonDraw.heart(self, Vector2(19, 40), 15.0, UiKit.RED)
		draw_string(font, Vector2(32, 46), "×%d" % _lives, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.INK)
	# The upper place shows what the next attack uses: a special weapon goes before the arrow.
	if _weapon >= 0:
		WeaponArt.weapon(self, GameData.weapon_kind(_weapon)["id"], Vector2(SIZE.x - 22, 19), -0.5, 0.6)
		if _armed:
			CartoonDraw.arrow(self, Vector2(SIZE.x - 12, 40), -0.35, 22.0)
	elif _armed:
		CartoonDraw.arrow(self, Vector2(SIZE.x - 9, 17), -0.35)
	if _eliminations > 0:
		draw_string(font, Vector2(SIZE.x - 78, 46), "⚔ %d" % _eliminations, HORIZONTAL_ALIGNMENT_RIGHT, 36, 14, UiKit.BROWN)
