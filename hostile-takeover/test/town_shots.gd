extends Node
## Pictures of the town: the square, everybody who works there and their pages.
## xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 60 res://test/town_shots.tscn -- <folder> [part of a picture's name]

var main: Node
var sim: Sim
var only := ""


func _ready() -> void:
	only = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	main._on_menu("solo", {"name": "Test", "me": "Ann", "rivals": 0, "seed": 7, "klass": "blade", "practice": false, "slot": 3})
	await frames(30)
	sim = main.session.sim
	var c: Dictionary = sim.state.companies[1]
	c.cash = 24000.0
	for g: String in ["steel", "coal", "essence", "voidglass", "fuel", "bread", "pizza", "coal"]:
		c.stock[g] = 30
	sim.state.bases.depot.held = "ours"
	main.fighter.pos = SimRift.gate() + Vector2(0, 4)
	await frames(40)
	await shot("portal")
	main.ui.open("portal", "town")
	await frames(20)
	await shot("portal_page")
	print("enter: '", sim.command(1, "town", {"do": "enter"}), "'")
	await frames(90)
	var bo := Fighter.new(sim.add_player(1, "Bo", "", "gun"), Sim.look(sim.state, 2))
	bo.pos = Town.spot("merchant") + Vector2(-1.5, 2.5)
	sim.state.fighters[2] = bo.to_net()
	await frames(20)
	await shot("arrive")
	var it := Gear.roll_item(sim._rng, 2, "", ["blade"])
	it.id = 900
	c.items.append(it)
	for who: String in ["merchant", "doctor", "smith", "pawn", "notary", "chef", "gate"]:
		main.fighter.pos = Town.spot(who) + Vector2(0.6, 2.4)
		await frames(60)
		await shot("at_" + who)
		if who != "gate":
			main.ui.toggle("town")
			await frames(15)
			await shot("page_" + who)
			if who in ["merchant", "smith", "pawn"]:
				print("accept: '", sim.command(1, "town", {"do": "accept", "id": {"merchant": "bills", "smith": "steel", "pawn": "brutes"}[who]}), "'")
				await frames(15)
				main.ui._panels["town"].tab = "quests"
				main.ui._panels["town"].redo()
				await frames(5)
				await shot("quests_" + who)
			main.ui.close_panel(main.ui._panels["town"])
	main.fighter.pos = Town.spot("smith") + Vector2(0.6, 2.4)
	c.stock.steel = 60
	c.stock.coal = 40
	await frames(30)
	print("deliver: '", sim.command(1, "town", {"do": "deliver", "id": "steel"}), "'")
	await frames(30)
	await shot("reward")
	main.fighter.pos = Town.mid() + Vector2(4, 13)
	await frames(60)
	await shot("south")
	main.fighter.pos = Town.spot("gate")
	await frames(20)
	sim.command(1, "town", {"do": "leave"})
	await frames(90)
	await shot("home")
	main.ui.open("gear", "melee")
	await frames(10)
	main.ui._panels["gear"].pick["melee"] = Town.WEAPON.blade
	main.ui._panels["gear"].redo()
	await frames(10)
	await shot("gear")
	get_tree().quit()


func frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false          # nobody looks while time passes. Needs --fixed-fps
	for i in n:
		if i == n - 5:
			RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true


func shot(what: String) -> void:
	if only != "" and what.find(only) < 0:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/town_%s.png" % [OS.get_cmdline_user_args()[0], what])
	print("saved ", what)
