extends RefCounted
## "What's new" on the title page: the new things of each version, each one a small game of its own to try it in. ui/school.gd runs them, nothing is saved.
## No class_name on purpose: a new global name needs the project to be imported again.
##
## The next version: put its block FIRST in LIST, with a line for each new thing, and write one function for each with the same name as its id.
## The page, the card, "Next new thing" and test/fresh.gd read everything from here.
##
## Such a function gives one dictionary, like a step in ui/lessons.gd, with no end to it:
##   {"lines": [two to four short lines, words with {action} where a key belongs] or a function that gives them,
##   "start": where you stand (a function, else open ground near headquarters). It runs first, so it may also build what is needed,
##   "enter": once, and again after another pick, "tick": about 60 times a second,
##   "klass": true puts the switch for the class on the card,
##   "picks": [[id, what the button says]], "pick_name": the word before them. The pick is s.pick, the first one to begin with,
##   "foes": as in a lesson, or a function that gives them ("apart": metres between them), "point", "hint": as in a lesson}

const LIST := [
	{"version": "5.19", "things": [
		{"id": "next", "title": "What to do next", "icon": "skills", "about": "Three things that make you stronger now"}]},
	{"version": "5.18", "things": [
		{"id": "town", "title": "The town", "icon": "portal", "about": "Six people, shops, quests and a blacksmith"},
		{"id": "cards", "title": "Cards on your moves", "icon": "bag", "about": "Rip open packs, then stack the cards"},
		{"id": "box", "title": "Severance package", "icon": "bag", "about": "The box a boss leaves behind"},
		{"id": "files", "title": "Company files", "icon": "mail", "about": "Five pages that open the Warden's lair"},
		{"id": "sign", "title": "Signature abilities", "icon": "melee", "about": "What a weapon learns when you fight with it"},
		{"id": "merger", "title": "Merger ultimates", "icon": "people", "about": "Join a friend's ultimate with yours"},
		{"id": "depot", "title": "Break into the ore depot", "icon": "defend", "about": "Nine rooms, four bells and a ballroom"},
		{"id": "own", "title": "Weapons of each class", "icon": "melee", "about": "61 weapons, guns and magic items"},
		{"id": "spells", "title": "Spells of each class", "icon": "spells", "about": "Four of its own, all with new looks"},
		{"id": "alts", "title": "New ultimate looks", "icon": "wave", "about": "Shift and V of all six classes"},
		{"id": "tree", "title": "The skill tree", "icon": "skills", "about": "One for each class, 24 skills"},
		{"id": "easier", "title": "Easier to learn", "icon": "map", "about": "Charge, new map key, calmer start"}]},
	{"version": "5.17", "things": [
		{"id": "chains", "title": "Weaker chains", "icon": "melee", "about": "Flash strikes and Chain lightning"},
		{"id": "signs", "title": "What is ready", "icon": "people", "about": "Shift and V, and a smoother ultimate"},
		{"id": "helpup", "title": "Help a friend up", "icon": "people", "about": "Hold a key within 20 seconds"},
		{"id": "pad", "title": "Warp pad", "icon": "map", "about": "The new way home and back"}]},
	{"version": "5.16", "things": [
		{"id": "engineer", "title": "The Engineer", "icon": "people", "about": "Turrets, live wire, a mech"},
		{"id": "medic", "title": "The Medic", "icon": "people", "about": "Shields, doses, nobody dies"},
		{"id": "mage", "title": "The Mage", "icon": "people", "about": "Freeze it, break it, a dragon"}]},
	{"version": "5.15", "things": [
		{"id": "bosses", "title": "Bosses in their own air", "icon": "boss", "about": "Four bosses, new bodies and colors"},
		{"id": "ink", "title": "The land in black ink", "icon": "map", "about": "Home, the Iron Hills, the lair"},
		{"id": "arms", "title": "Twelve weapon looks", "icon": "melee", "about": "Pick any one and swing it"}]},
	{"version": "5.14", "things": [
		{"id": "storm", "title": "Hold the depot", "icon": "people", "about": "Pick a prize, then they come back"},
		{"id": "flash", "title": "Flash strikes", "icon": "melee", "about": "New moves, one for each class"},
		{"id": "special", "title": "Special moves", "icon": "wave", "about": "All three are yours, charge fills up"},
		{"id": "leaders", "title": "Leaders of creatures", "icon": "boss", "about": "Three of them, one after the other"},
		{"id": "both", "title": "Blade and gun together", "icon": "gun", "about": "The blade loads the gun"},
		{"id": "people", "title": "Guard, Thug, Enforcer", "icon": "warn", "about": "New looks. Pick who fights you"},
		{"id": "outfits", "title": "Class outfits", "icon": "people", "about": "Change class and look at yourself"},
		{"id": "map", "title": "The new map", "icon": "map", "about": "The big map and the Iron Hills"},
		{"id": "warden", "title": "Siege of the Warden", "icon": "camp", "about": "Camp, mortar and shells in place"}]}]
