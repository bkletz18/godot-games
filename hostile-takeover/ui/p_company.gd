class_name UiCompany
extends UiPanel
## Headquarters, research, standing orders, the numbers, the council, and who is playing.


func sig() -> String:
	var m := ui.me()
	var vote: Dictionary = ui.state.get("vote", {})
	var crew := str(Sim.crew(ui.state, ui.cid).map(func(p: int) -> Array: return [p, ui.state.get("players", {}).get(p, {}).get("kit", [])])) if ui.together() else ""
	return "%s|%d|%s|%s|%s|%d" % [tab, m["hq_level"], m["research"], m["orders"], [vote.get("id", 0), vote.get("yes", {})], ui.state["companies"].size()] + str(ui.state.get("policy", {}).keys()) + crew + str(ui.state.get("rules", {}))


func build() -> void:
	head("company", "Company")
	if ui.together():                     # no council and no race: one company, and who is in it
		tabs([["hq", "Upgrades"], ["orders", "Orders"], ["numbers", "Money"], ["crew", "Crew"]])
		if tab in ["council", "players"]:
			tab = "hq"
	else:
		tabs([["hq", "Upgrades"], ["orders", "Orders"], ["numbers", "Money"], ["council", "Council" + (" (1)" if not ui.state["vote"].is_empty() else "")], ["players", "Ranking"]])
		if tab == "crew":
			tab = "hq"
	match tab:
		"crew": _crew()
		"orders": _orders()
		"numbers": _numbers()
		"council": _council()
		"players": _players()
		_: _upgrades()


func _upgrades() -> void:
	var lv := int(ui.me()["hq_level"])
	var up := ui.rules.hq_next(lv)
	var kids: Array = [UiSkin.row([UiSkin.icon("build_hq", 52), words("Headquarters, level %d of 4" % (lv + 1), "Holds %d of every good" % int(ui.me()["cap"]))], 10)]
	if up["cost"] > 0:
		kids.append(note("up", "Next level: " + String(up["text"]), UiSkin.BONE))
		kids.append(act("Upgrade", func() -> void: ui.cmd("hq"), func() -> float: return float(up["cost"]),
			func() -> String: return "You need a relic. Beat a boss for one" if up["relic"] and int(ui.me()["relics"]) < 1 else short_of(up["cost"])))
	else:
		kids.append(note("ok", "As tall as it goes", UiSkin.BONE))
	body.add_child(UiSkin.card(kids, 8))
	body.add_child(UiSkin.head("Research. Pay once, keep it for good"))
	for id: String in Defs.RESEARCH:
		var d: Dictionary = Defs.RESEARCH[id]
		var right: Control
		if ui.me()["research"].has(id):
			right = UiSkin.row([UiW.Glyph.new("ok", 18, UiSkin.BONE), UiSkin.lab("Done", UiSkin.BONE, 14, true)], 5)
			right.custom_minimum_size.x = 84
		else:
			var b := UiW.Btn.new("", func() -> void: ui.cmd("research", {"id": id}), "go")
			b.custom_minimum_size = Vector2(84, 36)
			live(func() -> void: b.put(Defs.fmt(d["cost"]), short_of(d["cost"])))
			right = b
		body.add_child(UiW.Line.new([words(d["title"], Defs.research_about(id, ui.together())), right], Callable(), 10, 4))


func _orders() -> void:
	body.add_child(UiSkin.para("Your staff do these without you, even while you fight."))
	for o: Array in [["sell", "Sell goods", "Sells what you don't keep. Choose how much to keep in the Market"], ["repair", "Repair buildings", "Damage mends slowly, for about 30% of the price"], ["guard", "Hire guards", "Guard posts replace fallen guards for $40 each"]]:
		var on: bool = ui.me()["orders"].get(o[0], false)
		body.add_child(UiW.Line.new([words(o[1], o[2]), UiW.Switch.new(on, func(yes: bool) -> void: ui.cmd("orders", {"key": o[0], "on": yes}))], Callable(), 10, 8))
	if ui.together():
		_siege_orders()
	body.add_child(UiTitle.gap(6))
	var go := UiW.Btn.new("Choose what to keep", func() -> void: ui.open("market", "goods"))
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(go)


