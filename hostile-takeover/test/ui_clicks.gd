extends SceneTree
## Presses real buttons with a real mouse and checks what the rules did. Needs a window (xvfb-run), because it moves the pointer.

var sim: Sim
var ui: UiRoot
var bad := 0
var through := 0


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":       # no pointer to move and no clipboard there: it used to hang half way instead of saying so
		print("FAIL this test needs a window. Run it under xvfb-run, as the first lines of the file say")
		quit(2)
		return
	create_timer(170.0).timeout.connect(func() -> void:       # a broken step must end the run, not hang it
		print("FAIL ran out of time: a step above never came back")
		quit(3))
	_go()


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


func click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	Input.warp_mouse(root.get_screen_transform() * at)
	await process_frame
	await process_frame
	for down: bool in [true, false]:
		var mv := InputEventMouseMotion.new()
		mv.position = at
		root.push_input(mv, true)
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		root.push_input(e, true)
		await process_frame
		await process_frame


func press(action: String) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputMap.action_get_events(action)[0].duplicate()
		e.pressed = down
		root.push_input(e, true)
		await process_frame


func btn(begins: String, from: Node = ui) -> UiW.Btn:
	for n in from.find_children("*", "Button", true, false):
		if n is UiW.Btn and n.is_visible_in_tree() and n.text.begins_with(begins):
			return n
	return null


func hit(begins: String, from: Node = ui) -> void:
	var b := btn(begins, from)
	if b == null:
		ok(false, "button '%s' is there" % begins)
		return
	await click(b.get_global_rect().get_center())