const Mergers := preload("res://combat/mergers.gd")
const MARK := "new_"                   # before the id where a lesson has its own, so the two never mix
const NOTE := "Six players: host a game and share the code. A controller works in all of these"      # what one player can't try alone, said on the page

const REFILL := 0.9                    # seconds until spent power is back
const NEXT_BOSS := 4.0                 # seconds after a boss falls until it wakes again
const NEXT_LEADER := 1.8               # seconds after one leader falls until the next comes
const SHELLS := 40
const COMES := 25                      # seconds until the counterattack here

var s                                  # the runner, ui/school.gd
var _spent := 0.0
var _ask := 0.0                       # seconds until Sam fires again
var _ups := 0                         # how often Sam was helped up
var _empty := 0.0                      # seconds the round meter has not been full
var _gone := 0.0                       # seconds without the boss
var _opened := false                   # the map has been up
var _read := false                     # and was closed again


## The id without its mark, "" for a lesson.
static func bare(id: String) -> String:
	return id.trim_prefix(MARK) if id.begins_with(MARK) else ""


static func info(id: String) -> Dictionary:
	for v: Dictionary in LIST:
		for x: Dictionary in v.things:
			if x.id == id:
				return x
	return {}


## The new thing after this one in its version, and round again.
static func after(id: String) -> String:
	for v: Dictionary in LIST:
		for i in v.things.size():
			if v.things[i].id == id:
				return v.things[(i + 1) % v.things.size()].id
	return ""


func step(id: String) -> Dictionary:
	var out: Dictionary = call("_" + id)
	out["id"] = id
	out["title"] = info(id).title
	return out


# ---------------------------------------------------------------- 5.19, easier to learn

func _next() -> Dictionary:
	return {"klass": true, "start": func() -> Vector2: return s.home() + Vector2(6, 6),
		"enter": func() -> void:
			s.points(3)
			SimPacks.give(s.sim(), s.ui.pid, "rare", "farm")
			SimTown.unlock(s.sim())
			s.ui.open("gear", "kit"),
		"lines": func() -> Array: return ["The Class page begins with what makes you stronger next. Do one thing and another comes up.",
			"The first pack waits for the first steps, and the ore depot gives its rewards one by one.",
			"Learn to play has three new lessons: cards, the ore depot, company files."]}


# ---------------------------------------------------------------- 5.18, the town and what came with it

func _town() -> Dictionary:
	return {"klass": true, "pick_name": "Go to", "picks": [["door", "Square"], ["smith", "Smith"], ["merchant", "Shop"], ["doctor", "Apothecary"], ["chef", "Caterer"]],
		"start": func() -> Vector2:
			SimTown.unlock(s.sim())
			SimTown._restock(s.sim())
			s.have({"steel": 120, "coal": 60, "fuel": 60, "bread": 60, "pizza": 30, "crystal": 60, "parts": 40, "essence": 30})
			return Town.spot("door"),
		"enter": func() -> void: s.go(Town.spot(s.pick) + (Vector2.ZERO if s.pick == "door" else (Town.spot("door") - Town.spot(s.pick)).normalized() * 2.5)),
		"lines": func() -> Array: return ["Stand beside somebody and press {use} to talk. Everybody sells something else, and most have a quest.",
			"The smith puts abilities on your weapon. You have money and goods here.",
			"In a real game the portal leads here once you have taken the ore depot."]}


func _cards() -> Dictionary:
	return {"klass": true, "start": func() -> Vector2: return s.home() + Vector2(6, 6),
		"enter": func() -> void:
			SimDeck.reach(s.sim(), s.ui.cid, Deck.STEPS.size() - 1)
			for kind: String in ["basic", "rare", "legend"]:
				SimPacks.give(s.sim(), s.ui.pid, kind, "hills")
			s.ui.open("cards"),
		"foes": [["crawler", {"hp": 60.0, "still": true, "apart": 2.4}, 5, 36.0]],
		"point": func() -> Array:
			var foe: Array = s._mine()
			return [] if foe.is_empty() or s.ui.panel_open() else s.marker(Vector2(foe[0].x, foe[0].y), "melee", "Try it here"),
		"lines": func() -> Array: return ["Three packs wait for you. Rip them open, then put cards on a move: attack, parry, roll, spell or ultimate.",
			"The lowest card in a stack is what happens, the others make it stronger.",
			"Then close the page and try it on the creatures at the sign. Cards can't be changed in a fight."]}


