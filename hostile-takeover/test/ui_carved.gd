extends "res://test/ui_look.gd"
## A quick look at the carved HUD and menus: pictures only, in about a minute. The checks are in ui_look, ui_hud and ui_siege.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_carved.tscn -- <folder> [sizes] [names that a picture must contain, comma separated]

var only: PackedStringArray


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	only = a[2].split(",") if a.size() > 2 else PackedStringArray()
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps: nothing is drawn while the game only waits. Take it out if the game gets GPU particles
	super()


func shot(name_: String) -> void:
	if only.size() > 0 and not Array(only).any(func(o: String) -> bool: return name_.contains(o)):
		return
	print("%6.1f s  %s" % [Time.get_ticks_msec() / 1000.0, name_])
	await frames(30)                      # menus have come in by then
	RenderingServer.render_loop_enabled = true
	await super(name_)
	RenderingServer.render_loop_enabled = false


func game_pages() -> void:
	RenderingServer.render_loop_enabled = false
	ui._cards.visible = false
	main._prompt.visible = false          # main stands still here, so it can't put its prompt away itself
	await super()


## The title pages take a while: only when a picture of them is wanted.
func title_pages() -> void:
	if only.size() == 0 or Array(only).any(func(o: String) -> bool: return o.begins_with("t")):
		await super()
