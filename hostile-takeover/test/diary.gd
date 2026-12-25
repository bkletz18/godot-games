extends SceneTree
## The run diary (sim/diary.gd): steps, falls, quiet spells, the text, and that a save keeps it. godot --headless --path . -s test/diary.gd
var bad := 0

func ok(yes: bool, what: String) -> void:
	print("ok     " if yes else "FAILED ", what)
	bad += 0 if yes else 1

func _init() -> void:
	var sim := Sim.new(5)
	sim.set_mode("together")
	var cid := sim.add_company("Acme", false, "")
	var a := sim.add_player(cid, "Ann", "", "blade")
	var b := sim.add_player(cid, "Bob", "", "gun")
	var at := sim.hq_pos(cid)
	var body := {"x": at.x, "y": at.y + 5.0, "dir": 0.0, "hp": 100.0, "max": 100.0, "sta": 100.0, "mana": 0.0, "act_t": 0.0, "shield": 0.0, "act": "idle", "weapon": "pipe", "gun": "", "armor": "", "down": false}
	sim.state.fighters[a] = body.duplicate()
	sim.state.fighters[b] = body.duplicate()
	for i in 30 * 40:
		sim.state.fighters[a].act = "swing1" if i / 30 % 5 == 0 else "idle"
		sim.state.fighters[b].down = i >= 300 and i < 360
		sim.step(1.0 / 30.0)
	sim.command(b, "ping", {"at": [at.x, at.y]})
	var r := Sim.Diary.report(sim)
	print(r)
	ok(r.who[0][2] < 6.0 and r.who[0][1] == 0, "Ann hits every five seconds: never quiet for long")
	ok(r.who[1][1] == 1 and absf(r.who[1][2] - 40.0) < 1.5, "Bob fell once and did nothing for 40 seconds")
	ok(r.steps.is_empty(), "no step reached")
	Sim.Raid.take(sim)
	sim.emit_event({"kind": "base", "what": "won"})
	var again := Sim.new(5)
	var kept := again.from_save(JSON.parse_string(JSON.stringify(sim.to_save())))
	print(kept, Sim.Diary.report(again))
	ok(kept and Sim.Diary.of(again).marks.has("depot") and Sim.Diary.report(again).who.size() == 2 and Sim.Diary.report(again).who[1][1] == 1, "a save keeps it")
	var e := {"kind": "siege", "what": "won", "text": ""}
	Sim.Diary.saw(sim, e)
	ok(e.has("run") and e.run.steps.size() == 3 and e.run.steps[2][0] == "Warden fell", "the victory carries the run")
	print(Sim.Diary.text(sim))
	print("diary: all fine" if bad == 0 else "%d failed" % bad)
	quit(bad)
