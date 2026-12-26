extends RefCounted
## The iron at the bottom of the screen on a wide one (preloaded by ui/hud.gd): health in the left orb, mana in the right one, stamina over the four spells,
## the ultimate between them, flasks on the far left and the gun on the far right. On a narrow screen, or with Settings "hud_orbs" off, UiHud draws bars instead.

const HALF := 322.0                   # from its middle to where it ends
const ORB := 40.0                     # the glass
const ORB_X := 205.0                  # from the middle to an orb's middle
const SLOT := 48.0
const TOP := 104.0                    # how far above the bottom of the screen its stamina bar is
const RISE := 12.0                    # and how far above that bar the two signs end

var hud: UiHud
var ui: UiRoot
var _balls: Array[ColorRect] = []
var _seen: Array[float] = [1.0, 1.0]  # each orb's ghost
var _was: Array[float] = [1.0, 1.0]
var _hurt := -9.0
var _cast: Array[float] = [-9.0, -9.0, -9.0, -9.0]
var _mana := 0.0
var _mid := -1.0
var _mid_at := 0.0


func _init(h: UiHud) -> void:
	hud = h
	ui = h.ui
	for i in 2:
		var b := ColorRect.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.size = Vector2(ORB, ORB) * 2.0
		b.visible = false
		var m := ShaderMaterial.new()
		m.shader = load("res://ui/orb.gdshader")
		m.set_shader_parameter("col", Color("8e1722") if i == 0 else Color("37509c"))
		b.material = m
		hud.add_child(b)
		_balls.append(b)


func on() -> bool:
	return hud.size.x >= 1160.0 and bool(Settings.v("hud_orbs"))


## Where its middle belongs: the screen's, unless the menu buttons or an open menu need the room.
func goal() -> float:
	var x := minf(hud.size.x * 0.5, hud.size.x - 8.0 - maxf(ui.nav_wide(), 280.0) - 8.0 - HALF)
	if aside():
		x = maxf(minf(x, ui.free_right() - 4.0 - HALF), HALF + 4.0)
	return roundf(x)


## Has a menu on the right pushed it to the left? Then it stands where the signs in the corner are, and those step out of its way.
func aside() -> bool:
	return ui.free_right() < hud.size.x


## Where its middle is now: it slides over when a menu opens.
func mid() -> float:
	var now := UiHud._now()
	var to := goal()
	var dt := now - _mid_at
	_mid_at = now
	_mid = to if _mid < 0.0 or dt > 0.5 or not UiSkin.motion() else lerpf(to, _mid, exp(-14.0 * dt))
	if absf(_mid - to) < 0.6:
		_mid = to
	return roundf(_mid)


func hide() -> void:
	for b in _balls:
		b.visible = false


func draw(c: Control, n: Dictionary) -> void:
	var cx := mid()
	var h := hud.size.y
	var now := UiHud._now()
	var ledge := UiSkin.part("ledge")
	if ledge != null:
		c.draw_texture(ledge, Vector2(cx - ledge.get_width() * 0.5, h - 88.0))
	_flask(c, n, cx - 296.0, h)
	_gun(c, n, cx + 296.0, h)
	# stamina, right over the spells: the bar you look at while you fight
	var sta := float(n["sta"])
	var most := maxf(float(n.get("max_sta", 100.0)), 1.0)
	var bar := Rect2(cx - 132.0, h - TOP, 214.0, 9.0)
	UiSkin.tube(c, bar, sta / most, UiSkin.STAMINA.lightened(0.12) if sta > 20.0 else UiSkin.AMBER)
	var got := clampf(float(n.get("swap_glow", 0.0)), 0.0, 1.0)
	if got > 0.0:
		c.draw_rect(bar, Color(1, 1, 1, got * 0.75))
	hud.pips(c, n, Vector2(cx + 116.0, h - TOP + 4.5), 14.0)
	_spells(c, n, cx, h)
	hud._draw_ult(c, Vector2(cx, h - 47.0), 31.0, float(n.get("ult", 0.0)), String(n.get("klass", "")), true)
	_orbs(c, n, cx, h, now)
	_level(c, cx, h, now)