func _go() -> void:
	await process_frame
	Session.folder = "user://test-ui-clicks/"       # the title reads the save slots: never the player's own
	Settings.reset_keys()
	Settings.put("ui_scale", 1.0)
	sim = Sim.new(7)
	sim.add_company("Me", false, "banker")
	for n: String in ["Limitless", "Apex", "Oil"]:
		sim.add_company(n, true, "engineer")
	for i in 60:
		sim.step(0.05)
	var c: Dictionary = sim.state.companies[1]
	c.cash = 9000.0
	c.orders.sell = false
	c.stock.steel = 30
	ui = UiRoot.new()
	ui.send = func(what: String, args: Dictionary) -> void: ui.show_reply(sim.command(1, what, args))
	root.add_child(ui)
	var spy := Spy.new()
	spy.host = self
	root.add_child(spy)
	root.move_child(spy, 0)       # like main.gd: it hears what the menus leave over
	var chose := []
	ui.menu_choice.connect(func(w: String, i: Dictionary) -> void: chose.append([w, i]))
	await create_timer(0.1).timeout
	await hit("New game")
	await create_timer(0.1).timeout
	await click(Vector2(700, 600), MOUSE_BUTTON_RIGHT)
	ok(ui._title._at == "main", "right click goes back a page on the title")
	await hit("New game")
	await create_timer(0.1).timeout
	await hit("Start solo")
	ok(chose.size() == 1 and chose[0][0] == "solo" and chose[0][1].has_all(["name", "ceo", "rivals"]), "title starts a solo game")
	ui.setup(1)
	ui.show_state(sim.state)
	ui.show_fighter({"hp": 50.0, "max": 100.0, "sta": 50.0, "mana": 50.0, "flasks": 3, "down": false, "weapon": "pipe"})
	await create_timer(0.3).timeout
	var n0 := through
	await click(Vector2(640, 360))
	ok(through == n0 + 1 and not ui.mouse_over_ui(), "a click on the world reaches the game")
	await press("market")
	await create_timer(0.3).timeout
	ok(ui.panel_open(), "X opens the market")
	n0 = through
	var cash: float = c.cash
	var want := ui.rules.sell_total("steel", 10)
	await hit("Sell 10", ui._panels["market"])
	ok(int(c.stock.steel) == 20 and absf(c.cash - cash - want) < 0.01, "sell 10 pays what the button said")
	ok(through == n0, "a click on a panel stays in the panel")
	ok(ui.mouse_over_ui(), "mouse_over_ui is true over a panel")
	cash = c.cash
	want = ui.rules.buy_total("steel", 10)
	await hit("Buy 10", ui._panels["market"])
	ok(int(c.stock.steel) == 30 and absf(cash - c.cash - want) < 0.01, "buy 10 costs what the button said")
	await press("company")
	await create_timer(0.3).timeout
	await hit("$1,500")
	ok("yield" in c.research, "research")
	await press("stocks")
	await create_timer(0.3).timeout
	var other: int = ui._panels["stocks"].pick
	cash = c.cash
	want = ui.rules.shares_total(other, 5, "shares_buy")
	await hit("Buy 5", ui._panels["stocks"])
	ok(int(sim.state.companies[other].shares.get(1, 0)) == 5 and absf(cash - c.cash - want) < 0.01, "buy 5 shares at the price shown")
	await press("bank")
	await create_timer(0.3).timeout
	await hit("Borrow $1,000")
	ok(c.loans.size() == 1, "borrow")
	await create_timer(0.3).timeout
	await hit("Repay all")
	ok(c.loans.is_empty(), "repay all")
	c.cash = 10.0
	await press("gear")
	await create_timer(0.3).timeout
	ui._panels["gear"].pick["melee"] = "sabre"
	ui._panels["gear"].redo()
	await create_timer(0.2).timeout
	await hit("Make it")
	ok(not "sabre" in c.owned_gear and ui._toast.get_child_count() > 0, "a blocked button says why")
	var picks := []
	ui.build_picked.connect(func(k: String) -> void: picks.append(k))
	await press("build")
	ok(ui.is_building() and not ui.holding(), "build tray counts as building")
	ui.pick_build("claim")
	await press("close")
	ok(picks == ["claim", ""] and ui._panels["build"].visible, "Esc drops the tool first")
	ui.set_target(sim.state.builds.keys()[0])
	await press("close")
	ok(ui.target == 0 and ui._panels["build"].visible, "Esc closes the top panel")
	await press("close")
	ok(not ui.panel_open() and not ui.is_building(), "Esc closes the last panel")
	await press("close")
	await create_timer(0.1).timeout
	await hit("Leave the game")
	ok(chose[-1][0] == "menu", "leave the game")
	ui._menu.visible = false
	await _right_clicks()
	await _keys()
	await _cards()
	await _map()
	UiV3State.fill(sim.state, 1)
	RenderingServer.render_loop_enabled = false      # nobody is watching, and it is ten times as fast
	await _every_button()
	await _rest()
	RenderingServer.render_loop_enabled = true
	for p: String in ["market", "stocks", "company", "bank", "gear", "build", "skills"]:
		ui.open(p)
		var t := Time.get_ticks_usec()
		for i in 20:
			ui._panels[p].tick()
		print("%s refresh %.2f ms" % [p, (Time.get_ticks_usec() - t) / 20000.0])
	print("problems: ", bad)
	quit(bad)


static var CODE := JoinCode.make("81.20.3.4", "192.168.1.20", 24650)
const PAGES := {"build": ["farm", "mine", "make", "defend", "power", "land"], "market": ["goods", "contracts", "trucks", "news"], "bank": ["loans", "insure", "lend", "auctions"], "stocks": ["shares", "rivals"],
	"company": ["hq", "orders", "numbers", "council", "players"], "gear": ["melee", "guns", "items", "armor", "spells"], "skills": [""],
	"chapter": ["goals", "boss"], "mail": [""], "portal": ["rift", "boss"]}


## The big map by its key and all of its buttons. test/ui_map.gd looks at the rest.
func _map() -> void:
	sim.state.fighters[1] = {"x": 40.0, "y": 44.0}
	ui.show_fighter({"x": 40.0, "y": 44.0, "hp": 50.0, "max": 100.0, "sta": 50.0, "mana": 50.0, "flasks": 3, "down": false, "weapon": "pipe"})
	await press("map")
	await create_timer(0.8).timeout
	ok(ui.map_open() and ui.land.done, "%s opens the map" % UiSkin.key("map"))
	var n0 := through
	var tools: Array = ui._map.find_children("*", "Button", true, false)
	for i in tools.size():
		var was := [ui._map.k, ui._map.mid, ui.map_open()]
		await click(tools[i].get_global_rect().get_center())
		ok(was != [ui._map.k, ui._map.mid, ui.map_open()], "map button '%s' does something" % tools[i].tooltip_text)
		if i == 1:
			ui._map.mid.x += 20.0         # looked away, so that the next one has something to do
	ok(not ui.map_open() and through == n0, "the last one closes it, and no click reached the game")
	var mini := ui._mini.get_global_rect().get_center()
	await create_timer(0.3).timeout
	await click(mini)
	ok(ui._mini.visible and through == n0 + 1, "a click on the small map goes to the game")
	await press("map")
	await click(Vector2(640, 400), MOUSE_BUTTON_RIGHT)
	ok(not ui.map_open() and not ui.panel_open(), "right click closes the map")
	ui.open("build", "land")
	await create_timer(0.2).timeout
	await hit("Open the map", ui._panels["build"])
	ok(ui.map_open() and not ui._panels["build"].visible, "the Land page opens the map")
	ui.close_map()


