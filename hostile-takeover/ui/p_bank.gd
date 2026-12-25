class_name UiBank
extends UiPanel
## Bank: borrow, repay, insure, lend to rivals, and bid on seized land.

var amount := 1000
var to := 0
var give := 1000
var rate := 0.04


func sig() -> String:
	var s := "%s|%d|%d|%d|%s|%s" % [tab, amount, to, give, rate, ui.me()["insured"]]
	for l: Dictionary in ui.me()["loans"]:
		s += ",%s" % l["id"]
	for a: Dictionary in ui.state["auctions"]:
		s += ";%s" % a["id"]
	for k: Dictionary in ui.rules.offers():
		s += "+%s" % k["id"]
	return s


func build() -> void:
	head("bank", "Bank")
	var n: int = ui.state["auctions"].size()
	if Sim.together(ui.state):            # one shared company: nobody to lend to and no land is seized, so those two tabs are not offered
		if tab in ["lend", "auctions"]:
			tab = "loans"
		tabs([["loans", "Loans"], ["insure", "Insurance"]])
	else:
		tabs([["loans", "Loans"], ["insure", "Insurance"], ["lend", "Lend"], ["auctions", "Auctions" + (" (%d)" % n if n > 0 else "")]])
	match tab:
		"insure": _insure()
		"lend": _lend()
		"auctions": _auctions()
		_: _loans()


func _find(id: Variant) -> Dictionary:
	for l: Dictionary in ui.me()["loans"]:
		if l["id"] == id:
			return l
	return {}


func _loans() -> void:
	for o: Dictionary in ui.rules.offers():
		var oid: Variant = o["id"]
		body.add_child(UiSkin.card([
			UiSkin.row([words("%s offers you %s" % [UiSkin.co_name(ui.state, o["from"]), Defs.fmt(o["amount"])], "Costs %s a minute in interest" % Defs.fmt(float(o["amount"]) * float(o["rate"])), UiSkin.VIOLET),
				UiW.Btn.new("Take it", func() -> void: ui.cmd("accept_loan", {"id": oid}), "go").big(110, 40)])], 5, UiSkin.VIOLET.darkened(0.4)))
	body.add_child(UiSkin.head("What you owe"))
	if ui.me()["loans"].is_empty():
		empty("ok", "You owe nothing.")
	else:
		body.add_child(fact("Next payment in", func() -> String: return UiSkin.clock(ui.rules.next_payday())))
	for l: Dictionary in ui.me()["loans"]:
		var id: Variant = l["id"]
		var left := UiSkin.lab("", UiSkin.TEXT, 18, true)
		var info := UiSkin.para("")
		var part := UiW.Btn.new("", func() -> void: ui.cmd("repay", {"id": id, "amount": minf(500.0, _find(id).get("left", 0.0))})).wide()
		var all := UiW.Btn.new("", func() -> void: ui.cmd("repay", {"id": id, "amount": ceilf(_find(id).get("left", 0.0))}), "go").wide()
		live(func() -> void:
			var k := _find(id)
			if k.is_empty():
				return
			var owe := float(k["left"])
			left.text = Defs.fmt(owe)
			var miss := int(k["missed"])
			var due := ui.rules.payday(owe, k["rate"])
			info.text = "%d missed. Miss %d more and they take some of your land" % [miss, maxi(1, 3 - miss)] if miss > 0 else "You pay %s a minute" % Defs.fmt(due[0] + due[1])
			info.add_theme_color_override("font_color", UiSkin.RED if miss > 0 else UiSkin.DIM)
			part.visible = owe > 500.0
			part.put("Repay $500", short_of(500.0))
			all.put("Repay all", short_of(ceilf(owe))))
		var who := "The bank" if int(l["from"]) == 0 else UiSkin.co_name(ui.state, l["from"])
		body.add_child(UiSkin.card([UiSkin.row([UiSkin.grow(who, UiSkin.TEXT, 15, true), left]), info, UiSkin.row([part, all], 8)], 6))
	_borrow()


func _borrow() -> void:
	var info := UiSkin.para("", UiSkin.TEXT)
	live(func() -> void:
		var r := ui.rules.loan_rate(amount)
		var due := ui.rules.payday(amount, r)
		info.text = "You pay %s in the first minute: %s interest and %s of the debt. It gets less each minute." % [Defs.fmt(due[0] + due[1]), Defs.fmt(due[0]), Defs.fmt(due[1])])
	foot.add_child(UiSkin.card([
		UiSkin.lab("Borrow from the bank", UiSkin.TEXT, 17, true),
		chips([500, 1000, 2500, 5000, 10000], amount, func(v: int) -> void: amount = v, func(v: int) -> String: return Defs.fmt(v)),
		info, note("warn", "Miss three payments and the bank sells a piece of your land.", UiSkin.AMBER),
		act("Borrow %s" % Defs.fmt(amount), func() -> void: ui.cmd("loan", {"amount": amount}), func() -> float: return -1.0,
			func() -> String: return "The bank lends you %s at most" % Defs.fmt(floorf(maxf(ui.rules.loan_limit(), 0))) if amount > ui.rules.loan_limit() else "")], 8))