func _numbers() -> void:
	var big := UiSkin.lab("", UiSkin.TEXT, 28, true)
	live(func() -> void:
		var p := float(ui.me()["profit"])
		big.text = UiSkin.signed(p)
		big.add_theme_color_override("font_color", UiSkin.updown(p)))
	body.add_child(UiSkin.row([big, UiSkin.lab("profit a minute", UiSkin.DIM, 15)], 10))
	body.add_child(UiSkin.head("Where money went, last 2 minutes"))
	var lines: Array = []
	for i in 6:
		var l := UiSkin.grow("", UiSkin.TEXT)
		var v := UiSkin.num("", 130, UiSkin.TEXT, true)
		var r := UiSkin.row([l, v])
		r.custom_minimum_size.y = 24
		lines.append([l, v])
		body.add_child(r)
	live(func() -> void:
		var sums := {}
		for e: Array in ui.ledger:
			if float(ui.state["t"]) - float(e[0]) < 120.0:
				var k: String = "Goods sold" if e[1] == "Sales" or String(e[1]).begins_with("Sold ") and not String(e[1]).contains("shares") else ("Goods bought" if String(e[1]).begins_with("Bought ") and String(e[1]) != "Bought your freedom" else e[1])
				sums[k] = float(sums.get(k, 0.0)) + float(e[2])
		var ks: Array = sums.keys()
		ks.sort_custom(func(x: String, y: String) -> bool: return absf(sums[x]) > absf(sums[y]))
		for i in 6:
			var on := i < ks.size()
			lines[i][0].get_parent().visible = on or i == 0
			lines[i][0].text = ks[i] if on else "Nothing yet"
			lines[i][1].text = UiSkin.signed(sums[ks[i]]) if on else ""
			if on:
				lines[i][1].add_theme_color_override("font_color", UiSkin.updown(sums[ks[i]])))
	var race := not ui.together()
	body.add_child(UiSkin.head("What you are worth" if race else "What you have"))
	if race:
		body.add_child(fact("Company worth", func() -> String: return "%s of %s to win" % [Defs.fmt(ui.me()["worth"]), Defs.fmt(ui.state["goal"])]))
	body.add_child(fact("Goods in storage", func() -> String:
		var t := 0.0
		for g: String in ui.me()["stock"]:
			t += float(ui.me()["stock"][g]) * float(ui.state["market"].get(g, {}).get("price", 0.0))
		return Defs.fmt(t)))
	body.add_child(fact("Debt", func() -> String:
		var t := 0.0
		for l: Dictionary in ui.me()["loans"]:
			t += float(l["left"])
		return Defs.fmt(t)))
	body.add_child(fact("Insurance", func() -> String: return "%s a minute" % Defs.fmt(ui.rules.premium()) if ui.me()["insured"] else "None"))
	if not race:
		return
	body.add_child(fact("Your share of the land's anger", func() -> String: return "+%.1f" % float(ui.me().get("anger", 0.0))))
	body.add_child(UiSkin.head("Your share price"))
	var ch := UiW.Chart.new(100, 100, true)
	live(func() -> void: ch.put(ui.me()["price_hist"]))
	body.add_child(ch)


