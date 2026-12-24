class_name CharacterPage
extends Page
## Choice of character from the main menu. They only differ in looks.


func _init() -> void:
	super(tr("menu.character"))


func _ready() -> void:
	var grid := CharacterGrid.new(Vector2(196, 262))
	body.add_child(UiKit.place(UiKit.panel(UiKit.box(UiKit.NAVY, UiKit.NAVY_DARK, 12, 3, 0)), Rect2(0, 20, 866, 580)))
	grid.position = Vector2(20, 40)
	body.add_child(grid)
	var info := CharacterInfo.new(Vector2(480, 360), true)
	body.add_child(UiKit.place(info, Rect2(890, 20, 500, 560)))
	grid.chosen.connect(func(id: String) -> void:
		Settings.character = id
		info.show_character(id)
	)
	grid.mark(Settings.character)
	info.show_character(Settings.character)
	var save := UiKit.button(tr("common.save"), leave, "pointed_green", 27)
	body.add_child(UiKit.place(save, Rect2(1000, 604, 280, 62)))
	grid.focus_on.call_deferred(Settings.character)


func leave() -> void:
	Settings.save()
	super()
