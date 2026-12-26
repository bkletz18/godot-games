class_name UiVenture
extends RefCounted
## Together: the regions, the siege, and the one next step. Every field is read with a default,
## so a guest's half-filled copy or rules that are still being written never break a menu.

## How each family of damage is called on screen.
const FAM := {
	"blade": {"word": "blades", "does": "blades do", "icon": "melee", "col": "e8ecf4"},
	"gun": {"word": "bullets", "does": "guns do", "icon": "gun", "col": "ffb938"},
	"blast": {"word": "blasts", "does": "blasts and shells do", "icon": "blast", "col": "ff8a4a"},
	"spell": {"word": "spells", "does": "spells do", "icon": "spells", "col": "9aa3ff"}}
## The road to the first siege. Shells and a first class item are part of the factory step now: a new factory starts on shells
## and a new camp arrives with a few, so neither is a step of its own (the texts for "refinery", "shells", "kit" stay for old rules).
## 5.12: the camp has to wait for the ore depot, so that is raided first ("depot"). Games from before keep the old road: see steps()
const STEPS := ["factory", "depot", "camp", "mortar", "files", "start"]

var ui: UiRoot


func _init(ui_: UiRoot) -> void:
	ui = ui_


# ---- regions ----

## "ours", "boss" or "" for land nobody has reached yet.
func held(id: String) -> String:
	var r: Dictionary = ui.state.get("regions", {}).get(id, {})
	if r.is_empty():
		return "ours" if id == "farm" else ("boss" if id == "hills" else "")
	return String(r.get("held", ""))


func fails() -> int:
	return int(ui.state.get("regions", {}).get("hills", {}).get("fails", 0))


## How much weaker he is after the sieges you lost, 0..1.
func weaker() -> float:
	return minf(float(rule("WEAKER", 0.08)) * fails(), float(rule("WEAKEST", 0.24)))


## A number of the siege rules by name, wherever the rules keep it, else "other".
static func rule(name_: String, other: Variant) -> Variant:
	for f: String in ["siege", "hills"]:
		var v: Variant = UiFacts.num(f, name_, null)
		if v != null:
			return v
	return other


## The middle of the Warden's lair in metres, or null while the land has none.
func lair() -> Variant:
	var at: Variant = ui.facts.ask("world", "lair", ["hills"], null)
	return at if at is Vector2 and (at as Vector2).is_finite() else null


## Where the hills are for somebody who has never been: the lair, or the middle of the region.
func hills_at() -> Vector2:
	var at: Variant = lair()
	if at is Vector2:
		return at
	var r: Dictionary = ui.facts.region("hills")
	if r.is_empty():
		return Vector2.ZERO
	return (Vector2((r["rect"] as Rect2i).position) + Vector2((r["rect"] as Rect2i).size) * 0.5) * Defs.CLAIM * Defs.CELL


# ---- the ore depot (5.12) ----

func depot() -> Dictionary:
	return Sim.Raid.base(ui.state)


## The road as it is in this game: without the depot where the camp doesn't wait for it.
func steps() -> Array:
	return STEPS.filter(func(id: String) -> bool: return id != "depot" or not (depot().is_empty() or depot().get("free", false))) \
		.filter(func(id: String) -> bool: return id != "files" or Sim.Files.on(ui.state) and not ui.state.files.get("free", false))


## Somebody of ours is close to it while it stands: the screen shows what is left of it.
func raiding() -> bool:
	return Sim.Raid.stands(ui.state) and not fighting() and Sim.Raid.off(depot(), ui.facts.me_at()) < 45.0


## What the counterattack and the repair want from you, {} when neither does: {"line","top","low","red": bool}
func depot_call() -> Dictionary:
	var w := Sim.Spoils.storm(ui.state)
	if not Sim.Raid.ours(ui.state) or fighting():
		return {}
	var n := int(w.get("n", 0))
	if Sim.Spoils.shut(ui.state):
		return {"line": "Shut down. Clear %d off it" % n if n > 0 else "Shut down. Repair it", "top": "The depot is shut", "low": "%d left" % n if n > 0 else "Repair it", "red": true}
	if w.is_empty():
		return {}
	if w.get("on", false):
		return {"line": "Hold it! %d left, held %d%%" % [n, ceili(float(w.get("hold", 1.0)) * 100.0)], "top": "Hold the depot", "low": "%d left" % n, "red": true}
	var left := maxf(0.0, float(w.get("at", 0.0)) - float(ui.state.get("t", 0.0)))
	return {"line": "Counterattack in %s" % UiSkin.clock(left), "top": "The ore depot", "low": "Attack in %s" % UiSkin.clock(left), "red": false}


