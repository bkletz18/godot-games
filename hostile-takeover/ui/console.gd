extends RefCounted
## What you watch in a fight (preloaded by ui/hud.gd), kept quiet: three thin bars at the top left, one row of slots at the bottom left,
## and over that row the attacks you can use, which only light up when a press does something.

const X := 24.0
const SLOT := 44.0
const LOW := 68.0                     # how far above the bottom edge the slots begin
const TYPE := 12

var hud: UiHud
var ui: UiRoot
var _hp_slow := 1.0
var _was := 1.0
var _hurt := -9.0
var _cast: Array[float] = [-9.0, -9.0, -9.0, -9.0]
var _mana := 0.0


func _init(h: UiHud) -> void:
	hud = h
	ui = h.ui


## Where the bars at the top left may end: the money begins right of it.
func room() -> float:
	return 240.0 if hud.size.x < 1160.0 else 300.0


func draw(c: Control, n: Dictionary) -> void:
	_vitals(c, n)
	_slots(c, n)


func _vitals(c: Control, n: Dictionary) -> void:
	var now := UiHud._now()
	var hp := clampf(float(n["hp"]) / maxf(float(n["max"]), 1.0), 0.0, 1.0)
	if hp < _was - 0.005:
		_hurt = now
	_was = hp
	if now - _hurt > 0.5:                 # what a blow took stays a moment, then runs out
		_hp_slow = maxf(hp, _hp_slow - 0.012)
	_hp_slow = maxf(_hp_slow, hp)
	var most := room()
	var r := Rect2(X, 11, clampf(float(n["max"]) * 2.2, 150.0, most), 9)
	var col := UiSkin.HEALTH
	if hp <= 0.3:
		col = col.lightened(0.18 + 0.18 * sin(now * 8.0))
	UiSkin.tube(c, r, hp, col, _hp_slow)
	var ward := float(n.get("shield", 0.0))
	if ward > 0.0:
		c.draw_rect(Rect2(X, 7, r.size.x * clampf(ward / 40.0, 0.0, 1.0), 2), Color("a9dcea"))
	_word(c, Vector2(r.end.x + 8, 20), "%d" % ceili(n["hp"]), UiSkin.TEXT, TYPE)
	var mr := Rect2(X, 24, clampf(float(n.get("max_mana", 100.0)) * 1.7, 120.0, most), 5)
	UiSkin.tube(c, mr, float(n["mana"]) / maxf(float(n.get("max_mana", 100.0)), 1.0), UiSkin.MANA)
	var sr := Rect2(X, 33, clampf(float(n.get("max_sta", 100.0)) * 1.9, 130.0, most), 5)
	var sta := float(n["sta"])
	UiSkin.tube(c, sr, sta / maxf(float(n.get("max_sta", 100.0)), 1.0), UiSkin.STAMINA if sta > 20.0 else UiSkin.AMBER)
	var got := clampf(float(n.get("swap_glow", 0.0)), 0.0, 1.0)      # stamina for a swap right after a hit
	if got > 0.0:
		c.draw_rect(sr, Color(1, 1, 1, got * 0.75))
	hud.pips(c, n, Vector2(sr.end.x + 13.0, 35.5), 11.0)


func _slots(c: Control, n: Dictionary) -> void:
	var y := hud.size.y - LOW
	var w := hud.size.x                   # a shadow along the bottom, so that the keys can be read on white marble too
	var h := hud.size.y
	var dark := Color(0, 0, 0, 0.75 if ui.facts.in_town() else 0.45)
	c.draw_polygon(PackedVector2Array([Vector2(0, y - 36.0), Vector2(w, y - 36.0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), dark, dark]))
	var x := X
	_flask(c, n, Rect2(x, y, SLOT, SLOT))
	x += SLOT + 14.0
	_spells(c, n, x, y)
	x += (SLOT + 6.0) * 4.0 + 8.0
	_gun(c, n, Rect2(x, y, SLOT, SLOT))
	x += SLOT + 14.0
	hud._draw_ult(c, Vector2(x + SLOT * 0.5, y + SLOT * 0.5), SLOT * 0.5 - 1.0, float(n.get("ult", 0.0)))
	_type(c, x, y, UiSkin.cap("ultimate"), float(n.get("ult", 0.0)) >= 100.0)
	if not ui.facts.in_town():            # nobody fights there, and the people have their names on the square
		_attacks(c, n, y - 12.0)
	hud._row = Rect2(X, y - 32.0, x + SLOT - X, LOW + 32.0)


