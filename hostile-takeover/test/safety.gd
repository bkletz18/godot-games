extends Node
## Save slots, the solo pause and the question before leaving a siege, in the real game. Also takes the pictures of those pages.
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
	check(T._at == "solo" and S.role == Session.Role.NONE, "and Start waits for a pick")
	await shot("3_new_game_full")
	DirAccess.remove_absolute(Session.slot_path(3))
	T.refresh()


func friends() -> void:
	T.page("join")
	await wait(0.2)
	var words := text_of(T)
	check(btn("Host a game", T) != null and btn("Join", T) != null and not words.contains("Character") and not words.contains("Your name"), "friends, step 1: host or join, nothing about who you are")
	await shot("5_friends_step1")
	await hit("Join", T)
	check(T._at == "join" and S.role == Session.Role.NONE, "Join without a code stays on step 1")
	T._addr.text = "192.168.1.20"
	T._typed(T._addr.text)
	await hit("Join", T)
	words = text_of(T)
	check(T._at == "who" and words.contains("Character") and words.contains("Your name") and not words.contains("Your look"), "step 2 asks who you are, and calls it Character")
	var cards := 0
	for p in T.find_children("*", "PanelContainer", true, false):
		if p.has_meta("ceo"):
			cards += 1
			var has_art := false
			for r in p.find_children("*", "TextureRect", true, false):
				has_art = has_art or r.texture != null
			var t := text_of(p)
			check(has_art and t.contains("First weapon: Lead pipe") and t.contains(UiTitle.STYLE[p.get_meta("ceo")]), "the %s card has a picture, a play style and the first weapon" % p.get_meta("ceo"))
	check(cards == Defs.CEOS.size(), "every character has a card (%d)" % cards)
	await shot("6_friends_step2_join")
	main.ui.right_click()
	check(T._at == "join", "right click goes back to step 1")
	await hit("Host a game", T)
	check(T._at == "host" and text_of(T).contains("Name of your company") and text_of(T).contains("Save slot"), "hosting: step 2 with the company, you and the slot")
	check(T._box.get_global_rect().position.y >= 0.0 and T._box.get_global_rect().end.y <= get_viewport().get_visible_rect().size.y, "the fullest page fits on the screen: %s" % [T._box.get_global_rect()])
	await shot("6_friends_step2_host")
	T.page("main")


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