## What is left of it in a few words: "3 guns, 2 spawners, core 80%"
func depot_line() -> String:
	return Sim.Raid.line(ui.state)


## Targets the crew has pinged there: [{"i","at": Vector2,"pid"}]
func marks() -> Array:
	var t := float(ui.state.get("t", 0.0))
	return depot().get("marks", []).filter(func(m: Variant) -> bool: return m is Dictionary and m.get("at") is Vector2 and float(m.get("until", 0.0)) > t)


# ---- the company files ----

## The nearest unfound one to me, {} when there is none to show: {"at","what"}
func file_near() -> Dictionary:
	return Sim.Files.nearest(ui.state, ui.cid, ui.facts.me_at()) if ui.together() else {}


# ---- the siege ----

func siege() -> Dictionary:
	var s: Variant = ui.state.get("siege", {})
	return s if s is Dictionary else {}


func on() -> bool:
	return not siege().is_empty()


func fighting() -> bool:
	return String(siege().get("phase", "")) == "fight"


## Seconds until a lost siege may be tried again, 0 when it may.
func regroup() -> float:
	if String(siege().get("phase", "")) != "lost":
		return 0.0
	return maxf(0.0, float(siege().get("until", 0.0)) - float(ui.state.get("t", 0.0)))


func warden() -> Dictionary:
	var foes: Dictionary = ui.state.get("foes", {})
	var b: Dictionary = foes.get(int(ui.state.get("boss", 0)), {})
	if not b.is_empty():
		return b
	for f: Dictionary in foes.values():
		if f.get("kind", "") == "warden":
			return f
	return {}


func stage() -> int:
	return clampi(int(siege().get("stage", 0)), 0, 2)


## The family he shrugs off now, or "".
func hard() -> String:
	var h := String(siege().get("hard", ""))
	return h if FAM.has(h) else ""


## {"family","left"} while a hardening is announced, else {}.
func warn() -> Dictionary:
	var w: Variant = siege().get("warn", {})
	if not w is Dictionary or not FAM.has(String(w.get("family", ""))):
		return {}
	var left := float(w.get("at", 0.0)) - float(ui.state.get("t", 0.0))
	return {"family": String(w["family"]), "left": left} if left > 0.0 else {}


## What a hardened family still does, 0..1.
static func soft() -> float:
	return float(rule("HARD", 0.25))


static func word(family: String) -> String:
	return String(FAM.get(family, {"word": family})["word"])


## "Hardened against bullets: guns do 45%"
static func hard_line(family: String, soon := false) -> String:
	return "%s against %s: %s %d%%" % ["Hardening" if soon else "Hardened", word(family), FAM[family]["does"], roundi(soft() * 100.0)]


## The breaker shell in one line for the plate under his health: [text, is it something to do now]. ["", false] when there is nothing to say.
func breaker_line() -> Array:
	var b: Variant = siege().get("breaker", {})
	if b is Dictionary and not b.is_empty():
		var left := float(b.get("t", 0.0)) - float(ui.state.get("t", 0.0))
		match String(b.get("at", "")):
			"road": return ["Breaker shell at the camp in %d s" % maxi(ceili(left), 0), false]
			"camp": return ["The breaker shell needs a mortar" if Sim.Raid.mortar_of(ui.state, ui.cid) == 0 else "Breaker shell loaded", false]
		return ["Breaker shell in the air", false]
	if hard() == "" or not warn().is_empty():
		return ["", false]
	var no := SimSiege.can_breaker(ui.state, ui.pid)
	return ["Break it: hold %s, breaker shell, %s" % [UiSkin.cap("orders"), Defs.fmt(float(SimSiege.BREAKER_COST))], true] if no == "" else [no, false]