func _claw(c: Control, cx: float, h: float) -> void:
	var t := UiSkin.part("claw")
	if t == null:
		return
	for side: float in [-1.0, 1.0]:
		var at := Vector2(cx + side * ORB_X, h - 56.0)
		c.draw_set_transform(at, 0.0, Vector2(-side, 1.0))
		c.draw_texture(t, Vector2(-84.0, -60.0))
		c.draw_set_transform(Vector2.ZERO)


func _orbs(c: Control, n: Dictionary, cx: float, h: float, now: float) -> void:
	var v := [clampf(float(n["hp"]) / maxf(float(n["max"]), 1.0), 0.0, 1.0), clampf(float(n["mana"]) / maxf(float(n.get("max_mana", 100.0)), 1.0), 0.0, 1.0)]
	if v[0] < _was[0] - 0.005:
		_hurt = now
	var ring := UiSkin.part("orb")
	for i in 2:
		var at := Vector2(cx + (ORB_X if i == 1 else -ORB_X), h - 56.0)
		_seen[i] = maxf(v[i], _seen[i] - 0.008)
		_was[i] = v[i]
		var b := _balls[i]
		b.visible = true
		b.position = at - Vector2(ORB, ORB)
		var m: ShaderMaterial = b.material
		m.set_shader_parameter("level", v[i])
		m.set_shader_parameter("ghost", _seen[i] if i == 0 else 0.0)
		m.set_shader_parameter("now", fmod(now, 1000.0))
		m.set_shader_parameter("hurt", clampf(1.0 - (now - _hurt) * 2.2, 0.0, 1.0) if i == 0 else 0.0)
		m.set_shader_parameter("beat", (0.5 + 0.5 * sin(now * 9.0)) if i == 0 and v[0] <= 0.3 else 0.0)
		if ring != null:
			c.draw_set_transform(at, 0.0, Vector2(1.0 if i == 0 else -1.0, 1.0))
			c.draw_texture(ring, -ring.get_size() * 0.5)
			c.draw_set_transform(Vector2.ZERO)
	var ward := float(n.get("shield", 0.0))
	var hat := Vector2(cx - ORB_X, h - 56.0)
	if ward > 0.0:
		c.draw_arc(hat, ORB + 5.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(ward / 40.0, 0.0, 1.0), 48, Color("8fe9ff"), 5.0, true)
	_claw(c, cx, h)
	for i in 2:                           # the figure stands over the talons
		var at := Vector2(cx + (ORB_X if i == 1 else -ORB_X), h - 56.0)
		var s := "%d" % ceili(float(n["hp"]) if i == 0 else float(n["mana"]))
		var px := 24 if i == 0 else 19
		UiSkin.on_map(c, at + Vector2(3.0 if i == 0 else -3.0, 9.0), s, Color("fff1d6"), px, "t")


func _level(c: Control, cx: float, h: float, now: float) -> void:
	var m := ui.me()
	var lv := int(m.get("level", 1))
	var xp := clampf(float(m.get("xp", 0.0)) / maxf(float(Gear.xp_for(lv)), 1.0), 0.0, 1.0)
	var r := Rect2(cx - 142.0, h - 10.0, 284.0, 4.0)      # experience: the thin line at the very bottom
	c.draw_rect(r.grow(1), UiSkin.BG)
	c.draw_rect(r, Color("2a2126"))
	c.draw_rect(Rect2(r.position, Vector2(r.size.x * xp, r.size.y)), UiSkin.TAN)
	for i in range(1, 10):
		c.draw_rect(Rect2(r.position.x + r.size.x * i / 10.0, r.position.y, 1, r.size.y), UiSkin.BG)
	var up := now - hud._lv_at
	var at := Vector2(cx - ORB_X, h - 13.0)
	if up < UiHud.LEVEL_NOTE:
		var k := clampf(1.0 - up / 1.2, 0.0, 1.0)
		c.draw_arc(at, 14.0 + up * 40.0 * k, 0, TAU, 40, Color(UiSkin.BONE, k), 4.0, true)
	UiSkin.diamond(c, at, 17.0, UiSkin.BG)
	UiSkin.diamond(c, at, 15.5, UiSkin.BONE if up < UiHud.LEVEL_NOTE else UiSkin.BRONZE)
	UiSkin.diamond(c, at, 13.5, Color("2a1016"))
	hud._t(c, at + Vector2(-20, 5), str(lv), UiSkin.BONE, 14, "t", 40.0, HORIZONTAL_ALIGNMENT_CENTER)


