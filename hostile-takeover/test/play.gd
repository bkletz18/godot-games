extends Node
## Plays the real game with scripted input and takes pictures. Args after --: solo | practice | host | join
var main
var tag := "solo"
func wait(t): await get_tree().create_timer(t).timeout
func shot(n):
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("/tmp/ht_%s.jpg" % n, 0.88); print(tag, " shot ", n)
func _ready():
	tag = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "solo"
	main = load("res://main.tscn").instantiate(); add_child(main)
	await wait(1.0)
	var S = main.session
	if tag == "solo":
		await shot("title"); main._on_menu("solo", {"name": "Bletz Holdings", "ceo": "engineer", "rivals": 3}); await wait(1.5); await shot("start")
		var c = S.state.companies[S.my_cid]; c.cash = 60000.0
		var home = Vector2i((main._home() / 2.0).floor()); var n = 0
		for kind in ["generator","generator","farm","field","field","field","drill","drill","refinery","kitchen","factory","tower","barracks","warehouse"]:
			var done = false
			for r in range(2, 22):
				if done: break
				for y in range(-r, r + 1):
					if done: break
					for x in range(-r, r + 1):
						if maxi(absi(x), absi(y)) == r and Checks.can_build(S.state, main.world, S.my_cid, kind, home.x + x, home.y + y) == "":
							if S.sim.command(S.my_cid, "build", {"kind": kind, "x": home.x + x, "y": home.y + y}) == "": n += 1; done = true; break
			if not done: print("no place for ", kind)
		print("built ", n)
		for i in 900: S.sim.step(1.0 / 30.0)
		await wait(1.0); await shot("base"); main.ui.open("market"); main.ui._panels["market"].good = "steel"; await wait(.8); await shot("market"); main.ui.open("stocks"); await wait(.6); await shot("stocks")
		var t0 = Time.get_ticks_usec(); var slow = []
		for i in 9000:
			var q = Time.get_ticks_usec(); S.sim.step(1.0 / 30.0); q = Time.get_ticks_usec() - q
			if q > 8000: slow.append([q / 1000, snappedf(S.state.t, 0.1)])
		print("slow steps (ms, time) ", slow)
		print("sim ms/step ", (Time.get_ticks_usec() - t0) / 9000000.0, " t ", S.state.t, " anger ", S.state.anger, " foes ", S.state.foes.size())
		for k in S.state.companies.values(): print(k.name, " cash ", int(k.cash), " worth ", int(k.worth), " price ", k.price)
		await wait(.5); await shot("later")
		S.save(); print("save ", FileAccess.file_exists(Session.SAVE)); main._on_menu("menu", {}); await wait(.3); main._on_menu("continue", {}); await wait(1); print("continued ", S.role, " builds ", S.state.builds.size()); await shot("continued")
	elif tag == "v3":
		main._on_menu("solo", {"name": "Bletz", "ceo": "engineer", "rivals": 3}); await wait(1.5); await shot("a0")
		var c = S.state.companies[S.my_cid]; c.cash = 60000.0; c.chapter = 3; c.weapon = "sabre"; c.armor = "plate"; S.state.t = 700.0
		main.fighter.pos = main._portal() + Vector2(0, -8); await wait(1.0); await shot("a1"); print("prompt ", main._prompt_text.text)
		print("enter '", S.sim.command(S.my_cid, "rift", {"what": "enter"}), "' or '", S.sim.command(S.my_cid, "rift", {"enter": true}), "'"); await wait(2.5); await shot("a2"); print("rift ", S.state.rift.get("phase"), " at ", main.fighter.pos, " blocked ", main._blocked(main.fighter.pos))
		for i in 6: await wait(2.0); main.fighter.hp = 100.0; if i == 2: await shot("a3")
		await shot("a4"); print("left ", S.state.rift.get("left"))
		var n := 0
		while S.state.rift.get("phase", "") in ["fight", "boss"] and n < 120:
			for fid in S.state.foes.keys():
				if S.state.foes[fid].cid == 0: S.sim.foes.hurt(fid, 40.0, S.my_cid)
			main.fighter.hp = 100.0; await wait(.5); n += 1
		await wait(2.0); await shot("a5"); print("phase ", S.state.rift.get("phase"), " bag ", S.state.rift.get("bag"))
		print("leave '", S.sim.command(S.my_cid, "rift", {"what": "leave"}), "' or '", S.sim.command(S.my_cid, "rift", {"leave": true}), "'"); await wait(2.0); await shot("a6"); print("home ", main.fighter.pos, " rift ", S.state.get("rift", {}).size(), " essence ", c.stock.get("essence", 0), " items ", c.get("items", []).size())
		var rival = S.state.companies.keys().filter(func(k): return k != S.my_cid)[0]
		print("raid '", S.sim.command(S.my_cid, "raid", {"on": rival, "squad": 2}), "' feud ", c.get("feud")); main.ui.open("stocks", "rivals"); await wait(.6); await shot("a7"); main.ui.open("mail"); await wait(.6); await shot("a8"); main.ui.open("chapter"); await wait(.6); await shot("a9")
		main._on_menu("menu", {}); await wait(.4)
		for b in ["board"]:
			main._on_menu("practice", {"name": "Bletz", "ceo": "engineer", "boss": b}); await wait(4.0); await shot("b_" + b); print(b, " ", S.state.boss_kind, " hp ", main.fighter.hp); main._on_menu("menu", {}); await wait(.4)
	elif tag == "v4":
		Settings.put("fights", "normal"); main._on_menu("solo", {"name": "Bletz", "ceo": "engineer", "rivals": 2}); await wait(1.5)
		var c = S.state.companies[S.my_cid]; c.cash = 6000.0
		main.ui.open("build"); main.ui._panels["build"].tab = "farm"; main.ui._panels["build"].redo(); await wait(.6); await shot("d0")
		var top := {}
		for h in Checks.help_cells(S.state, main.world, S.my_cid, "farm"):
			if not h.has("land") and (top.is_empty() or h.good > top.good): top = h
		print("farm '", S.sim.command(S.my_cid, "build", {"kind": "farm", "x": top.x, "y": top.y}), "'"); main.fighter.pos = Vector2(top.x + 1, top.y + 3.5) * Defs.CELL; await wait(1.0)
		for crop in ["wheat", "tomato", "emberroot"]:
			main.ui.pick_crop(crop); print(crop, " holding ", main.ui.picked, "/", main.ui.crop, " main ", main._building, "/", main._crop); await wait(.7)
			for i in 2:
				var cells = Checks.help_cells(S.state, main.world, S.my_cid, "field").filter(func(h): return not h.has("land"))
				if cells.is_empty(): print("no soil"); break
				var at = Vector2(cells[0].x + 1, cells[0].y + 1) * Defs.CELL
				for k in 20: main.get_viewport().warp_mouse(main.view.world_to_screen(at)); await get_tree().process_frame
				main._plant(true); await wait(.2)
			await wait(.8); await shot("d_" + crop); main.ui.pick_crop(crop); print("after ", main.ui.picked, "/", main.ui.crop, " main ", main._building, "/", main._crop)
		var kinds = S.state.builds.values().filter(func(b): return b.kind == "field" and b.cid == S.my_cid).map(func(b): return b.make); print("fields ", kinds)
		main.ui.pick_crop("tomato"); await wait(.8)
		var f0 = S.state.builds.values().filter(func(b): return b.kind == "field" and b.cid == S.my_cid)[0]
		for k in 20: main.get_viewport().warp_mouse(main.view.world_to_screen(Vector2(f0.x + 1, f0.y + 1) * Defs.CELL)); await get_tree().process_frame
		await wait(.3); await shot("d_change"); main._plant(true); await wait(.2); print("changed to ", f0.make, " next ", f0.next); main.ui.stop_building(); main.ui.close_panel(main.ui._panels["build"]); await wait(1.5); await shot("d_fields")
		print("hunt now ", S.state.hunt, " call '", S.sim.command(S.my_cid, "hunt", {}), "'"); await wait(1.0)
		if S.state.hunt.is_empty(): await wait(20.0)
		var w = S.state.hunt[S.my_cid]; await shot("e0"); main.fighter.pos = Vector2(w.x, w.y) + Vector2(0, 7); await wait(1.2); await shot("e1")
		var had = c.cash
		for fid in S.state.foes.keys(): S.sim.foes.hurt(fid, 999.0, S.my_cid)
		await wait(.5); await shot("e2"); print("pack paid ", int(c.cash - had), " hunts ", c.get("hunts"), " state ", S.state.hunt)
		main.fighter.pos = main._home(); await wait(1.0)
		var p0 = main.fighter.pos; Input.action_press("move_right"); await wait(1.0); print("ran ", p0.distance_to(main.fighter.pos), " m in 1 s, run ", main.fighter._run); Input.action_release("move_right")
		main.ui._settings.open("play"); await wait(.5); await shot("e3"); main.ui._settings.close(); main._on_menu("menu", {}); await wait(.4)
		for id in ["easy", "normal", "hard"]:
			Settings.put("fights", id); main._on_menu("practice", {"name": "Bletz", "ceo": "engineer", "boss": "repo"}); await wait(2.5)
			var b = S.state.foes[S.state.boss]; print(id, " boss hp ", b.max, " flasks ", main.fighter.flasks, " window ", main.fighter.parry_window()); main._on_menu("menu", {}); await wait(.4)
		Settings.put("fights", "normal")
	elif tag == "boss4":
		main._on_menu("practice", {"name": "Bletz", "ceo": "engineer", "boss": "board"})
		for i in 8: await wait(1.6); main.fighter.hp = 100.0; await shot("c%d" % i)
		var f = S.state.foes[S.state.boss]; print("board hp ", f.hp, " of ", f.max, " foes ", S.state.foes.size()); S.sim.foes.hurt(S.state.boss, f.max * 0.45, S.my_cid); await wait(4.0); main.fighter.hp = 100.0; await shot("c8"); print("phase ", f.get("phase"))
	elif tag == "guide":
		main._on_menu("solo", {"name": "Bletz", "ceo": "engineer", "rivals": 2}); await wait(1.5); await shot("g0"); print(main.ui.goals.how(), main.ui.goals.now())
		for n in 14:
			var g = main.ui.goals.now(); if g.is_empty(): break
			var id = String(g.get("pick", ""))
			if id == "claim":
				main.ui.open("build"); main.ui.pick_build("claim"); await wait(1.6); await shot("g%d" % (n + 1)); S.command("claim", {"cx": g.plot.x, "cy": g.plot.y}); main.ui.stop_building()
			elif id != "" and main.ui.goals.short() <= 0.0:
				main.ui.open("build"); main.ui.pick_build(id); await wait(1.6); await shot("g%d" % (n + 1))
				var top = {}
				for h in Checks.help_cells(S.state, main.world, S.my_cid, id):
					if not h.has("land") and (top.is_empty() or h.good > top.good): top = h
				S.command("build", {"kind": id, "x": top.x, "y": top.y}); main.ui.stop_building()
			else: await wait(1.0); await shot("g%d" % (n + 1))
			await wait(1.4); print(n + 1, " ", id, " -> ", main.ui.goals.how(), " cash ", int(S.state.companies[S.my_cid].cash))
	elif tag == "tour":
		main._on_menu("solo", {"name": "Bletz", "ceo": "engineer", "rivals": 2}); await wait(1.5)
		var c = S.state.companies[S.my_cid]; c.cash = 200000.0; c.points = 14; c.bosses = 1; c.relics = 3
		for g in Defs.GOODS: S.sim.add_stock(S.my_cid, g, 150)
		await shot("t_start"); main.ui.open("build"); await wait(.7); await shot("t_build")
		main.ui.pick_build("drill"); await wait(1.2); await shot("t_drill")
		var cells = Checks.help_cells(S.state, main.world, S.my_cid, "drill"); var t0 = Time.get_ticks_usec(); Checks.help_cells(S.state, main.world, S.my_cid, "drill"); print("help ms ", (Time.get_ticks_usec() - t0) / 1000.0, " cells ", cells.size())
		if not cells.is_empty(): print(Checks.spot_info(S.state, main.world, S.my_cid, "drill", cells[0].get("x", 0), cells[0].get("y", 0)))
		main.ui.pick_build("fence"); await wait(.4)
		main.ui.close_panel(main.ui._panels["build"]); main.ui.pick_build("fence"); await wait(2.5)
		var hq = main._home(); var q0 = main.view.world_to_screen(hq + Vector2(4.5, -7)); var q1 = main.view.world_to_screen(hq + Vector2(4.5, 2.5))
		for i in 30:
			var p: Vector2 = q0.lerp(q1, i / 29.0); get_viewport().warp_mouse(p); var mm := InputEventMouseMotion.new(); mm.position = p; mm.global_position = p; Input.parse_input_event(mm); await get_tree().physics_frame
			if i == 0: Input.action_press("attack")
			await get_tree().physics_frame
		Input.action_release("attack"); await wait(1.0); await shot("t_fence"); print("fences ", S.state.builds.values().filter(func(b): return b.kind == "fence").size())
		var rb := InputEventMouseButton.new(); rb.button_index = MOUSE_BUTTON_RIGHT; rb.pressed = true; rb.position = Vector2(300, 400); Input.parse_input_event(rb); await wait(.2); print("after right click holding ", main.ui.holding()); Input.parse_input_event(rb.duplicate()); await wait(.2); print("panel open ", main.ui.panel_open())
		for id in ["sabre", "spear", "hammer", "glaive"]:
			print(id, " '", S.sim.command(S.my_cid, "gear", {"id": id}), "'"); await wait(.5); await shot("t_w_" + id)
		print(S.sim.add_stock(S.my_cid, "steel", 40), S.sim.add_stock(S.my_cid, "parts", 5), S.sim.command(S.my_cid, "gear", {"id": "shotgun"}), S.sim.command(S.my_cid, "learn", {"id": "stamina"}), S.sim.command(S.my_cid, "hone", {"id": "glaive"})); await wait(.3); print("stamina ", main.fighter.max_stamina)
		main.ui.open("gear"); await wait(.6); await shot("t_gear"); main.ui.open("skills"); await wait(.6); await shot("t_skills"); main.ui.toggle("skills")
		var at = main.fighter.pos + Vector2(4, 0); var f1 = S.sim.foes.spawn("bulwark", at, 0); S.sim.foes.spawn("stalker", at + Vector2(1, 3), 0); S.sim.foes.spawn("needler", at + Vector2(5, -2), 0); await wait(.9)
		main._lock = main._pick_lock(); print("lock ", main._lock); await wait(.4); await shot("t_fight1"); main._pressed[&"shoot"] = true; Input.action_press("shoot"); await wait(.12); await shot("t_fight2"); Input.action_release("shoot"); await wait(.5); await shot("t_fight3"); print("mag ", main.fighter.mag, "/", main.fighter.mag_max)
		main.fighter.ult = 100.0; main._pressed[&"ultimate"] = true; await wait(1.4); await shot("t_ult1"); await wait(1.0); await shot("t_ult2"); print("stage ", not main.fighter.stage.is_empty(), " act ", main.fighter.act); await wait(4)
		main.fighter.hp = 1.0; await wait(6); print("down ", main.fighter.down, " graves ", S.state.graves); await shot("t_dead")
	elif tag == "wake":
		main._on_menu("solo", {"name": "Bletz", "ceo": "engineer", "rivals": 1}); await wait(1.5); await shot("wake0")
		var c = S.state.companies[S.my_cid]; c.cash = 1000.0
		main.fighter.pos = main._portal() + Vector2(0, -9); await wait(1.0); await shot("wake1"); print("poor: ", main._prompt.visible, " ", main._prompt_text.text)
		c.cash = 9000.0; await wait(.6); await shot("wake2"); print("rich: ", main._prompt_text.text, " can walk there: ", not main._blocked(main.fighter.pos))
		var ev := InputEventAction.new(); ev.action = "use"; ev.pressed = true; Input.parse_input_event(ev); await wait(1.2); await shot("wake3")
		print("boss ", S.state.boss, " cash ", int(c.cash), " prompt ", main._prompt.visible)
	elif tag == "practice":
		main._on_menu("practice", {"name": "Bletz", "ceo": "mage"}); await wait(4); await shot("boss1")
		for i in 5:
			await wait(1.7); await shot("boss_%d" % i)
		print("boss ", S.state.boss, " fighter ", main.fighter.to_net())
	elif tag == "fight":
		main._on_menu("practice", {"name": "Bletz", "ceo": "mage"}); await wait(1.0)
		var F = main.fighter; var seen = {}; var parries = 0; var hits = 0; var low = 999.0; var t0 = Time.get_ticks_msec(); var pics = 0; var last_hp = F.hp
		var evs = {}
		S.events.connect(func(l): for e in l: evs[e.kind] = evs.get(e.kind, 0) + 1)
		while Time.get_ticks_msec() - t0 < 150000 and not F.down:
			await get_tree().physics_frame
			var b = S.state.foes.get(int(S.state.boss), {})
			if b.is_empty(): continue
			var bp = Vector2(b.x, b.y); var q = main.view.world_to_screen(bp, 0.0)
			var mm := InputEventMouseMotion.new(); mm.position = q; mm.global_position = q; Input.parse_input_event(mm); get_viewport().warp_mouse(q)
			for a in ["guard", "attack", "roll", "move_up"]: Input.action_release(a)
			var d = F.pos.distance_to(bp)
			var a = b.atk
			if b.act == "attack" and not a.is_empty() and not seen.has(a.seq):
				var left = a.windup - b.act_t
				if left < 0.10 and left > -0.02:
					seen[a.seq] = true; var ev := InputEventAction.new(); ev.action = "roll" if a.red else "guard"; ev.pressed = true; Input.parse_input_event(ev); Input.action_press(ev.action); parries += 1
			elif d > 3.6: Input.action_press("move_up")
			elif F.act == "idle" or F.act == "walk":
				if F.stamina > 45 and (b.act != "attack" or b.act_t > a.get("windup", 0.0)):
					var ev := InputEventAction.new(); ev.action = "attack"; ev.pressed = true; Input.parse_input_event(ev); hits += 1
			if pics < 6 and (Time.get_ticks_msec() - t0) > 3500 * (pics + 1): shot("fight_%d" % pics); pics += 1
		var b2 = S.state.foes.get(int(S.state.boss), {})
		print("fight over: hp ", F.hp, " down ", F.down, " boss hp ", b2.get("hp"), "/", b2.get("max"), " phase ", b2.get("phase"), " presses ", parries, " attacks ", hits, " secs ", (Time.get_ticks_msec() - t0) / 1000.0, " events ", evs)
	elif tag == "host":
		main._on_menu("host", {"name": "Hostco", "ceo": "banker", "rivals": 1}); await wait(4.6); for k in 12: await wait(.35); print("HOST sees ", S.state.fighters.keys(), " ", S.state.fighters.get(3, {}).get("x"))
		print("HOST companies ", S.state.companies.values().map(func(c): return c.name), " fighters ", S.state.fighters.keys()); await shot("host"); await wait(6)
		print("HOST builds ", S.state.builds.values().map(func(b): return [b.kind, b.cid]))
	elif tag == "join":
		await wait(3); main._on_menu("join", {"name": "Guestco", "ceo": "mage", "address": "127.0.0.1", "rivals": 0}); await wait(3)
		print("JOIN cid ", S.my_cid, " companies ", S.state.get("companies", {}).size(), " t ", S.state.get("t"))
		var home = Vector2i((main._home() / 2.0).floor())
		for y in range(-8, 9):
			for x in range(-8, 9):
				if Checks.can_build(S.state, main.world, S.my_cid, "generator", home.x + x, home.y + y) == "": S.command("build", {"kind": "generator", "x": home.x + x, "y": home.y + y}); y = 99; break
			if y == 99: break
		await wait(2); print("JOIN sees fighters ", S.state.fighters.keys(), " builds ", S.state.builds.size(), " t ", S.state.t, " cash ", S.state.companies[S.my_cid].cash); await shot("join")
	print(tag, " done"); get_tree().quit()
