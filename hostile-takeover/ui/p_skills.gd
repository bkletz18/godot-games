class_name UiSkills
extends UiPanel
## Skills. In a shared game: the tree of your class (ui/tree.gd), yours alone. What you picked stands at the top left with its button,
## your points at the bottom. In a game against other companies: the company's four columns, each opening downward as points go in.

var pick := "stamina"
var _sure := false
var _lit := {}                        # skill -> when it was learned while this page is open: the light runs to it
var _had := {}

## What the four columns are called on screen. The classes (Swordsman, Gunner, Explosives expert) come from your kit, so the
## skills must not sound like classes. Only the names shown change: the ids and the saves stay.
const NAMES := {"fight": "Body", "gun": "Aim", "magic": "Focus", "trade": "Business"}
## 5.7: the column that suits each class is marked as suggested. Nothing is locked.
const SUGGEST := {"blade": "fight", "gun": "gun", "blast": "fight", "engineer": "fight", "medic": "fight", "mage": "magic"}


static func branch(id: String) -> String:
	return NAMES.get(id, String(Gear.BRANCHES.get(id, id)))


## A reason from the rules, with the column names as this page shows them.
static func plain(why: String) -> String:
	for id: String in Gear.BRANCHES:
		why = why.replace(" in %s first" % Gear.BRANCHES[id], " in %s first" % branch(id))
	return why


func opened() -> void:
	_sure = false
	_lit.clear()
	_had = _skills().duplicate()
	ui._layout()                          # the tree takes the whole width


## Yours in a shared game, the company's in one against others (there the two are the same Dictionary)
func _skills() -> Dictionary:
	return ui.my().get("skills", {})


func _points() -> int:
	return int(ui.my().get("points", 0))


func _as_company() -> Dictionary:      # what Gear.can_learn reads, even while a field is missing
	return {"skills": _skills(), "points": _points()}


func sig() -> String:
	return "%s|%s|%d|%d|%s|%s" % [pick, _skills(), _points(), ui.me().get("level", 1), _sure, Gear.klass_of(ui.my()) if ui.together() else ""]


