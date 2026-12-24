extends Node2D
## Visual check of drawn art without a match. Saves a screenshot to --out and quits.


func _ready() -> void:
	add_child(ArenaBackdrop.new())
	var canvas := Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_draw_items.bind(canvas))
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var out := "user://"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().get_texture().get_image().save_png(out + "/gallery.png")
	get_tree().quit()


func _draw_items(canvas: Node2D) -> void:
	var kinds: Array = GameData.weapons_config()["kinds"]
	for i: int in kinds.size():
		WeaponArt.weapon(canvas, kinds[i]["id"], Vector2(140 + i * 170, 160), 0.0, 2.4)
		WeaponArt.weapon(canvas, kinds[i]["id"], Vector2(140 + i * 170, 300), -0.5, 1.0, 0.3)
	WeaponArt.crate(canvas, Vector2(1350, 320), true, 0.3)
	WeaponArt.crate(canvas, Vector2(1480, 320), false, 0.0)