func _spells(c: Control, n: Dictionary, cx: float, h: float) -> void:
	var ids: Array = n.get("spells", ui.my().get("spells", Gear.SPELLS.keys().slice(0, 4)))
	var cheap := 1.0 + Gear.stat(ui.me().get("skills", {}), "spell_cost")
	var now := UiHud._now()
	var spent := _mana - float(n["mana"])
	_mana = float(n["mana"])
	for i in 4:
		var x: float = cx + [-146.0, -92.0, 44.0, 98.0][i]
		var r := Rect2(x, h - 64.0, SLOT, SLOT)
		var id := String(ids[i]) if i < ids.size() and ids[i] != null else ""
		var key := UiSkin.cap("spell_%d" % (i + 1))
		if not Gear.SPELLS.has(id):
			UiSkin.draw_art(c, r, "slot", Color(1, 1, 1, 0.8))
			hud._t(c, Vector2(x, r.position.y + SLOT * 0.5 + 5.0), key, UiSkin.DEAD, 14, "b", SLOT, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var cost := float(Gear.SPELLS[id]["mana"]) * cheap
		if spent > 1.0 and absf(spent - cost) < 1.5 and Input.is_action_pressed("spell_%d" % (i + 1)):
			_cast[i] = now
		var got := clampf(float(n["mana"]) / maxf(cost, 1.0), 0.0, 1.0)
		var ok := got >= 1.0
		if ok and not hud._ready_was[i]:
			hud._ready_at[i] = now
		hud._ready_was[i] = ok
		var flash := clampf(1.0 - (now - hud._ready_at[i]) * 2.5, 0.0, 1.0)
		var hit := clampf(1.0 - (now - _cast[i]) * 6.0, 0.0, 1.0)
		r = r.grow(-2.0 * hit)
		UiSkin.draw_art(c, r, "slot_hot" if ok else "slot")
		c.draw_texture_rect(UiSkin.tex("spell_" + id), r.grow(-5), false, Color.WHITE if ok else Color(0.5, 0.46, 0.48))
		if not ok:
			var z := r.grow(-4)
			c.draw_rect(Rect2(z.position, Vector2(z.size.x, z.size.y * (1.0 - got))), Color(0.03, 0.02, 0.02, 0.74))
			c.draw_rect(Rect2(z.position + Vector2(0, z.size.y * (1.0 - got)), Vector2(z.size.x, 2)), UiSkin.MANA.lightened(0.3))
		if flash > 0.0:
			c.draw_rect(r.grow(-3), Color(1, 1, 1, flash * 0.4))
			c.draw_rect(r.grow(1.0 + 4.0 * (1.0 - flash)), Color(UiSkin.BONE, flash), false, 2.0)
		UiW.Key.paint(c, Vector2(x + (SLOT - UiW.Key.cap_width(key, 11)) * 0.5, h - 76.0), key, 11, UiSkin.BONE if ok else UiSkin.DIM)


## The flask in its socket: how many are left, and its key.
func _flask(c: Control, n: Dictionary, x: float, h: float) -> void:
	var fl := int(n["flasks"])
	var r := Rect2(x - 25.0, h - 62.0, 44.0, SLOT)
	UiSkin.draw_art(c, r, "slot_hot" if fl > 0 else "slot")
	var at := r.position + Vector2(22.0, 27.0)
	var col := UiSkin.AMBER if fl > 0 else Color("463a35")
	c.draw_rect(Rect2(at + Vector2(-4, -17), Vector2(8, 5)), Color("b89f84") if fl > 0 else col)
	c.draw_rect(Rect2(at + Vector2(-3, -12), Vector2(6, 5)), Color(UiSkin.BONE, 0.5) if fl > 0 else col)
	c.draw_circle(at + Vector2(0, 3), 12.0, Color("d9c0a0") if fl > 0 else Color("3a302d"))
	c.draw_circle(at + Vector2(0, 3), 10.5, Color("1d1312"))
	if fl > 0:
		c.draw_circle(at + Vector2(0, 3), 9.0, col.darkened(0.15))
		c.draw_circle(at + Vector2(-3, 0), 2.5, Color("fff1d6"))
	UiSkin.on_map(c, r.end + Vector2(-9, -5), str(fl), Color("fff1d6") if fl > 0 else UiSkin.RED, 17, "t")
	var key := UiSkin.cap("flask")
	UiW.Key.paint(c, Vector2(r.position.x + (44.0 - UiW.Key.cap_width(key, 11)) * 0.5, h - 76.0), key, 11, UiSkin.BONE if fl > 0 else UiSkin.DEAD)


## The gun in its socket: what is in it, what you still have, and the key that brings it to your hand.
func _gun(c: Control, n: Dictionary, x: float, h: float) -> void:
	var gun := String(n.get("gun", ""))
	var r := Rect2(x - 19.0, h - 62.0, 44.0, SLOT)
	if gun == "":
		UiSkin.draw_art(c, r, "slot", Color(1, 1, 1, 0.8))
		hud._t(c, r.position + Vector2(0, 21), "No", UiSkin.DEAD, 12, "b", 44.0, HORIZONTAL_ALIGNMENT_CENTER)
		hud._t(c, r.position + Vector2(0, 34), "gun", UiSkin.DEAD, 12, "b", 44.0, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var mag := int(n.get("mag", 0))
	var full := maxi(int(n.get("mag_max", 1)), 1)
	var load := float(n.get("reload", 0.0))
	var stock := SimSiege.ammo_for(ui.state, ui.pid)
	var held := String(n.get("hand", "")) == "gun"
	UiSkin.draw_art(c, r, "slot_on" if held else "slot")
	c.draw_texture_rect(UiSkin.tex("gear_" + gun), Rect2(r.position + Vector2(7, 4), Vector2(30, 30)), false, Color(0.55, 0.52, 0.55) if mag <= 0 else (Color.WHITE if held else Color(0.78, 0.74, 0.7)))
	if load > 0.0:
		UiSkin.pour(c, Rect2(r.position + Vector2(5, 37), Vector2(34, 6)), load, UiSkin.AMBER)
	elif mag == 0:
		UiSkin.on_map(c, r.position + Vector2(22, 43), "No ammo" if stock <= 0 else "%s reload" % UiSkin.cap("reload"), UiSkin.RED if stock <= 0 else UiSkin.AMBER, 12)
	else:
		var a := str(mag)
		var b := "/%d" % stock
		var aw := UiHud._wide(a, 16, "t")
		var w := aw + UiHud._wide(b, 11) + 1.0
		var at := r.position + Vector2(22.0 - w * 0.5, 44.0)
		UiSkin.on_map(c, at, a, Color("fff1d6").lerp(UiSkin.AMBER, clampf(float(n.get("load_glow", 0.0)) * 1.5, 0.0, 1.0)), 16, "t", false)
		UiSkin.on_map(c, at + Vector2(aw + 1.0, 0), b, UiSkin.TEXT if stock > full else UiSkin.RED, 11, "", false)
	var key := UiSkin.cap("swap")
	UiW.Key.paint(c, Vector2(r.position.x + (44.0 - UiW.Key.cap_width(key, 11)) * 0.5, h - 76.0), key, 11, UiSkin.BONE if mag > 0 else UiSkin.DEAD)
