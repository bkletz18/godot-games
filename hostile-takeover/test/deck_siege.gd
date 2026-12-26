extends "res://test/sim_wins.gd"
## The Iron Hills siege alone, for each class with what it starts with and one mortar, without cards and with four builds: how much do they change?
## godot --headless --path . -s test/deck_siege.gd -- [fights each, 6] [class, - for all] [build, - for all] [first seed, 1]
## The scripted player hits, shoots, parries and rolls. It never casts a spell or an ultimate, so those stacks are left out.
## It checks nothing: the numbers are for whoever tunes the cards.

const BUILDS := {
	"none": [1, {}],
	"early": [1, {"attack": ["zap", "boss"], "parry": ["push", "copy"]}],
	"usual": [2, {"attack": ["cart", "boss", "copy"], "parry": ["heal", "shift", "rotate"], "roll": ["burn", "long", "heavy"]}],
	"strong": [3, {"attack": ["fist", "boss", "gold"], "parry": ["skin", "seed", "key"], "roll": ["actgod", "copy", "time"]}],
	"tank": [3, {"attack": ["slag", "heart", "boss"], "parry": ["shell", "copy", "leave"], "roll": ["heal", "copy", "hat"]}]}

var build := "none"


func _main() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 6
	var first := int(a[3]) if a.size() > 3 else 1
	for klass: String in ["blade", "gun", "blast", "engineer", "medic", "mage"]:
		if a.size() > 1 and a[1] not in ["-", klass]:
			continue
		for b: String in BUILDS:
			if a.size() > 2 and a[2] not in ["-", b]:
				continue
			build = b
			var wins := 0
			var time := 0.0
			var downs := 0
			var left := 0.0
			for i in n:
				var r := siege(first + i, 0, "start", false, klass)
				wins += 1 if r.win else 0
				time += r.time
				downs += r.downs
				left += r.left
			print("%-9s %-7s %d/%d  %4.0f s  down %.1f times  he keeps %3.0f%%" % [klass, b, wins, n, time / n, float(downs) / n, left / n * 100.0])
	quit(0)


func _ready_player(sim: Sim, pid: int) -> void:
	SimDeck.reach(sim, Sim.firm(sim.state, pid), Deck.STEPS.size() - 1)
	var d := SimDeck.book(sim.state.players[pid])
	for slot: String in BUILDS[build][1]:
		d.on[slot] = BUILDS[build][1][slot].map(func(id: String) -> Dictionary: return {"c": sim.new_id(), "id": id, "lv": BUILDS[build][0]})
