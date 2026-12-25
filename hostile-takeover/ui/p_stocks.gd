class_name UiStocks
extends UiPanel
## Stocks: who owns whom, and how to own more. 51 shares of a rival and the company is yours.
## The second tab is the other way to deal with a rival: how it feels about you, a raid, a truce.

var pick := 0
var amount := 5
var squad := 1
var bet := false          # the "bet against them" part is open


func opened() -> void:
	if pick == 0 or not ui.state["companies"].has(pick):
		pick = ui.cid
		for c: int in ui.state["companies"]:
			if c != ui.cid:
				pick = c
				break


func co(c: int) -> Dictionary:
	return ui.state["companies"].get(c, {})


func sig() -> String:
	if tab == "rivals":
		var r := "rivals|%d|%d" % [pick, squad]
		for c: int in ui.state["companies"]:
			r += ",%d%s%s%s" % [c, ui.facts.grudge(c) >= 20.0, ui.facts.mood(c)[0], co(c).get("owner", 0)]
		return r
	var s := "%d|%d|%s|%d|%s" % [pick, int(ui.me()["owner"]), co(pick).get("owner", 0), amount, bet]
	for c: int in ui.state["companies"]:
		s += ",%d" % c
	for h: Dictionary in ui.me()["shorts"]:
		s += ";%d/%d/%.1f" % [h["on"], h["n"], h["at"]]
	return s


func build() -> void:
	head("stocks", "Stocks")
	tabs([["shares", "Shares"], ["rivals", "Rivals"]])
	if tab == "rivals":
		_rivals()
		return
	var boss := int(ui.me()["owner"])
	if boss != 0:
		body.add_child(UiSkin.card([UiSkin.lab("%s owns you" % UiSkin.co_name(ui.state, boss), UiSkin.RED, 16, true), UiSkin.para("They take a quarter of your profit until you buy yourself free.", UiSkin.TEXT),
			act("Buy your freedom", func() -> void: ui.cmd("buyout_free"), func() -> float: return ui.rules.free_cost(), func() -> String: return short_of(ui.rules.free_cost()))], 6, UiSkin.RED.darkened(0.4)))
	body.add_child(UiSkin.row([UiSkin.grow("Company", UiSkin.DIM), UiSkin.num("You own", 66, UiSkin.DIM), UiSkin.num("A share", 66, UiSkin.DIM), UiSkin.num("Trend", 66, UiSkin.DIM), UiTitle.gap(0)], 10))
	for c: int in ui.state["companies"]:
		var pr := UiSkin.num("", 66, UiSkin.TEXT, true)
		var mine := UiSkin.num("", 66)
		var ch := UiW.Chart.new(60, 24)
		live(func() -> void:
			var k := co(c)
			if k.is_empty():
				return
			pr.text = UiSkin.price(k["price"])
			var n := int(k["shares"].get(ui.cid, 0))
			mine.text = "%d%%" % n if n > 0 else "-"
			mine.add_theme_color_override("font_color", UiSkin.BONE if n > 50 else (UiSkin.TEXT if n > 0 else UiSkin.DEAD))
			ch.put(k["price_hist"]))
		var l := UiW.Line.new([ui._panels["bank"].dot(c), UiSkin.grow(co(c)["name"] if c != ui.cid else "%s (you)" % co(c)["name"], UiSkin.TEXT, 14, true), mine, pr, ch], func() -> void:
			pick = c
			_redo_soon(), 10)
		l.on = c == pick
		body.add_child(l)
	if not ui.me()["shorts"].is_empty():
		body.add_child(UiSkin.head("Your bets against others"))
	for i: int in ui.me()["shorts"].size():
		var h: Dictionary = ui.me()["shorts"][i]
		var gain := UiSkin.lab("", UiSkin.TEXT, 15, true)
		live(func() -> void:
			var v := ui.rules.short_gain(h)
			gain.text = UiSkin.signed(v)
			gain.add_theme_color_override("font_color", UiSkin.updown(v)))
		body.add_child(UiW.Line.new([words(UiSkin.co_name(ui.state, h["on"]), "%d shares, from %s" % [h["n"], UiSkin.price(h["at"])]), gain, UiW.Btn.new("Cash out", func() -> void: ui.cmd("cover", {"i": i}))]))
	_detail()


# ---- how rivals feel about you ----

