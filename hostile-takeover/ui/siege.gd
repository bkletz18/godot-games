class_name UiSiege
extends RefCounted
## The siege, top middle of the screen: the Warden with his two thresholds, what he is hardened against,
## his anchors, what the camp holds, and for a player alone one row of orders. Drawn on the HUD's own canvas.

const SIGNS := {"blade": "melee", "gun": "gun", "blast": "blast", "spell": "spells"}

var hud: UiHud
var ui: UiRoot
var row: HBoxContainer            # the orders: real buttons, placed under the plate
var _row_sig := "?"
var _slow := 1.0
var _fam := ""                    # the warning as the event told it, for a copy of the state that is a moment behind
var _fam_until := -99.0
var low := 0.0                    # where the plate ends while he is fought: banners go below it


func _init(hud_: UiHud) -> void:
	hud = hud_
	ui = hud_.ui
	row = UiSkin.row([], 6)
	row.visible = false
	hud.add_child(row)


func fresh() -> void:
	_fam = ""
	_fam_until = -99.0
	low = 0.0
	_slow = 1.0
	row.visible = false


func over(m: Vector2) -> bool:
	return row.visible and row.get_global_rect().grow(4).has_point(m)


## He announced a hardening: family, and seconds until it holds.
func warned(family: String, left: float) -> void:
	_fam = family
	_fam_until = UiHud._now() + left


## {"family","left"} while the warning runs, from the state when it has it.
func warning() -> Dictionary:
	var w := ui.venture.warn()
	if not w.is_empty():
		return w
	var left := _fam_until - UiHud._now()
	return {"family": _fam, "left": left} if left > 0.0 and ui.venture.fighting() and ui.venture.hard() != _fam else {}


## Draws what there is to show and gives back where it ends, or -1 when there is no siege.
func draw(c: Control, span: Vector2, y: float) -> float:
	var v := ui.venture
	low = 0.0
	if not v.on() or ui.practice:
		row.visible = false
		return -1.0
	if not v.fighting():
		row.visible = false
		return _lost(c, span, y)
	var b := v.warden()
	var w := minf(span.y - span.x - 24.0, 600.0)
	var x := (span.x + span.y - w) * 0.5
	var all: Array = v.siege().get("anchors", [])
	var roots: bool = v.stage() >= 2 and not all.is_empty()
	var h := 66.0 + 30.0 * (3 if roots else 2)
	UiSkin.plate(c, Rect2(x - 12, y - 4, w + 24, h), Color(UiSkin.BG, 0.88), Color("3a2532"), 9)
	_head(c, b, x, y, w)
	var ry := y + 64.0
	_hardening(c, x, ry, w)
	ry += 30.0
	if roots:
		_anchors(c, all, x, ry, w)
		ry += 30.0
	_camp(c, x, ry, w)
	low = y + h
	return _orders(span, low + 4.0)


## Cannon shells on their way, in or out of a siege: "Dana's cannon shell lands in 3". Gives back where it ends.
func incoming(c: Control, span: Vector2, y: float) -> float:
	var gun: Variant = ui.state.get("cannon", {})
	if not gun is Dictionary or ui.practice:
		return y
	var t := float(ui.state.get("t", 0.0))
	for x: Variant in gun.get("shells", []):
		if not (x is Dictionary and x.has("t")):
			continue
		var left := float(x["t"]) - t
		if left <= -0.3:
			continue
		var who := UiSkin.pl_name(ui.state, int(x.get("pid", 0)))
		var s := "%s cannon shell lands in %d" % ["Your" if int(x.get("pid", 0)) == ui.pid else who + "'s", maxi(ceili(left), 0)]
		var w := minf(UiHud._wide(s, 15, "b") + 58.0, span.y - span.x - 16.0)
		var r := Rect2((span.x + span.y - w) * 0.5, y, w, 30)
		var beat := 0.5 + 0.5 * sin(UiHud._now() * 10.0)
		UiSkin.plate(c, r, Color(UiSkin.BG, 0.9), UiSkin.RED.lerp(Color.WHITE, beat * 0.4), 7, 2.0)
		hud._g(c, "blast", r.position + Vector2(10, 5), 20, UiSkin.RED.lightened(0.2))
		hud._t(c, r.position + Vector2(40, 21), hud._fit(s, w - 50.0, 15, "b"), UiSkin.TEXT, 15, "b")
		y = r.end.y + 6.0
	return y


