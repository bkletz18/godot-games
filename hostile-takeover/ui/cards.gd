class_name UiCards
extends UiW.Shade
## The few moments that deserve the middle of the screen: deeper or home, what a trip brought, the end of a chapter,
## and the code friends join with. They wait until nothing hostile is near, and step aside when something comes.

var _offered := false             # the work orders were shown by themselves
var _prized := false              # the depot's three prizes were shown by themselves
var ui: UiRoot
var now := {}                # {"kind": "choose" | "result" | "chapter" | "invite", ...}
var _queue: Array[Dictionary] = []
var _panel := PanelContainer.new()
var _sig := ""
var _trip := {}              # the last look at the trip you are on
var _clock: Label
var _told := {}              # what the rules said you brought home
var _since := 0              # when this choice came up
var _sent := 0.0             # an answer is on its way until then


func _init(ui_: UiRoot) -> void:
	super()
	ui = ui_
	visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UiSkin.cut(UiSkin.box(UiSkin.PANEL, Color("66544d"), 26, 22), 16))
	add_child(_panel)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func fresh() -> void:
	_offered = false
	_prized = false
	_queue.clear()
	_trip = {}
	_told = {}
	_hide()


func push(card: Dictionary) -> void:
	_queue.append(card)


func _hide() -> void:
	now = {}
	_sig = ""
	visible = false


func choosing() -> bool:
	if not ui.facts.inside() or ui.facts.rift().get("phase", "") != "choose" or ui.in_hospital():
		_since = 0
		return false
	if _since == 0:
		_since = Time.get_ticks_msec()
	var box: bool = Sim.Box.pending(ui.state, ui.pid, true)      # the elite left a box: time to walk up to it. It isn't lost, Pam brings it home
	box = box or ui._rip.visible or ui._rip.due > 0.0             # or its pack is in my hands
	if box and Time.get_ticks_msec() - _since < 25000:
		return false
	return ui.facts.chest() == null or Time.get_ticks_msec() - _since > 15000      # the chest first, but nobody has to


## Esc and right click. The choice in the Rift can't be waved away.
func close() -> bool:
	if not visible or now.get("kind", "") == "choose":
		return false
	_hide()
	return true


func event(e: Dictionary) -> void:
	if e.get("kind", "") == "siege" and e.get("what", "") in ["won", "lost"]:      # everybody's, whoever struck the last blow
		var stats: Variant = e.get("stats", ui.venture.siege().get("stats", {}))
		push({"kind": "siege", "won": e["what"] == "won", "help": String(e.get("help", "")), "run": e.get("run", {}), "stats": (stats as Dictionary).duplicate(true) if stats is Dictionary else {}})
		return
	if e.get("kind", "") == "base" and e.get("what", "") == "won" and int(e.get("cid", 0)) == ui.cid:      # 5.12: the ore depot
		push({"kind": "depot", "took": float(e.get("took", 0.0)), "by": e.get("by", {}).duplicate(), "shells": int(e.get("shells", 0)), "n": int(e.get("n", 0)), "goods": e.get("goods", {}).duplicate()})
		return
	if not Sim.mine(e, ui.pid, ui.cid):
		return
	match String(e.get("kind", "")):
		"chapter":
			push({"kind": "chapter", "n": int(e.get("chapter", ui.facts.chapter()))})
		"rift":
			if e.get("what", "") == "home":
				_told = e