## Version 3: the portal, the choice in the Rift, the cards, mail and the join box.
func _cards() -> void:
	var s := sim.state
	var c: Dictionary = s.companies[1]
	var sent := []
	var old := ui.send
	ui.send = func(what: String, args: Dictionary) -> void: sent.append([what, args])
	s.foes.clear()
	s.wave = {}
	s.boss = 0
	UiV3State.fill(s, 1)
	var gate := UiFacts.portal()
	var net := {"x": 10.0, "y": 10.0, "hp": 50.0, "max": 100.0, "sta": 50.0, "mana": 50.0, "flasks": 3, "down": false, "weapon": "pipe"}
	ui.show_fighter(net)
	await press("use")
	ok(not ui.panel_open() and ui.prompt().is_empty(), "E far from the portal is left to the game")
	net.x = gate.x
	net.y = gate.y + 2.0
	ok(not ui.prompt().is_empty(), "prompt() has the portal's line there")
	await press("use")
	await create_timer(0.3).timeout
	ok(ui._panels.portal.visible, "E at the portal opens it")
	ui._panels.portal.tab = "rift"
	ui._panels.portal.redo()
	c.cash = 9000.0
	await create_timer(0.3).timeout
	await hit("Go in", ui._panels.portal)
	ok(sent == [["rift", {"enter": true}]], "Go in sends rift enter %s" % [sent])
	UiV3State.rift(s, 1, "fight")
	await create_timer(0.5).timeout
	ok(not ui.panel_open() and not ui._cards.visible and not ui._nav_btns.build.visible, "inside: the portal menu is gone and so is Build")
	UiV3State.rift(s, 1, "choose")
	s.rift.chests[0].open = false
	await create_timer(0.5).timeout
	ok(not ui._cards.visible, "the choice waits for the chest")
	s.rift.chests[0].open = true
	await create_timer(0.5).timeout
	ok(ui._cards.visible and ui.mouse_over_ui(), "then it comes up")
	await click(Vector2(100, 400), MOUSE_BUTTON_RIGHT)
	ok(ui._cards.visible, "right click doesn't throw the choice away")
	await press("gear")
	await create_timer(0.4).timeout
	ok(ui._panels.gear.visible and not ui._cards.visible, "gear can be changed between depths")
	await press("gear")
	await create_timer(0.4).timeout
	sent.clear()
	await hit("Go to depth 3", ui._cards)
	ok(sent == [["rift", {"deeper": true}]], "deeper %s" % [sent])
	await create_timer(1.6).timeout
	sent.clear()
	await hit("Take the bag home", ui._cards)
	ok(sent == [["rift", {"leave": true}]], "home %s" % [sent])
	ui.show_event({"kind": "rift", "what": "home", "cid": 1, "goods": {"essence": 14}, "items": s.rift.items[1], "share": 1.0})
	s.rift = {}
	ui._cards.tick()
	s.foes[7] = {"kind": "brute", "x": net.x + 5.0, "y": net.y, "hp": 9.0, "max": 9.0, "act": "idle", "cid": 0, "dir": 0.0, "posture": 0.0, "stag": 0.0, "slow": 0.0, "phase": 0, "atk": {}, "act_t": 0.0}
	ui.show_event({"kind": "chapter", "cid": 1, "chapter": 2})
	ui.show_event({"kind": "mail", "cid": 1, "id": 4})
	await create_timer(0.6).timeout
	ok(not ui._cards.visible and ui._notes.get_child_count() == 0, "nothing pops up while a brute stands there")
	s.foes.clear()
	await create_timer(0.6).timeout
	ok(ui._cards.now.get("kind", "") == "result" and ui._cards.now.home == {"essence": 14}, "what you brought home shows once it is gone")
	await hit("Back to work", ui._cards)
	await create_timer(0.5).timeout
	ok(ui._cards.now.get("kind", "") == "chapter", "then the chapter")
	await hit("See the goals", ui._cards)
	await create_timer(0.3).timeout
	ok(ui._panels.chapter.visible, "its button opens the goals")
	await press("chapter")
	ok(not ui.panel_open(), "J closes them")
	await click(ui._hud._chap.get_global_rect().get_center())
	ok(ui._panels.chapter.visible, "a click on the chapter line opens them")
	await press("chapter")
	await create_timer(0.5).timeout
	ok(ui._notes.get_child_count() == 1, "Pam's slip is up")
	await click(ui._notes.get_child(0).get_global_rect().get_center())
	await create_timer(0.3).timeout
	ok(ui._panels.mail.visible and ui._panels.mail.pick == 4, "a click on it opens that mail")
	ui.open_mail(3)
	await create_timer(0.3).timeout
	sent.clear()
	await hit("Keep them", ui._panels.mail)
	ok(sent.has(["mail_choose", {"id": 3, "choice": "keep"}]), "an answer goes out %s" % [sent])
	await press("mail")
	await click(ui._hud._mail_x.get_global_rect().get_center())
	ok(ui._panels.mail.visible, "the envelope opens the mail")
	await press("mail")
	ui.hosting = true
	ui._cards.push({"kind": "invite"})
	await create_timer(0.5).timeout
	ok(btn("Copy", ui._cards).why != "", "no code yet: Copy says so")
	ui.set_code(CODE, "")
	await create_timer(0.5).timeout
	await hit("Copy", ui._cards)
	ok(DisplayServer.clipboard_get() == CODE, "Copy copies the code")
	await hit("Start working", ui._cards)
	ok(not ui._cards.visible, "and the card is gone")
	ui.hosting = false
	# what a guest types
	var chose := []
	ui.menu_choice.connect(func(w: String, i: Dictionary) -> void: chose.append([w, i]))
	ui._title.visible = true
	ui._title.page("join")
	await create_timer(0.1).timeout
	await hit("Paste", ui._title)
	await hit("Join", ui._title)
	ok(ui._title._at == "who" and chose.is_empty() or chose[-1][0] != "join", "the code leads to step 2: who you are")
	await hit("Join the game", ui._title)
	ok(chose[-1][0] == "join" and chose[-1][1].get("code", "") == CODE and not chose[-1][1].has("address"), "pasted code goes out as a code")
	ui._title._addr.text = "192.168.1.20"
	await hit("Join", ui._title)
	ok(chose[-1][1].get("address", "") == "192.168.1.20" and not chose[-1][1].has("code"), "an address goes out as an address")
	ui._title.page("practice")
	await create_timer(0.1).timeout
	for p in ui._title.find_children("*", "PanelContainer", true, false):
		if p.get_meta("boss", "") == "board":
			await click(p.get_global_rect().get_center())
			break
	await create_timer(0.1).timeout
	await hit("Fight the Chairman", ui._title)
	ok(chose[-1][0] == "practice" and chose[-1][1].boss == "board", "the Chairman can be practised unbeaten")
	ui.practice = false
	ui._title.visible = false
	s.rift = {}
	ui.send = old