func _council() -> void:
	var v: Dictionary = ui.state["vote"]
	if v.is_empty():
		body.add_child(UiSkin.para("Pay to put a new law to a vote. Every company has one vote."))
	else:
		var left := UiSkin.lab("", UiSkin.AMBER, 16, true)
		var count := UiSkin.para("", UiSkin.TEXT)
		live(func() -> void:
			var k: Dictionary = ui.state["vote"]
			if k.is_empty():
				return
			left.text = UiSkin.clock(float(k["ends"]) - float(ui.state["t"]))
			var y: Array[String] = []
			var n: Array[String] = []
			for c: int in k["yes"]:
				(y if k["yes"][c] else n).append(UiSkin.co_name(ui.state, c))
			count.text = "For: %s\nAgainst: %s" % [", ".join(y) if not y.is_empty() else "nobody", ", ".join(n) if not n.is_empty() else "nobody"])
		var mine: Variant = v["yes"].get(ui.cid)
		var id: Variant = v["id"]
		body.add_child(UiSkin.card([
			UiSkin.row([UiSkin.grow("Vote now", UiSkin.VIOLET, 17, true), UiW.Glyph.new("time", 16, UiSkin.AMBER), left]),
			UiSkin.para(v["text"], UiSkin.TEXT, 15), count,
			UiSkin.row([UiW.Btn.new("Vote for", func() -> void: ui.cmd("vote", {"id": id, "yes": true}), "on" if mine == true else "go").big(0, 42).wide(),
				UiW.Btn.new("Vote against", func() -> void: ui.cmd("vote", {"id": id, "yes": false}), "on" if mine == false else "bad").big(0, 42).wide()], 8)], 8, UiSkin.VIOLET.darkened(0.4)))
		body.add_child(UiSkin.head("Pay a rival to like you before they vote"))
		for c: int in ui.state["companies"]:
			if c == ui.cid:
				continue
			var r := UiSkin.row([ui._panels["bank"].dot(c), UiSkin.grow(UiSkin.co_name(ui.state, c))], 6)
			for n: int in [200, 500, 1000]:
				var b := UiW.Btn.new(Defs.fmt(n), func() -> void: ui.cmd("gift", {"to": c, "amount": n}), "warn")
				live(func() -> void: b.put(Defs.fmt(n), "They have already voted" if ui.state["vote"].get("yes", {}).has(c) else short_of(n)))
				r.add_child(b)
			body.add_child(r)
	for e: String in ui.state.get("policy", {}):
		if SimCouncil.EFFECTS.has(e):
			body.add_child(fact("Now law: " + String(SimCouncil.EFFECTS[e]["title"]), func() -> String: return UiSkin.clock(float(ui.state["policy"].get(e, 0)) - float(ui.state["t"]))))
	body.add_child(UiSkin.head("Propose a law for %s" % Defs.fmt(SimCouncil.COST)))
	for e: String in SimCouncil.EFFECTS:
		var d: Dictionary = SimCouncil.EFFECTS[e]
		var b := UiW.Btn.new("Propose", func() -> void: ui.cmd("propose", {"effect": e}), "magic")
		live(func() -> void: b.put("Propose", "One vote at a time" if not ui.state["vote"].is_empty() else ("Already the law" if ui.state.get("policy", {}).has(e) else short_of(SimCouncil.COST))))
		var mins := roundi(float(d["time"]) / 60.0)
		body.add_child(UiW.Line.new([words(d["title"], "%s. Lasts %s" % [d["about"], "%d minutes" % mins if mins > 1 else "a minute"]), b], Callable(), 10, 4))


func _players() -> void:
	body.add_child(UiSkin.para("The first company worth %s wins." % Defs.fmt(ui.state["goal"])))
	var ids: Array = ui.state["companies"].keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return float(ui.state["companies"][a]["worth"]) > float(ui.state["companies"][b]["worth"]))
	var i := 0
	for c: int in ids:
		i += 1
		var k: Dictionary = ui.state["companies"][c]
		var info := UiSkin.para("")
		var worth := UiSkin.lab("", UiSkin.TEXT, 17, true)
		var bar := UiW.Meter.new(5, UiSkin.co_color(ui.state, c))
		live(func() -> void:
			var n: Dictionary = ui.state["companies"].get(c, {})
			if n.is_empty():
				return
			worth.text = UiSkin.money(n["worth"])
			bar.put(float(n["worth"]) / maxf(float(ui.state["goal"]), 1.0))
			info.text = "%s, level %d. %s a minute" % [Defs.CEOS.get(n["ceo"], {"title": "?"})["title"], int(n.get("level", 1)), UiSkin.signed(n["profit"])])
		var state_ := "You" if c == ui.cid else ("Owned by %s" % UiSkin.co_name(ui.state, k["owner"]) if int(k["owner"]) != 0 else ("Human" if not k["ai"] else ""))
		var num_ := UiSkin.lab(str(i), UiSkin.AMBER if i == 1 else UiSkin.DIM, 20)
		num_.add_theme_font_override("font", UiSkin.font("t"))
		num_.custom_minimum_size.x = 24
		var text := UiSkin.col([UiSkin.row([UiSkin.grow(k["name"], UiSkin.TEXT, 15, true), UiSkin.lab(state_, UiSkin.BONE if c == ui.cid else (UiSkin.RED if int(k["owner"]) != 0 else UiSkin.DIM)), worth], 10), bar, info], 3)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(UiW.Line.new([num_, text], Callable(), 10, 5))


