class_name UiFacts
extends RefCounted
## What the menus know about chapters, the Rift, items, mail, rivals and trucks. Every field is read with a default,
## so an old save, a guest's half-filled copy or a renamed number never breaks a menu.

const TIERS := ["Common", "Fine", "Rare", "Legendary"]
const TIER_COL: Array[Color] = [Color("d9c0a0"), Color("e3cba6"), Color("bd86ff"), Color("ffb938")]
## Used only while the rules have no chapters of their own.
const STORY := [
	{"title": "Startup", "text": "Get something growing, something digging, and something to hit people with.", "goals": [], "boss": "repo", "unlock": ["Farms, drills, plants and towers", "The Rift, down to depth 3"]},
	{"title": "Expansion", "text": "Small companies ask. Yours is no longer small.", "goals": [], "boss": "warden", "unlock": ["The Rift below depth 3", "The armory", "Truck upgrades"]},
	{"title": "Monopoly", "text": "Competition is a choice. Choose against it.", "goals": [], "boss": "foreman", "unlock": ["The shield dome", "The crystal reactor"]},
	{"title": "Takeover", "text": "One company. One chair. Somebody is sitting in it.", "goals": [], "boss": "board", "unlock": ["The trading tower", "The Chairman"]}]
const LOCKS := {"armory": 2, "shield": 3, "reactor": 3, "exchange": 4}
const BOSSES := {
	"repo": {"title": "The Repo Man", "short": "Slow, with a shield.\nStart with this one.", "about": "A debt collector with a chain and a riot shield. The easiest of the four, and the one to learn parries on."},
	"warden": {"title": "The Warden", "short": "Stone and roots.\nSlow, heavy blows.", "about": "Stone and roots. Slow, heavy blows that break a tired guard."},
	"foreman": {"title": "The Foreman", "short": "Fast, with a saw.\nKeep moving.", "about": "Faster than the Warden, and it brought a saw."},
	"board": {"title": "The Chairman", "short": "Three phases.\nKnows all their tricks.", "about": "Runs the board. Three phases, each borrowed from somebody you already beat."}}
const BEATEN := "user://beaten.cfg"

var ui: UiRoot
var _defs: Dictionary = load("res://data/defs.gd").get_script_constant_map()
var _gear: Dictionary = load("res://data/gear.gd").get_script_constant_map()
var _scripts := {}


func _init(ui_: UiRoot) -> void:
	ui = ui_


## Calls a rule by file and name when the rules have it, otherwise gives back "other".
func ask(file: String, name_: String, args: Array, other: Variant) -> Variant:
	var key := file + "." + name_
	if not _scripts.has(key):
		_scripts[key] = null
		var path := "res://%s.gd" % (file if file.contains("/") else "sim/" + file)
		if ResourceLoader.exists(path):
			var s: GDScript = load(path)
			for m: Dictionary in s.get_script_method_list():
				if m["name"] == name_ and m["args"].size() == args.size():
					_scripts[key] = s
	return other if _scripts[key] == null else _scripts[key].callv(name_, args)


static func num(file: String, name_: String, other: Variant) -> Variant:
	var path := "res://sim/%s.gd" % file
	return load(path).get_script_constant_map().get(name_, other) if ResourceLoader.exists(path) else other


# ---- chapters ----

func chapters() -> Array:
	return _defs.get("CHAPTERS", STORY)


func chapter() -> int:
	return clampi(int(ui.me().get("chapter", 1)), 1, chapters().size())


func story(n: int) -> Dictionary:
	return chapters()[clampi(n - 1, 0, chapters().size() - 1)]


## [{"id","text","have","need","done"}]
func progress() -> Array:
	return ask("story", "progress", [ui.state, ui.cid], ui.state.get("test_goals", []))


func goals_left() -> int:
	return progress().filter(func(g: Dictionary) -> bool: return not g.get("done", false)).size()


## The boss that ends this chapter.
func boss() -> String:
	return String(story(chapter()).get("boss", "warden"))


static func boss_title(id: String) -> String:
	return BOSSES[id]["title"] if BOSSES.has(id) else id.capitalize()


## Bosses this company may already have behind it: every chapter before this one had one.
func beaten(id: String) -> bool:
	if ui.me().get("beaten", []).has(id):
		return true
	for i in chapter() - 1:
		if story(i + 1).get("boss", "") == id:
			return true
	return false


func beaten_n() -> int:
	return maxi(ui.me().get("beaten", []).size(), int(ui.me().get("bosses", 0)))