## What would have helped in a lost siege, in one sentence for the defeat card. what: SimSiege._help.
static func help_line(what: String) -> String:
	return {"camp": "A siege camp would have helped: it heals you and gets you back on your feet.",
		"mortar": "A mortar at the camp would have helped: it breaks his anchors and fires breaker shells.",
		"shells": "More shells would have helped: the mortar stood empty. Set a factory to shells, or order a rush delivery.",
		"breaker": "A breaker shell would have helped: he was still hardened. Order one with %s when his hide turns." % UiSkin.cap("orders")}.get(what, "")


## What still bites when one family does not.
static func instead(family: String) -> String:
	return {"blade": "Use guns, blasts or shells", "gun": "Use blades, blasts or shells", "blast": "Use blades or guns. Shells are weak now", "spell": "Use blades, guns or shells"}.get(family, "")


## The family that has hurt him most in this stage, "" before the first blow.
func leading() -> String:
	var best := ""
	var dealt: Dictionary = siege().get("dealt", {})
	for f: String in dealt:
		if FAM.has(f) and float(dealt[f]) > 0.0 and (best == "" or float(dealt[f]) > float(dealt[best])):
			best = f
	return best


## Anchors that still stand.
func anchors() -> Array:
	return siege().get("anchors", []).filter(func(a: Dictionary) -> bool: return float(a.get("hp", 0.0)) > 0.0)


func camp_id() -> int:
	var builds: Dictionary = ui.state.get("builds", {})
	var id := int(siege().get("camp", 0))
	if builds.has(id):
		return id
	for bid: int in builds:
		if builds[bid].get("kind", "") == "camp" and int(builds[bid].get("cid", 0)) == ui.cid:
			return bid
	return 0


func camp() -> Dictionary:
	return ui.state.get("builds", {}).get(camp_id(), {})


## What lies at the camp: {good: n}.
func store() -> Dictionary:
	var s: Variant = camp().get("store", {})
	return s if s is Dictionary else {}


## Trucks of ours that carry siege goods or are headed for the camp.
func on_road() -> int:
	var n := 0
	var to := camp_id()
	for t: Dictionary in ui.facts.trucks():
		var load: Dictionary = t.get("load", {})
		if to != 0 and int(t.get("to", 0)) == to and t.get("state", "") != "idle" or int(load.get("shell", 0)) + int(load.get("ration", 0)) > 0:
			n += 1
	return n


## Only one of us at the table: the orders row is for them.
func alone() -> bool:
	return Sim.crew(ui.state, ui.cid).size() <= 1


func order(key: String, other: Variant) -> Variant:
	return ui.me().get("orders", {}).get(key, other)


# ---- what we have ----

func have(kind: String) -> int:
	var n := 0
	for b: Dictionary in ui.state.get("builds", {}).values():
		if b.get("kind", "") == kind and int(b.get("cid", 0)) == ui.cid:
			n += 1
	return n


## A plant of ours is set to this good. "k_" asks for any kit item.
func making(good: String) -> bool:
	for b: Dictionary in ui.state.get("builds", {}).values():
		var m := String(b.get("make", ""))
		if int(b.get("cid", 0)) == ui.cid and (m == good or good == "k_" and m.begins_with("k_")):
			return true
	return false


func shells() -> int:
	return int(ui.me().get("stock", {}).get("shell", 0)) + int(store().get("shell", 0))


func kits() -> int:
	var n := 0
	var stock: Dictionary = ui.me().get("stock", {})
	for g: String in stock:
		if g.begins_with("k_"):
			n += int(stock[g])
	for p: int in Sim.crew(ui.state, ui.cid):
		n += ui.state.get("players", {}).get(p, {}).get("kit", []).size()
	return n


## Where kit can be taken from where I stand: ["camp" | "hq" | "", the pile {good: n}]. The same test the rules make.
func kit_place() -> Array:
	var at := ui.facts.me_at()
	var reach := float(rule("KIT_REACH", 12.0))
	if ui.in_hospital():
		return ["", {}]
	var b := camp()
	if not b.is_empty() and Defs.BUILDS.has("camp") and at.distance_to(Sim.build_pos(b)) <= reach:
		return ["camp", store()]
	var home: Variant = ui.facts.office(ui.cid)
	if home is Vector2 and at.distance_to(home) <= reach:
		return ["hq", ui.me().get("stock", {})]
	return ["", {}]


