class_name UiVenturePanel
extends UiPanel
## Together, in place of the chapters: the regions, who holds them, and for the hills the one next step.

var _sure := false


func opened() -> void:
	_sure = false


func sig() -> String:
	var v := ui.venture
	var s := "%s|%s|%s|%d|%s|%s" % [v.step()["id"], v.held("farm"), v.held("hills"), v.fails(), v.siege().get("phase", ""), _sure] + str([Sim.Spoils.shut(ui.state), Sim.Spoils.offers(ui.state).size(), ui.state.get("work", {}), Sim.Files.found(ui.state).size()])
	for id: String in v.steps():
		s += "1" if v._done(id) else "0"
	return s


func build() -> void:
	head("chapter", "Venture")
	body.add_child(UiSkin.para("Take this land region by region. Money is fuel, not the score.", UiSkin.TEXT, 15))
	var n := Sim.Files.found(ui.state).size()
	if n > 0 or Sim.Files.on(ui.state) and ui.venture.step()["id"] == "files":      # not a word about them before the first one is found or needed
		body.add_child(UiSkin.card([UiSkin.row([UiW.Glyph.new("mail", 20, UiSkin.AMBER if Sim.Files.locked(ui.state) else UiSkin.BONE), UiSkin.grow(Sim.Files.count(ui.state), UiSkin.TEXT, 17, true),
			UiW.Btn.new("Read them" if n > 0 else "Where are they?", func() -> void: ui.open("files"), "go").big(150, 36, 15)], 8)], 7))
	var later: Array[String] = []
	for r: Dictionary in ui.facts.regions():
		var id := String(r.get("id", ""))
		if id in ["farm", "hills"]:
			body.add_child(_region(r))
		else:
			later.append(String(r.get("title", id)))
	if not later.is_empty():
		body.add_child(UiSkin.head("Beyond the hills"))
		body.add_child(note("locked", "%d more regions, each one held. Not yet." % later.size()))


func _region(r: Dictionary) -> Control:
	var id := String(r["id"])
	var who := ui.venture.held(id)
	var ours := who == "ours"
	var col := UiSkin.BONE if ours else UiSkin.RED
	var tag := UiSkin.lab("Yours" if ours else ("The Warden holds it" if who == "boss" else "Nobody's"), col if who != "" else UiSkin.DIM, 14, true)
	var kids: Array = [UiSkin.row([UiW.Glyph.new("ok" if ours else "boss", 20, col), UiSkin.grow(String(r.get("title", id)), UiSkin.TEXT, 17, true), tag], 8),
		UiSkin.para(String(r.get("about", "")) + ".")]
	if id == "hills":
		_hills(kids)
	return UiSkin.card(kids, 7, col.darkened(0.55))