## The chapter that opens a building, or 0 when it is open now.
func locked(kind: String) -> int:
	if ui.together():
		return 0                          # no chapters together: everything the rules allow is open
	var at := int(_defs.get("BUILD_CHAPTER", LOCKS).get(kind, 1))
	return at if at > int(ui.me().get("chapter", 99)) else 0      # no chapter at all: an older game, nothing is locked


func lock_text(kind: String) -> String:
	var n := locked(kind)
	return "" if n == 0 else "Opens in chapter %d. Beat %s to get there" % [n, boss_title(String(story(n - 1).get("boss", "warden"))).replace("The ", "the ")] if n == chapter() + 1 else "Opens in chapter %d, %s" % [n, story(n)["title"]]


## Have and need in words: money as money, everything else as a plain number.
static func amount(g: Dictionary) -> String:
	var have := float(g.get("have", 0))
	var need := float(g.get("need", 1))
	if need >= 1000.0:
		return "%s of %s" % [UiSkin.money(minf(have, need)), UiSkin.money(need)]
	return "%d of %d" % [int(minf(have, need)), int(need)]


# ---- is this a good moment ----

func me_at() -> Vector2:
	return Vector2(float(ui.net.get("x", -999.0)), float(ui.net.get("y", -999.0)))


## True when nothing hostile is near and nothing is about to happen, so a card may come up.
func calm() -> bool:
	if ui.on_stage() or ui.in_hospital() or ui.rules.boss_awake() or String(rift().get("phase", "")) in ["fight", "boss"] and inside() or not raid_on_me().is_empty():
		return false
	var w := ui.rules.wave()
	if not w.is_empty() and w["mine"] and float(w["left"]) < 12.0:
		return false
	return not foes_near(22.0)


func foes_near(r: float) -> bool:
	var at := me_at()
	for f: Dictionary in ui.state.get("foes", {}).values():
		if int(f.get("cid", 0)) == 0 or f.has("from") and int(f["cid"]) == ui.cid:
			if f.get("act", "") != "dead" and Vector2(f["x"], f["y"]).distance_to(at) < r:
				return true
	return false


# ---- the portal and the Rift ----

