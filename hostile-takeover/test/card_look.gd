extends Node
## Cards up close: one of each rarity, one leaning under the mouse, one from behind.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/card_look.tscn -- <folder>

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1d1416")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	var list := [["burn", 1], ["wide", 1], ["push", 2], ["harv", 1], ["golem", 3], ["prison", 1], ["mother", 1], ["gold", 2], ["fist", 1], ["take", 1]]
	for i in list.size():
		var c := UiCard.new(list[i][0], list[i][1], 210.0)
		add_child(c)
		c.position = Vector2(35 + (i % 5) * 245, 30 + (i / 5) * 340)
		c.size = c.custom_minimum_size
		if i == 1: c.mark = "New"
		if i == 2: c.picked = true
		if i == 3: c.dim = true
		if i == 5: c.flip = 0.80
		if i == 6: c.lean = Vector2(0.2, -0.45); c._to = c.lean; c.still = true; c._mat.set_shader_parameter("on", 1.0); c._mat.set_shader_parameter("lamp", Vector2(0.75, 0.3)); c._push()
	for i in 40: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0] + "/cards.jpg", 0.93)
	get_tree().quit()