func _right_clicks() -> void:
	var world := Vector2(560, 380)
	for p: String in PAGES:
		ui.open(p)
		await process_frame
		var r: Rect2 = ui._panels[p].get_global_rect()
		var over := Vector2(r.end.x - 40.0, r.end.y - 60.0)
		await click(over, MOUSE_BUTTON_RIGHT)
		ok(not ui.panel_open(), "right click on the %s menu closes it" % p)
	ui.open("market")
	var n0 := through
	await click(world, MOUSE_BUTTON_RIGHT)
	ok(not ui.panel_open() and through == n0, "right click on the world closes a menu, and nothing else")
	await click(world, MOUSE_BUTTON_RIGHT)
	ok(through == n0 + 1 and not ui.panel_open(), "right click with nothing open is left to the game")
	ui.open("build", "mine")
	ui.pick_build("drill")
	ok(ui.right_click() and not ui.holding() and ui.panel_open(), "right_click() puts down what you place first")
	ok(ui.right_click() and not ui.panel_open() and not ui.right_click(), "then closes the menu, then says there is nothing left")
	ui.open("bank")
	ui.set_target(sim.state.builds.keys()[0])
	ok(ui.right_click() and ui.target == 0 and ui.right_click() and not ui.panel_open(), "building panel, then the menu under it")
	await press("close")
	ok(ui._menu.visible, "Esc with nothing open shows the pause menu")
	await click(Vector2(100, 300), MOUSE_BUTTON_RIGHT)
	ok(not ui._menu.visible, "right click closes the pause menu")
	ui.open_menu()
	await create_timer(0.1).timeout
	await hit("Settings", ui._menu)
	ok(ui._settings.visible, "settings open from the pause menu")
	await click(Vector2(100, 300), MOUSE_BUTTON_RIGHT)
	ok(not ui._settings.visible and ui._menu.visible, "right click closes settings, then the menu")
	ui.right_click()