## Together: the orders that keep a siege fed. The same three are on the screen during one, for a player alone.
func _siege_orders() -> void:
	var o: Dictionary = ui.me().get("orders", {})
	body.add_child(UiSkin.head("For the siege"))
	body.add_child(UiW.Line.new([words("Supply the camp", "Trucks carry shells and rations from storage to the siege camp"),
		UiW.Switch.new(bool(o.get("supply", true)), func(yes: bool) -> void: ui.cmd("orders", {"key": "supply", "on": yes}))], Callable(), 10, 8))
	var now := String(o.get("escort", "camp"))
	var where := UiSkin.row([], 4)
	for e: Array in [["camp", "Camp"], ["road", "Road"], ["me", "Me"]]:
		var id: String = e[0]
		where.add_child(UiW.Btn.new(e[1], func() -> void: ui.cmd("orders", {"key": "escort", "on": id, "value": id}), "on" if id == now else ""))
	body.add_child(UiW.Line.new([words("Guards", "Where your hired guards stand: at the camp, along the road, or with you"), where], Callable(), 10, 8))
	var robots := bool(ui.me().get("robots", false))
	var auto := UiW.Switch.new(bool(o.get("auto_shells", true)) and robots, func(yes: bool) -> void:
		if robots:
			ui.cmd("orders", {"key": "auto_shells", "on": yes})
		else:
			ui.show_reply("That takes robots. Build menu, Farm"))
	body.add_child(UiW.Line.new([words("Shells by themselves", "A factory switches to shells when he hardens against anything but blasts" + ("" if robots else ". Takes robots")), auto], Callable(), 10, 8))


## Who is in the company, and their class.
func _crew() -> void:
	body.add_child(UiSkin.para("One company. Anybody in it may build, buy and sell. What you carry is your own."))
	for m: Dictionary in ui.facts.team():
		var klass := String(m["klass"])
		var text := UiSkin.col([UiSkin.grow(String(m["name"]) + (" (you)" if m["me"] else ""), m["color"], 15, true),
			UiSkin.grow(("%s, %s, rank %d" % [String(Defs.CEOS.get(ui.state.get("players", {}).get(m["pid"], {}).get("ceo", ""), {}).get("title", "")).trim_prefix("The "), klass, int(Gear.standing(ui.state.get("players", {}).get(m["pid"], {})).rank)]) if klass != "" else "No class yet", UiSkin.TEXT if klass != "" else UiSkin.DIM)], 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(UiW.Line.new([UiW.Glyph.new("people", 22, m["color"]), text, UiSkin.lab("Down" if m["down"] else "", UiSkin.RED, 14, true)], Callable(), 10, 6))
	_spend_rule()
	body.add_child(note("info", "Friends join with the code in the menu (%s). Up to %d of you." % [UiSkin.key("close"), Sim.MOST_PLAYERS]))


## Shared money: everybody sees what is spent. The host may ask to be asked first when a friend spends a lot.
func _spend_rule() -> void:
	var r: Dictionary = ui.state.get("rules", {})
	if not r.has("ask_spend"):
		return
	var over := Defs.fmt(int(r.get("ask_over", 2000)))
	var on := bool(r.get("ask_spend", false))
	body.add_child(UiSkin.head("Shared money"))
	if ui.pid == 1:
		body.add_child(UiW.Line.new([words("Ask me before big spending", "When a friend wants to spend %s or more, you get a card and answer with %s or %s. No answer in 30 seconds is a no." % [over, OS.get_keycode_string(UiHud.KEY_YES), OS.get_keycode_string(UiHud.KEY_NO)]),
			UiW.Switch.new(on, func(yes: bool) -> void: ui.cmd("rule", {"ask_spend": yes}))], Callable(), 10, 8))
		body.get_child(-1).set_meta("rule", "ask_spend")
	else:
		body.add_child(note("info", "The host is asked before anyone spends %s or more." % over if on else "Anyone may spend without asking. The host can change that here.", UiSkin.AMBER if on else UiSkin.DIM))
	body.add_child(UiSkin.para("Everybody sees a line on screen for every purchase of $500 or more."))
