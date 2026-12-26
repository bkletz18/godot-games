extends Node
## Every card that does something by itself, set off in the real game next to five creatures: three pictures of each (at once, a moment later, near the end).
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 60 res://test/deck_film.tscn -- <folder> [card,card]
## Nothing is saved: Session.folder is set to the picture folder.
const WHEN := {"fist": [0.25, 0.55, 1.0], "wyrm": [0.3, 0.6, 0.9], "golem": [0.5, 1.5, 3.5], "mother": [0.5, 1.5, 3.5], "crow": [0.3, 1.2, 2.6], "dust": [0.4, 2.0, 5.0], "turret": [0.6, 1.4, 3.0], "seed": [0.5, 2.0, 3.6]}
var main
var S
var P
var here := Vector2.ZERO
var ids := []
var spots := [Vector2(2.6, 0), Vector2(4.5, -2.0), Vector2(5.0, 1.8), Vector2(7.5, -0.4), Vector2(1.5, 2.8)]


func wait(t: float) -> void:
	for i in maxi(1, roundi(t * 60.0)):
		await get_tree().process_frame
		P.hp = P.max_hp * 0.7
		P.pos = here
		var m := InputEventMouseMotion.new()
		m.position = main.view.world_to_screen(here + Vector2(4, 0), 0.0)
		m.global_position = m.position
		Input.parse_input_event(m)


func shot(to: String) -> void:
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	for i in 2:
		await wait(0.0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().get_region(Rect2i(240, 60, 960, 540)).save_jpg(to, 0.9)
	RenderingServer.render_loop_enabled = false
	get_viewport().disable_3d = true


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out := a[0]
	Session.folder = out + "/"
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps: only the pictures are drawn, the game runs on
	get_viewport().disable_3d = true
	main = load("res://main.tscn").instantiate()
	add_child(main)
	Settings._all.quality = "medium"
	Settings.changes += 1
	for i in 24: await get_tree().process_frame
	S = main.session
	main._on_menu("solo", {"name": "Bletz Holdings", "me": "Dana", "ceo": "engineer", "seed": 7, "klass": "blade"})
	for i in 30: await get_tree().process_frame
	P = main.fighter
	var st: Dictionary = S.state
	here = World.lair("hills") + Vector2(-58.0, 0.0)
	for dy: float in [0.0, 5.0, -5.0, 10.0, -10.0, 15.0, -15.0]:
		var free := true
		for x in range(-6, 14, 2):
			for side: float in [-4.0, 0.0, 4.0]:
				free = free and not S.sim.foes.blocked(World.lair("hills") + Vector2(-58.0 + x, dy + side))
		if free:
			here.y += dy
			break
	await wait(1.5)
	var pid: int = st.players.keys()[0]
	var only := a[1].split(",") if a.size() > 1 else PackedStringArray()
	for id: String in Deck.CARDS:
		if not Deck.is_effect(id) or not only.is_empty() and not only.has(id):
			continue
		for old: int in st.foes.keys():
			st.foes.erase(old)
		ids.clear()
		st.zones.clear()
		S.sim.foes.deck = DeckFx.fresh()
		for s: Vector2 in spots:
			var fid: int = S.sim.foes.spawn("crawler", here + s, 0)
			st.foes[fid].hp = 400.0
			st.foes[fid].max = 400.0
			S.sim.foes._mind(fid, st.foes[fid]).gap = 999.0
			ids.append(fid)
		await wait(0.5)
		var d: Dictionary = st.players[pid].deck
		d.on = {"attack": [{"c": 1, "id": id, "lv": 1}]}
		DeckFx.used(S.sim.foes, pid, "attack", here + spots[0], 0.0, ids[0])
		var t := 0.0
		var i := 0
		for when: float in WHEN.get(id, [0.12, 0.45, 1.3]):
			await wait(when - t)
			t = when
			i += 1
			await shot("%s/%s_%d.jpg" % [out, id, i])
		await wait(1.0)
	get_tree().quit()