## The step to take now, large, with the button that takes you there; under it the whole road so far.
func _hills(kids: Array) -> void:
	var v := ui.venture
	var st := v.step()
	var line := UiSkin.grow("", UiSkin.AMBER, 19, true)
	var more := UiSkin.para("", UiSkin.TEXT)
	live(func() -> void:
		var now := ui.venture.step()
		line.text = String(now["line"])
		more.text = String(now["more"]))
	kids.append(UiSkin.rule())
	kids.append(UiSkin.lab("Next" if st["id"] not in ["won", "fight"] else ("Done" if st["id"] == "won" else "Now"), UiSkin.DIM, 13, true))
	kids.append(UiSkin.row([UiW.Glyph.new("ok" if st["id"] == "won" else "point", 20, UiSkin.BONE if st["id"] == "won" else UiSkin.AMBER), line], 8))
	kids.append(more)
	if st["id"] == "won":
		return
	var work := Sim.Work.pick(ui.state)
	if Sim.Work.ALL.has(work):
		kids.append(note("info", "Work order, %s. %s. %s." % [Sim.Work.ALL[work].title, Sim.Work.says(ui.state, work, "bad"), Sim.Work.says(ui.state, work, "good")]))
	var btns := UiSkin.row([], 8)
	if st.has("nav"):
		btns.add_child(UiW.Btn.new("Open %s" % ui.nav_for(String(st["nav"])).capitalize(), func() -> void: ui.open(st["nav"], st["tab"]), "go").big(150, 40, 15))
	if st["id"] == "start":
		var go := UiW.Btn.new("Start the siege", func() -> void: ui.cmd("siege", {"do": "start", "start": true}), "magic").big(170, 40, 15)
		live(func() -> void: go.put("Start the siege", ui.venture.start_why()))
		btns.add_child(go)
	var near := v.file_near() if st["id"] == "files" else {}
	if not near.is_empty():
		btns.add_child(UiW.Btn.new("Show the nearest", func() -> void:
			var x := ui.venture.file_near()
			if not x.is_empty():
				ui.set_mark(x.at, "Company file")
				ui.open_map(), "go").big(160, 40, 15))
	if v.lair() is Vector2 and st["id"] in ["camp", "mortar", "files", "start", "regroup"]:
		btns.add_child(UiW.Btn.new("Show the lair", func() -> void:
			ui.set_mark(ui.venture.lair(), "The Warden's lair")
			ui.open_map()).big(140, 40, 15))
	if Sim.Work.can_pick(ui.state, ui.pid) == "":
		btns.add_child(UiW.Btn.new("Work orders", func() -> void:
			ui.close_panel(self)
			ui._cards.push({"kind": "work"})).big(140, 40, 15))
	if not Sim.Spoils.offers(ui.state).is_empty():
		btns.add_child(UiW.Btn.new("Choose the prize", func() -> void:
			ui.close_panel(self)
			ui._cards.push({"kind": "prize"}), "go").big(160, 40, 15))
	if Sim.Spoils.shut(ui.state):
		var fix := UiW.Btn.new("Repair the depot, %s" % Defs.fmt(Sim.Spoils.FIX), func() -> void: ui.cmd("depot_fix", {}), "go").big(230, 40, 15)
		live(func() -> void: fix.put("Repair the depot, %s" % Defs.fmt(Sim.Spoils.FIX), Sim.Spoils.can_fix(ui.state, ui.pid)))
		btns.add_child(fix)
	if st["id"] == "depot":
		btns.add_child(UiW.Btn.new("Show the depot", func() -> void:
			ui.set_mark(Sim.Raid.middle(ui.state), "The ore depot")
			ui.open_map()).big(150, 40, 15))
	if v.fighting():
		if _sure:
			kids.append(UiSkin.para("Call the retreat? He keeps the hills, takes the camp, and you wait two minutes.", UiSkin.TEXT, 15))
			btns.add_child(UiW.Btn.new("Retreat", func() -> void:
				_sure = false
				ui.cmd("siege", {"do": "retreat", "retreat": true}), "bad").big(120, 40, 15))
			btns.add_child(UiW.Btn.new("Stay", func() -> void:
				_sure = false
				_redo_soon()).big(120, 40, 15))
		else:
			btns.add_child(UiW.Btn.new("Retreat...", func() -> void:
				_sure = true
				_redo_soon()).big(120, 40, 15))
	if btns.get_child_count() > 0:
		kids.append(btns)
	else:
		btns.free()
	if st["id"] in ["fight", "regroup"]:
		if v.fails() > 0:
			kids.append(note("info", "Sieges lost: %d. He is %d%% weaker for it." % [v.fails(), roundi(v.weaker() * 100.0)]))
		return
	kids.append(UiSkin.rule())
	var names := {"refinery": "A refinery", "factory": "A factory", "shells": "Shells", "kit": "A kit", "depot": "The ore depot", "camp": "The siege camp", "mortar": "A mortar", "files": "%d company files" % Sim.Files.NEED, "start": "The siege"}
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 5)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in v.steps():
		var ok := v._done(id)
		var now: bool = id == st["id"]
		var cell := UiSkin.row([UiW.Glyph.new("ok" if ok else ("point" if now else "todo"), 16, UiSkin.BONE if ok else (UiSkin.AMBER if now else UiSkin.DEAD)),
			UiSkin.grow(names[id], UiSkin.DIM if ok else (UiSkin.TEXT if now else UiSkin.DEAD), 14, now)], 7)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(cell)
	kids.append(grid)
	if v.fails() > 0:
		kids.append(note("info", "Sieges lost: %d. He is %d%% weaker for it." % [v.fails(), roundi(v.weaker() * 100.0)]))
