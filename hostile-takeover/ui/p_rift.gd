class_name UiPortal
extends UiPanel
## What the portal offers when you stand at it: a trip into the Rift, the town, or a boss.


func opened() -> void:
	var g := ui.goals.now()       # sent here for a boss: show the boss
	tab = "boss" if g.get("id", "") == "boss" and not g.has("goal") else "rift"


func sig() -> String:
	return "%s|%s|" % [SimTown.open(ui.state), SimTown.book(ui.my()).on] + "%s|%s|%s|%s|%d|%s" % [tab, ui.facts.rift().get("party", []), ui.facts.rift().get("phase", ""), ui.rules.boss_awake(), ui.facts.chapter(), ui.facts.goals_left()]


func build() -> void:
	head("portal", "The portal")
	tabs([["rift", "The Rift"], ["town", "The town"], ["boss", "Bosses"]])
	if tab == "town":
		_town()
		return
	if tab == "boss":
		body.add_child(UiSkin.para("Bosses sleep in here. Beat one for a relic: relics make the best gear."))
		for c: Dictionary in ui.facts.chapters():
			if UiFacts.BOSSES.has(c.get("boss", "")):
				body.add_child(boss_card(c["boss"]))
		return
	body.add_child(UiSkin.para("Go down, beat what lives there, and fill your bag. After each depth you choose: deeper, or home with what you have.", UiSkin.TEXT, 15))
	body.add_child(UiTitle.gap(4))
	body.add_child(UiSkin.head("What you can win"))
	body.add_child(_find("icon_essence", "Essence", "For tonics, and for forging found weapons"))
	body.add_child(_find("icon_voidglass", "Voidglass", "From depth 2. Factories turn it into relicware"))
	body.add_child(_find("icon_heartstone", "Heartstone", "From the elite at every third depth"))
	body.add_child(_find("chest_0", "Weapons with traits", "They change how you fight"))
	body.add_child(UiTitle.gap(4))
	body.add_child(UiSkin.head("What you risk"))
	body.add_child(note("grave", "Fall in there and you lose two thirds of your bag. What you have at home is safe.", UiSkin.RED))
	body.add_child(note("defend", "Nothing attacks your base while you are inside.", UiSkin.BONE))
	_enter()


func _town() -> void:
	var open := SimTown.open(ui.state)
	body.add_child(UiSkin.para("%s. %s. Nobody attacks you there, and nobody attacks your base while all of you are away." % [Town.TITLE, Town.ABOUT], UiSkin.TEXT, 15))
	body.add_child(UiTitle.gap(4))
	body.add_child(UiSkin.head("Who you find there"))
	for who: String in Town.PEOPLE:
		var p: Dictionary = Town.PEOPLE[who]
		body.add_child(UiW.Line.new([UiW.Glyph.new({"smith": "make", "merchant": "market", "doctor": "plus", "pawn": "bank", "notary": "todo", "chef": "people"}[who], 26, UiSkin.AMBER),
			words("%s, %s" % [p.title, String(p.job).to_lower()], {"smith": "Abilities for your weapons", "merchant": "Rare weapons and goods from the Rift", "doctor": "Doses that make you alone stronger for a while", "pawn": "Buys the weapons you don't want", "notary": "Work, and the papers for it", "chef": "Meals that strengthen the whole party for a while"}[who])], Callable(), 10, 2))
	body.add_child(UiTitle.gap(4))
	body.add_child(note("todo", "All of them have quests. They pay with lasting boosts, abilities, and one weapon and one spell of your class that nobody can make.", UiSkin.BONE))
	var on: Array = ui.facts.quests()
	if not on.is_empty():
		body.add_child(UiTitle.gap(4))
		body.add_child(UiSkin.head("Your quests"))
		for q: Dictionary in on:
			body.add_child(words(q.title, q.line, UiSkin.AMBER if q.ready else UiSkin.TEXT))
	foot.add_child(UiSkin.card([act("Go to the town", func() -> void: ui.cmd("town", {"do": "enter"}), func() -> float: return 0.0 if open else -1.0, func() -> String: return ui.facts.town_why(), "magic")], 10, UiSkin.AMBER.darkened(0.4)))


func _find(pic: String, name_: String, about: String) -> Control:
	var l := UiW.Line.new([UiSkin.icon(pic, 32), words(name_, about)], Callable(), 10, 2)
	return l


func _enter() -> void:
	var kids: Array = []
	var best := ui.facts.best_depth()
	kids.append(UiSkin.row([UiW.Glyph.new("down", 18, UiSkin.VIOLET), UiSkin.grow("Your record", UiSkin.DIM, 15), UiSkin.lab("Depth %d" % best if best > 0 else "Not been yet", UiSkin.TEXT, 15, true)], 8))
	if ui.facts.rift().is_empty() and ui.facts.start_depth() > 1:
		kids.append(UiSkin.lab("You start at depth %d: you know the way" % ui.facts.start_depth(), UiSkin.DIM))
	var party: Array = ui.facts.rift().get("party", [])
	if not party.is_empty():
		var r := UiSkin.row([UiW.Glyph.new("people", 18, UiSkin.VIOLET), UiSkin.lab("Inside now, at depth %d" % ui.facts.depth(), UiSkin.DIM, 15), UiSkin.grow("")], 8)
		for c: int in party:
			r.add_child(UiSkin.row([UiSkin.lab("●", UiSkin.pl_color(ui.state, c), 14), UiSkin.lab(UiSkin.pl_name(ui.state, c), UiSkin.TEXT, 14, true)], 5))
		kids.append(r)
	kids.append(act("Join them" if not party.is_empty() else "Go in", func() -> void: ui.cmd("rift", {"enter": true}), func() -> float: return float(ui.facts.rift_cost()),
		func() -> String: return first([ui.facts.rift_why(), short_of(ui.facts.rift_cost())]), "magic"))
	foot.add_child(UiSkin.card(kids, 10, UiSkin.VIOLET.darkened(0.4)))