## A recipe's ingredients and batch in words, "" when the rules don't have it yet: "1 steel and 1 fuel make 4"
static func recipe(good: String) -> String:
	if not Defs.RECIPES.has(good):
		return ""
	var parts: Array[String] = []
	for g: String in Defs.RECIPES[good]["in"]:
		parts.append("%d %s" % [int(Defs.RECIPES[good]["in"][g]), UiSkin.good(g).to_lower()])
	return "%s make %d" % [" and ".join(parts), int(Defs.RECIPES[good]["n"])]


func _done(id: String) -> bool:
	match id:
		"refinery": return have("refinery") > 0 or have("factory") > 0
		"factory": return have("factory") > 0
		"shells": return not Defs.RECIPES.has("shell") or making("shell") or shells() >= 4
		"kit": return making("k_") or kits() > 0
		"depot": return not Sim.Raid.needed(ui.state) or camp_id() != 0
		"camp": return not Defs.BUILDS.has("camp") or camp_id() != 0
		"mortar": return not Defs.BUILDS.has("mortar") or have("mortar") > 0
		"files": return not Sim.Files.locked(ui.state)
	return false


## The next sensible step for the hills: {"id","line": a few words,"more": a sentence or two,"nav","tab": the menu that does it}
func step() -> Dictionary:
	if held("hills") == "ours":
		return {"id": "won", "line": "The Iron Hills are yours", "more": "The Warden is gone and his nests with him. What is under the hills is yours to dig."}
	var wait := regroup()
	if wait > 0.0:
		return {"id": "regroup", "line": "Regroup: %s" % UiSkin.clock(wait), "more": "He took the camp and the ground around it. Set a new one and fill it while the clock runs." + (" He is %d%% weaker now." % roundi(weaker() * 100.0) if fails() > 0 else "")}
	if fighting():
		var w := warn()
		if not w.is_empty():
			return {"id": "fight", "line": "He's hardening against %s" % word(w["family"]), "more": instead(w["family"]) + "."}
		if not anchors().is_empty() and stage() >= 2:
			return {"id": "fight", "line": "Break the anchors: %d left" % anchors().size(), "more": "Split up: all three within %d seconds, or they come back." % int(SimSiege.ANCHOR_WITHIN) if ui.state.get("fighters", {}).size() >= SimSiege.BIG_TEAM else "He regrows while one stands. Mortars reach them too."}
		if hard() != "":
			return {"id": "fight", "line": "He shrugs off %s" % word(hard()), "more": instead(hard()) + "."}
		return {"id": "fight", "line": "The siege is on", "more": "He hardens against whatever hurts him most. Keep a second way to hurt him ready."}
	for id: String in steps():
		if not _done(id):
			return _todo(id)
	return _todo("start")