static func portal() -> Vector2:
	return (Vector2(Defs.PORTAL_CLAIM) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL + Vector2(0, -13)


func at_portal() -> bool:
	return not ui.practice and not inside() and not ui.in_hospital() and me_at().distance_to(portal()) < 9.0


func rift() -> Dictionary:
	return ui.state.get("rift", {})


func inside() -> bool:
	return rift().get("party", []).has(ui.pid)


## I am in the town behind the portal. inside() is the Rift alone.
func in_town() -> bool:
	return World.in_town(me_at())


## Who I can talk to where I stand: a row of Town.PEOPLE, "gate" or ""
func folk() -> String:
	return SimTown.near(ui.state, ui.pid) if in_town() and not ui.in_hospital() else ""


## Why I can't go to the town now, or ""
func town_why() -> String:
	return SimTown.can_enter(ui.state, ui.pid) if at_portal() else "Walk to the portal in the middle of the Lowlands first"


## My quests: [{"id", "title", "line", "ready", "to": who gets it}]
func quests() -> Array:
	var out := []
	var on: Dictionary = SimTown.book(ui.my()).on
	for id: String in on:
		if Town.QUESTS.has(id):
			var ok := Town.ready(id, int(on[id]), ui.me().get("stock", {}))
			var to := String(Town.PEOPLE[Town.QUESTS[id].to].title)
			out.append({"id": id, "title": Town.QUESTS[id].title, "line": "Take it to %s" % to if ok else Town.progress(id, int(on[id]), ui.me().get("stock", {})), "ready": ok, "to": Town.QUESTS[id].to})
	return out


func depth() -> int:
	return int(rift().get("depth", 1))


func bag(c := -1) -> Dictionary:
	return rift().get("bag", {}).get(ui.pid if c < 0 else c, {})


func bag_items() -> Array:
	return rift().get("items", {}).get(ui.pid, [])


func rift_cost() -> int:
	return int(ask("rift", "fee", [ui.state, ui.cid], 0 if int(ui.me().get("rift_trips", 0)) == 0 else 250 * chapter()))


func best_depth() -> int:
	return int(ui.me().get("depth", 0))


## Why this company can't go in right now, or "".
func rift_why() -> String:
	if not at_portal():
		return "Walk to the portal in the middle of the Lowlands first"
	var s := String(ask("rift", "can_enter", [ui.state, ui.cid], "?"))
	if s != "?":
		return s
	if ui.rules.boss_awake():
		return "%s is awake. Deal with that first" % UiRules.foe(ui.state.get("boss_kind", "warden"))
	return ""


## The depth a new trip begins at.
func start_depth() -> int:
	return int(ask("rift", "start_depth", [ui.state, ui.cid], 1))


## The chest that opens when you walk up to it, or null.
func chest() -> Variant:
	for k: Dictionary in rift().get("chests", []):
		if not k.get("open", false):
			return Vector2(float(k["x"]), float(k["y"]))
	return null


## Why this company can't go one deeper, or "".
func deeper_why() -> String:
	return "Beat the Repo Man to go below depth 3. That starts chapter 2" if chapter() < 2 and depth() >= int(num("rift", "DEEP_FREE", 3)) and not Sim.together(ui.state) else ""


# ---- the big map ----

## [{"id","title","rect": in plots,"open","about"}]. Without any the whole land is one open place.
func regions() -> Array:
	return _defs.get("REGIONS", [])


func region_at(at: Vector2) -> Dictionary:
	var c := Vector2i((at / Defs.CELL / Defs.CLAIM).floor())
	for r: Dictionary in regions():
		if (r["rect"] as Rect2i).has_point(c):
			return r
	return {}


func region(id: String) -> Dictionary:
	for r: Dictionary in regions():
		if r["id"] == id:
			return r
	return {}


## One byte a plot, 1 = seen. Empty when these rules keep no fog: everything is known then.
func seen_plots() -> PackedByteArray:
	var s: Variant = ui.state.get("seen", {}).get(ui.cid)
	return s if s is PackedByteArray and s.size() == Defs.CLAIMS.x * Defs.CLAIMS.y else PackedByteArray()


func seen(at: Vector2) -> bool:
	var s := seen_plots()
	var c := Vector2i((at / Defs.CELL / Defs.CLAIM).floor())
	return s.is_empty() or c.x >= 0 and c.y >= 0 and c.x < Defs.CLAIMS.x and c.y < Defs.CLAIMS.y and s[c.y * Defs.CLAIMS.x + c.x] != 0


## How long a run of so many metres takes, in words.
static func walk(far: float) -> String:
	var s := far / (Fighter.SPEED * Fighter.RUN)
	return "%d s" % maxi(1, roundi(s)) if s < 90.0 else "%d min" % roundi(s / 60.0)


## Nests that stand and that you know of.
func nests() -> Array:
	return ui.state.get("nests", {}).values().filter(func(n: Dictionary) -> bool: return float(n.get("hp", 1.0)) > 0.0 and seen(spot(n)))


static func spot(d: Dictionary) -> Vector2:
	return Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))


## The middle of a company's headquarters in metres, or null.
func office(c: int) -> Variant:
	for b: Dictionary in ui.state.get("builds", {}).values():
		if b["kind"] == "hq" and int(b["cid"]) == c:
			return (Vector2(b["x"], b["y"]) + Vector2(1.5, 1.5)) * Defs.CELL
	return null


## Everyone else who plays, wherever they are on the land: [{"pid","cid","name","color","at","dir","down"}]
func friends() -> Array:
	var out := []
	var all: Dictionary = ui.state.get("fighters", {})
	for c: int in all:
		var f: Dictionary = all[c]
		if c != ui.pid and f.has("x") and Sim.firm(ui.state, c) != 0 and not World.in_rift(spot(f)):
			out.append({"pid": c, "cid": Sim.firm(ui.state, c), "name": UiSkin.pl_name(ui.state, c), "color": UiSkin.pl_color(ui.state, c),
				"at": spot(f), "dir": float(f.get("dir", 0.0)), "down": bool(f.get("down", false))})
	return out


## Everybody at the table of my company, me first: [{"pid","name","color","me","hp" 0..1 or -1 while unseen,"down","klass"}]
func team() -> Array:
	var out := []
	for p: int in Sim.crew(ui.state, ui.cid):
		var f: Dictionary = ui.net if p == ui.pid else ui.state.get("fighters", {}).get(p, {})
		var row := {"pid": p, "name": UiSkin.pl_name(ui.state, p), "color": UiSkin.pl_color(ui.state, p), "me": p == ui.pid,
			"hp": clampf(float(f.get("hp", 0.0)) / maxf(1.0, float(f.get("max", 1.0))), 0.0, 1.0) if f.has("hp") else -1.0,
			"down": bool(f.get("down", false)), "klass": String(Gear.standing(ui.state.get("players", {}).get(p, {})).title)}      # 5.7: the class the rules stored
		if p == ui.pid:
			out.push_front(row)
		else:
			out.append(row)
	return out


