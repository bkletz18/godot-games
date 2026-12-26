extends "res://test/speed.gd"
## The busiest places while they are played, one line for each second: the town, the ballroom of the ore depot, and a siege with six fighters.
## godot --path . --resolution 3440x1440 -s test/busy.gd -- [quality, high] [frame limit, 0] [world sharpness, 0 = auto] [folder for pictures] [places, as town,siege]
## The five team mates are there with everything the picture needs of them (body, blows, one ultimate every few seconds), but nobody plays them: what five
## more computers send over the internet is not in these numbers.

const Raid := preload("res://sim/raid.gd")
const WHAT := {"gun": "storm", "blast": "carpet", "engineer": "mech", "medic": "nobody", "mage": "dragon"}
var mates := {}


func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var only := a[4].split(",") if a.size() > 4 else PackedStringArray(["town", "ballroom", "siege"])
	await _begin(a)
	for id: String in only:
		await call("_" + id)
		if a.size() > 3 and a[3] != "-":
			root.get_texture().get_image().save_jpg("%s/busy_%s.jpg" % [a[3], id], 0.9)
	_end()


func _town() -> void:
	SimTown.unlock(main.session.sim)
	main.fighter.warp(Town.spot("door"))
	await create_timer(3.0).timeout
	await _part("town", 16, 0)


func _ballroom() -> void:
	var sim: Sim = main.session.sim
	var b := Raid.base(sim.state)
	for i: int in [14, Raid.FRONT, 11]:
		Raid._lose(sim, b, i, 9999.0, main.session.my_pid, "melee")
	main.fighter.warp(Raid.Halls.spot(Vector2(32.0, 25.0)))
	await create_timer(3.0).timeout
	await _part("ballroom", 20, 8)


func _siege() -> void:
	var sim: Sim = main.session.sim
	var st: Dictionary = sim.state
	var at := World.lair("hills")
	main.fighter.warp(at + Vector2(0.0, 9.0))
	st["files"] = {}
	for f: int in st.foes.keys():         # who followed from the last place
		if int(st.foes[f].get("cid", 0)) == 0 and st.foes[f].kind != "warden":
			st.foes.erase(f)
	for k: String in WHAT:
		var pid := sim.add_player(main.ui.cid, "P%d" % (mates.size() + 2), "", k)
		var f := Fighter.new(pid, Sim.look(st, pid))
		f.pos = at + Vector2.from_angle(mates.size() * 1.25) * 8.0
		st.fighters[pid] = f.to_net()
		mates[pid] = k
	await create_timer(2.0).timeout
	var no: String = sim.command(main.ui.pid, "siege", {"do": "start"})
	print("PLAY siege: ", "started" if no == "" else no, ", players ", st.fighters.size())
	await create_timer(3.0).timeout
	await _part("siege", 36, 14)
	print("PLAY siege at the end: phase ", st.get("siege", {}).get("phase", "none"), ", from the lair ", roundi(main.fighter.pos.distance_to(at)), " m")


## Only the fight that showed the slow state most
func _hills() -> void:
	main.fighter.warp(World.lair("hills") + Vector2(-40.0, 0.0))
	await create_timer(2.0).timeout
	await _part("hills", 30, 12)


## Every half second of a part: the five go round the boss, hit, and one after the other fire their ultimate
func _also(i: int) -> void:
	if mates.is_empty():
		return
	var sim: Sim = main.session.sim
	var st: Dictionary = sim.state
	var boss: Dictionary = st.foes.get(int(st.get("boss", 0)), {})
	var mid := World.lair("hills") if boss.is_empty() else Vector2(boss.x, boss.y)
	if not boss.is_empty():
		boss.hp = maxf(boss.hp, boss.max * 0.4)      # he hardens and calls his packs, but never falls
	if main.fighter.pos.distance_to(mid) > 11.0:      # stays with the others, so all six are in the picture
		main.fighter.warp(mid + (main.fighter.pos - mid).normalized() * 7.0)
	var n := 0
	for pid: int in mates:
		var f: Dictionary = st.fighters[pid]
		var to := mid + Vector2.from_angle(n * 1.25 + i * 0.12) * 6.0
		f.merge({"x": to.x, "y": to.y, "dir": (mid - to).angle(), "hp": f.max, "down": false, "act": "attack" if (i + n) % 2 == 0 else "walk", "act_t": 0.0}, true)
		if i % 10 == n * 2:
			sim.foes.ult_end.erase(pid)
			sim.foes.mv.bars[pid] = [float(Fighter.BARS), sim.foes.t]
			var line := PackedVector2Array([to, mid, mid + (mid - to)])
			sim.fighter_event(pid, {"kind": "move", "what": WHAT[mates[pid]], "to": mid, "pts": line})
		n += 1
