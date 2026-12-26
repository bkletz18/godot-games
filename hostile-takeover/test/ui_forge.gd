extends "res://test/ui_look.gd"
## 6.3: the blacksmith's page: plain and found weapons, a trait that makes room, a magic item, taking an ability off, and what the Gear page says of it.
## Its buttons are pressed with a real mouse and the real rules answer. Pictures at each size.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 --fixed-fps 60 res://test/ui_forge.tscn -- <folder> [sizes]


## Nothing is drawn while it waits, only for the pictures: without a graphics card that takes most of the time. Needs --fixed-fps
func frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	await super(n)


func shot(name_: String) -> void:
	await frames(4)
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name_])


func title_pages() -> void:
	pass


func pick(a: String) -> bool:
	var page: UiPanel = ui._panels.forge
	for l: Control in page.body.find_children("*", "PanelContainer", true, false):
		if l.get_meta("ability", "") == a:
			page.scroll.ensure_control_visible(l)
			await frames(2)
			await click(l.get_global_rect().get_center())
			await frames(5)
			return page.ability == a
	return false


## Presses the button with this word on the open page
func press(word: String) -> bool:
	var page: UiPanel = ui._panels.forge
	for b: Button in page.find_children("*", "Button", true, false):
		var t := b.text
		for l: Label in b.find_children("*", "Label", true, false):
			t += l.text
		if b.is_visible_in_tree() and t.begins_with(word) and not b.disabled:
			if page.scroll.is_ancestor_of(b):
				page.scroll.ensure_control_visible(b)
				await frames(2)
			await click(b.get_global_rect().get_center())
			await frames(5)
			return true
	return false


func fits(what: String) -> void:
	var page: UiPanel = ui._panels.forge
	await frames(6)
	whole(what, page)
	ok(page.get_global_rect().end.y <= ui.size.y + 1.0 and page.scroll.size.y >= 76.0, "%s: it fits the screen, and the list has %d high" % [what, page.scroll.size.y])
	await shot(what.replace(" ", "_"))


func game_pages() -> void:
	var c: Dictionary = st.companies[cid]
	var p: Dictionary = st.players[pid]
	st.guide_done = true
	ui.goals.hidden = true
	c.cash = 60000.0
	for g: String in ["steel", "parts", "fuel", "crystal", "essence", "voidglass"]:
		c.stock[g] = 60
	c.owned_gear = ["pipe", "suit", "sabre", "scales", "edge", "spear", "cards"]
	c.items = [{"id": 501, "base": "edge", "tier": 3, "traits": ["vampiric", "leveraged", "catered"]}, {"id": 502, "base": "sabre", "tier": 0, "traits": ["renewable"]}]
	c.forged = {}
	p["mastery"] = {"sabre": [1, 12], "edge": [3, 0]}
	p.merge({"klass": "blade", "weapon": "sabre", "gun": "scales", "item": 0, "gun_item": 0}, true)
	st.fighters[pid] = net
	net.down = false
	st.town.open = true
	net.x = Town.spot("smith").x + 1.0
	net.y = Town.spot("smith").y + 1.5
	ui.show_fighter(net)
	var said := []
	ui.send = func(what: String, args: Dictionary) -> void:
		var r := sim.command(pid, what, args)
		said.append([what, r])
		ui.show_reply(r)
	while ui.right_click():
		pass
	ui.open("forge")
	var page: UiPanel = ui._panels.forge
	await frames(10)
	ok(page.visible and page.item == "sabre" and page.found == 0, "it opens with the weapon in your hand on the anvil")
	await fits("f0 own")
	ok(page.body.find_children("*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("rank")).size() == 3 and page.foot.get_child_count() == 0, "it begins with what only this weapon can do, in three ranks")
	ok(await press("Forge onto it") and page.tab == "forge", "the other tab is what money buys")
	await fits("f1 plain")
	ok(await press("Forge it on") and c.forged.get("sabre") == {"bleed": 1}, "one click forges Bleed on the sabre %s" % [said])
	ok(await press("Make it level 2") and await press("Make it level 3") and c.forged.sabre.bleed == 3, "and two more make it level 3")
	ok(await pick("stun") and await press("Forge it on") and c.forged.sabre == {"bleed": 3, "stun": 1}, "then Stun")
	await fits("f2 forged")
	ok(await press("Take off...") , "taking it off asks first")
	await fits("f3 off")
	ok(await press("Take it off") and c.forged.sabre == {"bleed": 3}, "and does it")
	page._pick("edge", 501)
	page.redo()
	await frames(5)
	await pick("burn")
	await fits("f4 found")
	await press("Forge it on")
	ok(c.items[0].traits.size() == 3 and not c.items[0].has("forged"), "a found one without room wants a trait picked first")
	ok(await press("Leveraged") and await press("Forge it on") and c.items[0].traits == ["vampiric", "catered"] and c.items[0].forged == {"burn": 1}, "then it goes on in its place %s" % [said.back()])
	await fits("f5 swapped")
	page.tab = "own"
	page.redo()
	await fits("f9 mastered")
	page.tab = "forge"
	page._pick("scales", 0)
	page.redo()
	await frames(5)
	await pick("echo")
	await fits("f6 magic")
	page.scroll.scroll_vertical = 9999
	await fits("f7 magic end")
	c.cash = 10.0
	c.stock.crystal = 0
	page.redo()
	await fits("f8 poor")
	net.x += 40.0
	ui.show_fighter(net)
	await frames(20)
	ok(not page.visible, "it shuts when you walk away")
	net.x -= 40.0
	ui.show_fighter(net)
	p.item = 0
	ui._panels.gear.pick.melee = "sabre"
	ui.open("gear", "melee")
	await frames(8)
	whole("the Gear page")
	await shot("g1_melee")
	ui.open("gear", "items")
	await frames(8)
	whole("the Loot page")
	await shot("g2_loot")
	while ui.right_click():
		pass