func _action_btn(action: String) -> UiW.Btn:
	for n in ui._settings.find_children("*", "Button", true, false):
		if n.get_meta("action", "") == action:
			return n
	return null


func _send(e: InputEvent) -> void:
	for down: bool in [true, false]:
		e = e.duplicate()
		e.pressed = down
		root.push_input(e, true)
		await process_frame


func _keys() -> void:
	ui.open_settings("keys")
	await create_timer(0.1).timeout
	await click(_action_btn("market").get_global_rect().get_center())
	await create_timer(0.1).timeout
	ok(ui._settings.asking(), "a click on a key waits for the new one")
	var e := InputEventKey.new()
	e.physical_keycode = KEY_Q
	await _send(e)
	await create_timer(0.1).timeout
	ok(UiSkin.key("market") == "Q" and UiSkin.key("flask") == "none", "Q now opens the market and the flask lost it")
	ok(ui._settings._note_bad and ui._settings._note.contains("Drink a flask"), "it warns: " + ui._settings._note)
	await click(_action_btn("flask").get_global_rect().get_center())
	await create_timer(0.1).timeout
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_XBUTTON1
	m.position = Vector2(640, 300)
	await _send(m)
	await create_timer(0.1).timeout
	ok(UiSkin.key("flask") == "Mouse 4", "a mouse button works as a key")
	await click(_action_btn("roll").get_global_rect().get_center())
	await create_timer(0.1).timeout
	m = InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_RIGHT
	m.position = Vector2(640, 300)
	await _send(m)
	await create_timer(0.1).timeout
	ok(UiSkin.key("roll") == "Right click" and ui._settings.visible, "right click can be a key, and doesn't close settings while asked for")
	await click(_action_btn("roll").get_global_rect().get_center())
	await create_timer(0.1).timeout
	await press("close")
	ok(not ui._settings.asking() and ui._settings.visible, "Esc cancels the question, not the screen")
	await create_timer(0.1).timeout
	await hit("Reset all keys", ui._settings)
	await create_timer(0.1).timeout
	ok(UiSkin.key("market") == "X" and UiSkin.key("map") == "M" and UiSkin.key("flask") == "Q" and UiSkin.key("roll") == "Space" and UiSkin.key("guard") == "F" and UiSkin.key("heavy") == "Right click", "reset brings every key back (guard %s, heavy %s)" % [UiSkin.key("guard"), UiSkin.key("heavy")])
	await hit("Game", ui._settings)
	await create_timer(0.1).timeout
	var was: bool = Settings.v("numbers")
	var sw: Array = ui._settings.find_children("*", "Button", true, false).filter(func(n: Node) -> bool: return n is UiW.Switch)
	await click(sw[3].get_global_rect().get_center())
	ok(bool(Settings.v("numbers")) != was, "a switch changes its setting")
	Settings.put("numbers", was)
	await hit("Done", ui._settings)
	ok(not ui._settings.visible, "Done closes settings")


