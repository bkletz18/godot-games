class_name UiChapter
extends UiPanel
## The chapter you are in: what is left to do, the boss that ends it, and what comes after.


func opened() -> void:
	if tab == "":
		tab = "goals"


func sig() -> String:
	var s := "%s|%d|%s|%s" % [tab, ui.facts.chapter(), ui.facts.goals_left(), ui.rules.boss_awake()]
	for g: Dictionary in ui.facts.progress():
		s += "%s%s" % [g["id"], g.get("done", false)]
	return s


func build() -> void:
	head("chapter", "Chapter %d: %s" % [ui.facts.chapter(), ui.facts.story(ui.facts.chapter())["title"]])
	tabs([["goals", "Goals"], ["boss", "Bosses"]])
	if tab == "boss":
		body.add_child(UiSkin.para("Bosses sleep in the portal in the middle of the Lowlands. Beat one for a relic: relics make the best gear."))
		for id in ui.facts.chapters().map(func(c: Dictionary) -> String: return c.get("boss", "")):
			if UiFacts.BOSSES.has(id):
				body.add_child(boss_card(id))
		body.add_child(note("grave", "If one kills you, you drop some of your cash where you fall. Go back for it."))
		return
	_goals()


func _goals() -> void:
	var now := ui.facts.story(ui.facts.chapter())
	body.add_child(UiSkin.para(String(now["text"]), UiSkin.TEXT, 15))
	body.add_child(UiSkin.head("To do in this chapter"))
	var list := ui.facts.progress()
	for g: Dictionary in list:
		body.add_child(_goal(g))
	if list.is_empty():
		body.add_child(note("ok", "Nothing left to prepare. Only the boss", UiSkin.TEAL))
	var n := ui.facts.chapter()
	if n < ui.facts.chapters().size():
		var next := ui.facts.story(n + 1)
		body.add_child(UiTitle.gap(2))
		body.add_child(UiSkin.head("Then chapter %d, %s, opens" % [n + 1, next["title"]]))
		for u: String in next["unlock"]:
			body.add_child(note("locked", u))
	else:
		body.add_child(UiTitle.gap(2))
		body.add_child(note("boss", "Beat the Chairman and the whole market is yours. That is how you win.", UiSkin.AMBER))
	foot.add_child(boss_card(ui.facts.boss()))


func _goal(g: Dictionary) -> Control:
	var id := String(g["id"])
	var ok: bool = g.get("done", false)
	var text := UiSkin.para(String(g["text"]), UiSkin.DIM if ok else UiSkin.TEXT, 15)
	var mark := UiW.Glyph.new("ok" if ok else "todo", 20, UiSkin.TEAL if ok else UiSkin.AMBER)
	if ok:
		return UiW.Line.new([mark, text, UiSkin.lab("Done", UiSkin.TEAL, 14, true)], Callable(), 10, 4)
	var num := UiSkin.lab("", UiSkin.TEXT, 15, true)
	var bar := UiW.Meter.new(7, UiSkin.AMBER)
	live(func() -> void:
		for k: Dictionary in ui.facts.progress():
			if k["id"] == id:
				num.text = UiFacts.amount(k)
				bar.put(float(k.get("have", 0)) / maxf(float(k.get("need", 1)), 0.001)))
	var how := ui.goals.hint(id)
	var kids: Array = [UiSkin.row([text, num], 10), bar]
	if how != "":
		kids.append(UiSkin.para(how))
	var v := UiSkin.col(kids, 4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UiW.Line.new([mark, v], Callable(), 10, 6)
