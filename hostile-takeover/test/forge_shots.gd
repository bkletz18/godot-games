extends "res://test/town_shots.gd"
## Pictures of the forge in a real game: the blacksmith in the town, their page, the hammer, and what the abilities look like in a fight.
## xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 60 res://test/forge_shots.tscn -- <folder> [part of a picture's name]


func _ready() -> void:
	only = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	main._on_menu("solo", {"name": "Test", "me": "Ann", "rivals": 0, "seed": 7, "klass": "blade", "practice": false, "slot": 3})
	await frames(30)
	sim = main.session.sim
	var c: Dictionary = sim.state.companies[1]
	c.cash = 60000.0
	for g: String in ["steel", "parts", "fuel", "crystal", "essence", "voidglass"]:
		c.stock[g] = 80
	c.owned_gear.append_array(["edge", "spear", "cards"])
	c.items = [{"id": 501, "base": "edge", "tier": 3, "traits": ["vampiric", "leveraged", "catered"]}]
	sim.state.bases.depot.held = "ours"
	sim.state.players[1]["mastery"] = {"sabre": [2, 1], "spear": [0, 11], "edge": [3, 0]}
	main.fighter.pos = SimRift.gate() + Vector2(0, 4)
	await frames(40)
	sim.command(1, "town", {"do": "enter"})
	await frames(90)
	main.fighter.pos = Town.spot("smith") + Vector2(0.6, 2.4)
	await frames(60)
	await shot("forge_smith")
	main.ui.toggle("town")
	await frames(15)
	await shot("forge_talk")
	main.ui.open("forge")
	await frames(15)
	await shot("forge_own")
	main.ui._panels.forge.tab = "forge"
	for a: String in ["bleed", "bleed", "bleed", "burn", "burn"]:
		c.stock.merge({"steel": 40, "fuel": 40, "parts": 40}, true)      # storage holds no more than this at the start
		var r := sim.command(1, "forge", {"id": "sabre", "ability": a})
		if r != "":
			print("FAIL ", a, ": ", r)
	await frames(15)
	await shot("forge_page")
	main.ui.close_panel(main.ui._panels.forge)
	await frames(60)
	c.stock.fuel = 40
	sim.command(1, "forge", {"id": "sabre", "ability": "burn"})
	await frames(24)
	await shot("forge_hammer")
	c.forged.sabre = {"stun": 3, "burn": 3}
	sim.state.players[1].mastery = {"sabre": [3, 0]}
	main.fighter.pos = Town.spot("gate")
	await frames(20)
	sim.command(1, "town", {"do": "leave"})
	await frames(90)
	var here: Vector2 = main.fighter.pos
	var ids := []
	for at: Vector2 in [Vector2(2.4, 0.4), Vector2(3.2, -1.2), Vector2(3.0, 2.0)]:
		ids.append(sim.foes.spawn("brute", here + at))
	await frames(30)
	sim.foes.damage(ids[0], 30.0, 1, 0.0, "heavy", {"item": "sabre", "lvl": 0})      # the dash cut it: the next swing lands twice, on everybody beside it too
	await frames(20)
	sim.foes.damage(ids[0], 40.0, 1, 0.0, "melee")
	await frames(16)
	await shot("forge_fight")
	await frames(60)                        # the banner goes by the clock on the wall, so not long after it
	sim.emit_event({"kind": "mastery", "pid": 1, "cid": 1, "id": "sabre", "rank": 3, "at": main.fighter.pos})
	await frames(5)
	await shot("forge_mastered")
	get_tree().quit()
