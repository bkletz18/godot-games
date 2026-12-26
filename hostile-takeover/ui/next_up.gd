extends RefCounted
## "Get stronger next": the few things that would help this player most right now, best first, for the top of the Class page (ui/p_gear.gd).
## What can't be done yet is left out. Reads only the state, so it works for a guest too. Shared games only. No class_name on purpose, like ui/fresh.gd.

const MOST := 3


## [{"id", "icon": a UiGlyph, "text": what to do, "why": one short line, "go": what the button does, or an empty Callable when it is done somewhere else}]
static func list(ui: UiRoot) -> Array:
	if not ui.together() or ui.practice or ui.me().is_empty() or ui.my().is_empty():
		return []
	var out := []
	for one: Callable in [_points, _pack, _item, _card, _quest, _smith, _own, _dose]:
		var x: Dictionary = one.call(ui)
		if not x.is_empty():
			out.append(x)
		if out.size() >= MOST:
			break
	return out


static func _points(ui: UiRoot) -> Dictionary:
	var n := int(ui.my().get("points", 0))
	return {} if n <= 0 else {"id": "points", "icon": "skills", "text": "Spend your skill point" if n == 1 else "Spend your %d skill points" % n, "why": "Skills last for the whole game",
		"go": func() -> void: ui.open("skills")}


static func _pack(ui: UiRoot) -> Dictionary:
	var n := Packs.of(ui.my()).size()
	return {} if n <= 0 else {"id": "pack", "icon": "bag", "text": "Rip open your pack of cards" if n == 1 else "Rip open your %d packs of cards" % n, "why": "Each holds three cards for your moves",
		"go": func() -> void: ui.open("cards")}


## The next class item, once the factory can make it or it is ready
static func _item(ui: UiRoot) -> Dictionary:
	var p := ui.my()
	if Gear.klass_of(p) == "" or int(Gear.standing(p).next) == 0 or not ui.state.get("guide_done", false):
		return {}
	var plan := SimSiege.make_plan(ui.state, ui.pid)
	if String(plan.id) == "" or not String(plan.fix) in ["", "take"]:
		return {}
	var name_ := String(Gear.KIT[plan.id].title)
	return {"id": "item", "icon": "people", "text": "Take your %s" % name_ if plan.fix == "take" else "Make your %s" % name_, "why": "It is ready" if plan.fix == "take" else "Class items unlock your stronger powers. See Next item below", "go": Callable()}


## A card in the hand that could go on a move as it is
static func _card(ui: UiRoot) -> Dictionary:
	var p := ui.my()
	for x: Dictionary in Deck.bag(p):
		for slot: String in Deck.SLOTS:
			var on := Deck.stack(p, slot)
			if Deck.why_not(ui.me(), on, slot, x.id) == "" and Deck.idle(on, x.id) == "":
				return {"id": "card", "icon": "bag", "text": "Put %s on your %s" % [Deck.title(x.id), String(Deck.SLOT[slot].title).to_lower()], "why": Deck.rule(x.id, int(x.lv)),
					"go": func() -> void: ui.open("cards")}
	return {}


static func _quest(ui: UiRoot) -> Dictionary:
	if not SimTown.open(ui.state):
		return {}
	var p := ui.my()
	for id: String in SimTown.book(p).on:
		if Town.QUESTS.has(id) and Town.ready(id, int(SimTown.book(p).on[id]), ui.me().get("stock", {})):
			return {"id": "quest", "icon": "portal", "text": "Finish %s" % Town.QUESTS[id].title, "why": "Go to %s in the town. Quests make you stronger for good" % Town.PEOPLE[Town.QUESTS[id].to].title, "go": Callable()}
	if SimTown.book(p).on.is_empty():
		for who: String in Town.PEOPLE:
			if not SimTown.offers(p, who).is_empty():
				return {"id": "quest", "icon": "portal", "text": "Take a quest from %s" % Town.PEOPLE[who].title, "why": "In the town, through the portal. Quests make you stronger for good", "go": Callable()}
	return {}


## Room on the weapon in hand, and money and goods for an ability
static func _smith(ui: UiRoot) -> Dictionary:
	if not SimTown.open(ui.state):
		return {}
	var look := Sim.look(ui.state, ui.pid)
	var id := String(Gear.held(look).weapon)
	var it := Gear.item_of(look, int(look.get("item", 0)))
	if it.get("base", "") != id:
		it = {}
	var have: Dictionary = ui.me().get("stock", {})
	for a: String in Gear.Forge.choices(id):
		var no := Sim.Smith.can_forge(ui.state, ui.pid, id, a, it)
		if no != "" and no != Sim.Smith.FAR or Gear.Forge.of(ui.me(), id, it).has(a):
			continue
		var cost := Gear.Forge.cost(a, 1, id, it)
		if float(ui.me().cash) >= float(cost.cash) and cost.needs.keys().all(func(g: String) -> bool: return int(have.get(g, 0)) >= int(cost.needs[g])):
			return {"id": "smith", "icon": "melee", "text": "Add an ability to your %s" % String(Gear.WEAPONS.get(id, {}).get("title", "weapon")), "why": "Ingot, the blacksmith in the town, has room on it for one", "go": Callable()}
	return {}


## What the weapon in hand still has to learn
static func _own(ui: UiRoot) -> Dictionary:
	var id := String(Gear.held(Sim.look(ui.state, ui.pid)).weapon)
	if not Gear.Signature.has(id):
		return {}
	var b := Gear.Signature.book(ui.my(), id)
	if int(b[0]) >= Gear.Signature.MOST:
		return {}
	var need := Gear.Signature.need(id, b[0])
	return {"id": "own", "icon": "star_off", "text": "%s: %d of %d" % [Gear.Signature.task(id, b[0]), mini(b[1], need), need],
		"why": "Your %s then learns %s" % [String(Gear.WEAPONS.get(id, {}).get("title", "weapon")), Gear.Signature.ALL[id].title] if int(b[0]) == 0 else "%s gets stronger" % Gear.Signature.ALL[id].title, "go": Callable()}


static func _dose(ui: UiRoot) -> Dictionary:
	if not SimTown.open(ui.state) or Checks.camp_bid(ui.state, ui.cid) == 0 or SimTown.book(ui.my()).get("dose", "") != "" or SimTown.full(ui.state, ui.cid) > 0.0:
		return {}
	return {"id": "dose", "icon": "heal", "text": "Buy a dose or a meal before the siege", "why": "In the town. A dose is for you, a meal is for everybody", "go": Callable()}