## Presses every button on every page with the mouse and checks that each one does something: sends an order, moves the menu, or says why not.
func _every_button() -> void:
	var keep: Dictionary = sim.state.duplicate(true)
	var sent := []
	var odd := {}
	ui.send = func(what: String, args: Dictionary) -> void:
		var r := sim.command(1, what, args)
		sent.append([what, args, r])
		ui.show_reply(r)
	var pressed_ := 0
	var dead := []
	for p: String in PAGES:
		for tb: String in PAGES[p]:
			var k := 0
			while true:
				ui.stop_building()
				sim.state = keep.duplicate(true)
				var c: Dictionary = sim.state.companies[1]
				c.cash = 60000.0
				c.points = 3
				c.relics = 2
				c.debt_limit = 9000
				for g: String in Defs.GOODS:
					c.stock[g] = 60
				ui._panels.market.good = "steel"
				ui._panels.market.amount = 10
				ui._panels.bank.amount = 1000
				ui._panels.stocks.amount = 5
				ui._panels.stocks.pick = 2
				c.shares = {1: 55, 0: 40, 2: 5}
				sim.state.companies[2].shares[1] = 8
				ui._panels.gear.pick = {"melee": "sabre", "guns": "pistol", "armor": "vest", "spells": "void"}
				ui._panels.skills.pick = "stamina"
				ui.show_state(sim.state)
				while ui.panel_open():
					ui.right_click()
	
				ui.open(p, tb)
				for i in 3:
					await process_frame
				var pan: UiPanel = ui._panels[p]
				var list: Array = pan.find_children("*", "Control", true, false).filter(func(n: Control) -> bool:
					return n.is_visible_in_tree() and (n is Button or n is UiW.Tile or n is UiSkills.Knot or (n is UiW.Line and n.mouse_filter == Control.MOUSE_FILTER_STOP)))
				if k >= list.size():
					break
				var n: Control = list[k]
				k += 1
				if n.get_parent().get_parent() != null and pan.scroll.is_ancestor_of(n):
					pan.scroll.ensure_control_visible(n)
					for i in 2:
						await process_frame
				var at := n.get_global_rect().get_center()
				if n.size.y < 28.0 or n.size.x < 28.0:
					odd["%s/%s small button %s %s" % [p, tb, n.get("text"), n.size]] = true
				var name_: String = String(n.text) if n is Button else (n.name_ if n is UiW.Tile else n.get_class())
				var before := [sent.size(), pan._sig, ui.picked, ui.crop, 0 if ui._stack.is_empty() else ui._stack[-1].get_instance_id(), ui.free_right()]
				for old in ui._toast.get_children():
					ui._toast.remove_child(old)
					old.queue_free()
				await click(at)
				for i in 2:
					await process_frame
				pressed_ += 1
				if not is_instance_valid(n):
					continue                      # the page was laid out again: it did something
				var on: bool = n is UiW.Btn and n.kind in ["on", "tab_on"]
				if n is UiW.Line or n is UiSkills.Knot or n is UiW.Tile:
					on = n.on
				if before == [sent.size(), pan._sig, ui.picked, ui.crop, 0 if ui._stack.is_empty() else ui._stack[-1].get_instance_id(), ui.free_right()] and ui._toast.get_child_count() == 0 and not on:
					dead.append("%s/%s: %s" % [p, tb, name_])
	sim.state = keep
	if not Sim.together(keep):
		keep.players = keep.companies     # a deep copy tears these two apart: versus has ONE table for both (CONTRACT, "Versus trap"). Orders went to one, the checks below read the other
	ui.show_state(sim.state)
	ok(dead.is_empty(), "all %d buttons on all pages do something %s" % [pressed_, dead])
	ok(odd.is_empty(), "no button is smaller than 28 px %s" % [odd.keys()])
	var answers := {}
	for a: Array in sent:
		answers["%s -> %s" % [a[0], a[2] if a[2] != "" else "ok"]] = true
	for a: String in answers:
		print("     ", a)