## About five times a second.
func tick() -> void:
	_watch()
	var open: bool = Sim.Work.can_pick(ui.state, ui.pid) == ""
	if open and not _offered:           # the work orders, once: afterwards they lie in the Venture menu
		_offered = true
		push({"kind": "work"})
	elif not open:                      # somebody answered, or it is too late
		_queue = _queue.filter(func(card: Dictionary) -> bool: return card["kind"] != "work")
		if now.get("kind", "") == "work":
			_hide()
	var prize: bool = not Sim.Spoils.offers(ui.state).is_empty()
	if prize and not _prized:           # once: afterwards it lies in the Venture menu
		_prized = true
		push({"kind": "prize"})
	elif not prize:                     # it is settled
		_prized = false
		_queue = _queue.filter(func(card: Dictionary) -> bool: return card["kind"] != "prize")
		if now.get("kind", "") == "prize":
			_hide()
	if ui.panel_open():                 # a menu you opened yourself comes first
		visible = false
		return
	if choosing():
		if now.get("kind", "") != "choose":
			if not now.is_empty():
				_queue.push_front(now)
			now = {"kind": "choose"}
	elif now.get("kind", "") == "choose":
		_hide()
	elif not now.is_empty() and not _fits(now):
		_queue.push_front(now)
		_hide()
	if now.is_empty() and not _queue.is_empty() and _fits(_queue[0]):
		now = _queue.pop_front()
	visible = not now.is_empty()
	if not visible:
		return
	if is_instance_valid(_clock) and now["kind"] == "siege":
		var wait := ui.venture.regroup()
		_clock.text = "Try again in %s" % UiSkin.clock(wait) if wait > 0.0 else "You can try again now"
	if is_instance_valid(_clock) and now["kind"] == "choose":
		_clock.text = "In %s you go home by yourself, with the bag" % UiSkin.clock(float(ui.facts.rift().get("ends", 0.0)) - float(ui.state["t"]))
	var s := str(now)
	match now["kind"]:
		"choose": s += str([ui.facts.depth(), ui.facts.rift().get("party", []), ui.facts.bag(), ui.facts.bag_items().size(), Time.get_ticks_msec() < _sent])
		"prize": s += str(ui.venture.depot().get("prize", {}))
		"invite": s += ui.code + ui.code_note
	if s != _sig and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_sig = s
		_lay()


## The end of a siege is shown at once, also to somebody who is down. Everything else waits for a quiet moment.
func _fits(card: Dictionary) -> bool:
	return card.get("kind", "") in ["siege", "depot"] or ui.facts.calm()


## Remembers what is in your bag, so there is something to show when the trip ends.
func _watch() -> void:
	if ui.facts.inside():
		var died: bool = _trip.get("died", false) or ui.in_hospital()
		if not died or _trip.is_empty():
			_trip = {"depth": ui.facts.depth(), "bag": ui.facts.bag().duplicate(), "items": ui.facts.bag_items().duplicate(true), "best": _trip.get("best", ui.facts.best_depth())}
		_trip["died"] = died
	elif not _trip.is_empty():
		var t := _trip
		_trip = {}
		if ui.in_hospital():
			t["died"] = true
		var home: Dictionary = t["bag"]
		if _told.has("goods"):
			home = _told["goods"]
		elif t["died"]:
			home = {}
			for g: String in t["bag"]:
				home[g] = int(t["bag"][g]) / 3
		var got: Array = _told.get("items", [] if t["died"] else t["items"])
		_told = {}
		push({"kind": "result", "depth": t["depth"], "had": t["bag"], "home": home, "items": got, "died": t["died"], "record": int(t["depth"]) > int(t["best"])})


func _lay() -> void:
	for k in _panel.get_children():
		_panel.remove_child(k)
		k.queue_free()
	_panel.custom_minimum_size = Vector2.ZERO
	match String(now["kind"]):
		"choose": _choose()
		"result": _result()
		"chapter": _chapter()
		"invite": _invite()
		"siege": _siege()
		"work": _work()
		"depot": _depot()
		"prize": _prize()
	_panel.reset_size()


