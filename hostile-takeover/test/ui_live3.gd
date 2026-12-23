extends Node
## The real game, one trip into the Rift through the real menus. Run test/ui_live3.tscn; args after --: outdir
var main: Node
var out := "/tmp/ui_out3/"


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(out + n + ".jpg", 0.9)


func key(action: String) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputMap.action_get_events(action)[0].duplicate()
		e.pressed = down
		get_viewport().push_input(e, true)
		await get_tree().process_frame


func btn(begins: String, from: Node) -> UiW.Btn:
	for n in from.find_children("*", "Button", true, false):
		if n is UiW.Btn and n.is_visible_in_tree() and n.text.begins_with(begins):
			return n
	return null


func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0] + "/"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	main.ui._title.choose("solo")
	await wait(1.5)
	var ui: UiRoot = main.ui
	var S: Session = main.session
	S.events.connect(func(l: Array) -> void:
		for e: Dictionary in l:
			if e.kind == "warp" and int(e.cid) == S.my_cid:
				main.fighter.pos = e.at)
	main.fighter.pos = UiFacts.portal() + Vector2(0, 4)
	await wait(0.8)
	await shot("live_portal")
	await key("use")
	await wait(0.5)
	print("portal menu ", ui._panels.portal.visible, "  boss ", S.state.boss)
	await shot("live_portal_menu")
	ui._panels.portal.tab = "rift"
	ui._panels.portal.redo()
	btn("Go in", ui._panels.portal).pressed.emit()
	await wait(2.5)
	print("rift ", S.state.rift.get("phase"), " party ", S.state.rift.get("party"), " menu ", ui._panels.portal.visible)
	await shot("live_rift")
	for i in 120:                # clear it the short way
		for fid: int in S.state.foes.keys():
			if int(S.state.foes[fid].cid) == 0:
				S.sim.foes.hurt(fid, 9999.0, S.my_cid)
		main.fighter.hp = main.fighter.max_hp
		await wait(0.25)
		if S.state.rift.get("phase", "") == "choose":
			break
	await wait(1.0)
	print("phase ", S.state.rift.get("phase"), " bag ", S.state.rift.get("bag"), " card ", ui._cards.visible)
	await shot("live_chest")
	var box: Variant = ui.facts.chest()
	if box != null:
		main.fighter.pos = box
	await wait(1.5)
	print("card ", ui._cards.now)
	await shot("live_choose")
	btn("Take the bag", ui._cards).pressed.emit()
	await wait(2.0)
	print("home ", S.state.rift, " card ", ui._cards.now)
	await shot("live_home")
	get_tree().quit()