func _box() -> Dictionary:
	return {"tick": func() -> void:
			if not Sim.Box.pending(s.ui.state, s.ui.pid) and s.ago("ev:box:open") > 7.0:
				Sim.Box.drop(s.sim(), s.beside(3.0), "warden", [s.ui.pid]),
		"point": func() -> Array:
			for b: Dictionary in Sim.Box.all(s.ui.state).values():
				if Sim.Box.waits(b, s.ui.pid):
					return s.marker(Vector2(b.x, b.y), "bag", "The box")
			return [],
		"lines": func() -> Array: return ["Every boss leaves one of these, with a pack of cards for everybody who was there.",
			"Walk up to it and press {use}. The higher the light climbs, the better the pack. A new one lands a little later."]}


func _files() -> Dictionary:
	return {"pick_name": "Files found", "picks": [["1", "1"], ["3", "3"], ["4", "4"], ["5", "All 5"]],
		"enter": func() -> void:
			s.sim().state["files"] = {"found": Sim.Files.ALL.keys().slice(0, int(s.pick))}
			s.ui.open("files"),
		"lines": func() -> Array: return ["In a real game you find these in the ore depot, in nests and with leaders of creatures. Here you can read them right away.",
			"Three open the Warden's lair. The fourth and the fifth each take a strength from him.",
			"With all five he drops a Legendary weapon."]}


func _sign() -> Dictionary:
	return {"klass": true, "pick_name": "Weapon",
		"picks": func() -> Array: return (Gear.WEAPONS.keys() + Gear.GUNS.keys()).filter(func(id: String) -> bool: return Gear.made_for(id) == s.klass and Gear.Signature.has(id)).map(func(id: String) -> Array: return [id, _name(id)]),
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 45.0, "still": true, "apart": 2.4}, 5, 6.0]],
		"enter": func() -> void:
			s.hold(s.pick)
			s.me()["mastery"] = {s.pick: [Gear.Signature.MOST, 0]}
			s.wear()
			s.power_up(),
		"tick": func() -> void:
			s.have({"ammo": 60})
			_power(),
		"lines": func() -> Array:
			var d: Dictionary = Gear.Signature.ALL[s.pick]
			return ["%s: %s." % [d.title, Gear.Signature.say(s.pick, Gear.Signature.MOST)], "Mastered: %s." % String(d.twist).trim_suffix("."),
				"Yours is mastered here. In a real game it begins with a deed: %s." % String(d.task).to_lower()]}


func _merger() -> Dictionary:
	return {"klass": true, "pick_name": "Sam is",
		"picks": [["medic", "Medic"], ["engineer", "Engineer"], ["gun", "Gunner"]],
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["brute", {"hp": 400.0, "still": true, "apart": 3.0}, 3, 5.0]],
		"enter": func() -> void:
			s.friend()
			_ask = 3.0,
		"tick": func() -> void: _sam(),
		"lines": func() -> Array: return ["Sam fires an ultimate every few seconds. Press {ultimate} within 2 seconds, near Sam, and the two become one.",
			"This one is called %s. All 21 pairs have a name and a look of their own." % Mergers.title(s.pick, s.klass),
			"Your meter is always full here. With friends either of you can go first."]}


## Sam stands beside you and begins the ultimate of their class, again and again
func _sam() -> void:
	var sim: Sim = s.sim()
	var f: Fighter = s.fighter()
	if not f.down and f.hp < f.max_hp * 0.6:
		f.hp = f.max_hp
	if f._free():
		f.ult = 100.0
	var h: Foes = sim.foes
	if h == null or not sim.state.fighters.has(2):
		return
	h.ult_end.erase(s.ui.pid)
	var sam: Dictionary = sim.state.fighters[2]
	sim.state.players[2]["klass"] = s.pick
	_ask -= s.get_physics_process_delta_time()
	if _ask > 0.0 or not f._free():
		return
	_ask = 9.0
	var to: Vector2 = s.beside(3.0)
	sam.x = to.x
	sam.y = to.y
	sam.down = false
	sam.hp = float(sam.max)
	h.ult_end.erase(2)
	h.mv.bars[s.ui.pid] = [float(Fighter.BARS), h.t]
	h.mv.bars[2] = [float(Fighter.BARS), h.t]
	var foe: Array = s._mine()
	var at: Vector2 = to if foe.is_empty() else Vector2(foe[0].x, foe[0].y)
	sim.fighter_event(2, {"kind": "move", "what": {"medic": "nobody", "engineer": "mech", "gun": "storm"}[s.pick], "to": at})


