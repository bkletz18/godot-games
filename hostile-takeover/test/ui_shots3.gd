extends SceneTree
## Pictures of every version 3 screen. Run in a copy of the project:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 -s test/ui_shots3.gd -- outdir [name name...]
var sim: Sim
var ui: UiRoot
var out := "/tmp/ui_out3/"
var only: PackedStringArray


func _initialize() -> void:
	_go()


func shot(name_: String) -> void:
	if only.size() > 0 and not only.has(name_):
		return
	for i in 4:
		ui._dirty = true
		await process_frame
	await create_timer(0.12).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + name_ + ".jpg", 0.9)


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0] + "/"
	only = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	Settings.reset_keys()
	Settings.put("ui_scale", 1.0)
	DirAccess.remove_absolute(UiFacts.BEATEN)
	UiFacts.remember("repo")
	sim = Sim.new(7)
	sim.add_company("Grindstone Global Mining", false, "banker")
	for n: String in ["Limitless Holdings", "Apex Extraction", "Good Neighbor Oil"]:
		sim.add_company(n, true, "engineer")
	for i in 600:
		sim.step(1.0 / 30.0)
	sim.drain_events()
	var s := sim.state
	var c: Dictionary = s.companies[1]
	c.cash = 90000.0
	for p: Vector2i in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(0, 2)]:
		sim.command(1, "claim", {"cx": p.x, "cy": p.y})
	for k: String in ["generator", "farm", "field", "drill", "refinery", "tower"]:
		c.cash = 9000.0
		_put(k)
	c.cash = 5160.0
	c.worth = 7300.0
	UiV3State.fill(s, 1)
	s.foes.clear()
	s.wave = {}
	var back := TextureRect.new()
	back.texture = load("res://assets/art/title.png")
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	ui = UiRoot.new()
	ui.send = func(what: String, args: Dictionary) -> void:
		if what != "mail_read":
			ui.show_reply(sim.command(1, what, args))
	root.add_child(ui)
	var f := FileAccess.open(UiRoot.SAVE, FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	ui._title.refresh()
	await shot("title_main")
	DirAccess.remove_absolute(UiRoot.SAVE)
	for pg: String in ["join", "host", "practice"]:
		ui._title.page(pg)
		await shot("title_" + pg)
	ui.hosting = true
	ui.setup(1)
	ui.show_state(s)
	var net := {"x": 40.0, "y": 40.0, "dir": 0.0, "hp": 71.0, "max": 120.0, "sta": 64.0, "max_sta": 124.0, "mana": 33.0, "max_mana": 100.0, "flasks": 2, "act": "idle", "act_t": 0.0, "combo": 0, "down": false,
		"weapon": "sabre", "armor": "vest", "gun": "pistol", "mag": 5, "mag_max": 8, "reload": 0.0, "ult": 62.0, "shield": 0.0, "spells": ["bolt", "frost", "chain", "heal"], "lock": 0}
	ui.show_fighter(net)
	await shot("invite_wait")
	ui.set_code("A6X42C-FCXH3B-W3EBYE", "Your router didn't open the door by itself. Friends in the same house can join; others may not get through")
	await shot("invite")
	ui.right_click()
	ui.open_menu()
	await shot("menu_code")
	ui.right_click()
	ui.show_event({"kind": "mail", "cid": 1, "id": 4})
	ui.show_event({"kind": "item", "cid": 1, "item": c.items[1]})
	await shot("notes")
	await create_timer(0.4).timeout
	await shot("notes2")
	ui._notes.fresh()
	ui.goals.done.clear()
	for p: Array in [["chapter", "goals"], ["chapter", "boss"], ["mail", ""], ["gear", "items"], ["gear", "melee"], ["stocks", "shares"], ["stocks", "rivals"], ["market", "trucks"], ["build", "defend"], ["build", "power"]]:
		ui.open(p[0], p[1])
		await shot("%s_%s" % p)
	ui.open_mail(3)
	await shot("mail_choice")
	ui.open_item(72)
	await shot("item_other")
	ui._panels["gear"]._swap = 1
	await shot("item_swap")
	ui._panels["gear"]._swap = -1
	ui._panels["gear"]._sure = 72
	await shot("item_scrap")
	ui.open("stocks", "rivals")
	ui._panels["stocks"].pick = 3
	await shot("rival_war")
	while ui.panel_open():
		ui.right_click()
	for bid: int in s.builds:
		if s.builds[bid].cid == 1 and s.builds[bid].kind == "drill":
			ui.set_target(bid)
			s.raids = [{"from": 3, "on": 1, "bid": bid, "at_t": s.t + 13.0, "x": 160.0, "y": 90.0}]
	await shot("target_load")
	ui.right_click()
	ui.show_event({"kind": "raid", "what": "warn", "from": 3, "on": 1, "at": Vector2(160, 90)})
	await shot("raid")
	s.raids = []
	ui.raid = {}
	net.x = UiFacts.portal().x
	net.y = UiFacts.portal().y + 3.0
	ui.open("portal")
	await shot("portal_rift")
	ui.open("portal", "boss")
	await shot("portal_boss")
	ui.right_click()
	UiV3State.rift(s, 1, "fight")
	await shot("rift_hud")
	UiV3State.rift(s, 1, "choose")
	s.rift.chests[0].open = false
	await shot("rift_chest")
	s.rift.chests[0].open = true
	await shot("rift_choose")
	UiV3State.rift(s, 1, "choose", 3)
	await shot("rift_choose3")
	ui.show_event({"kind": "rift", "what": "home", "cid": 1, "goods": {"essence": 14, "voidglass": 3}, "items": s.rift.items[1], "share": 1.0})
	s.rift = {}
	c.depth = 3
	await shot("rift_result")
	ui.right_click()
	UiV3State.rift(s, 1, "fight")
	ui._dirty = true
	await create_timer(0.1).timeout
	net.down = true
	net.hp = 0.0
	await shot("rift_down")
	ui.show_event({"kind": "rift", "what": "home", "cid": 1, "goods": {"essence": 5, "voidglass": 1}, "items": [], "share": 0.33})
	s.rift = {}
	ui._dirty = true
	await create_timer(0.1).timeout
	net.down = false
	net.hp = 100.0
	await shot("rift_died")
	ui.right_click()
	c.chapter = 2
	c.beaten = ["repo"]
	ui.show_event({"kind": "chapter", "cid": 1, "chapter": 2})
	await shot("chapter_card")
	ui.right_click()
	await shot("hud_ch2")
	c.chapter = 1
	c.beaten = []
	c.bosses = 0
	s.boss = 9999
	s.boss_kind = "repo"
	s.foes[9999] = {"kind": "repo", "hp": 700.0, "max": 1100.0, "posture": 62.0, "stag": 0.0, "phase": 1, "act": "idle", "cid": 0, "x": 0.0, "y": 0.0}
	await shot("boss_repo")
	s.boss = 0
	s.foes.clear()
	c.relics = 0
	c.items = []
	c.item = 0
	c.owned_gear.append("sabre")
	c.weapon = "sabre"
	net.x = 40.0
	c.worth = 7300.0
	for id: String in Guide.STEPS:
		if id != "boss":
			ui.goals.done[id] = true
	ui.goals.done.erase("boss")
	ui.goals._now = Guide.todo(Guide.look(s, sim.world, 1), "boss")
	ui.goals._wait = 9999
	await shot("guide_worth")
	c.worth = 9400.0
	ui.goals._now = Guide.todo(Guide.look(s, sim.world, 1), "boss")
	await shot("guide_portal")
	Settings.put("ui_scale", 1.5)
	ui.apply_scale()
	for i in 3:
		await process_frame
	await shot("big_hud")
	ui.open("gear", "items")
	c.items = [UiV3State.item(72, "hammer", 3, ["echoing", "leveraged", "terminating"])]
	await shot("big_items")
	ui.right_click()
	UiV3State.rift(s, 1, "choose")
	await shot("big_choose")
	Settings.put("ui_scale", 1.0)
	quit()


func _put(kind: String) -> void:
	for y in range(0, 24):
		for x in range(0, 24):
			if Checks.can_build(sim.state, sim.world, 1, kind, x, y) == "":
				sim.command(1, "build", {"kind": kind, "x": x, "y": y})
				return
	print("no place for ", kind)
