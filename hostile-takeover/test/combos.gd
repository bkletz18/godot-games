extends SceneTree
## Every combo, pressed the way a player presses it.

var bad := 0

func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	bad += 0 if yes else 1


## plan: [[seconds, input], ...]. Returns the attacks that happened, in order.
func play(plan: Array, parried := false) -> Array:
	var f := Fighter.new(1, {})
	f.pos = Vector2(50, 50)
	if parried:
		f._parried = 0.0
	var out := []
	var t := 0.0
	var foes := {1: {"kind": "brute", "x": 80.0 if not parried else 52.0, "y": 50.0, "dir": PI, "hp": 9999.0, "max": 9999.0, "cid": 0, "act": "idle", "act_t": 0.0, "atk": {}}}
	for step: Array in plan:
		var first := true
		var left: float = step[0]
		while left > 0.0:
			f.stamina = 100.0
			var i: Dictionary = {"aim": f.pos + Vector2.RIGHT}
			i.merge(step[1])
			for k: String in ["attack_hit", "roll_hit", "heavy_hit"]:
				if not first:
					i.erase(k)
			f.step(1.0 / 60.0, i, foes, func(_p: Vector2) -> bool: return false)
			first = false
			if (Fighter.SWINGS.has(f.act) or f.act == "own") and (out.is_empty() or out[-1] != f.act):
				out.append(f.act)
			left -= 1.0 / 60.0
			t += 1.0 / 60.0
	return out + [f]


func _init() -> void:
	var tap := [0.1, {"attack": true, "attack_hit": true}]
	var hold := [0.9, {"heavy": true, "heavy_hit": true}]      # 5.4: the heavy attack has its own key
	var keep := [1.5, {"attack": true, "attack_hit": true}]
	var gap := [0.36, {}]
	ok(play([tap, gap, tap, gap, tap, gap]).slice(0, 3) == ["swing1", "swing2", "swing3"], "three clicks")
	# 6.3: the heavy key gives the weapon's own attack, also in the middle of a combo (it was an uppercut or a finisher there)
	ok(play([hold]).slice(0, -1) == ["own"], "heavy key: the weapon's own heavy")
	var r := play([tap, gap, hold])
	ok(r.slice(0, -1) == ["swing1", "own"], "click, heavy: the same %s" % [r.slice(0, -1)])
	r = play([tap, gap, tap, gap, hold])
	ok(r.slice(0, -1) == ["swing1", "swing2", "own"], "click, click, heavy: the same %s" % [r.slice(0, -1)])
	r = play([keep])
	ok(r.slice(0, 3) == ["swing1", "swing2", "swing3"] and not "heavy" in r, "hold the click: the combo goes on by itself %s" % [r.slice(0, -1)])
	r = play([[0.6, {"roll_hit": true, "move": Vector2.RIGHT}], tap, gap, tap, gap])
	ok(r.slice(0, 2) == ["rush", "swing2"], "roll, click, click: rush and on into the combo %s" % [r.slice(0, -1)])
	r = play([tap, gap, tap, gap, tap, gap], true)
	ok(r.slice(0, 3) == ["counter", "swing2", "swing3"], "parry, click: one counter, then the combo %s" % [r.slice(0, -1)])
	ok(r[-1].chain == 3, "three hits, chain of %d" % r[-1].chain)
	r = play([[1.2, {"move": Vector2.RIGHT}], tap, gap])
	ok("rush" in r or r.size() == 1 or r[0] == "swing1", "out of a run: %s" % [r.slice(0, -1)])
	print("combos: ", "all fine" if bad == 0 else "%d wrong" % bad)
	quit(bad)