func _insure() -> void:
	var on: bool = ui.me()["insured"]
	body.add_child(UiSkin.row([UiW.Glyph.new("defend", 40, UiSkin.BONE if on else UiSkin.DEAD), words("Your buildings are covered" if on else "Your buildings are not covered", "Creatures wreck a building, you get 70% of its price back.", UiSkin.BONE if on else UiSkin.TEXT)], 12))
	body.add_child(UiSkin.rule())
	body.add_child(fact("Costs you now", func() -> String: return "%s a minute" % Defs.fmt(ui.rules.premium())))
	body.add_child(note("info", Defs.insure_note(ui.together())))
	foot.add_child(UiSkin.card([act("Cancel the cover" if on else "Get insured", func() -> void: ui.cmd("insure", {"on": not on}), func() -> float: return -1.0, func() -> String: return "", "bad" if on else "go")]))


func _lend() -> void:
	var others: Array = []
	for c: int in ui.state["companies"]:
		if c != ui.cid:
			others.append(c)
	if not others.has(to):
		to = others[0] if not others.is_empty() else 0
	body.add_child(UiSkin.para("Lend a rival money and collect the interest. If they can't pay, their land goes to auction."))
	if others.is_empty():
		empty("people", "There is nobody to lend to.")
		return
	body.add_child(UiSkin.head("Who gets it"))
	for c: int in others:
		var cash := UiSkin.num("", 100, UiSkin.DIM)
		live(func() -> void: cash.text = "has %s" % UiSkin.money(ui.state["companies"][c]["cash"]))
		var l := UiW.Line.new([dot(c), UiSkin.grow(UiSkin.co_name(ui.state, c), UiSkin.TEXT, 14, true), cash], func() -> void:
			to = c
			_redo_soon())
		l.on = c == to
		body.add_child(l)
	var owed: Array = []
	for c: int in others:
		for l: Dictionary in ui.state["companies"][c]["loans"]:
			if int(l["from"]) == ui.cid:
				owed.append([c, l])
	if not owed.is_empty():
		body.add_child(UiSkin.head("Owed to you"))
	for o: Array in owed:
		body.add_child(UiSkin.row([dot(o[0]), UiSkin.grow(UiSkin.co_name(ui.state, o[0])), UiSkin.lab("%s, pays %s a minute" % [Defs.fmt(o[1]["left"]), Defs.fmt(float(o[1]["left"]) * float(o[1]["rate"]))], UiSkin.TEXT, 14, true)], 8))
	foot.add_child(UiSkin.card([
		UiSkin.lab("Lend to %s" % UiSkin.co_name(ui.state, to), UiSkin.TEXT, 17, true),
		chips([500, 1000, 2500, 5000, 10000], give, func(v: int) -> void: give = v, func(v: int) -> String: return Defs.fmt(v)),
		UiSkin.lab("Interest a minute. Ask too much and they say no.", UiSkin.DIM),
		chips([0.02, 0.04, 0.08, 0.12, 0.2], rate, func(v: float) -> void: rate = v, func(v: float) -> String: return "%d%%" % roundi(v * 100.0)),
		UiSkin.lab("You would earn %s a minute" % Defs.fmt(give * rate), UiSkin.BONE, 15, true),
		act("Offer the loan", func() -> void: ui.cmd("lend", {"to": to, "amount": give, "rate": rate}), func() -> float: return float(give), func() -> String: return short_of(give))], 8))


func dot(c: int) -> ColorRect:
	var r := ColorRect.new()
	r.color = UiSkin.co_color(ui.state, c)
	r.custom_minimum_size = Vector2(5, 22)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _auctions() -> void:
	body.add_child(UiSkin.para("When a company can't pay, the bank sells its land here. The highest bid wins."))
	if ui.state["auctions"].is_empty():
		empty("land", "No land for sale right now.")
	for a: Dictionary in ui.state["auctions"]:
		var id: Variant = a["id"]
		var land := ui.rules.plot(a["claim"])
		var find := func() -> Dictionary:
			for k: Dictionary in ui.state["auctions"]:
				if k["id"] == id:
					return k
			return a
		var left := UiSkin.lab("", UiSkin.AMBER, 16, true)
		var who := UiSkin.para("", UiSkin.TEXT)
		live(func() -> void:
			var k: Dictionary = find.call()
			var by := int(k["by"])
			left.text = UiSkin.clock(float(k["ends"]) - float(ui.state["t"]))
			who.text = "No bids yet" if by == 0 else ("You lead with %s" % Defs.fmt(k["bid"]) if by == ui.cid else "%s leads with %s" % [UiSkin.co_name(ui.state, by), Defs.fmt(k["bid"])])
			who.add_theme_color_override("font_color", UiSkin.BONE if by == ui.cid else UiSkin.TEXT))
		body.add_child(UiSkin.card([
			UiSkin.row([UiW.Glyph.new("land", 34, UiSkin.BONE), words("Land of %s" % UiSkin.co_name(ui.state, land["owner"]), "Has %s. Usually worth %s" % [land["has"], Defs.fmt(land["value"])]), UiW.Glyph.new("time", 16, UiSkin.AMBER), left], 8), who,
			act("Bid", func() -> void: ui.cmd("bid", {"id": id, "amount": ui.rules.next_bid(find.call())}), func() -> float: return float(ui.rules.next_bid(find.call())),
				func() -> String: return "You already lead" if int(find.call()["by"]) == ui.cid else short_of(ui.rules.next_bid(find.call())))], 8))
