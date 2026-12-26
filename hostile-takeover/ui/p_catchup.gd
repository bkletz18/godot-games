class_name UiCatchup
extends UiPanel
## "While you were away": what the team did without you, what you got for it, with the packs you missed (sim/catchup.gd).
## Opens by itself once when you sit down. Packs left sealed wait under Character, Cards, like any other.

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


## The missed packs that are still sealed, best first
func _left() -> Array:
	var ids: Array = _shown.get("packs", [])
	return Packs.of(ui.my()).filter(func(x: Dictionary) -> bool: return int(x.id) in ids)


func sig() -> String:
	return "%s|%d|%s" % [_left(), _points(), _shown.hash()]


func build() -> void:
	var fresh: bool = _shown.get("fresh", false)
	head("bag", "Caught up" if fresh else "While you were away")
	if _shown.is_empty():
		empty("ok", "You are up to date.")
		return
	body.add_child(UiSkin.para(_team(), UiSkin.TEXT, 15))
	var list := _left()
	if not list.is_empty():
		_packs(list)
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


func _packs(list: Array) -> void:
	var n := list.size()
	body.add_child(UiSkin.head("%d pack%s kept for you" % [n, "" if n == 1 else "s"]))
	var row := UiSkin.row([], 14)
	for k: String in ["legend", "rare", "basic"]:
		var of_kind := list.filter(func(x: Dictionary) -> bool: return x.kind == k).size()
		if of_kind > 0:
			row.add_child(UiSkin.row([UiSkin.icon(Packs.icon(k), 44), UiSkin.lab("%d %s" % [of_kind, "Legendary" if k == "legend" else k.capitalize()], (Packs.KINDS[k].color as Color).lightened(0.35), 16, true)], 6))
	var full := row.get_child_count() > 2      # three kinds: the button goes below them, or the page would grow over the game
	var last := UiSkin.row([], 14) if full else row
	last.add_child(UiSkin.grow(""))
	var next: int = list[0].id
	var rip := UiW.Btn.new("Rip one", func() -> void: ui.open_pack(next), "go").big(120, 40, 16)
	rip.set_meta("rip", next)
	live(func() -> void: rip.put("Rip one", SimPacks.can_open(ui.state, ui.pid)))
	last.add_child(rip)
	body.add_child(UiSkin.card([row, last] if full else [row], 4))
	body.add_child(UiSkin.para("Their cards are yours to play, but can't be traded. The rest wait under Character, Cards.", UiSkin.DIM, 13))
