extends SceneTree
## Clicking and holding must never become a heavy attack (5.4: holding keeps swinging), and the heavy key always must. Every weapon, 60 and 144 steps a second.
func run(weapon: String, hz: float, down: float, up: float, secs: float, key := "attack") -> Dictionary:
	var f := Fighter.new(1, {"weapon": weapon, "armor": "suit"}); var t := 0.0; var was := false; var n := {"light": 0, "heavy": 0, "at": -1.0}; var act := ""
	while t < secs:
		var on := fmod(t, down + up) < down
		f.stamina = 100.0
		f.step(1.0 / hz, {"move": Vector2.ZERO, "aim": f.pos + Vector2(3, 0), key: on, key + "_hit": on and not was, "guard": false}, {}, Callable())
		was = on; t += 1.0 / hz
		if f.act != act:
			act = f.act
			if Fighter.is_heavy(act):
				n.heavy += 1
				if n.at < 0.0: n.at = t
			elif act.begins_with("swing"): n.light += 1
	return n
func _init() -> void:
	var bad := 0; var least := 999
	for w: String in Gear.WEAPONS:
		for hz in [60.0, 144.0]:
			for down in [0.03, 0.06, 0.1, 0.14, 0.18, 0.22, 0.25]:
				for up in [0.03, 0.06, 0.1, 0.2]:
					var n := run(w, hz, down, up, 6.0)
					least = mini(least, n.light)
					if n.heavy > 0: bad += 1; print("BAD ", w, " ", hz, " click ", down, " gap ", up, " ", n)
			var h := run(w, hz, 9.0, 1.0, 3.0)
			if h.heavy != 0 or h.light < 3: bad += 1; print("BAD hold ", w, " ", h)
			var k := run(w, hz, 9.0, 1.0, 0.9, "heavy")
			if k.heavy != 1 or k.at > 0.1 or k.light != 0: bad += 1; print("BAD heavy key ", w, " ", k)
	print("clicks: ", "all fine" if bad == 0 else "%d wrong" % bad, ", fewest swings in 6 s ", least); quit()
