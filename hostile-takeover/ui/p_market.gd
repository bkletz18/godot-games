class_name UiMarket
extends UiPanel
## Market: pick a good, then sell it, buy it, or say how many to keep. Contracts and news have their own tabs.

var good := "wheat"
var amount := 10          # 0 = all of it
var _seen := false


func opened() -> void:
	if not _seen:
		_seen = true
		var best := 0.0
		for g: String in ui.me()["stock"]:
			var v := float(ui.me()["stock"][g]) * _price(g)
			if v > best:
				best = v
				good = g


func _order() -> Array:
	var mine: Array = []
	var rest: Array = []
	for g: String in Defs.GOODS:
		if ui.state["market"].has(g) and Defs.trades(g):
			(mine if _have(g) > 0 else rest).append(g)
	mine.sort_custom(func(a: String, b: String) -> bool: return _have(a) * SimMarket.base(a) > _have(b) * SimMarket.base(b))
	return [mine, rest]


func sig() -> String:
	var ids := ""
	if tab == "contracts":
		for c: Dictionary in ui.state["contracts"]:
			ids += "%d," % c["id"]
	elif tab == "trucks":
		ids = "%d %d %s" % [int(ui.me().get("truck_level", 0)), ui.facts.chapter(), ui.facts.waiting().keys()]
	elif tab == "news":
		ids = "%d %s" % [ui.state["news"].size(), ui.state["news"][-1]["t"] if not ui.state["news"].is_empty() else 0]
	else:
		var held: Array = Defs.GOODS.keys().filter(func(g: String) -> bool: return _have(g) > 0)
		ids = str(held)          # sorted again only when something runs out or turns up, so rows stay under the mouse
	return "%s|%s|%d|%s|%s|%s" % [tab, good, amount, ids, ui.me()["auto"].get(good, 0), ui.me()["keep"].get(good, 0)]


func build() -> void:
	head("market", "Market")
	var n: int = ui.state["contracts"].size()
	tabs([["goods", "Goods"], ["contracts", "Contracts" + (" (%d)" % n if n > 0 else "")], ["trucks", "Trucks"], ["news", "News"]])
	match tab:
		"trucks": _trucks()
		"contracts": _contracts()
		"news": _news()
		_: _goods()


func _price(g: String) -> float:
	return float(ui.state["market"].get(g, {}).get("price", 0.0))


func _have(g: String) -> int:
	return int(ui.me()["stock"].get(g, 0))


func _goods() -> void:
	var o := _order()
	if not o[0].is_empty():
		body.add_child(UiSkin.head("In your storage"))
		for g: String in o[0]:
			_line(g)
	body.add_child(UiSkin.head("Everything else" if not o[0].is_empty() else "All goods"))
	for g: String in o[1]:
		_line(g)
	_kept()
	_detail()


## What you carried out of the Rift. Nobody trades it, so there is nothing to press here, only what it is for.
func _kept() -> void:
	var first_ := true
	for g: String in {"essence": 1, "voidglass": 1, "heartstone": 1}:
		if _have(g) == 0:
			continue
		if first_:
			body.add_child(UiSkin.head("From the Rift. Not for sale"))
			first_ = false
		var use: String = {"essence": "Tonics, and forging found weapons", "voidglass": "Relicware, and forging rare weapons", "heartstone": "Rare. Keep them"}[g]
		body.add_child(UiW.Line.new([UiSkin.icon("icon_" + g, 24), UiSkin.lab(UiSkin.good(g), UiSkin.TEXT, 14, true), UiSkin.grow(use, UiSkin.DIM), UiSkin.lab(str(_have(g)), UiSkin.TEXT, 15, true)], Callable(), 8, 1))


## Is today a good day to sell? In a word, with an arrow.
static func mood(p: float, base: float) -> Array:
	var d := p / maxf(base, 0.01) - 1.0
	if d > 0.1:
		return ["up", "High", UiSkin.BONE]
	return ["down", "Low", UiSkin.RED] if d < -0.1 else ["same", "Normal", UiSkin.DIM]


