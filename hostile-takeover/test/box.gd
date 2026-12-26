extends SceneTree
## The mystery box after a boss (sim/box.gd) and the things it leaves with a player (data/boons.gd).
## godot --headless --path . -s test/box.gd

var bad := 0


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	bad += 0 if yes else 1


func _init() -> void:
	_boons()
	print("box: ", "all fine" if bad == 0 else "%d FAILED" % bad)
	quit(1 if bad else 0)


func _look(boons: Array, more := {}) -> Dictionary:
	var l := {"cid": 1, "weapon": "sabre", "armor": "suit", "gun": "pistol", "spells": ["bolt", "frost", "chain", "heal"], "kit": [], "klass": "blade", "skills": {}, "hone": {}, "boons": boons}
	l.merge(more, true)
	return l


func _all(from: Dictionary) -> Array:
	return from.keys().map(func(id: String) -> Dictionary: return {"from": "box", "id": id, "tier": from[id].tier})


func _boons() -> void:
	var fine := true
	var tiers := {}
	for id: String in Boons.BOX:
		var d: Dictionary = Boons.BOX[id]
		tiers[d.tier] = int(tiers.get(d.tier, 0)) + 1
		fine = fine and d.add.keys().all(func(k: String) -> bool: return Boons.MOST.has(k)) and Art.tex(d.icon) != null and ResourceLoader.exists("res://assets/art/%s.png" % d.icon)
	ok(fine, "every item has a picture and only gives what has a ceiling")
	ok(tiers.size() == Boons.TIERS.size(), "there is something in each of the six tiers: %s" % tiers)
	var p := {}
	ok(Boons.give(p, "box", "mug", 0) and not Boons.give(p, "box", "mug", 0) and not Boons.give(p, "box", "nonsense", 0) and p.boons.size() == 1 and Boons.has(p, "mug"), "each thing counts once, and nonsense not at all")
	var all := {"boons": _all(Boons.BOX)}
	fine = true
	for what: String in Boons.MOST:
		fine = fine and absf(Boons.stat(all, what)) <= absf(Boons.MOST[what]) + 0.001
	ok(fine and is_equal_approx(Boons.stat(all, "melee"), 0.4) and Boons.used(all, "melee") == 1.0 and not Boons.gains(all, {"melee": 0.1}), "with everything at once nothing goes past its ceiling, and a shop can ask")
	# a fighter
	var a := Fighter.new(1, _look([], {"skills": {"health": 2}}))
	var b := Fighter.new(1, _look([{"from": "box", "id": "belt", "tier": 1}, {"from": "box", "id": "vest", "tier": 3}], {"skills": {"health": 2}}))
	ok(is_equal_approx(b.max_hp - a.max_hp, 37.0), "health from skills and from boons is one sum")
	b.set_gear({"kit": []})
	ok(is_equal_approx(b.max_hp - a.max_hp, 37.0), "and it stays when only the kit changes")
	a.hp = 50.0
	b.hp = 50.0
	a._harm(20.0, 0, {}, [])
	b._harm(20.0, 0, {}, [])
	ok(is_equal_approx((50.0 - b.hp) / (50.0 - a.hp), 0.88), "the vest takes 12% off a blow")
	var c := Fighter.new(1, _look([{"from": "box", "id": "parachute", "tier": 5}]))
	c._harm(9999.0, 0, {}, [])
	ok(not c.down and is_equal_approx(c.hp, c.max_hp * Boons.SECOND_HP), "the parachute catches a killing blow")
	c._harm(9999.0, 0, {}, [])
	ok(c.down, "but not the next one")