func build() -> void:
	head("skills", "Skills")
	if ui.together():
		_tree()
		return
	_top()
	var cols := UiSkin.row([], 12)
	for br: String in Gear.BRANCHES:
		var v := UiSkin.col([], 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := Gear.spent(_skills(), br)
		var h := UiSkin.lab(branch(br), UiSkin.TEXT, 17)
		h.add_theme_font_override("font", UiSkin.font("t"))
		v.add_child(UiSkin.row([UiW.Glyph.new({"fight": "melee", "gun": "gun", "magic": "spells", "trade": "stocks"}[br], 20, UiSkin.BONE), h, UiSkin.grow(""), UiSkin.lab("%d spent" % n if n > 0 else "", UiSkin.DIM)], 8))
		var tip := UiSkin.lab("Suggested" if ui.together() and SUGGEST.get(Gear.klass_of(ui.my()), "") == br else "", UiSkin.AMBER, 12, true)      # for your class
		tip.set_meta("suggest", br)
		v.add_child(tip)
		v.add_child(UiTitle.gap(2))
		var first_ := true
		for id: String in Gear.SKILLS:
			if Gear.SKILLS[id]["branch"] == br and not (ui.together() and id in Gear.NOT_TOGETHER):      # Market maker: no company to own there
				var k := Knot.new(id, int(_skills().get(id, 0)), plain(Gear.can_learn(_as_company(), id)), n, id == pick, first_)
				k.hit.connect(func() -> void:
					pick = id
					_redo_soon())
				v.add_child(k)
				first_ = false
		cols.add_child(v)
		v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(cols)
	_detail()


func _top() -> void:
	var lv := int(ui.me().get("level", 1))
	var pts := _points()
	var big := UiSkin.lab("Level %d" % lv, UiSkin.TEXT, 20)
	big.add_theme_font_override("font", UiSkin.font("t"))
	var bar := UiW.Meter.new(12, UiSkin.BONE)
	var num := UiSkin.lab("", UiSkin.DIM)
	live(func() -> void:
		var need := Gear.xp_for(int(ui.me().get("level", 1)))
		var xp := float(ui.me().get("xp", 0.0))
		bar.put(xp / maxf(need, 1.0))
		num.text = "%d of %d to the next level" % [int(xp), need])
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var p := UiSkin.lab("%d point%s to spend" % [pts, "" if pts == 1 else "s"], UiSkin.AMBER if pts > 0 else UiSkin.DIM, 17, true)
	var line := UiSkin.row([big, bar, num, p], 14)
	pinned.add_child(line)
	var total := 0
	for br: String in Gear.BRANCHES:
		total += Gear.spent(_skills(), br)
	if total == 0:
		return
	var cost := 2000 + 500 * lv
	if not _sure:
		line.add_child(UiW.Btn.new("Start over...", func() -> void:
			_sure = true
			_redo_soon(), "tab"))
		return
	var yes := UiW.Btn.new("Yes, start over", func() -> void:
		_sure = false
		ui.cmd("respec"), "bad")
	live(func() -> void: yes.put("Yes, start over", short_of(cost)))
	pinned.add_child(UiSkin.row([UiSkin.grow(""), UiSkin.lab("Take back all %d points for %s?" % [total, Defs.fmt(cost)], UiSkin.TEXT, 14, true), yes, UiW.Btn.new("No", func() -> void:
		_sure = false
		_redo_soon())], 8))


func _detail() -> void:
	var d: Dictionary = Gear.SKILLS[pick]
	var have := int(_skills().get(pick, 0))
	var most := int(d["most"])
	var id := pick
	var text := words("%s   %d of %d" % [d["title"], have, most], ("Next rank: %s" if have < most else "Each rank gave: %s") % d["about"])
	var spare := UiSkin.lab("Costs 1 point", UiSkin.DIM)
	spare.visible = have < most
	var why := plain(Gear.can_learn(_as_company(), id))
	var no := UiSkin.row([UiW.Glyph.new("ok" if why == "Fully learned" else ("locked" if why.begins_with("Spend") else "warn"), 16, UiSkin.BONE if why == "Fully learned" else UiSkin.AMBER), UiSkin.lab(why, UiSkin.BONE if why == "Fully learned" else UiSkin.AMBER)], 6)
	no.visible = why != ""
	var b := UiW.Btn.new("Learn", func() -> void: ui.cmd("learn", {"id": id}), "go", why).big(170)
	var card := UiSkin.card([UiSkin.row([UiSkin.icon("skill_" + id, 48), text, UiSkin.col([no, spare], 2), b], 14)])
	foot.add_child(card)


# ---- the tree of a class ----

const ASIDE := 300.0                  # how wide the words beside the tree are

func _tree() -> void:
	var f := Gear.klass_of(ui.my())
	if f == "":
		empty("skills", "Every class has its own skill tree. Pick your class first, on the Class page.")
		return
	var all := SkillTree.nodes(f)
	if not all.has(pick):
		pick = String(SkillTree.swap({pick: 1}, f).keys().front()) if not SkillTree.node(pick).is_empty() else f + "_w1"
	for id: String in _skills():
		if not _had.has(id):
			_lit[id] = Time.get_ticks_msec()
	_had = _skills().duplicate()
	var fan := UiTree.new(f, _skills(), _points(), pick, _lit)
	fan.custom_minimum_size.y = 400.0
	fan.picked.connect(func(id: String) -> void:
		pick = id
		_redo_soon())
	fan.wanted.connect(func(id: String) -> void:
		pick = id
		if SkillTree.can_learn(f, _skills(), _points(), id) == "":
			ui.cmd("learn", {"id": id})
		_redo_soon())
	body.add_child(fan)
	var words_ := _picked(f)
	if ui.size.x >= 1000.0:
		words_.position = Vector2(4, 2)
		words_.custom_minimum_size.x = ASIDE
		fan.add_child(words_)
	else:                                 # no room beside it
		foot.add_child(UiSkin.card([words_]))
	var p := _purse()
	fan.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 4)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var over := _over()
	fan.add_child(over)
	over.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	over.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	over.grow_vertical = Control.GROW_DIRECTION_BEGIN


## The skill you picked: its name, its price, what it does, and the button or why there is none
func _picked(f: String) -> Control:
	var d := SkillTree.node(pick)
	var id := pick
	var why := SkillTree.can_learn(f, _skills(), _points(), id)
	var name_ := UiSkin.lab(d.title, UiSkin.BONE, 24)
	name_.add_theme_font_override("font", UiSkin.font("t"))
	var mine := why == "Learned"
	var price := UiSkin.grow("Learned" if mine else "%d skill point%s" % [d.cost, "" if int(d.cost) == 1 else "s"], UiSkin.BONE if mine else UiSkin.AMBER, 15, true)
	var kids: Array = [name_, UiSkin.rule(), UiSkin.row([price, UiSkin.lab("For the whole company" if d.add.keys().any(func(k: String) -> bool: return k in SkillTree.COMPANY) else SkillTree.BRANCHES[d.branch], UiSkin.DIM)], 8),
		UiSkin.para(d.about + ".", UiSkin.TEXT, 15)]
	if not mine:
		if why != "":
			kids.append(UiSkin.row([UiW.Glyph.new("locked" if why.begins_with("Learn ") else "warn", 16, UiSkin.AMBER), UiSkin.para(why, UiSkin.AMBER)], 6))
			return UiSkin.col(kids, 6)
		var b := UiW.Btn.new("Learn", func() -> void: ui.cmd("learn", {"id": id}), "go").big(150)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		kids.append(b)
	return UiSkin.col(kids, 6)