func _line(g: String) -> void:
	var st := UiSkin.num("", 100, UiSkin.TEXT, false)
	var pr := UiSkin.num("", 66, UiSkin.TEXT, true)
	var gl := UiW.Glyph.new("same", 11)
	var up := UiSkin.lab("")
	up.custom_minimum_size.x = 50
	live(func() -> void:
		var n := _have(g)
		var full := n >= int(ui.me()["cap"])
		st.text = "" if n == 0 else ("%d, full!" % n if full else str(n))
		st.add_theme_color_override("font_color", UiSkin.AMBER if full else UiSkin.TEXT)
		pr.text = UiSkin.price(_price(g))
		var m := mood(_price(g), SimMarket.base(g))
		gl.id = m[0]
		gl.col = m[2]
		up.text = m[1]
		up.add_theme_color_override("font_color", m[2]))
	var l := UiW.Line.new([UiSkin.icon("icon_" + g, 24), UiSkin.grow(UiSkin.good(g), UiSkin.TEXT, 14, true), st, pr, UiSkin.row([gl, up], 5)], func() -> void:
		good = g
		_redo_soon(), 8, 2)
	l.custom_minimum_size.y = 34
	l.on = g == good
	body.add_child(l)


func _sell_n() -> int:
	return _have(good) if amount == 0 else amount


func _buy_n() -> int:
	return ui.rules.most_buy(good) if amount == 0 else amount


func _detail() -> void:
	var g := good
	var info := UiSkin.lab("", UiSkin.DIM)
	var pr := UiSkin.lab("", UiSkin.TEXT, 20, true)
	var ch := UiW.Chart.new(170, 44)
	live(func() -> void:
		pr.text = UiSkin.price(_price(g))
		info.text = "You have %d. Room for %d" % [_have(g), ui.me()["cap"]]
		ch.put(ui.state["market"][g]["hist"]))
	var name_ := UiSkin.col([UiSkin.row([UiSkin.lab(UiSkin.good(g), UiSkin.TEXT, 17, true), pr], 12), info], 0)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sell := UiW.Btn.new("", func() -> void: ui.cmd("sell", {"good": g, "n": mini(_sell_n(), _have(g))}), "go").big(0, 46).wide()
	var buy := UiW.Btn.new("", func() -> void: ui.cmd("buy", {"good": g, "n": _buy_n()}), "warn").big(0, 46).wide()
	sell.tooltip_text = "Every sale pushes the price down a little"
	live(func() -> void:
		var n := _sell_n()
		var shut := "Closed for the market holiday" if ui.rules.market_shut() else ""
		sell.put("Sell %s" % ("all" if amount == 0 else str(n)) + ("   +%s" % UiSkin.money(ui.rules.sell_total(g, mini(n, _have(g)))) if _have(g) > 0 else ""),
			first([shut, "You have no %s" % UiSkin.good(g).to_lower() if _have(g) == 0 else "", "You only have %d" % _have(g) if n > _have(g) else ""]))
		var k := _buy_n()
		var cost := ui.rules.buy_total(g, k)
		buy.put("Buy %d   -%s" % [k, UiSkin.money(cost)], first([shut, "No room left. Build a warehouse" if _have(g) + maxi(k, 1) > int(ui.me()["cap"]) else "", "You can't afford any" if k == 0 else short_of(cost)])))
	var c := chips([1, 10, 50, 0], amount, func(v: int) -> void: amount = v, func(v: int) -> String: return "All" if v == 0 else str(v))
	foot.add_child(UiSkin.card([UiSkin.row([UiSkin.icon("icon_" + g, 40), name_, ch], 10), c, UiSkin.row([sell, buy], 8)], 8))
	_auto(g)


