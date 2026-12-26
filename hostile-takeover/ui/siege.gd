class_name UiSiege
extends RefCounted
## The siege on the HUD. Top middle: the Warden with his two thresholds, and ONE thin line for what he is hardened against.
## Beside the small map: what the camp holds, the trucks on the road and the orders in force. Orders are given with the wheel (ui/wheel.gd).
## Nothing here takes the mouse. Drawn on the HUD's own canvas.

const SIGNS := {"blade": "melee", "gun": "gun", "blast": "blast", "spell": "spells", "engineer": "make", "medic": "plus", "mage": "spells"}
const WIDE := 600.0               # the plate at most
const ROW := 24.0                 # one line of text under the health bar
const SIDE_ROW := 22.0            # one line beside the small map
const SIDE_FLOOR := 76.0          # the camp plate ends this far above the bottom, where the menu buttons are
const HUNGRY := "No rations at the camp: if you fall, the siege is lost. Set a food plant to rations."

var hungry := false              # the camp plate shows the rations warning
var hud: UiHud
var ui: UiRoot
var _slow := 1.0
var _fam := ""                    # the warning as the event told it, for a copy of the state that is a moment behind
var _fam_until := -99.0
var low := 0.0                    # where the plate ends while he is fought: banners go below it
var side := Rect2()               # the camp plate beside the small map, empty when it is not shown


func _init(hud_: UiHud) -> void:
	hud = hud_
	ui = hud_.ui


func fresh() -> void:
	_fam = ""
	_fam_until = -99.0
	low = 0.0
	_slow = 1.0
	side = Rect2()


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


## The thin line under his health: [family or "", text, colour, what to do instead or "", is it the warning].
func hard_now() -> Array:
	var v := ui.venture
	var warn := warning()
	if not warn.is_empty():
		return [warn["family"], "%s, in %d" % [UiVenture.hard_line(warn["family"], true), ceili(warn["left"])], UiSkin.AMBER, UiVenture.instead(warn["family"]), true]
	if v.hard() != "":
		return [v.hard(), UiVenture.hard_line(v.hard()), UiSkin.AMBER, UiVenture.instead(v.hard()), false]
	var marks: Array = UiVenture.rule("STAGES", [0.66, 0.33])
	if v.stage() >= 2:
		return ["", "Not hardened", UiSkin.DIM, "", false]
	var lead := v.leading()
	return ["", "Not hardened. At %d%% he hardens against what hurt him most" % roundi(float(marks[mini(v.stage(), marks.size() - 1)]) * 100.0), UiSkin.DIM,
		"So far: %s" % UiVenture.word(lead) if lead != "" else "", false]


## Draws what there is to show and gives back where it ends, or -1 when there is no siege.
func draw(c: Control, span: Vector2, y: float) -> float:
	var v := ui.venture
	low = 0.0
	if not v.on() or ui.practice:
		return -1.0
	if not v.fighting():
		return _lost(c, span, y)
	var b := v.warden()
	var w := minf(span.y - span.x - 24.0, WIDE)
	var x := (span.x + span.y - w) * 0.5
	# the one line: worked out first, because it may need two rows on a narrow screen
	var now := hard_now()
	var tw := w - (32.0 if now[0] != "" else 0.0)
	var rows: Array[String] = UiHud.lines_of(now[1], tw, 14, "b")
	var tip := String(now[3])
	var beside: bool = tip != "" and rows.size() == 1 and UiHud._wide(rows[0], 14, "b") + UiHud._wide(tip) + 18.0 <= tw
	var tips: Array[String] = []
	if tip != "" and not beside:
		tips = UiHud.lines_of(tip, tw, 14, "")
	var crack: Array = v.breaker_line()      # one row more while there is something to break
	var crack_h := ROW + 5.0 if crack[0] != "" else 0.0
	var h := 62.0 + UiHud.NAME_UP + ROW * (rows.size() + tips.size()) + crack_h
	var hot: bool = now[4]
	var beat := 0.5 + 0.5 * sin(UiHud._now() * 12.0)
	UiSkin.plate(c, Rect2(x - 12, y - 4, w + 24, h), Color(UiSkin.BG, 0.88), UiSkin.AMBER.lerp(Color.WHITE, beat * 0.5) if hot else UiSkin.LINE, 9, 2.0 if hot else 1.0)
	_head(c, b, x, y, w)
	var ry := y + 60.0 + UiHud.NAME_UP
	if hot:
		c.draw_rect(Rect2(x - 10, ry - 1, w + 20, ROW * (rows.size() + tips.size())), Color(UiSkin.AMBER, 0.10 + 0.12 * beat))
	var tx := x
	if now[0] != "":
		sign_(c, now[0], Vector2(x, ry + 1), 22, UiSkin.AMBER)
		tx += 32.0
	var col: Color = (now[2] as Color).lerp(Color.WHITE, beat * 0.5) if hot else now[2]
	for s in rows:
		hud._t(c, Vector2(tx, ry + 17), s, col, 14, "b" if now[0] != "" else "")
		ry += ROW
	if beside:
		hud._t(c, Vector2(x, ry - ROW + 17), tip, UiSkin.TEXT, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)
	for s in tips:
		hud._t(c, Vector2(tx, ry + 17), s, UiSkin.TEXT, 14)
		ry += ROW
	if crack_h > 0.0:
		hud._g(c, "blast", Vector2(x + 2, ry + 2), 18, UiSkin.BONE if crack[1] else UiSkin.DIM)
		hud._t(c, Vector2(x + 32, ry + 17), hud._fit(crack[0], w - 32.0, 14, "b" if crack[1] else ""), UiSkin.BONE if crack[1] else UiSkin.DIM, 14, "b" if crack[1] else "")
	low = y + h
	return low + 4.0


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