func _rivals() -> void:
	var list: Array = ui.state["companies"].keys().filter(func(c: int) -> bool: return c != ui.cid)
	if list.is_empty():
		empty("people", "You have no rivals in this game.")
		return
	if pick == ui.cid or not list.has(pick):
		pick = list[0]
	for c: int in list:
		var m := ui.facts.mood(c)
		var bar := UiW.Meter.new(6, m[1], 90)
		bar.size_flags_horizontal = Control.SIZE_SHRINK_END
		var left := UiSkin.lab("", UiSkin.RED, 15, true)
		live(func() -> void:
			var f := ui.facts.feud(c)
			left.text = UiSkin.clock(f)
			left.visible = f > 0.0
			bar.visible = f <= 0.0
			bar.put(ui.facts.grudge(c) / 100.0, ui.facts.mood(c)[1]))
		var l := UiW.Line.new([UiSkin.face("face_rival_%d" % (c % 4), 38), _wide2(co(c)["name"], m), left, bar], func() -> void:
			pick = c
			_redo_soon(), 10, 3)
		l.on = c == pick
		body.add_child(l)
	_rival()


func _wide2(name_: String, m: Array) -> Control:
	var v := UiSkin.col([UiSkin.grow(name_, UiSkin.TEXT, 15, true), UiSkin.grow(m[0], m[1])], 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


func _rival() -> void:
	var c := pick
	var k := co(c)
	var kids: Array = [UiSkin.grow(k["name"], UiSkin.TEXT, 17, true)]
	if int(k.get("owner", 0)) == ui.cid:
		kids.append(note("ok", "This one is yours. Raiding it would only cost you.", UiSkin.BONE))
		foot.add_child(UiSkin.card(kids, 8))
		return
	if ui.facts.feud(c) > 0.0:
		var why := UiSkin.para("", UiSkin.TEXT)
		live(func() -> void: why.text = "You are at war for another %s. They may send thugs, and your own hits hurt their buildings: go and break one to rob it." % UiSkin.clock(ui.facts.feud(c)))
		kids.append(why)
		kids.append(_peace(c))
		kids.append(UiSkin.rule())
	elif ui.facts.grudge(c) >= 20.0:
		kids.append(UiSkin.para("They hold a grudge, and people with grudges send thugs. A truce settles it.", UiSkin.TEXT))
		kids.append(_peace(c))
		kids.append(UiSkin.rule())
	else:
		kids.append(UiSkin.para("On good terms, more or less.", UiSkin.TEXT))
	kids.append(UiSkin.para("Hire thugs to wreck or rob one of their buildings. It means war for 4 minutes: they can hit you back.", UiSkin.DIM))
	kids.append(chips([1, 2, 3], squad, func(v: int) -> void: squad = v, func(v: int) -> String: return "%d people" % ui.facts.gang(v)))
	kids.append(act("Send them", func() -> void: ui.cmd("raid", {"on": c, "squad": squad}), func() -> float: return float(ui.facts.raid_cost(c, squad)),
		func() -> String: return first([ui.facts.raid_why(c, squad), short_of(ui.facts.raid_cost(c, squad))]), "bad"))
	foot.add_child(UiSkin.card(kids, 9))


func _peace(c: int) -> Control:
	return act("Make peace", func() -> void: ui.cmd("truce", {"with": c}), func() -> float: return float(ui.facts.truce_cost(c)), func() -> String: return short_of(ui.facts.truce_cost(c)))


func _parts(k: Dictionary) -> Array:
	var out: Array = []
	var sh: Dictionary = k["shares"]
	var who: Array = sh.keys()
	# yours first, so you see how close to the mark you are
	who.sort_custom(func(a: int, b: int) -> bool: return (-1 if a == ui.cid else (a if a != 0 else 999)) < (-1 if b == ui.cid else (b if b != 0 else 999)))
	for o: int in who:
		if int(sh[o]) > 0:
			out.append([int(sh[o]), UiSkin.co_color(ui.state, o) if o != 0 else Color("54403a")])
	return out


func _detail() -> void:
	var c := pick
	var k0 := co(c)
	if k0.is_empty():
		return
	var self_ := c == ui.cid
	var facts := UiSkin.para("")
	var bar := UiW.Split.new(18)
	var held := UiSkin.para("")
	var goal := UiSkin.para("", UiSkin.TEXT, 15)
	live(func() -> void:
		var k := co(c)
		if k.is_empty():
			return
		facts.text = "Worth %s. Makes %s a minute" % [UiSkin.money(k["worth"]), UiSkin.signed(k["profit"])]
		bar.put(_parts(k))
		var names: Array[String] = []
		for o: int in k["shares"]:
			if int(k["shares"][o]) > 0:
				names.append("%s %d%%" % ["For sale" if o == 0 else ("You" if o == ui.cid else UiSkin.co_name(ui.state, o)), k["shares"][o]])
		held.text = ",  ".join(names)
		var n := int(k["shares"].get(ui.cid, 0))
		var col := UiSkin.TEXT
		if self_:
			goal.text = "You are safe while you hold more than half." if n > 50 else "You hold %d%%. A rival who gets 51 takes the company!" % n
			col = UiSkin.BONE if n > 50 else UiSkin.RED
		elif int(k["owner"]) == ui.cid:
			goal.text = "Yours. A quarter of their profit goes to you."
			col = UiSkin.BONE
		elif k.get("weak", false):
			goal.text = "They are in trouble. %d more shares and they are yours. When none are for sale, you can force the founder out for 60%% extra." % (51 - n)
			col = UiSkin.AMBER
		else:
			goal.text = "%d more shares and the company is yours." % (51 - n)
		goal.add_theme_color_override("font_color", col))
	var buy := UiW.Btn.new("", func() -> void: ui.cmd("shares_buy", {"of": c, "n": amount}), "go").big(0, 46).wide()
	var sell := UiW.Btn.new("", func() -> void: ui.cmd("shares_sell", {"of": c, "n": amount}), "warn").big(0, 46).wide()
	var free := UiSkin.lab("", UiSkin.DIM)
	live(func() -> void:
		var k := co(c)
		if k.is_empty():
			return
		var n := amount
		var left := int(k["shares"].get(0, 0))
		var cost := ui.rules.shares_total(c, n, "shares_buy")
		var why := "Only %d for sale" % left if n > left else short_of(cost)
		if n > left and left == 0 and k.get("weak", false) and not self_:
			cost = ui.rules.shares_total(c, n, "force")
			why = "The founder has only %d left" % int(k["shares"].get(c, 0)) if n > int(k["shares"].get(c, 0)) else short_of(cost)
		buy.put("Buy %d   -%s" % [n, UiSkin.money(cost)], why)
		var have := int(k["shares"].get(ui.cid, 0))
		sell.put("Sell %d   +%s" % [n, UiSkin.money(ui.rules.shares_total(c, n, "shares_sell"))], "You hold %d" % have if n > have else ("Your owner won't allow it" if self_ and int(ui.me()["owner"]) != 0 else ""))
		free.text = why)
	var kids: Array = [UiSkin.row([UiSkin.grow(k0["name"], UiSkin.TEXT, 17, true), UiSkin.lab("Owned by %s" % UiSkin.co_name(ui.state, k0["owner"]) if int(k0["owner"]) != 0 else "", UiSkin.RED)]), facts, UiTitle.gap(2), bar, held, goal,
		chips([1, 5, 10, 25], amount, func(v: int) -> void: amount = v, func(v: int) -> String: return "1 share" if v == 1 else str(v)), UiSkin.row([buy, sell], 8)]
	if not self_:
		if not bet:
			var more := UiW.Btn.new("Bet against them...", func() -> void:
				bet = true
				_redo_soon(), "tab")
			more.size_flags_horizontal = Control.SIZE_SHRINK_END
			kids.append(UiSkin.row([_wide(free), more]))
		else:
			kids.append(free)
			kids.append(UiSkin.rule())
			kids.append(UiSkin.para("You put down a deposit. Their shares fall, you win. Their shares double, you lose it."))
			var r := UiSkin.row([], 6)
			for n: int in [5, 10, 25]:
				var b := UiW.Btn.new("", func() -> void: ui.cmd("short", {"on": c, "n": n}), "magic").wide()
				live(func() -> void:
					var open := n
					for h: Dictionary in ui.me()["shorts"]:
						open += int(h["n"]) if int(h["on"]) == c else 0
					var cost := ui.rules.shares_total(c, n, "short")
					b.put("Bet %d  %s" % [n, UiSkin.money(cost)], "40 shares against one company at most" if open > 40 else short_of(cost)))
				r.add_child(b)
			kids.append(r)
	else:
		kids.append(free)
	foot.add_child(UiSkin.card(kids, 7))


static func _wide(l: Label) -> Label:
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