## Opens a page, presses one button and returns the last order that went out with its answer.
func _one(p: String, tb: String, label: String) -> Array:
	var got := []
	ui.send = func(what: String, args: Dictionary) -> void:
		var r := sim.command(1, what, args)
		got.append_array([what, r])
		ui.show_reply(r)
	if ui._panels[p].visible:          # opening it again would forget a question that is waiting for an answer
		ui._panels[p].tab = tb
		ui._panels[p].redo()
	else:
		ui.open(p, tb)
	for i in 3:
		await process_frame
	var pan: UiPanel = ui._panels[p]
	var b := btn(label, pan)
	if b == null:
		return ["no button " + label]
	if pan.scroll.is_ancestor_of(b):
		pan.scroll.ensure_control_visible(b)
		for i in 2:
			await process_frame
	await click(b.get_global_rect().get_center())
	for i in 3:
		await process_frame
	return got


## Orders that need something set up first.
func _rest() -> void:
	var c: Dictionary = sim.state.companies[1]
	if not c.has("forged"):
		print("skipped: these rules are version 1")
		return
	c.cash = 80000.0
	c.points = 2
	c.skills = {"stamina": 1}
	for g: String in Defs.GOODS:
		c.stock[g] = 90
	ui.show_state(sim.state)
	var gear: UiPanel = ui._panels.gear
	gear.pick = {"melee": "sabre", "guns": "pistol", "armor": "vest", "spells": "void"}
	var t := func(got: Array, what: String) -> void: ok(got == [what, ""], "%s %s" % [what, got])
	t.call(await _one("gear", "melee", "Make it"), "gear")
	if c.weapon != "sabre":
		t.call(await _one("gear", "melee", "Use it"), "equip")
	ui.practice = true
	sim.hid.practice = true               # as if the blacksmith stood beside you
	ui.open("forge")
	await process_frame
	ui._panels.forge._pick("sabre", 0)
	t.call(await _one("forge", "forge", "Forge it on"), "forge")
	ui.practice = false
	sim.hid.practice = false
	gear.pick.melee = "pipe"
	t.call(await _one("gear", "melee", "Use it"), "equip")
	t.call(await _one("gear", "guns", "Make it"), "gear")
	if c.gun == "":
		t.call(await _one("gear", "guns", "Use it"), "equip")
	t.call(await _one("gear", "guns", "Put away"), "equip")
	ok(c.gun == "", "the gun is away")
	t.call(await _one("gear", "spells", "Learn it"), "spell_learn")
	gear.slot = 2
	t.call(await _one("gear", "spells", "Put on key"), "spell_set")
	ok(c.spells[2] == "void", "the bought spell is on the third key")
	t.call(await _one("skills", "", "Learn"), "learn")
	await _one("skills", "", "Start over")
	var cash: float = c.cash
	t.call(await _one("skills", "", "Yes, start over"), "respec")
	ok(int(c.points) >= 2 and cash - c.cash == 2000.0 + 500.0 * int(c.level), "all points are back for the price shown")
	sim.state.contracts = [{"id": 900, "good": "steel", "n": 40, "pay": 2380, "ends": sim.state.t + 143.0, "done": {}}]
	t.call(await _one("market", "contracts", "Deliver"), "deliver")
	sim.state.vote = {"id": 903, "text": "Drilling cap: Every drill digs at half speed", "ends": sim.state.t + 22.0, "yes": {}, "effect": "drill_cap"}
	t.call(await _one("company", "council", "$200"), "gift")
	t.call(await _one("company", "council", "Vote for"), "vote")
	for kind: String in ["generator", "tower"]:
		for y in Defs.MAP.y:
			for x in Defs.MAP.x:
				if not sim.state.builds.values().any(func(b: Dictionary) -> bool: return b.cid == 1 and b.kind == kind) and Checks.can_build(sim.state, sim.world, 1, kind, x, y) == "":
					sim.command(1, "build", {"kind": kind, "x": x, "y": y})
	for bid: int in sim.state.builds:
		if sim.state.builds[bid].cid == 1 and sim.state.builds[bid].kind == "tower":
			ui.set_target(bid)
	for i in 6:
		await process_frame
	t.call(await _one("target", "", "Upgrade"), "upgrade")
	t.call(await _one("target", "", "Switch off"), "toggle")
	await _one("target", "", "Knock down")
	t.call(await _one("target", "", "Knock it down"), "demolish")
	ui._process(0.3)
	ok(ui.target == 0, "its panel is gone with it")


class Spy extends Node:
	var host: Object
	func _unhandled_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			host.through += 1