## Name, stage, health with the 66% and 33% marks, and how close he is to a stagger.
func _head(c: Control, b: Dictionary, x: float, y: float, w: float) -> void:
	var nw := hud._t(c, Vector2(x, y + 17), "The Warden", UiSkin.TEXT, 18, "t")
	var stage := ui.venture.stage()
	for i in 3:
		UiSkin.plate(c, Rect2(x + nw + 14 + i * 16, y + 5, 11, 11), UiSkin.VIOLET if i <= stage else Color("2b2438"), Color.TRANSPARENT, 4)
	var stag := float(b.get("stag", 0.0)) > 0.0
	if stag:
		hud._t(c, Vector2(x, y + 17), "STAGGERED! HIT HIM HARD", UiSkin.AMBER, 15, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)
	elif int(ui.net.get("lock", 0)) == int(ui.state.get("boss", -1)):
		hud._t(c, Vector2(x, y + 16), "Locked on", UiSkin.TEAL, 14, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var s := "to lock on"
		hud._t(c, Vector2(x, y + 16), s, UiSkin.DIM, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)
		UiW.Key.paint(c, Vector2(x + w - UiHud._wide(s) - UiW.Key.cap_width(UiSkin.key("lock"), 12) - 7, y), UiSkin.key("lock"), 12)
	var hp := clampf(float(b.get("hp", 0.0)) / maxf(float(b.get("max", 1.0)), 1.0), 0.0, 1.0)
	_slow = maxf(hp, _slow - 0.005)
	var bar := Rect2(x, y + 27, w, 15)
	hud._bar(c, bar, hp, Color("b3223f"), _slow)
	var marks: Array = UiVenture.rule("STAGES", [0.66, 0.33])
	for m: Variant in marks:
		var mx := x + w * float(m)
		var gone := hp < float(m)
		var col := Color("59627a") if gone else Color.WHITE
		c.draw_rect(Rect2(mx - 1.5, bar.position.y - 4, 3, bar.size.y + 8), Color(0, 0, 0, 0.85))
		c.draw_rect(Rect2(mx - 0.5, bar.position.y - 4, 1.5, bar.size.y + 8), col)
		c.draw_colored_polygon(PackedVector2Array([Vector2(mx - 5, bar.position.y - 7), Vector2(mx + 5, bar.position.y - 7), Vector2(mx, bar.position.y - 1)]), col)
	var pv := 1.0 if stag else clampf(float(b.get("posture", 0.0)) / 100.0, 0.0, 1.0)
	c.draw_rect(Rect2(x, y + 49, w, 6), Color("1a1f2a"))
	c.draw_rect(Rect2(x + w * (1.0 - pv) * 0.5, y + 49, w * pv, 6), UiSkin.TEXT if stag else UiSkin.AMBER)


## A family's sign on a small shield.
func sign_(c: Control, family: String, at: Vector2, px: float, col: Color) -> void:
	UiSkin.plate(c, Rect2(at, Vector2(px, px)), Color("241a0c"), col, 5, 2.0)
	hud._g(c, SIGNS.get(family, "info"), at + Vector2(px, px) * 0.16, px * 0.68, col)


func _hardening(c: Control, x: float, y: float, w: float) -> void:
	var v := ui.venture
	var warn := warning()
	var hard := v.hard()
	if not warn.is_empty():
		var beat := 0.5 + 0.5 * sin(UiHud._now() * 12.0)
		c.draw_rect(Rect2(x - 6, y - 1, w + 12, 28), Color(UiSkin.AMBER, 0.14 + 0.14 * beat))
		sign_(c, warn["family"], Vector2(x, y), 26, UiSkin.AMBER)
		hud._t(c, Vector2(x + 34, y + 19), hud._fit("%s, in %d" % [UiVenture.hard_line(warn["family"], true), ceili(warn["left"])], w - 40.0, 15, "b"), UiSkin.AMBER.lerp(Color.WHITE, beat * 0.5), 15, "b")
		return
	if hard != "":
		sign_(c, hard, Vector2(x, y), 26, UiSkin.AMBER)
		var tw := hud._t(c, Vector2(x + 34, y + 19), hud._fit(UiVenture.hard_line(hard), w - 40.0, 15, "b"), UiSkin.AMBER, 15, "b")
		var tip := UiVenture.instead(hard)
		if UiHud._wide(tip) < w - tw - 56.0:
			hud._t(c, Vector2(x, y + 19), tip, UiSkin.TEXT, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	hud._g(c, "info", Vector2(x + 3, y + 4), 20, UiSkin.DIM)
	var marks: Array = UiVenture.rule("STAGES", [0.66, 0.33])
	var next := roundi(float(marks[mini(v.stage(), marks.size() - 1)]) * 100.0)
	var s := "Not hardened. At %d%% he hardens against what hurt him most" % next if v.stage() < 2 else "Not hardened"
	var tw := hud._t(c, Vector2(x + 34, y + 19), hud._fit(s, w - 40.0), UiSkin.DIM)
	var lead := v.leading()
	var most := "So far: %s" % UiVenture.word(lead)
	if lead != "" and v.stage() < 2 and UiHud._wide(most, 14, "b") < w - tw - 56.0:
		hud._t(c, Vector2(x, y + 19), most, UiSkin.TEXT, 14, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)


func _anchors(c: Control, all: Array, x: float, y: float, w: float) -> void:
	hud._g(c, "anchor", Vector2(x + 3, y + 4), 20, UiSkin.VIOLET)
	var ax := x + 34.0 + hud._t(c, Vector2(x + 34, y + 19), "Anchors", UiSkin.TEXT, 14, "b") + 12.0
	var up := 0
	for a: Dictionary in all:
		var v := clampf(float(a.get("hp", 0.0)) / maxf(float(a.get("max", 1.0)), 1.0), 0.0, 1.0)
		if v > 0.0:
			up += 1
			hud._bar(c, Rect2(ax, y + 9, 44, 10), v, UiSkin.VIOLET)
		else:
			c.draw_rect(Rect2(ax, y + 9, 44, 10), Color("1a1f2a"))
			c.draw_line(Vector2(ax + 16, y + 8), Vector2(ax + 28, y + 20), UiSkin.DEAD, 2.0)
			c.draw_line(Vector2(ax + 28, y + 8), Vector2(ax + 16, y + 20), UiSkin.DEAD, 2.0)
		ax += 52.0
	var s := "He regrows while one stands" if up > 0 else "All down. He regrows no more"
	if UiHud._wide(s) > x + w - ax:
		s = "%d standing" % up if up > 0 else "All down"
	hud._t(c, Vector2(x, y + 19), s, UiSkin.AMBER if up > 0 else UiSkin.TEAL, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)


## Shells and rations at the camp, and how many trucks are bringing more.
func _camp(c: Control, x: float, y: float, w: float) -> void:
	var v := ui.venture
	var has := v.camp_id() != 0
	hud._g(c, "camp", Vector2(x + 3, y + 4), 20, UiSkin.TEXT if has else UiSkin.AMBER)
	if not has:
		hud._t(c, Vector2(x + 34, y + 19), hud._fit("No camp. No shells, no rations, nowhere to get up", w - 40.0, 14, "b"), UiSkin.AMBER, 14, "b")
		return
	var cx := x + 34.0 + hud._t(c, Vector2(x + 34, y + 19), "Camp", UiSkin.TEXT, 14, "b") + 14.0
	var store := v.store()
	for g: String in ["shell", "ration"]:
		var n := int(store.get(g, 0))
		c.draw_texture_rect(UiSkin.tex("icon_" + g), Rect2(cx, y + 2, 24, 24), false)
		cx += 28.0
		cx += hud._t(c, Vector2(cx, y + 20), str(n), UiSkin.RED if n == 0 else UiSkin.TEXT, 16, "b") + 5.0
		cx += hud._t(c, Vector2(cx, y + 19), ("shell" if g == "shell" else "ration") + ("" if n == 1 else "s"), UiSkin.DIM) + 16.0
	var road := v.on_road()
	var s := "%d truck%s on the road" % [road, "" if road == 1 else "s"] if road > 0 else "No truck on the road"
	if UiHud._wide(s) + 30.0 > x + w - cx:
		s = str(road)
	var sw := UiHud._wide(s)
	hud._g(c, "truck", Vector2(x + w - sw - 26, y + 4), 20, UiSkin.TEAL if road > 0 else UiSkin.DEAD)
	hud._t(c, Vector2(x + w - sw, y + 19), s, UiSkin.TEXT if road > 0 else UiSkin.DEAD)


## After a loss: how long until the next try.
func _lost(c: Control, span: Vector2, y: float) -> float:
	var v := ui.venture
	var w := minf(span.y - span.x - 24.0, 460.0)
	var x := (span.x + span.y - w) * 0.5
	UiSkin.plate(c, Rect2(x - 12, y - 4, w + 24, 60), Color(UiSkin.BG, 0.88), UiSkin.AMBER.darkened(0.5), 9)
	hud._g(c, "time", Vector2(x, y + 10), 28, UiSkin.AMBER)
	hud._t(c, Vector2(x + 38, y + 20), "Regroup", UiSkin.TEXT, 17, "b")
	var clock := UiSkin.clock(v.regroup())
	hud._t(c, Vector2(x, y + 31), clock, UiSkin.AMBER, 30, "t", w, HORIZONTAL_ALIGNMENT_RIGHT)
	var s := "The Warden holds the hills. He took your camp"
	if v.fails() > 0:
		s = "He took your camp, and is %d%% weaker for the next try" % roundi(v.weaker() * 100.0)
	hud._t(c, Vector2(x + 38, y + 41), hud._fit(s, w - 50.0 - UiHud._wide(clock, 30, "t")), UiSkin.DIM)
	return y + 68.0


## Alone, nobody else can run the base: supply, where the guards stand, and shells by themselves.
func _orders(span: Vector2, y: float) -> float:
	var v := ui.venture
	var show := v.alone() and not ui.on_stage() and not ui.in_hospital() and not hud.loud()      # a banner needs the room for a moment
	row.visible = show
	if not show:
		return y
	var supply := bool(v.order("supply", true))
	var escort := String(v.order("escort", "camp"))
	var auto := bool(v.order("auto_shells", true))
	var robots := bool(ui.me().get("robots", false))
	var s := "%s|%s|%s|%s" % [supply, escort, auto, robots]
	if s != _row_sig and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_row_sig = s
		for k in row.get_children():
			row.remove_child(k)
			k.queue_free()
		var b := UiW.Btn.new("Supply: %s" % ("on" if supply else "off"), func() -> void: ui.cmd("orders", {"key": "supply", "on": not supply}), "on" if supply else "")
		b.tooltip_text = "Trucks carry shells and rations to the camp"
		row.add_child(b)
		row.add_child(UiSkin.lab("  Guards", UiSkin.DIM, 14, true))
		for e: Array in [["camp", "Camp"], ["road", "Road"], ["me", "Me"]]:
			var id: String = e[0]
			var g := UiW.Btn.new(e[1], func() -> void: ui.cmd("orders", {"key": "escort", "on": id, "value": id}), "on" if escort == id else "")
			g.tooltip_text = {"camp": "Your guards hold the camp", "road": "Your guards keep the road for the trucks", "me": "Your guards stay with you"}[id]
			row.add_child(g)
		row.add_child(UiSkin.lab(" ", UiSkin.DIM))
		var a := UiW.Btn.new("Auto shells: %s" % ("on" if auto and robots else "off"), func() -> void: ui.cmd("orders", {"key": "auto_shells", "on": not auto}), "on" if auto and robots else "", "" if robots else "That takes robots. Build menu, Farm")
		a.tooltip_text = "A factory switches to shells by itself when he hardens against anything but blasts"
		row.add_child(a)
		for k in row.get_children():
			if k is UiW.Btn:
				k.custom_minimum_size = Vector2(0, 30)
		row.reset_size()
	var bg := Rect2((span.x + span.y - row.size.x) * 0.5 - 8.0, y, row.size.x + 16.0, row.size.y + 8.0)
	row.position = bg.position + Vector2(8, 4)
	UiSkin.plate(hud._fight, bg, Color(UiSkin.BG, 0.88), Color("2b3242"), 7)
	return bg.end.y + 8.0


## The four seconds before a hardening holds: across the screen, so nobody misses it.
func draw_warning(c: Control) -> bool:
	var warn := warning()
	if warn.is_empty() or ui.in_hospital():
		return false
	var w := ui.free_right()
	if w < 460.0:
		return false
	var fam: String = warn["family"]
	var left: float = warn["left"]
	var beat := 0.5 + 0.5 * sin(UiHud._now() * 12.0)
	var y := maxf(hud.size.y * 0.3, low + 62.0)
	var big := 40 if w > 1100.0 else 28
	c.draw_rect(Rect2(0, y - 54, w, 112), Color(0.1, 0.06, 0.0, 0.86))
	for e: float in [-54.0, 56.0]:
		c.draw_rect(Rect2(0, y + e, w, 3), Color(UiSkin.AMBER, 0.6 + 0.4 * beat))
	var s := "HARDENING AGAINST %s" % UiVenture.word(fam).to_upper()
	var tw := UiHud._wide(s, big, "t")
	var px := 52.0
	var x0 := (w - tw - px - 18.0) * 0.5
	sign_(c, fam, Vector2(x0, y - 44), px, UiSkin.AMBER.lerp(Color.WHITE, beat * 0.5))
	hud._t(c, Vector2(x0 + px + 18.0, y), s, UiSkin.AMBER.lerp(Color.WHITE, beat * 0.6), big, "t")
	hud._t(c, Vector2(0, y + 34), "In %d: %s %d%%. %s" % [ceili(left), String(UiVenture.FAM[fam]["does"]), roundi(UiVenture.soft() * 100.0), UiVenture.instead(fam)], UiSkin.TEXT, 18 if w > 900.0 else 15, "b", w, HORIZONTAL_ALIGNMENT_CENTER)
	var span := minf(w * 0.4, 420.0) * clampf(left / 4.0, 0.0, 1.0)
	c.draw_rect(Rect2((w - span) * 0.5, y + 46, span, 4), UiSkin.AMBER)
	return true