## Points to spend, and the way to the next one
func _purse() -> Control:
	var n := _points()
	var what := UiSkin.lab("%d skill point%s to spend" % [n, "" if n == 1 else "s"], UiSkin.AMBER if n > 0 else UiSkin.DIM, 15)
	what.add_theme_font_override("font", UiSkin.font("t"))
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := UiW.Meter.new(8, UiSkin.BONE)
	bar.custom_minimum_size.x = 220
	var next := UiSkin.lab("", UiSkin.DIM, 13)
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	live(func() -> void:
		var lv := int(ui.me().get("level", 1))
		var need := Gear.xp_for(lv)
		var xp := float(ui.me().get("xp", 0.0))
		bar.put(xp / maxf(need, 1.0))
		next.text = "Level %d. %d of %d to the next" % [lv, int(xp), need])
	var c := UiSkin.col([what, bar, next], 4)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _over() -> Control:
	var total := SkillTree.spent(_skills())
	if total == 0:
		return UiSkin.col([])
	if not _sure:
		return UiW.Btn.new("Start over...", func() -> void:
			_sure = true
			_redo_soon(), "tab")
	var cost := SimGrowth.respec_cost(ui.me())
	var yes := UiW.Btn.new("Yes, start over", func() -> void:
		_sure = false
		ui.cmd("respec"), "bad")
	live(func() -> void: yes.put("Yes, start over", short_of(cost)))
	var ask := UiSkin.lab("Take back your %d point%s for %s?" % [total, "" if total == 1 else "s", Defs.fmt(cost)], UiSkin.TEXT, 14, true)
	return UiSkin.col([ask, UiSkin.row([UiSkin.grow(""), yes, UiW.Btn.new("No", func() -> void:
		_sure = false
		_redo_soon())], 8)], 6)


## One skill in the four columns, with the line that leads to it.
class Knot extends Control:
	signal hit
	var id := ""
	var rank := 0
	var why := ""
	var on := false
	var top := false
	var need := 0
	var _hot := false

	func _init(id_: String, rank_: int, why_: String, spent: int, on_: bool, top_: bool) -> void:
		id = id_
		rank = rank_
		why = why_
		on = on_
		top = top_
		need = maxi(0, int(Gear.SKILLS[id]["after"]) - spent)
		custom_minimum_size = Vector2(140, 60)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func() -> void: _hot = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hot = false; queue_redraw())

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			hit.emit()

	func _draw() -> void:
		var most := int(Gear.SKILLS[id]["most"])
		var shut := need > 0 and rank == 0
		var full := rank >= most
		var open := why == ""
		var r := Rect2(0, 0 if top else 9, size.x, size.y - (0 if top else 9) - 1)
		if not top:
			draw_rect(Rect2(28, 0, 3, 9), Color("3a2c28") if shut else UiSkin.BONE.darkened(0.3))
		var line := UiSkin.BONE if on else (UiSkin.AMBER.darkened(0.15) if open else (Color("8f7160") if _hot else (UiSkin.BONE.darkened(0.45) if rank > 0 else UiSkin.LINE)))
		UiSkin.plate(self, r, Color("29231a") if on or full else (UiSkin.CELL_HI if _hot else UiSkin.CELL), line, 8, 2.0 if on or open else 1.0)
		var px := minf(r.size.y - 12.0, 42.0)
		draw_texture_rect(UiSkin.tex("skill_" + id), Rect2(8, r.position.y + (r.size.y - px) * 0.5, px, px), false, Color(0.4, 0.42, 0.48) if shut else Color.WHITE)
		var x := px + 18.0
		var f := UiSkin.font("b")
		var s := String(Gear.SKILLS[id]["title"])
		while s.length() > 4 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > size.x - x - 6.0:
			s = s.left(-1)
		draw_string(f, Vector2(x, r.position.y + r.size.y * 0.5 - 4), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiSkin.DEAD if shut else UiSkin.TEXT)
		var y := r.position.y + r.size.y * 0.5 + 8.0
		if shut:
			UiGlyph.draw(self, "locked", Rect2(x - 1, y - 3, 14, 14), UiSkin.DEAD)
			draw_string(UiSkin.font(), Vector2(x + 18, y + 10), "%d more point%s" % [need, "" if need == 1 else "s"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiSkin.DEAD)
			return
		for i in most:
			draw_rect(Rect2(x + i * 17, y, 13, 7), UiSkin.BONE if i < rank else Color("3a2c28"))