# ---- items ----

func traits() -> Dictionary:
	return _gear.get("TRAITS", {})


func items_most() -> int:
	return int(_defs.get("ITEMS_MOST", 24))


## An item's full name, such as "Litigious Steel Sabre of Compound Interest".
func title(i: Dictionary) -> String:
	return String(ask("data/gear", "item_title", [i], base_title(String(i.get("base", "")))))


func trait_of(id: String) -> Dictionary:
	return traits().get(id, {"title": id.capitalize(), "about": ""})


## The weapon or gun in your hands, item or plain.
func held(gun: bool) -> String:
	var i := item(int(ui.my().get("gun_item" if gun else "item", 0)))
	return String(i.get("base", "")) if not i.is_empty() else String(ui.my().get("gun" if gun else "weapon", ""))


## What another go at one trait takes from your storage.
func reroll_cost(i: Dictionary) -> Dictionary:
	return ask("items", "reroll_cost", [ui.state, ui.cid, i], {"essence": 6 + 4 * tier(i), "voidglass": 1 + tier(i)})


func scrap_gives(i: Dictionary) -> int:
	return int(num("items", "ESSENCE", [3, 6, 12, 24])[tier(i)])


static func base_title(id: String) -> String:
	return String(Gear.WEAPONS.get(id, Gear.GUNS.get(id, {"title": id.capitalize()}))["title"])


func items() -> Array:
	return ui.me().get("items", [])


func item(id: int) -> Dictionary:
	for i: Dictionary in items():
		if int(i["id"]) == id:
			return i
	return {}


static func is_gun(i: Dictionary) -> bool:
	return Gear.GUNS.has(String(i.get("base", "")))


func in_hand(i: Dictionary) -> bool:
	return int(ui.my().get("gun_item" if is_gun(i) else "item", 0)) == int(i.get("id", -1))


## The team mate who has it in hand, "" when nobody else does.
func held_by(i: Dictionary) -> String:
	var has := SimItems.holder(ui.state, ui.cid, int(i.get("id", 0)))
	return UiSkin.pl_name(ui.state, has) if has != 0 and has != ui.pid else ""


static func tier(i: Dictionary) -> int:
	return clampi(int(i.get("tier", 0)), 0, 3)


# ---- rivals ----

func grudge(c: int) -> float:
	return clampf(float(ui.state.get("companies", {}).get(c, {}).get("grudge", {}).get(ui.cid, 0.0)), 0.0, 100.0)


## Seconds of feud left with this company, 0 = none.
func feud(c: int) -> float:
	var t := float(ui.state.get("t", 0.0))
	return maxf(0.0, maxf(float(ui.me().get("feud", {}).get(c, 0.0)), float(ui.state.get("companies", {}).get(c, {}).get("feud", {}).get(ui.cid, 0.0))) - t)


## [word, colour]
func mood(c: int) -> Array:
	if feud(c) > 0.0:
		return ["At war with you", UiSkin.RED]
	var g := grudge(c)
	if g >= 70.0:
		return ["Furious with you", UiSkin.RED]
	if g >= 40.0:
		return ["Angry with you", UiSkin.AMBER]
	return ["Annoyed", UiSkin.AMBER] if g >= 20.0 else ["No quarrel", UiSkin.DIM]


## Why no squad can go there now, or "".
func raid_why(c: int, squad: int) -> String:
	return String(ask("feud", "can_raid", [ui.state, ui.cid, c, squad], ""))


## How many people a squad of this size is.
func gang(squad: int) -> int:
	return count(num("feud", "GANGS", [{"thug": 2}, {"thug": 4}, {"thug": 6}])[squad - 1])


func raid_cost(c: int, squad: int) -> int:
	return int(ask("feud", "raid_cost", [ui.state, ui.cid, c, squad], _defs.get("RAID_COST", [1500, 3500, 7000])[squad - 1]))