## Words straight on the world: a soft shadow instead of a box.
func _word(c: Control, at: Vector2, s: String, col: Color, px := 14, f := "b") -> float:
	c.draw_string_outline(UiSkin.font(f), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(0, 0, 0, 0.55 * col.a))
	c.draw_string(UiSkin.font(f), at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	return UiHud._wide(s, px, f)


## The key under a slot.
func _type(c: Control, x: float, y: float, key: String, lit: bool) -> void:
	_word(c, Vector2(x + (SLOT - UiHud._wide(key, TYPE, "b")) * 0.5, y + SLOT + 15.0), key, UiSkin.TEXT if lit else UiSkin.DIM, TYPE)


## The drawn attack, the ultimate and the heavy attack's special, in one line. What you can't do yet is only a shadow of a word.
func _attacks(c: Control, n: Dictionary, y: float) -> void:
	var x := X
	var ult := float(n.get("ult", 0.0))
	var klass := String(n.get("klass", ""))
	var list := []
	if klass != "":
		list.append([UiSkin.cap("draw"), UiHud.DRAW_NAMES.get(klass, "Drawn attack"), ult >= Fighter.DRAW_COST - 0.01, UiSkin.GOLD])
	list.append([UiSkin.cap("ultimate"), UiHud.ULT_NAMES.get(klass, "Ultimate"), ult >= 100.0, Color("fff3d2")])
	var sp := hud.special_now()
	if not sp.is_empty():                 # 5.9: what the heavy key gives once the power marks are full enough
		list.append([UiSkin.cap("heavy"), String(sp["title"]), bool(sp["lit"]), UiSkin.GOLD])
	for e: Array in list:
		var a := 1.0 if e[2] else 0.8
		x += _word(c, Vector2(x, y), e[0], Color(UiSkin.TEXT if e[2] else UiSkin.DIM, a), 13) + 8.0
		x += _word(c, Vector2(x, y), e[1], Color(e[3] if e[2] else UiSkin.DIM, a), 14) + 20.0
	var to := int(n.get("join", 0))
	var up := UiHud._now() - hud._lv_at
	if to != 0:                           # 6.4: a friend has just fired theirs: for a moment the same key joins it, so it is said large
		var mate: Dictionary = ui.state.get("fighters", {}).get(to, {})
		var col := UiSkin.GOLD.lerp(UiSkin.BONE, 0.5 + 0.5 * sin(UiHud._now() * 9.0))
		var kw := UiW.Key.paint(c, Vector2(X, y - 42.0), UiSkin.cap("ultimate"), 16, UiSkin.BONE)
		_word(c, Vector2(X + kw + 10.0, y - 25.0), "Join: " + Fighter.Mergers.title(String(mate.get("klass", "")), klass), col, 20)
	elif up < UiHud.LEVEL_NOTE:
		var al := clampf(UiHud.LEVEL_NOTE - up, 0.0, 1.0) * minf(up * 5.0 + 0.2, 1.0)
		_word(c, Vector2(X, y - 24.0), "Level %d. 1 skill point: press %s" % [hud._lv, UiSkin.key("skills")], Color(UiSkin.GOLD, al), 15)


func _spells(c: Control, n: Dictionary, x0: float, y: float) -> void:
	var ids: Array = n.get("spells", ui.my().get("spells", Gear.SPELLS.keys().slice(0, 4)))
	var now := UiHud._now()
	var spent := _mana - float(n["mana"])
	_mana = float(n["mana"])
	for i in 4:
		var r := Rect2(x0 + i * (SLOT + 6.0), y, SLOT, SLOT)
		var id := String(ids[i]) if i < ids.size() and ids[i] != null else ""
		var key := UiSkin.cap("spell_%d" % (i + 1))
		UiSkin.draw_art(c, r, "slot")
		if not Gear.SPELLS.has(id):
			_type(c, r.position.x, y, key, false)
			continue
		var cost := Gear.mana_cost(ui.my().get("skills", {}), id)
		if spent > 1.0 and absf(spent - cost) < 1.5 and Input.is_action_pressed("spell_%d" % (i + 1)):
			_cast[i] = now
		var got := clampf(float(n["mana"]) / maxf(cost, 1.0), 0.0, 1.0)
		var ok := got >= 1.0
		if ok and not hud._ready_was[i]:
			hud._ready_at[i] = now
		hud._ready_was[i] = ok
		var flash := clampf(1.0 - (now - hud._ready_at[i]) * 2.5, 0.0, 1.0)
		var hit := clampf(1.0 - (now - _cast[i]) * 6.0, 0.0, 1.0)
		c.draw_texture_rect(UiSkin.tex("spell_" + id), r.grow(-5.0 - 2.0 * hit), false, Color.WHITE if ok else Color(0.45, 0.45, 0.48))
		if not ok:                        # fills up from the bottom as mana comes back
			c.draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(SLOT - 2.0, (SLOT - 2.0) * (1.0 - got))), Color(0, 0, 0, 0.6))
		if flash > 0.0:
			c.draw_rect(r, Color(UiSkin.GOLD, flash), false, 1.5)
		_type(c, r.position.x, y, key, ok)


