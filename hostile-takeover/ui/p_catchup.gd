class_name UiCatchup
extends UiPanel
## "While you were away": what the team did without you, what you got for it, and a pick for each mystery box you missed (sim/catchup.gd).
## Opens by itself once when you sit down. While picks are left, the box button beside the mail brings it back.

var _shown := {}      # the page as it was when it opened: the host clears it as soon as it has been seen


static func waiting(p: Dictionary) -> bool:
	return not SimCatchup.of(p).get("page", {}).is_empty()


func opened() -> void:
	var page: Dictionary = SimCatchup.of(ui.my()).get("page", {})
	_shown = page.duplicate(true)
	if not page.is_empty():
		ui.cmd("catchup", {"do": "seen"})


func _points() -> int:
	return int(ui.my().get("points", ui.me().get("points", 0)))      # a player's own with the skill tree, the company's without


func sig() -> String:
	return "%s|%d|%s" % [SimCatchup.owed(ui.my()), _points(), _shown.hash()]


func build() -> void:
	var fresh: bool = _shown.get("fresh", false)
	head("bag", "Missed packages" if _shown.is_empty() else ("Caught up" if fresh else "While you were away"))
	if not _shown.is_empty():
		body.add_child(UiSkin.para(_team(), UiSkin.TEXT, 15))
	var owed := SimCatchup.owed(ui.my())
	if not owed.is_empty():
		_box(owed)
	elif _shown.is_empty():
		empty("ok", "You have picked something from every package you missed.")
	if _shown.is_empty():
		return
	var got: Array = []
	if _points() > 0:
		var go := UiW.Btn.new("Spend them", func() -> void: ui.open("skills")).big(120, 32, 14)
		var n := _points()
		got.append(UiSkin.row([UiW.Glyph.new("skills", 18, UiSkin.BONE), UiSkin.grow("%d skill point%s to spend" % [n, "" if n == 1 else "s"], UiSkin.TEXT, 15), go], 8))
	var lent: Array = _shown.get("lent", [])
	if not lent.is_empty():
		var names: PackedStringArray = []
		for id: String in lent:
			names.append(Gear.KIT[id].title)
		got.append(note("gear", "%d class item%s on loan, so you keep up: %s. A real one takes a lent one's place." % [lent.size(), "" if lent.size() == 1 else "s", ", ".join(names)], UiSkin.BONE))
	for move: String in _shown.get("moves", []):
		got.append(note("melee", "%s, a move everyone else already has. Put it on at headquarters or the camp." % SimHunt.Specials.title(move), UiSkin.BONE))
	var quests: Array = SimCatchup.of(ui.my()).get("quests", [])
	if not quests.is_empty():
		got.append(note("people", "%d town quest%s your friends finished. Accept %s and hand %s in, there is nothing to redo." % [quests.size(), "" if quests.size() == 1 else "s",
			"it" if quests.size() == 1 else "them", "it" if quests.size() == 1 else "them"], UiSkin.BONE))
	if not got.is_empty():
		body.add_child(UiSkin.head("Yours"))
		for g: Control in got:
			body.add_child(g)


## "Your company went from level 3 to 7, beat 2 bosses and put up 9 buildings."
func _team() -> String:
	var was: Dictionary = _shown.was
	var now: Dictionary = _shown.now
	var did: PackedStringArray = []
	if int(now.level) > int(was.level):
		did.append("reached level %d" % now.level if _shown.fresh else "went from level %d to %d" % [was.level, now.level])
	for k: Array in [["bosses", "beat %d boss%s", "es"], ["plots", "claimed %d plot%s of land", "s"], ["builds", "put up %d building%s", "s"]]:
		var n := int(now[k[0]]) - int(was[k[0]])
		if n > 0:
			did.append(k[1] % [n, "" if n == 1 else k[2]])
	var start := "Before you came, your company " if _shown.fresh else "In %s without you, your company " % _span(_shown.gone)
	if did.is_empty():
		return start + "kept things running."
	var last := did[-1]
	did.remove_at(did.size() - 1)
	return start + (", ".join(did) + " and " if not did.is_empty() else "") + last + "."


static func _span(sec: float) -> String:
	var m := maxi(1, roundi(sec / 60.0))
	if m < 60:
		return "%d minute%s" % [m, "" if m == 1 else "s"]
	return "%d h %d min" % [m / 60, m % 60]


func _box(owed: Array) -> void:
	var n := owed.size()
	body.add_child(UiSkin.head("You missed %s. Pick one" % ("a severance package" if n == 1 else "%d severance packages" % n)))
	for id: String in owed[0].ids:
		var r: Dictionary = Boons.BOX[id]
		var col: Color = Boons.COLORS[int(r.tier)]
		var take := UiW.Btn.new("Take", func() -> void: ui.cmd("catchup", {"do": "pick", "id": id}), "go").big(96, 36, 15)
		take.set_meta("pick", id)
		var text := UiSkin.col([UiSkin.row([UiSkin.grow(String(r.title), UiSkin.TEXT, 16, true), UiSkin.lab(Boons.TIERS[int(r.tier)], col, 13, true)], 8), UiSkin.para(String(r.about) + ".", UiSkin.TEXT, 14)], 2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(UiSkin.card([UiSkin.row([UiSkin.icon(String(r.icon), 36), text, take], 12)], 4, col.darkened(0.4)))
	body.add_child(UiSkin.para("It stays with you for the rest of the game." + (" The next one comes after this." if n > 1 else ""), UiSkin.DIM, 13))
