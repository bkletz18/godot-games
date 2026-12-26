extends Node
## Save slots, the solo pause and the question before leaving a siege, in the real game. Also takes the pictures of those pages.
## Version 5.3: the game's name on the title and the window, the class page for solo, host and guest, and the question an old save gets once (pictures k1 to k7, named by window size).
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 res://test/safety.tscn -- <folder for pictures, or nothing>
## Keeps its saves in user://test-safety/, so a player's own slots are never touched.
var main
var S: Session
var T: UiTitle
var out := ""
var bad := 0
const DIR := "user://test-safety/"


func wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout      # runs on while the game is paused


func check(ok: bool, what: String) -> void:
	print("ok   " if ok else "FAIL ", what)
	bad += 0 if ok else 1


func shot(name: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func btn(begins: String, from: Node = null) -> UiW.Btn:
	for n in (from if from else main.ui).find_children("*", "Button", true, false):
		if n is UiW.Btn and n.is_visible_in_tree() and n.text.begins_with(begins):
			return n
	return null


func hit(begins: String, from: Node = null) -> void:
	var b := btn(begins, from)
	check(b != null, "button '%s' is there" % begins)
	if b:
		b.pressed.emit()
	await wait(0.15)


func text_of(n: Node) -> String:
	var all := ""
	for l in n.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			all += l.text + "\n"
	return all


func bytes(slot: int) -> String:
	return FileAccess.get_file_as_string(Session.slot_path(slot)).md5_text() if FileAccess.file_exists(Session.slot_path(slot)) else ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else ""
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
	Session.folder = DIR
	DirAccess.make_dir_recursive_absolute(DIR)
	for n in Session.SLOTS:
		DirAccess.remove_absolute(Session.slot_path(n + 1))
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await wait(0.5)
	Settings.reset_keys()
	Settings.put("ui_scale", 1.0)
	S = main.session
	S.port = 24688
	T = main.ui._title
	await slots()
	await friends()
	await klass()
	await pause()
	await leave()
	await small_things()
	print("safety: all fine" if bad == 0 else "safety: %d FAILED" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func slots() -> void:
	check(Session.played(20.0) == "Just started" and Session.played(125.0) == "2 minutes played" and Session.played(9000.0) == "2.5 hours played", "time played reads well")
	check(Session.slots().all(func(d: Dictionary) -> bool: return not d.used), "three empty slots to begin with")
	T.refresh()
	await wait(0.2)
	check(btn("Continue", T) == null, "no Continue without a saved game")
	# an old single save: the file older versions wrote, without the few lines for the title page
	T._name.text = "Old Guard"
	T.page("solo")
	await wait(0.2)
	check(T._slot == 1, "a first game goes into slot 1")
	await hit("Start solo", T)
	await wait(0.6)
	check(S.role == Session.Role.HOST and S.slot == 1, "it runs in slot 1")
	S.state.t = 9000.0
	main._on_menu("menu", {})
	await wait(0.3)
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Session.slot_path(1)))
	check(old.has("head") and old.head.name == "Old Guard", "a save carries the lines for its slot card")
	old.erase("head")
	var f := FileAccess.open(Session.slot_path(1), FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	check(Session.slot_path(1).ends_with("hostile-takeover-5.json"), "slot 1 is the file older versions wrote")
	var one := Session.slot_info(1)
	check(one.ok and one.name == "Old Guard" and one.region == "The Lowlands" and absf(one.t - 9000.0) < 5.0, "an old single save shows up as slot 1: %s" % [one])
	var before := bytes(1)
	T.refresh()
	await wait(0.2)
	check(btn("Continue", T) != null, "Continue is on the title")
	await shot("1_title")
	await hit("Continue", T)
	check(T._at == "slots" and text_of(T).contains("Old Guard") and text_of(T).contains("2.5 hours played") and text_of(T).contains("The Lowlands"), "the slot page names the company, the hours and the region")
	await shot("2_slots_one")
	# a new game goes into the next empty slot and leaves slot 1 alone
	T._name.text = "Second Wind"
	T.page("solo")
	await wait(0.2)
	check(T._slot == 2, "a new game picks the first empty slot")
	await shot("3_new_game")
	await hit("Start solo", T)
	await wait(0.6)
	check(S.role == Session.Role.HOST and S.slot == 2, "the new game runs in slot 2")
	S.save()
	S._save = Session.SAVE_EVERY + 1.0     # the autosave is due
	await wait(0.3)
	check(bytes(1) == before and bytes(2) != "" and bytes(3) == "", "saving wrote slot 2 only, slot 1 is untouched")
	main._on_menu("menu", {})
	await wait(0.3)
	check(bytes(1) == before and Session.slot_info(2).name == "Second Wind", "and so did leaving")
	await hit("Continue", T)
	await shot("2_slots")
	# a new game into a used slot asks first
	T._name.text = "Third Try"
	T.page("solo")
	await wait(0.2)
	check(T._slot == 3, "the next new game would take slot 3")
	T._slot = 1
	T._fill()
	await wait(0.2)
	await hit("Start solo", T)
	check(T._at == "replace" and S.role == Session.Role.NONE, "a used slot asks before anything starts")
	check(text_of(T).contains("Old Guard") and text_of(T).contains("gone for good"), "the question names what would be replaced")
	await shot("4_replace")
	await hit("Keep it", T)
	check(T._at == "solo" and S.role == Session.Role.NONE and bytes(1) == before, "Keep it goes back, and slot 1 is as it was")
	main.ui.right_click()
	check(T._at == "main", "one step back is the first page")
	# the old save loads
	await hit("Continue", T)
	var go: UiW.Btn = null
	for b in T.find_children("*", "Button", true, false):
		if b is UiW.Btn and b.text == "Continue" and b.get_meta("slot", 0) == 1:
			go = b
	check(go != null, "slot 1 has a Continue button")
	if go:
		go.pressed.emit()
	await wait(0.8)
	check(S.role == Session.Role.HOST and S.slot == 1 and S.state.companies[S.my_cid].name == "Old Guard", "the old save loads from slot 1")
	var two := bytes(2)
	S.save()
	check(bytes(2) == two and Session.slot_info(1).has("name") and JSON.parse_string(FileAccess.get_file_as_string(Session.slot_path(1))).has("head"), "it saves back into slot 1 only, now with its lines")
	main._on_menu("menu", {})
	await wait(0.3)
	# replacing for real
	T._name.text = "Third Try"
	T.page("solo")
	T._slot = 2
	T._fill()
	await wait(0.2)
	await hit("Start solo", T)
	await hit("Replace it", T)
	await wait(0.6)
	check(S.role == Session.Role.HOST and S.slot == 2, "Replace it starts the new game in that slot")
	main._on_menu("menu", {})
	await wait(0.3)
	check(Session.slot_info(2).name == "Third Try" and Session.slot_info(1).name == "Old Guard", "and only that slot changed")
	# a broken file is shown, not opened
	f = FileAccess.open(Session.slot_path(3), FileAccess.WRITE)
	f.store_string("rubbish")
	f.close()
	var three := Session.slot_info(3)
	check(three.used and not three.ok and three.why != "", "a damaged slot says so")
	check(S.resume(false, 3) != "" and S.role == Session.Role.NONE, "and does not load")
	T.refresh()
	T.page("solo")
	await wait(0.2)
	check(T._slot == 0, "with three used slots none is picked for you")
	await hit("Start solo", T)
	check(T._at == "solo" and S.role == Session.Role.NONE, "and the start waits for a pick")
	await shot("3_new_game_full")
	DirAccess.remove_absolute(Session.slot_path(3))
	T.refresh()


func friends() -> void:
	T.page("join")
	await wait(0.2)
	var words := text_of(T)
	check(btn("Host a game", T) != null and btn("Join", T) != null and not words.contains("Who are you") and not words.contains("Your name"), "friends, step 1: host or join, nothing about who you are")
	await shot("5_friends_step1")
	await hit("Join", T)
	check(T._at == "join" and S.role == Session.Role.NONE, "Join without a code stays on step 1")
	T._addr.text = "192.168.1.20"
	T._typed(T._addr.text)
	await hit("Join", T)
	words = text_of(T)
	check(T._at == "who" and words.contains("Who are you") and words.contains("Your name") and not words.contains("Your look"), "step 2 asks who you are")
	var cards := 0
	for p in T.find_children("*", "PanelContainer", true, false):
		if p.has_meta("klass"):
			cards += 1
			var has_art := false
			for r in p.find_children("*", "TextureRect", true, false):
				has_art = has_art or r.texture != null
			var t := text_of(p)
			check(has_art and not t.contains("First weapon") and not t.contains("only for the host") and t.contains(Gear.STARTERS[p.get_meta("klass")].play), "the %s card has a picture and how it plays" % p.get_meta("klass"))
	check(cards == Gear.STARTERS.size(), "every class has a card (%d)" % cards)
	check(klass_more().contains("For the company"), "and under them stands what the picked class gives the company")
	await shot("6_friends_step2_join")
	main.ui.right_click()
	check(T._at == "join", "right click goes back to step 1")
	await hit("Host a game", T)
	check(T._at == "host" and text_of(T).contains("Name of your company") and text_of(T).contains("Save slot"), "hosting: step 2 with the company, you and the slot")
	check(T._box.get_global_rect().position.y >= 0.0 and T._box.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y, "the fullest page fits on the screen: %s" % [T._box.get_global_rect()])
	await shot("6_friends_step2_host")
	T.page("main")


func klass_cards() -> Dictionary:
	var out := {}
	for p in T.find_children("*", "PanelContainer", true, false):
		if p.has_meta("klass") and p.is_visible_in_tree():
			out[p.get_meta("klass")] = p
	return out


## What the panel under the cards says about the class that is picked
func klass_more() -> String:
	for p in T.find_children("*", "PanelContainer", true, false):
		if p.has_meta("klass_more") and p.is_visible_in_tree():
			return text_of(p)
	return ""


func on_screen(what: String) -> void:
	var r := T._box.get_global_rect()
	check(r.position.y >= 0.0 and r.end.y <= get_viewport().get_visible_rect().size.y, "%s fits on the screen: %s of %s" % [what, r, get_viewport().get_visible_rect().size])


func gear_btn(begins: String) -> UiW.Btn:
	return btn(begins, main.ui._panels["gear"])


## The name, the class page three ways, and an old save.
func klass() -> void:
	var size_ := "%dx%d" % [get_window().size.x, get_window().size.y]
	T.refresh()
	await wait(0.2)
	var big := ""
	for l in T.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.get_theme_font_size("font_size") >= 60:
			big = l.text
	check(big.replace("\n", " ") == "Siege & Desist" and UiTitle.name_lines().replace("\n", " ") == "SIEGE & DESIST" and not text_of(T).to_upper().contains("HOSTILE"), "the title page reads Siege & Desist: %s" % big.replace("\n", " / "))
	check(get_window().title == "Siege & Desist" and Session.game_name() == "Siege & Desist", "the window is called Siege & Desist: %s" % get_window().title)
	await shot("k1_title_%s" % size_)
	# alone
	var chose := []
	var hear := func(w: String, i: Dictionary) -> void: chose.append([w, i])
	T._name.text = "Class Act"
	T._me.text = "Dana"
	await hit("New game", T)
	check(T._at == "solo" and btn("Start solo", T) != null, "a new game asks everything on one page")
	var free := T._slot                   # the empty slot this part of the test plays in, and empties again
	var cards := klass_cards()
	check(cards.size() == 6 and cards.keys() == Gear.STARTERS.keys(), "one pick: six cards")
	for id: String in cards:
		var t := text_of(cards[id])
		var has_art := 0
		for r in cards[id].find_children("*", "TextureRect", true, false):
			has_art += 1 if r.texture != null else 0
		var s: Dictionary = Gear.STARTERS[id]
		check(has_art >= 2 and t.contains(Defs.CEOS[s.ceo].title) and t.contains(Gear.FAMILIES[id].title) and t.contains(s.play),
			"the %s card: a still, the weapon, the character, the class and how it plays" % Gear.FAMILIES[id].title)
	on_screen("the class page alone")
	await shot("k2_class_solo_%s" % size_)
	# clicking a card picks it
	var gun: Control = cards["gun"]
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	gun.gui_input.emit(e)
	await wait(0.2)
	check(T._klass == "gun", "a click picks the Gunner")
	for id: String in Gear.STARTERS:      # the panel under the cards tells the rest about the one that is picked
		var s: Dictionary = Gear.STARTERS[id]
		T._klass = id
		T._fill()
		await wait(0.1)
		var more := klass_more()
		check(more.contains(Defs.CEOS[s.ceo].about) and more.contains(Gear.KIT[s.kit[0]].title) and more.contains(Gear.KIT[s.kit[1]].title) and more.contains(s.start), "%s: both items, what works at once and what the company gets" % Gear.FAMILIES[id].title)
		on_screen("the page with the %s" % Gear.FAMILIES[id].title)
	T._klass = "gun"
	T._fill()
	await wait(0.1)
	main.ui.right_click()
	check(T._at == "main", "right click goes back to the first page")
	await hit("New game", T)
	check(T._klass == "gun" and T._slot == free and free > 0, "and the pick and the slot are kept")
	main.ui.menu_choice.connect(hear)
	await hit("Start solo", T)
	await wait(0.8)
	check(chose.size() == 1 and chose[0][0] == "solo" and chose[0][1].get("klass", "") == "gun", "Start sends the class")
	var p: Dictionary = S.state.players[S.my_pid] if S.role == Session.Role.HOST else {}
	check(p.get("gun", "") == "pistol" and p.get("kit", []) == ["sight", "spring"] and p.get("pick", "") == "gun", "the solo game starts with the pistol and the Gunner's two items: %s" % [p.get("kit", [])])
	check(main.fighter != null and main.fighter.gun == "pistol" and main.fighter.mag > 0, "and the fighter holds a loaded pistol")
	check(not main.ui._panels["gear"].visible and main.ui._hud.klass_line() == "Gunner  To rank 2: 0 of 2 items" and main.fighter.hand == "gun", "nothing is asked, the plate by your health names the class and the next rank, and the pistol is in the hand: %s" % main.ui._hud.klass_line())
	await wait(0.6)
	await shot("k3_started_gunner_%s" % size_)
	main._on_menu("menu", {})
	await wait(0.3)
	DirAccess.remove_absolute(Session.slot_path(free))
	T.refresh()
	# hosting
	chose.clear()
	T.page("join")
	await wait(0.1)
	await hit("Host a game", T)
	check(T._at == "host" and text_of(T).contains("Step 2 of 2") and text_of(T).contains("a mix is stronger") and btn("Start hosting", T) != null, "hosting: step 2 is the pick, with the note about a mix")
	on_screen("the class page for a host")
	await shot("k4_class_host_%s" % size_)
	T._klass = "blast"
	T._fill()
	await wait(0.1)
	await hit("Start hosting", T)
	await wait(0.8)
	check(chose.size() == 1 and chose[0][0] == "host" and chose[0][1].get("klass", "") == "blast", "Start hosting sends the class")
	p = S.state.players[S.my_pid] if S.role == Session.Role.HOST else {}
	check(p.get("weapon", "") == Gear.STARTERS.blast.weapon and p.get("gun", "") == Gear.STARTERS.blast.gun and p.get("kit", []) == Gear.STARTERS.blast.kit, "the hosted game starts with the Explosives expert's set")
	main._on_menu("menu", {})
	await wait(0.3)
	DirAccess.remove_absolute(Session.slot_path(free))
	T.refresh()
	# joining
	chose.clear()
	T.page("join")
	await wait(0.1)
	T._addr.text = "192.168.1.20"
	T._typed(T._addr.text)
	await hit("Join", T)
	check(T._at == "who" and text_of(T).contains("Step 2 of 2") and btn("Join the game", T) != null and klass_cards().size() == 6, "joining: step 2 is your name and the pick")
	on_screen("the class page for a guest")
	await shot("k5_class_guest_%s" % size_)
	main.ui.right_click()
	check(T._at == "join", "right click goes back to the code")
	await hit("Join", T)
	main.ui.menu_choice.disconnect(hear)
	# what a guest's last button sends, without a host to reach
	T._klass = "blade"
	var sent := []
	var hear2 := func(w: String, i: Dictionary) -> void: sent.append([w, i])
	main.ui.menu_choice.disconnect(main._on_menu)
	main.ui.menu_choice.connect(hear2)
	await hit("Join the game", T)
	main.ui.menu_choice.disconnect(hear2)
	main.ui.menu_choice.connect(main._on_menu)
	check(sent.size() == 1 and sent[0][0] == "join" and sent[0][1].get("klass", "") == "blade" and sent[0][1].get("ceo", "") == "lawyer" and sent[0][1].get("address", "") == "192.168.1.20", "Join the game sends the class with the address")
	T.page("main")
	# an old save: asked once, in Gear
	DirAccess.copy_absolute("res://test/klass_old_save.json", Session.slot_path(free))
	T.refresh()
	await wait(0.2)
	main._on_menu("continue", {"slot": free})
	await wait(1.0)
	var gear: UiPanel = main.ui._panels["gear"]
	p = S.state.players[S.my_pid] if S.role == Session.Role.HOST else {}
	check(S.role == Session.Role.HOST and gear.visible and gear.tab == "kit" and text_of(gear).contains("Pick your class") and gear_btn("Pick Swordsman") != null and gear_btn("Pick Gunner") != null and gear_btn("Pick Explosives expert") != null and gear_btn("Keep what I have") != null,
		"a game saved before the class pick opens Gear on the question")
	check(p.has("pick") and Gear.pick_open(p), "and the rules know it was asked")
	await shot("k6_old_save_question_%s" % size_)
	main.ui.right_click()
	await wait(0.2)
	check(not gear.visible, "it can be closed without an answer")
	main._on_menu("menu", {})
	await wait(0.4)
	main._on_menu("continue", {"slot": free})
	await wait(1.0)
	check(S.role == Session.Role.HOST and not gear.visible, "the next load does not ask again")
	main.ui.open("gear", "kit")
	await wait(0.3)
	check(text_of(gear).contains("Pick your class"), "but the question still waits under Gear, Class")
	await hit("Pick Swordsman", gear)
	await wait(0.5)
	p = S.state.players[S.my_pid]
	check(p.weapon == "sabre" and p.kit == ["edge", "guard"] and not text_of(gear).contains("Pick your class") and text_of(gear).contains("2 more blade items"), "picking gives the sabre and two items, and the Class tab is itself again")
	check(main.fighter.weapon == "sabre", "and the fighter holds the sabre at once")
	await shot("k7_old_save_picked_%s" % size_)
	main._on_menu("menu", {})
	await wait(0.4)
	main._on_menu("continue", {"slot": free})
	await wait(1.0)
	main.ui.open("gear", "kit")
	await wait(0.3)
	check(not text_of(gear).contains("Pick your class") and S.state.players[S.my_pid].kit == ["edge", "guard"], "after that it is never asked again")
	main._on_menu("menu", {})
	await wait(0.3)
	DirAccess.remove_absolute(Session.slot_path(free))
	T.refresh()


func pause() -> void:
	main._on_menu("solo", {"name": "Quiet", "ceo": "mage", "slot": 3})
	await wait(1.0)
	var menu: UiRoot.UiPause = main.ui.pause_menu()
	check(S.can_pause() and menu.solo, "a solo game can pause")
	var t0: float = S.state.t
	await wait(0.5)
	check(S.state.t > t0, "time runs while you play")
	main.ui.open_menu()
	await wait(0.2)
	t0 = S.state.t
	var foes := var_to_str(S.state.foes).hash()
	await wait(1.0)
	check(S.paused and get_tree().paused and S.state.t == t0 and var_to_str(S.state.foes).hash() == foes, "solo: with the Esc menu open the time and the creatures stand still")
	check(text_of(menu).contains("The game is paused") and not text_of(menu).contains("keeps moving"), "and the menu says so")
	await shot("7_paused")
	main.ui.open_settings("keys")
	await wait(0.3)
	check(S.paused, "it stays paused in the settings")
	main.ui.right_click()
	main.ui.right_click()
	await wait(0.5)
	check(not S.paused and not get_tree().paused and S.state.t > t0, "closing the menu lets it run again")
	main.ui.open_menu()
	await wait(0.2)
	await hit("Leave the game")
	check(S.role == Session.Role.NONE and not get_tree().paused and T.visible, "outside a siege, leaving goes without a question and nothing stays paused")
	# a practice fight may pause too
	main._on_menu("practice", {"boss": "warden"})
	await wait(1.0)
	main.ui.open_menu()
	await wait(0.3)
	check(S.paused, "a practice fight pauses")
	await hit("Leave the game")
	# hosting never pauses
	main.ui.hosting = true
	main._on_menu("host", {"name": "Open House", "me": "Ann", "ceo": "banker", "slot": 3})
	await wait(1.0)
	check(S.role == Session.Role.HOST and not S.can_pause() and not menu.solo, "a hosted game can't pause")
	main.ui.open_menu()
	await wait(0.2)
	t0 = S.state.t
	await wait(0.6)
	check(not S.paused and not get_tree().paused and S.state.t > t0, "hosting: time runs on with the Esc menu open")
	check(text_of(menu).contains("The land keeps moving while this is open") and not text_of(menu).contains("paused"), "and the old line is there")
	check(text_of(menu).contains("Ask before big spending"), "the host finds the spending switch in the menu")
	var sent := []
	var real: Callable = main.ui.send
	main.ui.send = func(w: String, a: Dictionary) -> void: sent.append([w, a])
	for sw in menu.find_children("*", "Button", true, false):
		if sw is UiW.Switch:
			sw.button_pressed = true
	main.ui.send = real
	check(sent == [["rule", {"ask_spend": true}]], "it sends the rule: %s" % [sent])
	await shot("7_host_menu")
	await hit("Leave the game")
	await wait(0.3)


func leave() -> void:
	main._on_menu("solo", {"name": "Brave", "ceo": "mage", "slot": 3})
	await wait(1.5)
	var menu: UiRoot.UiPause = main.ui.pause_menu()
	var pid: int = S.my_pid
	Sim.Files.open(S.sim)                 # no company files needed here
	SimSiege.start(S.sim, pid)
	await wait(0.5)
	check(S.state.get("siege", {}).get("phase", "") == "fight", "a siege is on")
	main.ui.open_menu()
	await wait(0.2)
	await hit("Leave the game")
	check(S.role == Session.Role.HOST and menu.asking(), "leaving in a siege asks first")
	check(text_of(menu).contains("from the start of this stage") and text_of(menu).contains("is lost") and btn("Stay and fight") != null and btn("Leave anyway") != null, "it says what is lost, and staying is the first button")
	var kids: Array = menu.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is UiW.Btn)
	check(kids.size() == 2 and kids[0].text == "Stay and fight", "two buttons, stay first")
	await shot("8_leave_question")
	await hit("Stay and fight")
	check(S.role == Session.Role.HOST and menu.visible and not menu.asking(), "staying goes back to the menu")
	main.ui.right_click()
	await wait(0.2)
	main._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await wait(0.3)
	check(S.role == Session.Role.HOST and menu.asking() and btn("Close the game anyway") != null and S.paused, "closing the window in a siege asks too, and the game waits")
	await shot("8_close_question")
	main.ui.right_click()
	await wait(0.2)
	check(not menu.visible and not S.paused and S.role == Session.Role.HOST, "Esc on the question means stay")
	main.ui.open_menu()
	await wait(0.2)
	await hit("Leave the game")
	await hit("Leave anyway")
	await wait(0.3)
	check(S.role == Session.Role.NONE and T.visible and not get_tree().paused, "Leave anyway leaves")
	check(Session.slot_info(3).ok, "and what the save holds can be opened again")
	check(S.resume(false, 3) == "", "it loads")
	check(S.state.get("siege", {}).is_empty() and not S.state.regions.hills.get("resume", {}).is_empty(), "and the siege waits there, as the question said: %s" % [S.state.regions.hills.get("resume", {}).keys()])
	await wait(0.5)
	main._on_menu("menu", {})
	await wait(0.3)


func small_things() -> void:
	main.ui.open_settings("keys")
	await wait(0.3)
	var acts := []
	for b in main.ui._settings.find_children("*", "Button", true, false):
		if b.has_meta("action"):
			acts.append(b.get_meta("action"))
	check(not "stocks" in acts and "build" in acts, "the keys page has no Stocks key outside an old versus game")
	main.ui.right_click()
	T.page("practice")
	await wait(0.2)
	var tags := {}
	for l in T.find_children("*", "Label", true, false):
		if l.has_meta("tag"):
			tags[l.get_meta("tag")] = l.text
	check(tags.get("repo", "") == "Practice only" and tags.get("foreman", "") == "Practice only" and tags.get("board", "") == "Practice only" and tags.get("warden", "") != "Practice only", "the three bosses that are not in the game say practice only: %s" % [tags])
	await shot("9_practice")
	T.page("main")
	for n in Session.SLOTS:
		DirAccess.remove_absolute(Session.slot_path(n + 1))
