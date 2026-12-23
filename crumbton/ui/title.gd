class_name TitleScreen
extends Control


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	var back := TextureRect.new()
	back.texture = Art.picture("title")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(back)
	shade.color = Color("22304455")
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(middle)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 12)
	col.custom_minimum_size.x = 380
	middle.add_child(col)
	var name_label := Style.label("Crumbton", 84, Color("ffe9bd"))
	name_label.add_theme_color_override(&"font_outline_color", Style.INK)
	name_label.add_theme_constant_override(&"outline_size", 18)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_label)
	var line := Style.wrapped("You've inherited a tired farm and an empty bakery. Grow it, bake it, sell it, then teach it to run itself.", 18, Color.WHITE)
	line.add_theme_color_override(&"font_outline_color", Style.INK)
	line.add_theme_constant_override(&"outline_size", 6)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(line)
	if Saves.has_save():
		_choice(col, "Continue", true, Style.GREEN)
		_choice(col, "New game (replaces your save)", false, Style.SOFT)
	else:
		_choice(col, "Start", false, Style.GREEN)
	var test := Style.button("Test game: unlimited money, everything unlocked", Color("8a5a2b"))
	test.pressed.connect(func() -> void:
		visible = false
		Game.start_test())
	col.add_child(test)
	var keys := Style.label("Walk with WASD or the arrow keys. E uses things, I opens your backpack, Tab your phone, B the world view.", 15, Color("e6ecf2"))
	keys.add_theme_color_override(&"font_outline_color", Style.INK)
	keys.add_theme_constant_override(&"outline_size", 6)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(keys)


func _choice(col: VBoxContainer, text: String, load_save: bool, color: Color) -> void:
	var b := Style.button(text, color)
	b.custom_minimum_size.y = 50
	b.pressed.connect(func() -> void:
		visible = false
		Game.start(load_save))
	col.add_child(b)