## Name, stage, health with the 66% and 33% marks, and how close he is to a stagger. On the right his anchors once he has rooted.
func _head(c: Control, b: Dictionary, x: float, y: float, w: float) -> void:
	var nw := hud._t(c, Vector2(x, y + 27), "The Warden", UiSkin.BONE, 36, "n")
	y += UiHud.NAME_UP
	var stage := ui.venture.stage()
	for i in 3:
		UiSkin.diamond(c, Vector2(x + nw + 20 + i * 16, y + 10), 6.0, UiSkin.BLOOD if i <= stage else Color("3a2c28"))
	var free := w - nw - 70.0                 # room right of the name and the stage marks
	var stag := float(b.get("stag", 0.0)) > 0.0
	var all: Array = ui.venture.siege().get("anchors", [])
	if stag:
		var s := "STAGGERED! HIT HIM HARD" if UiHud._wide("STAGGERED! HIT HIM HARD", 15, "b") <= free else "STAGGERED!"
		hud._t(c, Vector2(x, y + 17), s, UiSkin.AMBER, 15, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)
	elif stage >= 2 and not all.is_empty():
		_anchors(c, all, x, y, w, free)
	elif int(ui.net.get("lock", 0)) == int(ui.state.get("boss", -1)):
		hud._t(c, Vector2(x, y + 16), "Locked on", UiSkin.BONE, 14, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var s := "to lock on"
		var kw := UiW.Key.cap_width(UiSkin.key("lock"), 12)
		if UiHud._wide(s) + kw + 7.0 <= free:
			hud._t(c, Vector2(x, y + 16), s, UiSkin.DIM, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)
			UiW.Key.paint(c, Vector2(x + w - UiHud._wide(s) - kw - 7, y), UiSkin.key("lock"), 12)
	var hp := clampf(float(b.get("hp", 0.0)) / maxf(float(b.get("max", 1.0)), 1.0), 0.0, 1.0)
	_slow = maxf(hp, _slow - 0.005)
	var bar := Rect2(x, y + 27, w, 15)
	hud._bar(c, bar, hp, UiSkin.HEALTH, _slow)
	var marks: Array = UiVenture.rule("STAGES", [0.66, 0.33])
	for m: Variant in marks:
		var mx := x + w * float(m)
		var gone := hp < float(m)
		var col := Color("705f58") if gone else Color.WHITE
		c.draw_rect(Rect2(mx - 1.5, bar.position.y - 4, 3, bar.size.y + 8), Color(0, 0, 0, 0.85))
		c.draw_rect(Rect2(mx - 0.5, bar.position.y - 4, 1.5, bar.size.y + 8), col)
		c.draw_colored_polygon(PackedVector2Array([Vector2(mx - 5, bar.position.y - 7), Vector2(mx + 5, bar.position.y - 7), Vector2(mx, bar.position.y - 1)]), col)
	var pv := 1.0 if stag else clampf(float(b.get("posture", 0.0)) / 100.0, 0.0, 1.0)
	c.draw_rect(Rect2(x, y + 49, w, 6), Color("271f1c"))
	c.draw_rect(Rect2(x + w * (1.0 - pv) * 0.5, y + 49, w * pv, 6), UiSkin.TEXT if stag else UiSkin.AMBER)


## A family's sign on a small shield.
func sign_(c: Control, family: String, at: Vector2, px: float, col: Color) -> void:
	UiSkin.plate(c, Rect2(at, Vector2(px, px)), Color("1a1112"), col, 5, 2.0)
	hud._g(c, SIGNS.get(family, "info"), at + Vector2(px, px) * 0.16, px * 0.68, col)


## Three small bars on the name's line, and in a word what they mean, where there is room for it.
func _anchors(c: Control, all: Array, x: float, y: float, w: float, free: float) -> void:
	var up := 0
	for a: Dictionary in all:
		if float(a.get("hp", 0.0)) > 0.0:
			up += 1
	var within := maxf(0.0, float(ui.state.get("siege", {}).get("within", 0.0)) - float(ui.state.get("t", 0.0)))      # five or six players: all three before this runs out
	var s := "All down within %d s" % ceili(within) if up > 0 and within > 0.0 else "He regrows while one stands" if up > 0 else "He regrows no more"
	var bars := all.size() * 34.0 + 26.0
	if UiHud._wide(s) + bars + 14.0 > free:
		s = "%d s" % ceili(within) if up > 0 and within > 0.0 else "%d standing" % up if up > 0 else "All down"
	if UiHud._wide(s) + bars + 14.0 > free:
		s = ""
	var ax := x + w - (UiHud._wide(s) + 10.0 if s != "" else 0.0) - bars
	hud._g(c, "anchor", Vector2(ax, y + 1), 18, UiSkin.VIOLET)
	ax += 26.0
	for a: Dictionary in all:
		var v := clampf(float(a.get("hp", 0.0)) / maxf(float(a.get("max", 1.0)), 1.0), 0.0, 1.0)
		if v > 0.0:
			hud._bar(c, Rect2(ax, y + 6, 28, 9), v, UiSkin.VIOLET)
		else:
			c.draw_rect(Rect2(ax, y + 6, 28, 9), Color("271f1c"))
			c.draw_line(Vector2(ax + 9, y + 5), Vector2(ax + 19, y + 16), UiSkin.DEAD, 2.0)
			c.draw_line(Vector2(ax + 19, y + 5), Vector2(ax + 9, y + 16), UiSkin.DEAD, 2.0)
		ax += 34.0
	if s != "":
		hud._t(c, Vector2(x, y + 16), s, UiSkin.AMBER if up > 0 else UiSkin.BONE, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)


## After a loss: how long until the next try.
func _lost(c: Control, span: Vector2, y: float) -> float:
	var v := ui.venture
	var w := minf(span.y - span.x - 24.0, 460.0)
	var x := (span.x + span.y - w) * 0.5
	var clock := UiSkin.clock(v.regroup())
	var s := "Camp lost. He is %d%% weaker." % roundi(v.weaker() * 100.0) if v.fails() > 0 else "Camp lost. He holds the hills."
	var rows: Array[String] = UiHud.lines_of(s, w - 50.0 - UiHud._wide(clock, 30, "t"), 14, "")
	UiSkin.plate(c, Rect2(x - 12, y - 4, w + 24, 40.0 + 20.0 * rows.size()), Color(UiSkin.BG, 0.88), UiSkin.AMBER.darkened(0.5), 9)
	hud._g(c, "time", Vector2(x, y + 10), 28, UiSkin.AMBER)
	hud._t(c, Vector2(x + 38, y + 20), "Regroup", UiSkin.TEXT, 17, "b")
	hud._t(c, Vector2(x, y + 31), clock, UiSkin.AMBER, 30, "t", w, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in rows.size():
		hud._t(c, Vector2(x + 38, y + 41 + 20.0 * i), rows[i], UiSkin.DIM)
	return y + 48.0 + 20.0 * rows.size()


# ---- beside the small map: the camp, the road, the orders ----

## Is there anything to say about the camp or the orders right now?
func side_wanted() -> bool:
	return ui.together() and not ui.practice and not ui.facts.inside() and (ui.venture.fighting() or ui.venture.camp_id() != 0)


## The orders in force, as three short lines: [[icon, text, is it on]].
func orders() -> Array:
	var v := ui.venture
	var supply := bool(v.order("supply", true))
	var escort := String(v.order("escort", "camp"))
	var auto := bool(v.order("auto_shells", true)) and bool(ui.me().get("robots", false))
	return [["truck", "Supply on" if supply else "Supply off", supply], ["defend", "Guards: %s" % {"camp": "camp", "road": "road", "me": "with me"}.get(escort, escort), true],
		["blast", "Auto shells on" if auto else "Auto shells off", auto]]


## Shells and rations at the camp, trucks bringing more, and the orders, in the corner under the small map. r: the room it gets.
## Seconds until the next rush delivery can leave. 0 when it is ready.
func rush_wait() -> float:
	return maxf(float(ui.state.get("rush", {}).get("ready", 0.0)) - float(ui.state.get("t", 0.0)), 0.0)


func rush_line() -> String:
	var wait := rush_wait()
	return "Rush in %d s" % ceili(wait) if wait > 0.0 else "Rush ready"


func draw_side(c: Control, r: Rect2) -> void:
	side = Rect2()
	if not side_wanted():
		return
	var v := ui.venture
	var has := v.camp_id() != 0
	var list := orders()
	var x := r.position.x + 10.0
	var w := r.size.x - 20.0
	hungry = has and int(v.store().get("ration", 0)) < SimSiege.WAKE_COST      # nobody wakes at a camp without rations
	var f := UiSkin.font("b")
	var warn_h := f.get_multiline_string_size(HUNGRY, HORIZONTAL_ALIGNMENT_LEFT, w, 13).y + 6.0 if hungry else 0.0
	var fixed := 20.0 + SIDE_ROW * (4.0 if has else 3.0) + warn_h
	if r.position.y + fixed + list.size() * (SIDE_ROW - 2.0) > c.size.y - SIDE_FLOOR:      # no room above the menu buttons: the orders stay on the wheel only
		list = []
		fixed -= SIDE_ROW + 8.0
	side = Rect2(r.position, Vector2(r.size.x, fixed + list.size() * (SIDE_ROW - 2.0)))
	UiSkin.plate(c, side, Color(UiSkin.BG, 0.88), Color("3a2c28"), 9)
	var y := r.position.y + 6.0
	hud._g(c, "camp", Vector2(x, y + 2), 17, UiSkin.TEXT if has else UiSkin.AMBER)
	if not has:
		hud._t(c, Vector2(x + 24, y + 16), "No camp", UiSkin.AMBER, 14, "b")
	else:
		var cx := x + 24.0
		var store := v.store()
		for g: String in ["shell", "ration", "ammo"]:
			var n := int(store.get(g, 0))
			if g == "ammo" and n == 0:        # only shown once the trucks have brought some
				continue
			c.draw_texture_rect(UiSkin.tex("icon_" + g), Rect2(cx, y, 21, 21), false)
			cx += 24.0
			cx += hud._t(c, Vector2(cx, y + 17), str(n), UiSkin.RED if n == 0 else UiSkin.TEXT, 15, "b") + 9.0
	y += SIDE_ROW
	if has:                               # the rush delivery: ready, or how long until it is
		var wait := rush_wait()
		hud._g(c, "truck", Vector2(x, y + 2), 17, UiSkin.BONE if wait <= 0.0 else UiSkin.DEAD)
		hud._t(c, Vector2(x + 24, y + 16), rush_line(), UiSkin.BONE if wait <= 0.0 else UiSkin.DIM, 13, "b" if wait <= 0.0 else "")
		y += SIDE_ROW
	if hungry:
		c.draw_multiline_string(f, Vector2(x, y + 14), HUNGRY, HORIZONTAL_ALIGNMENT_LEFT, w, 13, -1, UiSkin.RED)
		y += warn_h
	var road := v.on_road()
	hud._g(c, "truck", Vector2(x, y + 2), 17, UiSkin.BONE if road > 0 else UiSkin.DEAD)
	hud._t(c, Vector2(x + 24, y + 16), hud._fit("%d on the road" % road if road > 0 else "None on the road", w - 24.0, 13), UiSkin.TEXT if road > 0 else UiSkin.DEAD, 13)
	if list.is_empty():
		return
	y += SIDE_ROW + 3.0
	c.draw_rect(Rect2(x, y, w, 1), UiSkin.LINE)
	y += 4.0
	var kw := UiW.Key.paint(c, Vector2(x, y), "Hold " + UiSkin.cap("orders"), 12, UiSkin.DIM)
	hud._t(c, Vector2(x + kw + 7, y + 16), hud._fit("Orders", w - kw - 7.0, 13, "b"), UiSkin.DIM, 13, "b")
	y += SIDE_ROW + 1.0
	for o: Array in list:
		hud._g(c, o[0], Vector2(x + 2, y + 3), 14, UiSkin.BONE if o[2] else UiSkin.DEAD)
		hud._t(c, Vector2(x + 24, y + 15), hud._fit(o[1], w - 24.0, 13), UiSkin.TEXT if o[2] else UiSkin.DEAD, 13)
		y += SIDE_ROW - 2.0