func _todo(id: String) -> Dictionary:
	var shell := recipe("shell")
	match id:
		"refinery": return {"id": id, "line": "Build a refinery", "more": "Shells and blades start as steel. Iron ore and coal go in.", "nav": "build", "tab": "make"}
		"factory":
			var gift := int(ui.me().get("free", {}).get("factory", 0)) > 0
			return {"id": id, "line": "Place your free factory" if gift else "Build a factory", "more": "It starts on shells for the mortar. Character, under Class, has it make your next class item.", "nav": "build", "tab": "make"}
		"shells": return {"id": id, "line": "Make shells", "more": "Set a factory to shells, in Company under Buildings, or on the map.%s" % (" %s." % shell.capitalize() if shell != "" else ""), "nav": "assets", "tab": "work"}
		"kit": return {"id": id, "line": "Make a kit", "more": "Character, under Class, has a factory make your next class item. Then take it there.", "nav": "gear", "tab": "kit"}
		"depot":
			var armed := have("mortar") > 0
			var begun: bool = float(depot().get("t0", 0.0)) > 0.0
			return {"id": id, "line": ("Ore depot: " + depot_line()) if begun else "Raid the ore depot", "more": ("Tap %s on its walls and the guns in its yard and the mortar fires at them. " % UiSkin.key("ping") if armed else "")
				+ "Hold %s on a target and the cannon at headquarters fires at it: %d shells a shot. " % [UiSkin.key("ping"), SimSiege.CANNON_SHELLS] + "Only shells break its front door. Inside, plaques tell you in which order to ring the bells, and that opens the ballroom. Beat the Foreman and break the core.", "nav": "build", "tab": "siege"}
		"camp":
			return {"id": id, "line": "Set a camp near the lair", "more": "Open ground in the hills, inside the ring round his lair. Trucks fill it with shells, rations and items.", "nav": "build", "tab": "siege"}
		"mortar": return {"id": id, "line": "Bring a mortar", "more": "Build it inside the ring round your camp. It lobs a shell every 4 s for as long as the camp has some.", "nav": "build", "tab": "siege"}
		"files":
			return {"id": id, "line": Sim.Files.count(ui.state), "more": "The lair is sealed, and %d of our files open it. They lie in the ore depot, in nests in the hills and with leaders of creatures. The marker shows the nearest." % Sim.Files.NEED}
	return {"id": "start", "line": "Start the siege", "more": "Walk to the lair. Within %d m, start it here, or just hit him. It costs nothing, and losing only pushes you back.%s" % [int(rule("START_REACH", 20.0)), " More company files make him weaker." if Sim.Files.on(ui.state) and Sim.Files.found(ui.state).size() < Sim.Files.MOST else ""]}


## Why the siege can't be started from here, "" when it can.
func start_why() -> String:
	var said: Variant = ui.facts.ask("siege", "can_start", [ui.state, ui.pid], null)
	if said is String and not (said as String).begins_with("Go to the lair"):
		return said
	if on():
		return "The siege is on" if fighting() else "Regroup first: %s" % UiSkin.clock(regroup())
	var at: Variant = lair()
	if at is Vector2 and ui.facts.me_at().distance_to(at) > float(rule("START_REACH", 20.0)):
		return "Get within %d m of the lair. You are %d m away" % [int(rule("START_REACH", 20.0)), roundi(ui.facts.me_at().distance_to(at))]
	return ""


## What each player did, builders first when shells landed: [{"pid","name","color","lines":[String],"builder":bool}]
func deeds(stats: Dictionary) -> Array:
	var out := []
	for k: Variant in stats:
		var s: Variant = stats[k]
		if not s is Dictionary:
			continue
		var p := int(k)
		var lines: Array[String] = []
		var name_ := UiSkin.pl_name(ui.state, p)
		var shells_ := int(s.get("shells", 0))
		if shells_ > 0:
			lines.append("%s shells landed %s" % [name_ + ("'" if name_.ends_with("s") else "'s"), "once" if shells_ == 1 else "%d times" % shells_])
		if int(s.get("hauled", 0)) > 0:
			lines.append("Kept the road open for %d goods" % int(s["hauled"]))
		if int(s.get("built", 0)) > 0:
			lines.append("Built %d thing%s for the siege" % [int(s["built"]), "" if int(s["built"]) == 1 else "s"])
		if float(s.get("dmg", 0.0)) >= 1.0:
			lines.append("Dealt %s damage by hand" % Defs.fmt(float(s["dmg"])).trim_prefix("$"))
		if int(s.get("parries", 0)) > 0:
			lines.append("Parried %s" % ("once" if int(s["parries"]) == 1 else "%d times" % int(s["parries"])))
		if int(s.get("revives", 0)) > 0:
			lines.append("Got a team mate up %s" % ("once" if int(s["revives"]) == 1 else "%d times" % int(s["revives"])))
		if lines.is_empty():
			lines.append("Was there")
		out.append({"pid": p, "name": name_, "color": UiSkin.pl_color(ui.state, p), "lines": lines, "builder": shells_ > 0, "shells": shells_})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["shells"]) > int(b["shells"]) or int(a["shells"]) == int(b["shells"]) and int(a["pid"]) < int(b["pid"]))
	return out