# ---------------------------------------------------------------- 5.17

func _chains() -> Dictionary:
	return {"klass": true, "start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"apart": 2.6}, 6, 7.0]],
		"tick": func() -> void:
			s.have({"ammo": 60})
			var f: Fighter = s.fighter()
			f.mana = f.max_mana
			if not f.down and f.hp < f.max_hp * 0.6:
				f.hp = f.max_hp,
		"lines": func() -> Array: return ["A kill still lets you flash to the next one with {attack}. That strike does half of what it did: it finishes the hurt ones.",
			"Pick the Engineer for Chain lightning on {spell_1}. It takes a third less from the first enemy, and less with every jump.", "Too weak now, or still too strong?"]}


func _signs() -> Dictionary:
	return {"klass": true, "start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 3.0, "still": true, "apart": 2.4}, 5, 6.0]],
		"enter": func() -> void: s.fighter().ult = 0.0,
		"tick": func() -> void:
			var f: Fighter = s.fighter()
			if f._free() and f.ult < 100.0:
				f.ult = minf(100.0, f.ult + 9.0 * s.get_physics_process_delta_time()),
		"lines": func() -> Array: return ["Two signs over the round meter: {draw} lights up at one bar, {ultimate} at three. Here the meter fills by itself.",
			"The ultimate no longer slows time or freezes the picture. Does it still hang for you?"]}


func _spells() -> Dictionary:
	return {"klass": true, "start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 60.0, "still": true, "apart": 2.4}, 5, 7.0]],
		"tick": func() -> void:
			var all: Array = Gear.spells_of(s.klass)
			if s.me().get("spells", []) != all.slice(0, 4):      # the one to learn is known here too
				var known: Array = s.company().get_or_add("known_spells", [])
				for id: String in all:
					if not id in known:
						known.append(id)
				s.me()["spells"] = all.slice(0, 4)
				s.wear()
			s.fighter().mana = s.fighter().max_mana,
		"lines": func() -> Array:
			var names: Array = Gear.spells_of(s.klass).map(func(id: String) -> String: return String(Gear.SPELLS[id].title))
			return ["{spell_1} %s, {spell_2} %s, {spell_3} %s, {spell_4} %s." % names.slice(0, 4), "Point with the mouse. Mana is free here. In a real game you learn the fourth one yourself."]}


func _alts() -> Dictionary:
	return {"klass": true, "start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 90.0, "still": true, "apart": 2.4}, 6, 7.0]],
		"tick": func() -> void:
			var f: Fighter = s.fighter()
			if f._free() and f.ult < 100.0:
				f.ult = minf(100.0, f.ult + 30.0 * s.get_physics_process_delta_time()),
		"lines": func() -> Array: return ["{ultimate} is the ultimate, {draw} the drawn attack. The meter fills fast here.", "Change the class and look at all six. What they do is the same as before, only the looks are new."]}


func _tree() -> Dictionary:
	return {"klass": true, "enter": func() -> void:
			s.me()["points"] = 12
			s.ui.open("skills"),
		"lines": func() -> Array: return ["Spells to the left, weapons up, survival to the right. You have 12 points to spend.", "Click a skill with a bright ring, then press Learn. {skills} opens the page again."]}


func _easier() -> Dictionary:
	return {"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 45.0}, 3, 7.0]],
		"lines": func() -> Array: return ["Every hit builds charge, up to three marks. {heavy} spends it. It used to be called power.",
			"{map} opens the map now, and {market} the market.",
			"The start guide is calmer too: begin a new game to see it. The tower and the tractor come after your free factory."]}