static func big(text: String, col := UiSkin.TEXT, px := 32) -> Label:
	var l := UiSkin.lab(text, col, px)
	l.add_theme_font_override("font", UiSkin.font("t"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func mid(text: String, col := UiSkin.TEXT, px := 16) -> Label:
	var l := UiSkin.para(text, col, px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Goods as pictures with numbers, in the middle.
static func goods(list: Dictionary, px := 34.0) -> Control:
	var r := UiSkin.row([], 18)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for g: String in list:
		if int(list[g]) > 0:
			r.add_child(UiSkin.row([UiSkin.icon("icon_" + g, px), UiSkin.col([UiSkin.lab(str(int(list[g])), UiSkin.TEXT, 20, true), UiSkin.lab(UiSkin.good(g), UiSkin.DIM)], -2)], 8))
	return r


func _things(list: Array) -> Control:
	var v := UiSkin.col([], 6)
	for i: Dictionary in list.slice(0, 4):
		var col := UiFacts.TIER_COL[UiFacts.tier(i)]
		var names: Array[String] = []
		for t: String in i.get("traits", []):
			names.append(String(ui.facts.trait_of(t)["title"]))
		var r := UiSkin.row([UiSkin.icon("gear_" + String(i.get("base", "")), 32), UiSkin.lab(ui.facts.title(i), col, 16, true), UiSkin.lab(", ".join(names), UiSkin.DIM)], 10)
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(r)
	if list.size() > 4:
		v.add_child(mid("and %d more" % (list.size() - 4), UiSkin.DIM, 14))
	return v


# ---- deeper or home ----

func _choose() -> void:
	var d := ui.facts.depth()
	var bag := ui.facts.bag()
	var items := ui.facts.bag_items()
	var some := UiFacts.count(bag) > 0 or not items.is_empty()
	var tight := ui.size.y < 600.0
	var kids: Array = [big("Depth %d is clear" % d, UiSkin.VIOLET, 24 if tight else 32)]
	if not tight or not some:
		kids.append(mid("Your bag" if some else "Your bag is empty", UiSkin.DIM, 15))
	if UiFacts.count(bag) > 0:
		kids.append(goods(bag))
	if not items.is_empty():
		kids.append(_things(items) if not tight else mid("and %d weapon%s with traits" % [items.size(), "" if items.size() == 1 else "s"], UiFacts.TIER_COL[items.map(UiFacts.tier).max()], 15))
	var waits := Time.get_ticks_msec() < _sent
	var down := _side("down", "Go deeper", UiSkin.VIOLET, [["up", "Pays about half as much again", UiSkin.BONE],
		["boss" if (d + 1) % 3 == 0 else "warn", "An elite waits at the bottom" if (d + 1) % 3 == 0 else "More creatures, and they hit harder", UiSkin.AMBER], ["grave", "Fall: two thirds of the bag is gone", UiSkin.RED]],
		UiW.Btn.new("Go to depth %d" % (d + 1), func() -> void: _answer({"deeper": true}), "magic", "One moment" if waits else ui.facts.deeper_why()))
	var home := _side("home", "Go home", UiSkin.BONE, [["bag", "Everything in your bag is yours" if some else "Nothing to carry yet", UiSkin.BONE], ["ok", "No more fighting down here", UiSkin.BONE], ["portal", "You can come back any time", UiSkin.DIM]],
		UiW.Btn.new("Take the bag home" if some else "Leave", func() -> void: _answer({"leave": true}), "go", "One moment" if waits else ""))
	var both := UiSkin.row([down, home], 16)
	down.size_flags_vertical = Control.SIZE_FILL
	home.size_flags_vertical = Control.SIZE_FILL
	kids.append(both)
	if ui.facts.rift().has("ends"):
		_clock = mid("", UiSkin.DIM, 15)
		kids.append(_clock)
	var why := ui.facts.deeper_why()
	if why != "":
		kids.append(mid(why, UiSkin.AMBER, 15))
	elif ui.facts.rift().get("party", []).size() > 1 and not tight:
		kids.append(mid("If anyone goes deeper, everyone who is still here goes along.", UiSkin.DIM, 15))
	_panel.add_child(UiSkin.col(kids, 6 if tight else 14))


func _side(icon: String, name_: String, col: Color, lines: Array, b: UiW.Btn) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.box(UiSkin.CELL, col.darkened(0.4), 20, 18))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = minf(340.0, (ui.size.x - 120.0) * 0.5)
	var h := UiSkin.lab(name_, UiSkin.TEXT, 24)
	h.add_theme_font_override("font", UiSkin.font("t"))
	var v := UiSkin.col([UiSkin.row([UiW.Glyph.new(icon, 28, col), h], 12), UiTitle.gap(2)], 10)
	for l: Array in lines if ui.size.y >= 600.0 else lines.slice(0, 1) + lines.slice(2, 3):
		v.add_child(UiSkin.row([UiW.Glyph.new(l[0], 18, l[2]), UiSkin.para(l[1], UiSkin.TEXT, 15)], 10))
	var fill := UiTitle.gap(2)
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	b.big(0, 58 if ui.size.y >= 600.0 else 46, 19)
	v.add_child(b)
	p.add_child(v)
	return p


func _answer(args: Dictionary) -> void:
	_sent = Time.get_ticks_msec() + 1200.0
	ui.cmd("rift", args)


# ---- after a trip ----

func _result() -> void:
	var died: bool = now["died"]
	var had: Dictionary = now["had"]
	var home: Dictionary = now["home"]
	var kids: Array = [big("You fell at depth %d" % now["depth"] if died else "Back from depth %d" % now["depth"], UiSkin.RED if died else UiSkin.BONE)]
	if now["record"]:
		kids.append(mid("The deepest you have ever been", UiSkin.AMBER, 17))
	var some := UiFacts.count(home) > 0
	if some or not now["items"].is_empty():
		kids.append(mid("In your storage now" if not died else "What you still had on you", UiSkin.DIM, 15))
	if some:
		kids.append(goods(home, 44))
	if not now["items"].is_empty():
		kids.append(_things(now["items"]))
		kids.append(mid("Find them in Character, under Gear", UiSkin.DIM, 14))
	if not some and now["items"].is_empty():
		kids.append(mid("Nothing to show for it. We'll call it research.", UiSkin.TEXT))
	var lost := UiFacts.count(had) - UiFacts.count(home)
	if died and lost > 0:
		kids.append(mid("%d things stayed down there" % lost, UiSkin.RED, 15))
	_end(kids, "Back to work", [["Open Character", func() -> void: ui.open("gear", "items")]] if not now["items"].is_empty() else [])


# ---- the end of a chapter ----

func _chapter() -> void:
	var n := int(now["n"])
	var s := ui.facts.story(n)
	var before := ui.facts.story(n - 1)
	var kids: Array = [mid("%s is out of the way. Chapter %d is done." % [UiFacts.boss_title(String(before.get("boss", ""))), n - 1], UiSkin.DIM, 16),
		big("CHAPTER %d" % n, UiSkin.AMBER, 24), big(String(s["title"]).to_upper(), UiSkin.TEXT, 46), mid(String(s["text"]), UiSkin.TEXT, 17), UiSkin.head("Now open")]
	var list := UiSkin.col([], 8)
	for u: String in s["unlock"]:
		list.add_child(UiSkin.row([UiW.Glyph.new("ok", 20, UiSkin.BONE), UiSkin.para(u, UiSkin.TEXT, 16)], 10))
	kids.append(list)
	_end(kids, "On with it", [["See the goals", func() -> void: ui.open("chapter", "goals")]])


# ---- the work orders ----

## Two harder ways to go at the hills, take one or neither. Also opened from the Venture menu.
func _work() -> void:
	var sides: Array = []
	for id: String in Sim.Work.offers(ui.state):
		var w: Dictionary = Sim.Work.ALL[id]
		var side := _side(w.icon, w.title, UiSkin.AMBER, [["warn", Sim.Work.says(ui.state, id, "bad"), UiSkin.RED], ["ok", Sim.Work.says(ui.state, id, "good"), UiSkin.BONE]],
			UiW.Btn.new("Take it on", func() -> void: _work_pick(id), "go"))
		sides.append(side)
	var why := mid("Beat the Warden with one in force and everybody gets a special move they don't have, or %s." % Defs.fmt(float(Sim.Work.CASH)), UiSkin.TEXT, 16)
	var both := UiSkin.row(sides, 16)
	for side: Control in sides:
		side.size_flags_vertical = Control.SIZE_FILL
	both.alignment = BoxContainer.ALIGNMENT_CENTER
	var no := UiSkin.row([UiW.Btn.new("Neither", func() -> void: _work_pick("none")).big(170, 46), UiW.Btn.new("Decide later", func() -> void: _hide()).big(170, 46)], 12)
	no.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(UiSkin.col([big("Two work orders", UiSkin.BONE, 30), why, both, no], 14 if ui.size.y >= 600.0 else 6))


func _work_pick(id: String) -> void:
	_hide()
	ui.cmd("work", {"id": id})


# ---- the end of a siege ----

## Who did what, the builder first when shells landed. After a loss: what he took, and when the next try is.
func _siege() -> void:
	var won: bool = now["won"]
	var deeds := ui.venture.deeds(now["stats"])
	var kids: Array = [big("THE IRON HILLS ARE YOURS" if won else "THE WARDEN HOLDS THE HILLS", UiSkin.BONE if won else UiSkin.RED, 32 if won else 30)]
	if won:
		kids.append(mid("He is down, and his nests go with him.", UiSkin.TEXT))
	else:
		kids.append(mid("He took the camp with everything on its ground, and your claim nearest his lair. The nests are back.", UiSkin.TEXT))
		_clock = mid("", UiSkin.AMBER, 20)
		_clock.add_theme_font_override("font", UiSkin.font("b"))
		kids.append(_clock)
		kids.append(mid("Nothing else is lost. He is %d%% weaker for the next try." % roundi(ui.venture.weaker() * 100.0) if ui.venture.fails() > 0 else "Nothing else is lost. Losing only pushes you back.", UiSkin.DIM, 15))
		var help := UiVenture.help_line(now.get("help", ""))
		if help != "":
			kids.append(mid(help, UiSkin.BONE, 16))
	var run: Dictionary = now.get("run", {}) if won and now.get("run", {}) is Dictionary else {}
	if not run.is_empty():
		kids.append(mid("  ".join(run["steps"].map(func(x: Array) -> String: return "%s %s." % [x[0], Sim.Diary.clock(x[1])])), UiSkin.DIM, 15))
	if not deeds.is_empty() and deeds[0]["builder"]:
		var top := mid(String(deeds[0]["lines"][0]), UiSkin.AMBER, 21)
		top.add_theme_font_override("font", UiSkin.font("b"))
		kids.append(top)
	if not deeds.is_empty():
		kids.append(UiSkin.head("What you did" if deeds.size() == 1 else "What each of you did"))
	var fell := {}                         # name -> how often, and the longest quiet spell (sim/diary.gd)
	for x: Array in run.get("who", []):
		fell[String(x[0])] = "%s, longest quiet spell %s" % ["Fell once" if x[1] == 1 else "Never fell" if x[1] == 0 else "Fell %d times" % x[1], Sim.Diary.clock(x[2])]
	var crowd := deeds.size() > 3
	for d: Dictionary in deeds:
		var lines: Array = d["lines"].slice(1) if d == deeds[0] and d["builder"] and d["lines"].size() > 1 else d["lines"]
		if crowd:                          # four to six players: their best deed only, or the card outgrows a small screen
			lines = lines.slice(0, 1)
		if fell.has(String(d["name"])):
			lines = lines + [fell[String(d["name"])]]
		var name_ := UiSkin.lab(String(d["name"]), d["color"], 16, true)
		name_.custom_minimum_size.x = 110
		var text := UiSkin.para(". ".join(lines) + ".", UiSkin.TEXT, 15)
		kids.append(UiSkin.row([name_, text], 12))
		name_.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_end(kids, "Carry on", [["Open the run file", func() -> void: OS.shell_open(ProjectSettings.globalize_path(Session.folder + Session.RUNS))]] if won and ui.pid == 1 and DirAccess.dir_exists_absolute(Session.folder + Session.RUNS) else [], 760.0 if crowd else 560.0)


# ---- the ore depot ----

func _depot() -> void:
	var kids: Array = [big("THE ORE DEPOT IS YOURS", UiSkin.BONE, 32), mid("It stays yours, whatever the Warden does. Next comes a siege camp near his lair. Your mortar follows it there.", UiSkin.TEXT)]
	kids.append(mid("The raid took %s%s" % [UiSkin.clock(now["took"]), ". %d shell%s hit it" % [now["shells"], "" if now["shells"] == 1 else "s"] if now["shells"] > 0 else ", without a single shell"], UiSkin.AMBER, 17))
	kids.append(mid("%s for the company, and in storage:" % Defs.fmt(now["n"]), UiSkin.DIM, 15))
	kids.append(goods(now["goods"], 44))
	if now["by"].size() > 1:
		kids.append(UiSkin.head("Damage by hand"))
		for p: Variant in now["by"]:
			kids.append(UiSkin.row([UiSkin.lab(UiSkin.pl_name(ui.state, int(p)), UiSkin.pl_color(ui.state, int(p)), 16, true), UiSkin.lab(str(roundi(float(now["by"][p]))), UiSkin.TEXT, 15)], 12))
	_end(kids, "Carry on", [["Place the camp", func() -> void: ui.open("build", "siege")]])


## What the company takes from the depot: one of three. Also opened from the Venture menu.
func _prize() -> void:
	var sides: Array = []
	var mine := Sim.Spoils.vote_of(ui.state, ui.pid)
	for id: String in Sim.Spoils.offers(ui.state):
		var w: Dictionary = Sim.Spoils.ALL[id]
		var lines := [["ok", w.says, UiSkin.BONE]]
		if id != "move":
			lines.append(["info", "Each cannon shell and every %dth mortar shell" % Sim.Spoils.EVERY, UiSkin.DIM])
		else:
			lines.append(["info", "Yours for good. Put it on at headquarters", UiSkin.DIM])
		var who: Array = []
		for v: Array in ui.venture.depot()["prize"].get("votes", []):
			if String(v[1]) == id:
				who.append(UiSkin.pl_name(ui.state, int(v[0])))
		if not who.is_empty():
			lines.append(["people", ", ".join(who), UiSkin.AMBER])
		var side := _side(w.icon, w.title, UiSkin.AMBER, lines, UiW.Btn.new("Your vote" if mine == id else "Take it", func() -> void: ui.cmd("prize", {"id": id}), "go"))
		side.custom_minimum_size.x = minf(300.0, (ui.size.x - 130.0) / 3.0)
		side.size_flags_vertical = Control.SIZE_FILL
		sides.append(side)
	var row := UiSkin.row(sides, 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var alone: bool = Sim.crew(ui.state, ui.cid).size() < 2
	var why := mid("Take one from the depot. Then get ready: they come back for it once." if alone else "Everybody votes, and the host breaks a tie. Then get ready: they come back for it once.", UiSkin.TEXT, 16)
	var no := UiSkin.row([UiW.Btn.new("Decide later", func() -> void: _hide()).big(170, 46)], 12)
	no.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(UiSkin.col([big("What do you take?", UiSkin.BONE, 30), why, row, no], 14 if ui.size.y >= 600.0 else 6))


# ---- playing with friends ----

func _invite() -> void:
	var kids: Array = [big("Your game is open", UiSkin.TEXT, 28), mid("Friends pick \"Play with friends\" on the title screen and type this code:", UiSkin.DIM, 15), code_row(ui, 34)]
	if ui.code_note != "":
		kids.append(mid(ui.code_note, UiSkin.AMBER, 15))
	kids.append(mid("You find it again with %s, in the menu." % UiSkin.key("close"), UiSkin.DIM, 14))
	_end(kids, "Start working", [])


## The code, large, with a button that copies it. Also in the pause menu.
static func code_row(ui_: UiRoot, px: int) -> Control:
	var text: Label
	if ui_.code == "":
		text = UiSkin.lab("Working out your code...", UiSkin.DIM, 18, true)
	else:
		text = big(ui_.code, UiSkin.BONE, px)
	var b := UiW.Btn.new("Copy", Callable(), "go", "The code isn't ready yet" if ui_.code == "" else "").big(110, 46)
	b._cb = func() -> void:
		DisplayServer.clipboard_set(ui_.code)
		b.put("Copied")
		ui_.show_reply("Copied. Paste it to your friends", true)
	var r := UiSkin.row([text, b], 20)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	return r


func _end(kids: Array, label: String, more: Array, wide := 560.0) -> void:
	kids.append(UiTitle.gap(4))
	var r := UiSkin.row([], 12)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for m: Array in more:
		r.add_child(UiW.Btn.new(m[0], func() -> void:
			_hide()
			m[1].call()).big(170, 50))
	r.add_child(UiW.Btn.new(label, func() -> void: _hide(), "go").big(220, 50, 18))
	kids.append(r)
	var v := UiSkin.col(kids, 12)
	v.custom_minimum_size.x = minf(wide, ui.size.x - 100.0)
	_panel.add_child(v)
