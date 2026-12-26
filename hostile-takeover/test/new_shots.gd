extends Node
## What the Engineer, the Medic and the Mage of 6.1 look like at work: a picture of each thing they do.
## xvfb-run -a godot --path . --resolution 1600x900 --fixed-fps 60 res://test/new_shots.tscn -- <folder> [part of a picture's name]

const Six := preload("res://combat/six.gd")
const AT := Vector2(328, 78)
var main: Node
var sim: Sim
var only := ""


func _ready() -> void:
	only = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await frames(20)
	for k: String in ([only] if only in Gear.FAMILIES else ["mage"] if only == "dragon" else ["engineer", "medic", "mage"]):
		main._on_menu("solo", {"name": "Test", "me": "P1", "rivals": 0, "seed": 7, "klass": k, "practice": false, "slot": 3})
		await frames(20)
		for c in main.get_children():
			if c is CanvasLayer and c != main.view.overlay:
				c.visible = false
		sim = main.session.sim
		main.fighter.pos = AT
		var f := Fighter.new(sim.add_player(1, "P2", "", "blade"), Sim.look(sim.state, 2))
		f.pos = AT + Vector2(-3, 1)
		sim.state.fighters[2] = f.to_net()
		await frames(50)
		await call(k)
	get_tree().quit()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(what: String) -> void:
	if only != "" and not only in Gear.FAMILIES and what.find(only) < 0:
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/new_%s.png" % [OS.get_cmdline_user_args()[0], what])


func foe(kind: String, off: Vector2) -> int:
	var id: int = sim.foes.spawn(kind, AT + off, 0)
	var f: Dictionary = sim.state.foes[id]
	f.act = "idle"
	f.hp = 9999.0
	f.max = 9999.0
	sim.foes._mind(id, f).gap = 999.0
	return id


func gone() -> void:
	for id: int in sim.state.foes.keys():
		if sim.state.foes[id].cid == 0:
			sim.state.foes.erase(id)


func line(a: Vector2, b: Vector2, c: Vector2) -> PackedVector2Array:
	return PackedVector2Array([AT + a, AT + b, AT + c])


func engineer() -> void:
	foe("brute", Vector2(6, 0))
	foe("crawler", Vector2(5, 3))
	Six.turret(sim.foes, 1, AT + Vector2(1.5, 1.5))
	await frames(50)
	await shot("turret")
	Six.wire(sim.foes, 1, line(Vector2(3, -3), Vector2(6, 0), Vector2(7, 4)))
	await frames(40)
	await shot("wire")
	Six.mech(sim.foes, 1, {"dir": 0.0}, AT, AT + Vector2(4, 1))
	await frames(40)
	await shot("mech_falls")
	await frames(24)
	await shot("mech_lands")
	await frames(70)
	await shot("mech_fights")
	gone()


func medic() -> void:
	foe("brute", Vector2(4, 0))
	Six.cover(sim.foes, 1, 1, AT)
	Six.cover(sim.foes, 1, 2, AT + Vector2(-3, 1))
	Six.mend(sim.foes, 1, AT, 4.0, 8.0)
	await frames(8)
	await shot("cover")
	await frames(60)
	Six.nobody(sim.foes, 1, AT)
	await frames(14)
	await shot("nobody")
	await frames(60)
	await shot("nobody_later")
	gone()


func mage() -> void:
	if only == "dragon":
		await dragon()
		return
	var a := foe("brute", Vector2(4, 0))
	var b := foe("crawler", Vector2(5.5, 1.5))
	var c := foe("spitter", Vector2(6, -2))
	for id: int in [a, b, c]:
		Six.freeze(sim.foes, id, 1)
	await frames(20)
	await shot("frozen")
	sim.foes.damage(a, 50.0, 1, 0.0, "heavy")
	await frames(6)
	await shot("shatter")
	gone()
	await frames(20)
	foe("brute", Vector2(5, 1))
	foe("crawler", Vector2(8, -2))
	Six.spines(sim.foes, 1, PackedVector2Array([AT + Vector2(2, 2), AT + Vector2(3.6, 1.6), AT + Vector2(5.2, 1.2), AT + Vector2(6.8, 0.4), AT + Vector2(8, -0.8)]))
	await frames(30)
	await shot("spines")
	await frames(60)
	await dragon()


func dragon() -> void:
	if only == "dragon":
		foe("brute", Vector2(5, 1))
		Six.spines(sim.foes, 1, PackedVector2Array([AT + Vector2(2, 2), AT + Vector2(3.6, 1.6), AT + Vector2(5.2, 1.2), AT + Vector2(6.8, 0.4), AT + Vector2(8, -0.8)]))
		await frames(30)
		await shot("dragon_spines")
	Six.dragon(sim.foes, 1, line(Vector2(-4, 3), Vector2(4, 1), Vector2(10, -3)))
	await frames(80)
	await shot("dragon")
	await frames(30)
	await shot("dragon_on")
	gone()