func _flask(c: Control, n: Dictionary, r: Rect2) -> void:
	var fl := int(n["flasks"])
	UiSkin.draw_art(c, r, "slot")
	var t := UiSkin.fine("flask_%d" % clampi(fl, 0, 4))
	if t != null:
		c.draw_texture_rect(t, r.grow(-1.0), false)
	_word(c, r.end + Vector2(-UiHud._wide(str(fl), 14, "b") - 4.0, -5), str(fl), UiSkin.BONE if fl > 0 else UiSkin.RED)
	_type(c, r.position.x, r.position.y, UiSkin.cap("flask"), fl > 0)


## The gun: what is in it, what you still have, and the key that brings it to your hand.
func _gun(c: Control, n: Dictionary, r: Rect2) -> void:
	var gun := String(n.get("gun", ""))
	var held := gun != "" and String(n.get("hand", "")) == "gun"
	UiSkin.draw_art(c, r, "slot_on" if held else "slot")
	if gun == "":
		return
	var mag := int(n.get("mag", 0))
	var full := maxi(int(n.get("mag_max", 1)), 1)
	var load := float(n.get("reload", 0.0))
	var free := Gear.free_ammo(ui.my())   # 6.2: a class that shoots first never runs out
	var stock := full if free else SimSiege.ammo_for(ui.state, ui.pid)
	c.draw_texture_rect(UiSkin.tex("gear_" + gun), Rect2(r.position + Vector2(6, 1), Vector2(32, 32)), false, Color(0.5, 0.5, 0.53) if mag <= 0 else (Color.WHITE if held else Color(0.8, 0.8, 0.8)))
	if load > 0.0:
		UiSkin.pour(c, Rect2(r.position + Vector2(4, SLOT - 6.0), Vector2(SLOT - 8.0, 2)), load, UiSkin.GOLD)
	else:
		var s := str(mag) if mag > 0 else ("Empty" if stock <= 0 else UiSkin.cap("reload"))
		var tail := " %d" % stock if mag > 0 else ""
		var w := UiHud._wide(s, 13, "b") + UiHud._wide(tail, 10)
		var at := r.position + Vector2((SLOT - w) * 0.5, SLOT - 4.0)
		var col := UiSkin.BONE.lerp(UiSkin.AMBER, clampf(float(n.get("load_glow", 0.0)) * 1.5, 0.0, 1.0)) if mag > 0 else (UiSkin.RED if stock <= 0 else UiSkin.AMBER)
		var used := _word(c, at, s, col, 13)
		_word(c, at + Vector2(used, 0), tail, UiSkin.DIM if free or stock > full else UiSkin.RED, 10, "")
	_type(c, r.position.x, r.position.y, UiSkin.cap("swap"), mag > 0)