## The raid coming at you, or {}: {"from","on","at": Vector2,"bid","left": seconds until they come,"here": they have come}
func raid_on_me() -> Dictionary:
	for r: Dictionary in ui.state.get("raids", []):
		if int(r.get("on", 0)) == ui.cid:
			var left := float(r.get("at_t", 0.0)) - float(ui.state["t"])
			var out := {"from": int(r.get("from", 0)), "on": ui.cid, "bid": int(r.get("bid", 0)), "left": left, "here": left <= 0.0, "at": ui.raid.get("at")}
			if r.has("x"):
				out["at"] = Vector2(float(r["x"]), float(r["y"]))
			elif r.get("at") is Vector2:
				out["at"] = r["at"]
			return out
	if not ui.raid.is_empty() and int(ui.raid.get("on", 0)) == ui.cid:
		var left := float(ui.raid["until"]) - float(ui.state["t"])
		if left > -90.0:
			return {"from": int(ui.raid.get("from", 0)), "on": ui.cid, "bid": int(ui.raid.get("bid", 0)), "left": left, "here": left <= 0.0, "at": ui.raid.get("at")}
	return {}


func truce_cost(_c: int) -> int:
	return int(ask("feud", "truce_cost", [ui.state, ui.cid], 1500))


# ---- mail ----

func mails() -> Array:
	return ui.me().get("mail", [])


func unread() -> int:
	return mails().filter(func(m: Dictionary) -> bool: return not m.get("read", false)).size()


## Mail that waits for an answer.
static func open_choice(m: Dictionary) -> bool:
	return not m.get("choices", []).is_empty() and String(m.get("chosen", "")) == ""


## [name, picture]
func sender(from: String) -> Array:
	if from.begins_with("rival:"):
		var c := int(from.trim_prefix("rival:"))
		return [UiSkin.co_name(ui.state, c), "face_rival_%d" % (absi(c) % 4)]
	return {"board": ["The board", "face_board"], "assistant": ["Pam", "face_assistant"], "bank": ["The bank", "face_bank"], "land": ["The land", "face_land"]}.get(from, [from.capitalize(), "face_board"])


static func ago(sec: float) -> String:
	return "just now" if sec < 60.0 else ("%d min ago" % int(sec / 60.0) if sec < 3600.0 else "%d h ago" % int(sec / 3600.0))


# ---- trucks ----

func trucks() -> Array:
	return ui.state.get("trucks", {}).values().filter(func(t: Dictionary) -> bool: return int(t.get("cid", 0)) == ui.cid)


## {bid: how many units wait there}
func waiting() -> Dictionary:
	var out := {}
	for bid: int in ui.state.get("builds", {}):
		var b: Dictionary = ui.state["builds"][bid]
		if int(b["cid"]) == ui.cid:
			var n := count(b.get("load", {}))
			if n > 0:
				out[bid] = n
	return out


static func count(goods: Dictionary) -> int:
	var n := 0
	for g: String in goods:
		n += int(goods[g])
	return n


## A truck of yours that is on its way to this building.
func truck_to(bid: int) -> bool:
	return trucks().any(func(t: Dictionary) -> bool: return int(t.get("to", 0)) == bid and t.get("state", "") == "go")


func truck_why() -> String:
	var most := int(num("trucks", "MOST", 8))
	return "%d trucks is all the road can take" % most if truck_count() >= most else ""


## Yours in all, with the ones still being replaced.
func truck_count() -> int:
	return maxi(int(ui.me().get("trucks", 0)), trucks().size())


## The next step for all your trucks: {"cost","why","text"}, or {} when there is none left.
func truck_upgrade() -> Dictionary:
	var lv := int(ui.me().get("truck_level", 0))
	var costs: Array = num("trucks", "UPGRADE", [2500, 6000])
	if lv >= costs.size():
		return {}
	var holds: Array = num("trucks", "HOLDS", [30, 45, 60])
	return {"cost": int(costs[lv]), "why": "Better trucks come with chapter 2" if chapter() < 2 and not Sim.together(ui.state) else "", "text": "Better trucks carry %d instead of %d, and drive faster" % [holds[lv + 1], holds[lv]]}


func truck_cost() -> int:
	return int(ask("trucks", "price", [ui.me()], 600 + 400 * maxi(0, truck_count() - 2)))


# ---- bosses beaten on this computer, for the title screen ----

static func beaten_here() -> Array:
	var f := ConfigFile.new()
	return f.get_value("beaten", "list", []) if f.load(BEATEN) == OK else []


static func remember(id: String) -> void:
	var l := beaten_here()
	if id not in l:
		l.append(id)
		var f := ConfigFile.new()
		f.set_value("beaten", "list", l)
		f.save(BEATEN)