func _helpup() -> Dictionary:
	return {"enter": func() -> void: s.friend_down(true),
		"point": func() -> Array: return s.marker(s.friend_at(), "people", "Sam is down") if s.sim().state.fighters[2].down else [],
		"tick": func() -> void:
			if s.sim().state.fighters[2].down:
				if s.n("ev:revive") > _ups:
					_ups = s.n("ev:revive")
					s.friend_down(false)
			elif s.ago("ev:revive") > 5.0:
				s.friend_down(true),
		"lines": func() -> Array: return ["A friend who falls waits 20 seconds for you, in a siege and everywhere else.",
			"Stand beside Sam and hold {use} for 3 seconds. A Medic needs one second. Sam falls again a little later."]}


func _pad() -> Dictionary:
	return {"start": func() -> Vector2:
			s.siege_ready()
			s.put("warp_pad")
			var b: Dictionary = s._own_build("warp_pad")
			return Sim.build_pos(b) + Vector2(0, 2.5) if not b.is_empty() else s.camp_at() + Vector2(0, 5),
		"tick": func() -> void: s.warm_pad(),
		"lines": func() -> Array: return ["You build a warp pad beside the siege camp to travel home and back. The camp alone no longer does it.",
			"Press {ride} here and stand still for 5 seconds. Beside headquarters the same key takes you back.", "It doesn't work in a fight, and after a trip home you wait 90 seconds before the next."]}


# ---------------------------------------------------------------- 5.16

func _engineer() -> Dictionary:
	return _new_class("engineer", ["Roll with {roll}: a turret stays behind and shoots. What it hits takes 25% more from you.",
		"Hold {draw}, draw a line and let go: live wire. Then point at the ground and press {ultimate}: a mech drops in and fights."])


func _medic() -> Dictionary:
	return _new_class("medic", ["Parry with {guard} as the gold ring touches you: a shield for you, and for a friend. Your third blow doses them.",
		"Hold {draw}, draw a line and let go: you run it, cut and heal. {ultimate}: for 6 seconds nobody on your team can fall."])


func _mage() -> Dictionary:
	return _new_class("mage", ["Two chills freeze: {spell_2}, a bullet, or your third blow. Then {heavy} breaks the ice over all of them.",
		"Hold {draw}, draw a line and let go: ice spikes. {ultimate}, then draw the storm dragon's path with the mouse and click."])


## One class with everything it can have: six items, and the round meter fills up again by itself.
func _new_class(k: String, how: Array) -> Dictionary:
	return {"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 5.0, "still": true, "apart": 2.6}, 4, 6.0], ["crawler", {"hp": 8.0, "only": ["late_bite"], "eager": true}, 1, 6.0]],
		"enter": func() -> void:
			s.set_klass(k)
			s.kit_up(6)
			s.wear(),
		"tick": func() -> void:
			s.have({"ammo": 60})
			var f: Fighter = s.fighter()
			f.mana = f.max_mana
			_empty = _empty + s.get_physics_process_delta_time() if f._free() and f.ult < 99.0 else 0.0
			if _empty > REFILL:
				f.ult = 100.0,
		"lines": func() -> Array: return how + ["You have all six items, and the round meter fills up again by itself. {swap} takes out your gun."]}


func _own() -> Dictionary:
	return {"klass": true, "pick_name": "Weapon",
		"picks": func() -> Array: return (Gear.WEAPONS.keys() + Gear.GUNS.keys()).filter(func(id: String) -> bool: return Gear.made_for(id) == s.klass).map(func(id: String) -> Array: return [id, _name(id)]),
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 5.0, "still": true, "apart": 2.6}, 3, 6.0]],
		"enter": func() -> void:
			s.hold(s.pick)
			s.power_up(),
		"tick": func() -> void: s.have({"ammo": 60}),
		"lines": func() -> Array: return ["Only this class can use these. {attack} strikes or shoots. {heavy} spends your charge on its own big move.",
			String((Gear.GUNS if Gear.GUNS.has(s.pick) else Gear.WEAPONS)[s.pick].about) + "."]}


func _name(id: String) -> String:
	return String((Gear.GUNS if Gear.GUNS.has(id) else Gear.WEAPONS)[id].title)


# ---------------------------------------------------------------- 5.15

