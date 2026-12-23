extends SceneTree
## Rivals growing side by side, and the slowest steps. godot --headless -s test/sim_spike.gd
func _init() -> void:
	var sim := Sim.new(9)
	for i in 8: sim.add_company("", true, Defs.CEOS.keys()[i % 3])
	var worst := []
	for i in 30 * 60 * 30:
		var n := {}
		for c in sim.state.companies: n[c] = sim.hid.brain.get(c, {}).get("turn", 0)
		var t := Time.get_ticks_usec(); sim.step(1/30.0); t = Time.get_ticks_usec() - t
		var who := 0
		for c in n: if sim.hid.brain.get(c, {}).get("turn", 0) != n[c]: who = c
		worst.append([t, i, who, sim.state.foes.size()])
		sim.drain_events()
		if i % 9000 == 0 or i in [3600, 10800]: print("min %d worth/cash " % (i / 1800), sim.state.companies.values().map(func(c): return "%d/%d +%d" % [c.worth, c.cash, c.profit]))
	worst.sort_custom(func(a, b): return a[0] > b[0])
	print("worst [us, step, rival thinking, foes]: ", worst.slice(0, 8))
	print("over 16 ms: ", worst.filter(func(x): return x[0] > 16000).size(), " over 8 ms: ", worst.filter(func(x): return x[0] > 8000).size(), " of ", worst.size())
	quit()
