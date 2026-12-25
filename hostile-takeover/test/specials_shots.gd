extends Node
## Pictures of the special moves of 5.9, of the leaders who carry them and of the Gear page's move slot, taken in the real game with real key presses.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/specials_shots.tscn -- <folder> [page]
## It draws only the moments it keeps, so it takes a few minutes. Nothing is saved: Session.folder is set to the picture folder.
const Specials := preload("res://combat/specials.gd")

var main
var S
var P
var out := ""
var at := Vector2.ZERO                # where the mouse is kept, on the ground
var here := Vector2.ZERO


func draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	get_viewport().disable_3d = not on


func wait(t: float) -> void:
	for i in maxi(1, roundi(t * 60.0)):
		await get_tree().process_frame
		P.hp = P.max_hp
		P.stamina = P.max_stamina
		aim(at)


func press(a: String, on := true) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


func aim(to: Vector2) -> void:
	at = to
	var m := InputEventMouseMotion.new()
	m.position = main.view.world_to_screen(to, 0.0)
	m.global_position = m.position
	Input.parse_input_event(m)
	get_viewport().warp_mouse(m.position)


func shot(name_: String) -> void:
	draw(true)
	for i in 3:                           # the first frames after a pause are not whole yet
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("picture ", name_)
	draw(false)


func empty() -> void:
	S.state.foes.clear()
	S.sim.foes._ai.clear()
	S.state.shots.clear()
	S.state.zones.clear()
	P.pos = here
	P.dir = 0.0
	await wait(0.6)


func still(kind: String, where: Vector2) -> int:
	var id: int = S.sim.foes.spawn(kind, where, 0)
	S.state.foes[id].hp = 900.0
	S.state.foes[id].max = 900.0
	S.state.foes[id].act = "idle"
	S.sim.foes._mind(id, S.state.foes[id]).gap = 99.0
	return id


func heavy(lvl: int) -> void:
	P.built = float(lvl)
	P._built_left = 3.0
	S.sim.foes.add_power(S.my_pid, -9.0)
	S.sim.foes.add_power(S.my_pid, lvl)
	press("heavy")
	await wait(0.05)
	press("heavy", false)


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	Session.folder = out + "/"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": "gun"})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	draw(false)
	var only := OS.get_cmdline_user_args().slice(1)      # "page": just the last three pictures
	var me: Dictionary = S.state.players[S.my_pid]
	S.state.guide_done = true
	here = World.lair("hills") + Vector2(-6.0, 11.0)      # open ground in front of the sleeping Warden
	P.pos = here
	at = here + Vector2(8, 0)
	await wait(1.0)
	me.moves = ["slash", "ricochet"]
	me.move_on = {"sabre": "slash", String(me.gun): "ricochet"}
	if "page" in only:
		await pages(me)
		return
	# Flying slash
	if P.hand == "gun":
		press("swap"); await wait(0.1); press("swap", false); await wait(0.4)
	print("in hand %s, special %s" % [P.hand, P.special()])
	for lvl in [2, 3]:
		await empty()
		for p: Vector2 in [Vector2(4, 0.5), Vector2(7, -0.6)]:
			still("crawler", here + p)
		await wait(0.2)
		await heavy(lvl)
		for i in 90:
			await wait(1.0 / 60.0)
			if not main.view.moves._waves.is_empty() and main.view.moves._waves[0].d > 2.5:
				break
		await shot("slash_%d" % lvl)
		await wait(0.8)
	# Ricochet
	press("swap"); await wait(0.1); press("swap", false); await wait(0.4)
	await empty()
	for p: Vector2 in [Vector2(5, 0), Vector2(8, 3), Vector2(10, -2), Vector2(6, -4)]:
		still("brute", here + p)
	await wait(0.2)
	await heavy(2)
	for i in 60:
		await wait(1.0 / 60.0)
		if S.state.shots.any(func(s: Dictionary) -> bool: return S.sim.foes.shot_info.get(s.id, {}).get("jumps", 9) <= 1):
			break
	await shot("ricochet")
	# Sticky charge
	me.moves = ["slash", "ricochet", "sticky"]
	me.move_on = {String(me.gun): "sticky", "sabre": "slash"}
	await empty()
	still("brute", here + Vector2(6, 0))
	still("crawler", here + Vector2(6.5, 1.8))
	at = here + Vector2(6, 0)
	await wait(0.2)
	await heavy(2)
	await wait(0.9)
	await shot("sticky_stuck")
	for i in 60:
		await wait(1.0 / 60.0)
		if not S.state.zones.any(func(z: Dictionary) -> bool: return z.kind == "charge"):
			break
	await shot("sticky_burst")
	# the leaders
	for m: String in Specials.LEADERS:
		await empty()
		var l: Dictionary = Specials.LEADERS[m]
		var id := still(l.foe, here + Vector2(6, 0))
		S.sim.foes.make_leader(id, m)
		at = here + Vector2(6, 0)
		await wait(0.8)
		var f: Dictionary = S.state.foes[id]
		var h: Foes = S.sim.foes
		h._seq += 1
		f.dir = (P.pos - Vector2(f.x, f.y)).angle()
		f.atk = Attacks.make(l.move, Vector2(f.x, f.y), f.dir, h._seq)
		f.act = "attack"
		f.act_t = 0.0
		h._mind(id, f).at = P.pos
		await wait(f.atk.windup * 0.75)
		await shot("leader_%s_windup" % m)
		for i in 60:
			await wait(1.0 / 60.0)
			if not S.state.shots.is_empty():
				break
		await wait(0.12)
		await shot("leader_%s_move" % m)
		if m == "sticky":
			for i in 60:
				await wait(1.0 / 60.0)
				if S.state.zones.any(func(z: Dictionary) -> bool: return z.kind == "stuck"):
					break
			await wait(0.4)
			await shot("leader_sticky_lies")
	await pages(me)


## The marker, the hunt's line and the Gear page
func pages(me: Dictionary) -> void:
	await empty()
	S.state.companies[S.my_cid].brute_met = true
	me.moves = ["slash", "sticky"]
	me.move_on = {"sabre": "slash"}
	P.pos = S.sim.hq_pos(S.my_cid) + Vector2(0, 6)
	at = P.pos + Vector2(4, 0)
	await wait(0.5)
	S.sim.hid.hunt_lead = {S.my_cid: [0, 0]}
	print("pack: '%s' %s" % [SimHunt.call_pack(S.sim, S.my_cid, S.my_pid), S.state.hunt.get(S.my_cid, {})])
	await wait(0.3)
	await shot("marker")
	S.state.foes.clear()
	S.state.hunt.clear()
	for tab: String in ["melee", "guns"]:
		main.ui.open("gear", tab)
		await wait(0.4)
		var page: UiGear = main.ui._panels["gear"]
		if tab == "melee":
			await shot("gear_weapon")
		page._choosing = true             # what the button "Change" does
		page._redo_soon()
		await wait(0.3)
		if tab == "guns":                 # and one press of a real button, far down the chain: the rules must answer
			var b := page.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return x.has_meta("special"))
			print("buttons to put on: ", b.map(func(x: Node) -> String: return x.get_meta("special")))
			if not b.is_empty():
				b[0].pressed.emit()
				await wait(0.6)
				print("on the gun now: ", me.move_on)
		await wait(0.1)
		await shot("gear_" + tab)
	get_tree().quit()
