extends Node
## The same moments of a fight in each of the view's colour looks, frozen, to compare them.
## xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 60 res://test/colour_shots.tscn -- <folder> <scenes: warden,foreman,repo,board,people,depot,home> [looks: now,ink,boss]
const Raid := preload("res://sim/raid.gd")
var main: Node
var view: WorldView
var state: Dictionary
var net: Dictionary
var out := ""
var looks: PackedStringArray


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	looks = (a[2] if a.size() > 2 else "now,ink,boss").split(",")
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "high"
	Settings.changes += 1
	get_viewport().disable_3d = true
	for i in 20: await get_tree().process_frame
	seed(1)
	main._on_menu("solo", {"name": "Test", "ceo": "", "klass": "blade", "rivals": 0, "seed": 7})
	for i in 20: await get_tree().process_frame
	for c in main.get_children():
		if c is CanvasLayer: c.visible = false
	view = main.view
	state = main.session.sim.state
	var b := Raid.base(state)
	main.set_process(false)
	main.set_physics_process(false)
	main.set_process_input(false)
	main.set_process_unhandled_input(false)
	main.session.set_physics_process(false)
	main.session.set_process(false)
	net = main.fighter.to_net()
	var home := Vector2(net.x, net.y)
	var lair := World.lair("hills")
	var gate: Vector2 = SimRift.gate()
	for id: String in a[1].split(","):
		state.foes.clear()
		state.boss = 0
		state.boss_kind = ""
		var at := lair + Vector2(-3.4, 2.4)
		match id:
			"warden":
				_boss("warden", lair, Attacks.make("quake", lair, PI * 0.5, 1))
			"wardenrest":
				_boss("warden", lair, {})
			"foreman", "repo", "board":
				var mid := gate + Vector2(0, 14)
				at = mid + Vector2(-3.4, 2.4)
				_boss(id, mid, {})
			"people":
				at = lair + Vector2(0, 3)
				var n := 0
				for q: Array in [["guard", -5, -2], ["guard", 4, 3], ["thug", -2.5, -3.5], ["thug", 6, -1], ["enforcer", 2, -4], ["enforcer", -6, 3]]:
					_foe(9100 + n, q[0], at + Vector2(q[1], q[2]), {})
					n += 1
			"depot":
				var o := Raid.out_way(b)
				at = Raid.at_of(b, 14) + o * 7.0
				for i in 4:
					_foe(9100 + i, ["guard", "guard", "crawler", "brute"][i], at - o * (5.0 + i % 2) + o.orthogonal() * (i * 3.4 - 5.0), {})
			"home":
				at = home + Vector2(4, 1)
		for l in looks:
			view.set_look(l)
			await _settle(at)
			get_viewport().disable_3d = false
			for i in 3:
				_run(0.02, 0.02)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, id, l])
			get_viewport().disable_3d = true
			print("shot ", id, " ", l, " ", Time.get_ticks_msec())
	get_tree().quit()


func _foe(fid: int, kind: String, at: Vector2, atk: Dictionary) -> void:
	state.foes[fid] = {"kind": kind, "x": at.x, "y": at.y, "dir": PI * 0.5 + 0.3 * sin(fid), "hp": 90.0, "max": 100.0, "posture": 0.0, "cid": 0, "act": "attack" if atk else "idle", "act_t": 0.5, "atk": atk, "stag": 0.0, "slow": 0.0, "phase": 1}


func _boss(kind: String, at: Vector2, atk: Dictionary) -> void:
	_foe(id_of(kind), kind, at, atk)
	state.boss = id_of(kind)
	state.boss_kind = kind


func _run(seconds: float, step: float) -> void:
	for i in maxi(1, roundi(seconds / step)):
		view.set_local_fighter(net)
		view.show_state(state, step)


func _settle(at: Vector2) -> void:
	net.x = at.x
	net.y = at.y
	net.act = "idle"
	net.dir = -0.5
	_run(4.0, 0.1)
	for i in 40:
		_run(0.05, 0.05)
		await get_tree().process_frame
		if i > 2 and view.terrain.waiting() == 0: break


func id_of(kind: String) -> int:
	return 9001 + ["warden", "foreman", "repo", "board"].find(kind)