## Selling by itself, as one sentence you can change.
func _auto(g: String) -> void:
	var at := roundi(float(ui.me()["auto"].get(g, 0)))
	var kept := int(ui.me()["keep"].get(g, 0))
	var base := float(SimMarket.base(g))
	var on := at > 0 and kept < 99999
	var sw := UiW.Switch.new(on, func(yes: bool) -> void:
		if yes and kept >= 99999:
			ui.cmd("keep", {"good": g, "n": int(Defs.KEEP.get(g, 0))})
		ui.cmd("auto", {"good": g, "floor": maxi(1, floori(base * 0.5)) if yes else 0}))
	var kids: Array = [UiSkin.row([words("Sell by itself", "Sells what you don't keep" if on else "Off. It piles up until you sell it"), sw])]
	if on:
		if not bool(ui.me()["orders"].get("sell", true)):
			kids.append(UiSkin.row([UiSkin.grow("Selling by itself is off for the company", UiSkin.AMBER), UiW.Btn.new("Turn it on", func() -> void: ui.cmd("orders", {"key": "sell", "on": true}), "warn")]))
		kids.append(UiSkin.row([UiSkin.lab("Keep", UiSkin.DIM), _step("-", "keep", g, kept, -1, 10.0), _figure(str(kept)), _step("+", "keep", g, kept, 1, 10.0), UiSkin.grow(""),
			UiSkin.lab("Lowest price", UiSkin.DIM), _step("-", "auto", g, at, -1, base * 0.1), _figure("$%d" % at), _step("+", "auto", g, at, 1, base * 0.1)], 5))
	foot.add_child(UiSkin.card(kids, 6))


func _figure(s: String) -> Label:
	var l := UiSkin.lab(s, UiSkin.TEXT, 15, true)
	l.custom_minimum_size.x = 38
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _step(sign_: String, what: String, g: String, now: int, dir: int, size_: float) -> UiW.Btn:
	var by := maxi(1, roundi(size_))
	if what == "keep" and (now >= 100 and dir > 0 or now > 100):
		by = 50
	var next := maxi(0 if what == "keep" else 1, (floori(float(now) / by) + 1) * by if dir > 0 else (ceili(float(now) / by) - 1) * by)
	if what == "keep":
		next = mini(next, maxi(int(ui.me()["cap"]), now))
	return UiW.Btn.new(sign_, func() -> void: ui.cmd(what, {"good": g, "floor" if what == "auto" else "n": next}))


func _contracts() -> void:
	body.add_child(UiSkin.para("Deliver it all before the time runs out and you get paid." if ui.together() else "The first company to deliver it all gets paid."))
	if ui.state["contracts"].is_empty():
		empty("time", "No contracts right now.\nA new one turns up every minute or two.")
	for c: Dictionary in ui.state["contracts"]:
		var id: int = c["id"]
		var g: String = c["good"]
		var find := func() -> Dictionary:
			for k: Dictionary in ui.state["contracts"]:
				if k["id"] == id:
					return k
			return c
		var left := UiSkin.lab("", UiSkin.AMBER, 16, true)
		var bar := UiW.Meter.new(8)
		var info := UiSkin.para("")
		var give := func() -> int:
			var k: Dictionary = find.call()
			return clampi(int(k["n"]) - int(k["done"].get(ui.cid, 0)), 0, _have(g))
		var b := UiW.Btn.new("", func() -> void: ui.cmd("deliver", {"id": id, "n": give.call()}), "go").big(150, 42)
		live(func() -> void:
			var k: Dictionary = find.call()
			var mine := int(k["done"].get(ui.cid, 0))
			var lead := 0
			var who := 0
			for o: int in k["done"]:
				if o != ui.cid and int(k["done"][o]) > lead:
					lead = k["done"][o]
					who = o
			left.text = UiSkin.clock(float(k["ends"]) - float(ui.state["t"]))
			bar.put(float(mine) / float(k["n"]))
			info.text = "You delivered %d of %d" % [mine, k["n"]] + (". %s has %d" % [UiSkin.co_name(ui.state, who), lead] if who != 0 else "")
			b.put("Deliver %d" % give.call(), "You have no %s to deliver" % UiSkin.good(g).to_lower() if _have(g) == 0 else ""))
		var worth := float(c["pay"]) / maxf(_price(g) * float(c["n"]), 1.0)
		body.add_child(UiSkin.card([
			UiSkin.row([UiSkin.icon("icon_" + g, 34), words("%d %s" % [c["n"], UiSkin.good(g).to_lower()], "%.1f times the market price" % worth, UiSkin.TEXT), UiW.Glyph.new("time", 16, UiSkin.AMBER), left], 8),
			bar, info, UiSkin.row([UiSkin.grow(Defs.fmt(c["pay"]), UiSkin.BONE, 20, true), b])], 8))


