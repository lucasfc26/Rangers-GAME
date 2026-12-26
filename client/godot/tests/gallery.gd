extends Node2D
## Visual check of drawn art without a match. Saves screenshots to --out and quits.

var _out := "user://"


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out = argument.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--map="):
			only = argument.trim_prefix("--map=")
	if only.is_empty():
		await _page("items", _show_items)
		await _page("characters", _show_characters)
		await _page("poses", _show_poses)
	for id: String in GameData.map_ids():
		if only.is_empty() or only == id:
			await _page("map_" + id, _show_map.bind(id, 0))
			await _page("map_%s_worn" % id, _show_map.bind(id, 1))
			await _page("map_%s_late" % id, _show_map.bind(id, 2))
	get_tree().quit()


func _page(title: String, fill: Callable) -> void:
	var page := Node2D.new()
	add_child(page)
	fill.call(page)
	await get_tree().create_timer(0.12).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, title])
	page.queue_free()


func _show_items(page: Node2D) -> void:
	page.add_child(ArenaBackdrop.new())
	var canvas := Node2D.new()
	page.add_child(canvas)
	canvas.draw.connect(func() -> void:
		var kinds: Array = GameData.weapons_config()["kinds"]
		for i: int in kinds.size():
			WeaponArt.weapon(canvas, kinds[i]["id"], Vector2(140 + i * 170, 160), 0.0, 2.4)
			WeaponArt.weapon(canvas, kinds[i]["id"], Vector2(140 + i * 170, 300), -0.5, 1.0, 0.3)
		WeaponArt.crate(canvas, Vector2(1350, 320), true, 0.3)
		WeaponArt.crate(canvas, Vector2(1480, 320), false, 0.0))


func _character(page: Node2D, id: String, index: int, at: Vector2, size: float) -> CharacterView:
	var view := CharacterView.new()
	page.add_child(view)
	view.setup(id, GameData.player_color(index))
	view.position = at
	view.scale = Vector2.ONE * size
	return view


## Every character: large, and at the size seen in a match.
func _show_characters(page: Node2D) -> void:
	page.add_child(_flat(Color("8fb6d8")))
	var ids: Array = GameData.match_config()["characters"]
	for i: int in ids.size():
		var body := PlayerBody.at(Vector2.ZERO)
		body.grounded = true
		var column := i % 4
		_character(page, ids[i], i, Vector2(200 + column * 400, 400 + 420 * (i / 4)), 4.4).pose(body, true, 0.0, 0.016)
		_character(page, ids[i], i, Vector2(350 + column * 400, 400 + 420 * (i / 4)), 1.0).pose(body, true, 0.0, 0.016)


func _show_poses(page: Node2D) -> void:
	page.add_child(_flat(Color("8fb6d8")))
	var ids: Array = GameData.match_config()["characters"]
	var names: Array[String] = ["run", "jump", "flip", "fall", "charge", "hurt", "throw aim", "throw", "pickup", "victory", "taunt", "death", "crouch", "back weapon"]
	for i: int in names.size():
		var body := PlayerBody.at(Vector2.ZERO)
		body.grounded = true
		var view := _character(page, ids[i % ids.size()], i % 8, Vector2(130 + (i % 7) * 225, 330 + 400 * (i / 7)), 2.6)
		var charge := 0.0
		match names[i]:
			"run":
				body.vx = 240.0
			"jump":
				body.grounded = false
				body.vy = -450.0
				view.react(MovementSimulation.EVENT_JUMPED)
			"flip":
				body.grounded = false
				body.vy = -300.0
				view.react(MovementSimulation.EVENT_DOUBLE_JUMPED)
			"fall":
				body.grounded = false
				body.vy = 600.0
			"charge":
				charge = 1.0
				body.aim = -0.6
			"hurt":
				view.hurt()
			"throw aim":
				view.weapon = "axe"
				view.aiming_throw = true
			"throw":
				view.throw_item()
			"pickup":
				view.pick_up()
			"victory":
				view.gesture = CharacterView.Gesture.VICTORY
			"taunt":
				view.gesture = CharacterView.Gesture.TAUNT
			"death":
				view.die()
			"crouch":
				body.crouching = true
			"back weapon":
				view.weapon = "sword"
		for step: int in 7:
			view.pose(body, true, charge, 0.016)
		var label := UiKit.banner(names[i], 20)
		label.position = view.position + Vector2(-60, 20)
		page.add_child(label)


func _flat(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.size = Vector2(1600, 900)
	return rect


## `wear` is 0 for an intact arena, 1 for a damaged one, 2 for one that has mostly collapsed.
func _show_map(page: Node2D, id: String, wear: int) -> void:
	var map := GameData.arena_map(id)
	var backdrop := ArenaBackdrop.new()
	backdrop.theme = map.theme
	page.add_child(backdrop)
	var arena := ArenaView.new()
	page.add_child(arena)
	var looks := ""
	for i: int in map.cells.size():
		match wear:
			0:
				looks += "0"
			1:
				looks += "1" if i % 9 == 4 else ("2" if i % 13 == 7 else ("4" if i % 7 == 3 else ("3" if i % 11 == 2 else "0")))
			_:
				looks += "0" if i % 5 == 0 else "4"
	arena.show_map(map, looks)
	var ids: Array = GameData.match_config()["characters"]
	for i: int in 8:
		var body := PlayerBody.at(map.spawns[i])
		body.grounded = true
		_character(page, ids[i], i, map.spawns[i], 1.0).pose(body, true, 0.0, 0.016)