func _bosses() -> Dictionary:
	var about := {"repo": "The Repo Man fights in dirty amber.", "board": "The Chairman fights in bone gold.", "foreman": "The Foreman fights in rust.", "warden": "The Warden fights in faint violet."}
	return {"klass": true, "picks": [["repo", "Repo Man"], ["board", "Chairman"], ["foreman", "Foreman"], ["warden", "Warden"]], "pick_name": "Boss",
		"start": func() -> Vector2: return UiFacts.portal() + Vector2(0, 14),
		"enter": func() -> void: _wake(),
		"tick": func() -> void:
			s.have({"ammo": 60})
			var f: Fighter = s.fighter()
			if not f.down and f.hp < f.max_hp * 0.6:      # there to look at: nobody should die of it
				f.hp = f.max_hp
			_wake_again(),
		"lines": func() -> Array: return [String(about[s.pick]) + " Do the body, the air and the ground fit together?",
			"The Repo Man, the Chairman and the Foreman have new bodies. Can you read each blow before it lands?",
			"Your health fills up by itself here, so take your time. Beat one and it wakes again."]}


func _wake() -> void:
	_gone = 0.0
	s.sim().command(s.ui.pid, "wake", {"practice": true, "boss": s.pick})


## A fallen boss is back after a moment.
func _wake_again() -> void:
	var there: bool = s.ui.state.foes.values().any(func(f: Dictionary) -> bool: return f.kind == s.pick and f.act != "dead")
	_gone = 0.0 if there else _gone + s.get_physics_process_delta_time()
	if _gone > NEXT_BOSS:
		_wake()


func _ink() -> Dictionary:
	return {"picks": [["home", "Home"], ["hills", "Iron Hills"], ["lair", "The lair"]], "pick_name": "Place",
		"start": func() -> Vector2:
			s.Rules.base(s.sim(), s.ui.pid, ["farm", "fields", "power"])
			return s.home() + Vector2(0, 7),
		"enter": func() -> void: s.go(s.home() + Vector2(0, 7) if s.pick == "home" else s.Rules.ramp(s.sim()) if s.pick == "hills" else s.Rules.open(s.sim(), World.lair("hills"), 16.0, 30.0, 6.0)),
		"lines": func() -> Array: return ["The blue is gone from the open air. The land is dark ink, so people and creatures stand out.",
			"Walk about. Can you still see the way, the ore and the edges of the high ground?", "Is it too dark anywhere on your screen?"]}


func _arms() -> Dictionary:
	var all: Array = (Gear.WEAPONS.keys() + Gear.GUNS.keys()).filter(func(id: String) -> bool: return Gear.twin(id) == id)      # the first twelve
	return {"picks": all.map(func(id: String) -> Array: return [id, _name(id)]), "pick_name": "Weapon",
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 5.0, "still": true, "apart": 2.6}, 3, 6.0]],
		"enter": func() -> void: s.hold(s.pick),
		"tick": func() -> void: s.have({"ammo": 60}),
		"lines": func() -> Array: return ["Only the looks are new. How a weapon hits is the same as before.", "Turn the mouse wheel to come closer, then strike with {attack} and {heavy}."]}


# ---------------------------------------------------------------- 5.14

func _depot() -> Dictionary:
	return {"klass": true,
		"start": func() -> Vector2:
			s.have({"shell": SHELLS, "bread": 40})
			return s.Rules.raid(s.sim(), s.ui.pid),
		"lines": func() -> Array:
			if Sim.Raid.ours(s.ui.state):
				return ["The ore depot is yours, and the mortar has moved in. In a real game the siege camp goes here now.", "Start over puts it all back up."]
			return ["Break into the yard, then hold {ping} on the front door of the building: only shells break it. %d shells here." % SHELLS,
				"Inside it is far bigger. Plaques in four rooms say in which order to ring the bells of the music room.",
				"The bells open the ballroom. When the Foreman puts on armor, hold {ping} on him: shells come through the glass roof.",
				"Beat him, then break the core. A strongbox stands in the treasury, on the right."],
		"point": func() -> Array:
			var b: Dictionary = Sim.Raid.base(s.ui.state)
			if b.get("held", "") != "them" or Sim.Raid.off(b, s.pos()) < 14.0:
				return []
			return s.marker(Sim.Raid.at_of(b, 14), "defend", "The gate of the depot")}


