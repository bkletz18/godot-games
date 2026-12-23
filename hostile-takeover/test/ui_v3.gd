class_name UiV3State
extends RefCounted
## Hand-made version 3 state for the menu tests, so they don't have to play for an hour first.

static func fill(s: Dictionary, cid: int) -> void:
	var c: Dictionary = s.companies[cid]
	var t: float = s.t
	c.merge({"chapter": 1, "beaten": [], "jobs": 1, "depth": 3, "rift_trips": 2, "gun_item": 0, "item": 71, "feud": {3: t + 154.0}}, true)
	c.items = [item(71, "sabre", 1, ["inflammatory", "rearming"]), item(72, "hammer", 3, ["echoing", "leveraged", "terminating"]), item(73, "pistol", 0, ["frozen"]), item(74, "rail", 2, ["targeted", "predatory"]), item(75, "daggers", 0, ["renewable"])]
	for g: String in ["essence", "voidglass", "heartstone"]:
		c.stock[g] = {"essence": 22, "voidglass": 3, "heartstone": 1}[g]
	var i := 0
	for o: int in s.companies:
		if o != cid:
			s.companies[o].grudge = {cid: [10.0, 85.0, 45.0, 20.0][i % 4]}
			i += 1
	c.mail = [
		mail(1, t - 1400.0, "board", "Welcome aboard", "You have a desk, a pipe and our full confidence, in that order.", true),
		mail(2, t - 700.0, "bank", "A word about your balance", "We noticed it. We would like to notice more of it.", true),
		mail(3, t - 200.0, "rival:3", "Those shares", "You bought into my company without so much as a fruit basket. Sell them back and we forget this happened. Keep them and I will remember it for both of us.", false, [{"id": "sell", "text": "Sell them back at today's price"}, {"id": "keep", "text": "Keep them. Send a fruit basket"}]),
		mail(4, t - 20.0, "assistant", "Your 3 o'clock", "Your 3 o'clock is a brute. I told it you were in a meeting. It is now in the meeting.", false)]
	i = 0
	for bid: int in s.builds:
		var b: Dictionary = s.builds[bid]
		if b.cid == cid and b.kind in ["drill", "farm", "refinery"]:
			b.load = {"iron_ore": 34, "coal": 12} if b.kind == "drill" else ({"wheat": 18} if b.kind == "farm" else {"steel": 9})
			if i == 0:
				s.trucks[501] = {"cid": cid, "x": 30.0, "y": 30.0, "dir": 0.0, "load": {}, "to": bid, "state": "go"}
			i += 1
	s.trucks[502] = {"cid": cid, "x": 30.0, "y": 30.0, "dir": 0.0, "load": {}, "to": 0, "state": "idle"}


static func item(id: int, base: String, tier: int, traits: Array) -> Dictionary:
	return {"id": id, "base": base, "tier": tier, "traits": traits}


static func mail(id: int, t: float, from: String, subject: String, text: String, read: bool, choices := []) -> Dictionary:
	return {"id": id, "t": t, "from": from, "subject": subject, "text": text, "read": read, "choices": choices, "chosen": ""}


static func rift(s: Dictionary, cid: int, phase: String, depth := 2) -> void:
	s.rift = {"seed": 5, "depth": depth, "phase": phase, "left": 7 if phase == "fight" else 0, "party": [cid, 3], "bag": {cid: {"essence": 14, "voidglass": 3}}, "items": {cid: [item(80, "ripper", 2, ["compounding", "terminating"])]}, "t0": s.t,
		"ends": s.t + 71.0, "chests": [{"x": 96.0, "y": 184.0, "open": phase == "choose"}]}