func _news() -> void:
	var list: Array = ui.state["news"]
	if list.is_empty():
		empty("info", "Nothing has happened yet.")
	for i in range(list.size() - 1, -1, -1):
		var when := UiSkin.lab("", UiSkin.DIM)
		when.custom_minimum_size.x = 70
		when.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		var t := float(list[i]["t"])
		live(func() -> void:
			var ago := maxf(0.0, float(ui.state["t"]) - t)
			when.text = "now" if ago < 10.0 else ("%d s ago" % int(ago) if ago < 60.0 else "%d min ago" % int(ago / 60.0)))
		var r := UiSkin.row([when, UiSkin.para(list[i]["text"], UiSkin.TEXT if i > list.size() - 4 else UiSkin.DIM, 15)], 10)
		when.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		body.add_child(r)
		body.add_child(UiSkin.rule())


# ---- trucks ----

func _trucks() -> void:
	body.add_child(UiSkin.para("Buildings close to your headquarters or a warehouse hand over their goods by themselves. Trucks fetch the rest by themselves. A warehouse next to far-off buildings saves the trip."))
	var wait := ui.facts.waiting()
	body.add_child(UiSkin.head("Waiting for a truck"))
	if wait.is_empty():
		body.add_child(note("ok", "Nothing is waiting", UiSkin.BONE))
	var ids: Array = wait.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return wait[a] > wait[b])
	for bid: int in ids:
		var b: Dictionary = ui.state["builds"][bid]
		var goods := UiSkin.row([], 10)
		live(func() -> void: _fill_load(goods, ui.state["builds"].get(bid, {}).get("load", {})))
		var on := UiSkin.lab("", UiSkin.BONE)
		live(func() -> void:
			var yes := ui.facts.truck_to(bid)
			on.text = "Truck coming" if yes else "Waiting"
			on.add_theme_color_override("font_color", UiSkin.BONE if yes else UiSkin.DIM))
		body.add_child(UiW.Line.new([UiSkin.icon(UiBuild.pic(b["kind"]), 38), UiSkin.lab(Defs.BUILDS[b["kind"]]["title"], UiSkin.TEXT, 15, true), goods, UiSkin.grow(""), on], func() -> void: ui.set_target(bid), 10, 3))
	var n := UiSkin.lab("", UiSkin.TEXT, 17, true)
	var road := UiSkin.lab("", UiSkin.DIM)
	live(func() -> void:
		var t := ui.facts.trucks()
		var out := t.filter(func(k: Dictionary) -> bool: return k.get("state", "idle") != "idle").size()
		var all := ui.facts.truck_count()
		n.text = "%d truck%s" % [all, "" if all == 1 else "s"]
		road.text = "%d on the road" % out if out > 0 else "All parked")
	foot.add_child(UiSkin.card([UiSkin.row([UiSkin.icon("truck_side", 56), UiSkin.col([n, road], 0), UiSkin.grow("")], 12),
		act("Buy a truck", func() -> void: ui.cmd("trucks", {"buy": true}), func() -> float: return float(ui.facts.truck_cost()), func() -> String: return first([ui.facts.truck_why(), short_of(ui.facts.truck_cost())]))], 9))
	var up := ui.facts.truck_upgrade()
	if not up.is_empty() and up["why"] == "":
		foot.add_child(UiSkin.card([note("up", up["text"], UiSkin.BONE), act("Improve them all", func() -> void: ui.cmd("trucks", {"upgrade": true}), func() -> float: return float(up["cost"]), func() -> String: return first([up["why"], short_of(up["cost"])]))], 6))


static func _fill_load(r: HBoxContainer, goods: Dictionary) -> void:
	var key := str(goods)
	if r.get_meta("key", "") == key:
		return
	r.set_meta("key", key)
	for k in r.get_children():
		r.remove_child(k)
		k.queue_free()
	for g: String in goods:
		if int(goods[g]) > 0 and r.get_child_count() < 3:
			r.add_child(UiSkin.row([UiSkin.icon("icon_" + g, 22), UiSkin.lab(str(int(goods[g])), UiSkin.TEXT, 14, true)], 4))