func _storm() -> Dictionary:
	return {"klass": true,
		"start": func() -> Vector2:
			var b: Dictionary = Sim.Raid.base(s.ui.state)
			s.have({"shell": SHELLS, "bread": 40})
			Sim.Raid.take(s.sim())
			Sim.Spoils.taken(s.sim(), b)
			b.storm.at = s.ui.state.t + COMES
			return s.Rules.open(s.sim(), Sim.Raid.middle(s.ui.state), 0.0, 10.0, 5.0),
		"tick": func() -> void: s.have({"ammo": 60}),
		"lines": func() -> Array:
			if Sim.Spoils.shut(s.ui.state):
				return ["They shut the depot down. The mortar here is silent, and the cannon at home can't cover this ground from it.", "Drive them off, then repair it, or start over."]
			if s.n("ev:base:held") > 0:
				return ["You held it. In a real game that pays $1,500 and 6 shells.", "Start over brings them back."]
			return ["You have just taken the depot. Pick one of three prizes: smoke shells, tar shells or a special move.",
				"%d seconds later they want it back, once. In a real game you have 90." % COMES,
				"Stay on the yard. If they hold it without you for 45 seconds, mortar and cannon lose it until you repair it."]}


func _flash() -> Dictionary:
	var how := {"blade": "The Swordsman lunges right through and cuts.", "gun": "The Gunner hops back and shoots. Keep the gun in your hand.", "blast": "The Explosives expert leaps in and leaves a bomb behind.",
		"engineer": "The Engineer leaves a turret where they stood.", "medic": "The Medic strikes and is shielded.", "mage": "The Mage strikes and chills it."}
	return {"klass": true,
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 0.3, "still": true, "apart": 5.0}, 5, 7.0], ["crawler", {"hp": 8.0, "only": ["late_bite"], "eager": true}, 1, 6.0]],
		"tick": func() -> void: s.have({"ammo": 60}),
		"lines": func() -> Array: return ["Kill one. The next one glows for a second: click {attack} on it and you are there. Go on like that.",
			"It also opens when you parry the one that bites ({guard} as the ring touches you), or roll through its bite.", String(how.get(s.klass, "Every class strikes in its own way."))]}


func _special() -> Dictionary:
	var what := {"slash": "Flying slash: a cutting wave, 8 m far, or 12 m with three marks.", "ricochet": "Ricochet: one shot jumps between up to 4 of them.", "sticky": "Sticky bomb: throw it where you point. It sticks, then bursts."}
	return {"picks": [["slash", "Flying slash"], ["ricochet", "Ricochet"], ["sticky", "Sticky bomb"]], "pick_name": "Move",
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 5.0, "still": true, "apart": 2.6}, 4, 7.5]],
		"enter": func() -> void:
			for m: String in ["slash", "ricochet", "sticky"]:
				s.win_move(m)
			s.arm("pistol")
			s.put_move(String(s.me().weapon), "sticky" if s.pick == "sticky" else "slash")
			s.put_move(String(s.me().gun), "ricochet")
			s.arm("pistol", "gun" if s.pick == "ricochet" else "blade")
			s.power_up(),
		"tick": func() -> void:
			s.have({"ammo": 60})
			_power(),
		"lines": func() -> Array: return [String(what[s.pick]), "Point at them and press {heavy}. It needs two marks of charge or more. Here your charge comes back by itself.",
			"The slash and the shot have new animations. {swap} changes between blade and gun."]}


## Spent power is back a moment later.
func _power() -> void:
	var f: Fighter = s.fighter()
	_spent = _spent + s.get_physics_process_delta_time() if f._free() and f.built < Fighter.POWER_MAX else 0.0
	if _spent > REFILL or f.built > Fighter.POWER_MAX - 0.5 and _spent > 0.0:      # full power that only fades is topped up at once
		_spent = 0.0
		s.power_up()


func _leaders() -> Dictionary:
	var all: Dictionary = Fighter.Specials.LEADERS
	var about := {"slash": "Cost Cutter throws a cutting wave. Parry it or roll.", "ricochet": "Middleman's shot turns round and comes back at you. Parry it both times.", "sticky": "Deal Breaker throws a charge that bursts on the ground. Get away from it."}
	return {"klass": true, "picks": all.keys().map(func(m: String) -> Array: return [m, all[m].name]), "pick_name": "Leader",
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": func() -> Array: return [[all[s.pick].foe, {"lead": s.pick}, 1, 9.0, true]],
		"tick": func() -> void:
			s.have({"ammo": 60})
			if s.n("ev:foe_dead") > 0 and s.ago("ev:foe_dead") > NEXT_LEADER and not s.fighter().down:
				var ids: Array = all.keys()
				s.set_pick(ids[(ids.find(s.pick) + 1) % ids.size()]),
		"lines": func() -> Array: return [String(about[s.pick]), "Beat it and its move is yours: %s." % Fighter.Specials.title(s.pick), "Then the next one comes."]}


func _both() -> Dictionary:
	return {"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": [["crawler", {"hp": 5.0, "still": true}, 2, 4.0], ["crawler", {"hp": 2.0}, 1, 9.0]],
		"enter": func() -> void:
			s.arm("pistol", "blade")
			s.company().stock["ammo"] = 0
			s.last_bullet(),
		"lines": ["Your gun has one bullet, and here there are none in storage. Every blade hit that lands puts one in.", "Hit a few times, press {swap}, shoot them, swap back.",
			"Swap right after a hit and you get 30 stamina back, once every 6 seconds. The green bar lights up."]}


func _people() -> Dictionary:
	var about := {"guard": "The Guard has a baton and shoves you. In a real game Guards work for you. This one doesn't.", "thug": "The Thug is quick, circles you and rushes in with a club.", "enforcer": "The Enforcer shoots buckshot from a distance and kicks when you come close."}
	return {"klass": true, "picks": [["guard", "Guard"], ["thug", "Thug"], ["enforcer", "Enforcer"]], "pick_name": "Enemy",
		"start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"foes": func() -> Array: return [[s.pick, {}, 1, 8.0]],
		"tick": func() -> void: s.have({"ammo": 60}),
		"lines": func() -> Array: return [String(about[s.pick]), "Look at the new body and how it moves. Can you tell each blow before it lands?", "Beat it and another one comes."]}


func _outfits() -> Dictionary:
	var who := {"blade": "The Swordsman is the Lawyer.", "gun": "The Gunner is the Banker.", "blast": "The Explosives expert is the Liquidator.", "engineer": "This is the Engineer.", "medic": "The Medic is the Intern.", "mage": "The Mage is the Consultant."}
	return {"klass": true, "start": func() -> Vector2: return s.Rules.wide(s.sim(), s.home()),
		"tick": func() -> void: s.have({"ammo": 60}),
		"lines": func() -> Array: return ["Each class has an outfit of its own. " + String(who.get(s.klass, "")), "Pick another class here and watch it change.", "Turn the mouse wheel to come closer. Walk, roll with {roll} and strike with {attack} to see it move."]}


func _map() -> Dictionary:
	var up := {}
	return {"start": func() -> Vector2:
			s.Rules.see_all(s.sim(), s.ui.cid)
			var foot: Vector2 = s.Rules.ramp(s.sim())
			up["at"] = s.Rules.ramp_at(s.sim(), foot)
			return foot,
		"point": func() -> Array: return s.marker(up.at, "up", "The ramp") if up.at != Vector2.INF and s.pos().distance_to(up.at) > 3.0 else [],
		"tick": func() -> void:
			if s.ui.map_open():
				_opened = true
			elif not _opened and s.t() > 0.5:
				s.ui.open_map()
			elif _opened:
				_read = true,
		"lines": func() -> Array:
			if not _read:
				return ["The map is a survey sheet now. Squares are people, diamonds are the land and its creatures.", "The Iron Hills have three levels. The pale strips with bars are the ramps up.", "Drag it, turn the wheel, then close it with {map}."]
			return ["You stand at the foot of a ramp in the Iron Hills. Walk up and see if the way is clear.", "The valley leads straight to the Warden. The shelf runs round it, and the heights stand on the shelf.", "Is the small map easy to read? {map} opens the big one again."]}


func _warden() -> Dictionary:
	return {"klass": true,
		"start": func() -> Vector2:
			s.siege_ready()
			return s.Rules.open(s.sim(), World.lair("hills"), 30.0, 48.0, 9.0),
		"tick": func() -> void:
			s.have({"ammo": 60})
			s.Rules.cash(s.sim(), s.ui.cid, 5000.0),
		"point": func() -> Array: return s.marker(World.lair("hills"), "boss", "The Warden") if not s.ui.venture.fighting() and s.ui.venture.held("hills") != "ours" and s.pos().distance_to(World.lair("hills")) > 12.0 else [],
		"lines": func() -> Array:
			if s.ui.venture.held("hills") == "ours":
				return ["The Warden has fallen and the hills are yours.", "Start over wakes him up again."]
			if s.lost_siege():
				return ["The siege is lost and the camp is gone.", "Start over sets everything up again."]
			return ["Walk up to him and press {use}. He has his full health.", "The ore depot is taken. Your camp and mortar stand near his lair, with shells, rations and bullets.",
				"He hardens against what hurts him most, so change how you hit. In the last third, break the anchors.", "Once he has hardened, hold {orders} and order a breaker shell. The mortar cracks him open with it."]}
