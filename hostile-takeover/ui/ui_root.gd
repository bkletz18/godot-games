class_name UiRoot
extends Control
## The only entry point to the menus. Reads state, sends commands, draws nothing of the world.

signal build_picked(kind: String)   # a Defs.BUILDS key, "claim", or "" to stop
signal crop_picked(good: String)    # paint this crop, "" to stop
signal panel_changed(open: bool)
signal menu_choice(what: String, info: Dictionary)

## send.call(what, args). The answer comes back through show_reply().
var send: Callable
const SAVE := Session.SAVE
const UiSchool := preload("res://ui/school.gd")      # a lesson: its steps and its card
const UiPause := preload("res://ui/pause_menu.gd")      # the Esc menu

var cid := 0                           # my company
var pid := 0                           # me as a fighter
var state := {}
var net := {}
var target := 0
var picked := ""       # what the build tray has in hand
var crop := ""                         # the seed in hand. While it is set, picked is "field"
var _seed := "wheat"
var bill := 0.0
var bill_at := -99.0
var practice := false
var ledger: Array = []  # [time, what for, amount] of recent cash changes
var rules: UiRules
var goals: UiGoals
var facts: UiFacts
var venture: UiVenture
var raid := {}         # the last warning about a raid, see show_event
var land := UiMapLand.new()      # the ground both maps draw
var mark: Variant = null         # the place you marked on the map, in metres
var mark_name := ""
var code := ""         # what friends type to join, "" while it is being worked out
var code_note := ""
var hosting := false

var _panels := {}
var _stack: Array[UiPanel] = []
var _hud: UiHud
var _stage: UiStage
var _nav: GridContainer           # one row; two when a row with the names on does not fit
var _wheel: Control               # ui/wheel.gd: the order wheel on the orders key
var _orders_held := false
var _nav_btns := {}
var _last := {"company": "company", "character": "kit"}      # the page each of the two big menus was left on
var _gear_tab := "melee"          # the tab the Gear page was left on
var _title: UiTitle
var _menu: UiPause               # ui/pause_menu.gd
var _settings: UiSettings
var _toast: VBoxContainer
var _cards: UiCards
var _pips: UiDeckPips            # ui/deck_pips.gd: the cards on your moves while you fight
var _rip: UiRip                  # ui/rip.gd: a pack in your hands
var _notes: UiNotes
var _map: UiMap
var _mini: UiMapMini
var school: UiSchool                 # a lesson and its card, see ui/lessons.gd
var _at_region := ""             # the region you are in, once you are well inside it
var _next_region := ""
var _region_t := 0.0
var _wait := 0.0
var _dirty := true
var _tip := ""
var _tip_ok := true
var _just_dropped := ""            # the group of the page that made room for the one that opens now

const TOP := 56.0          # panels start here
const LOW := 72.0          # and end this far above the bottom
const BODY_W := 404.0      # the plate with your health, bottom left: the menu buttons stay right of it
const Wheel := preload("res://ui/wheel.gd")
const UiForge := preload("res://ui/p_forge.gd")      # 6.3: abilities on weapons, at the forge
var pad: Control = null               # the controller (ui/pad.gd), put here by main.gd
var _caught_up := false               # "While you were away" has opened by itself since you sat down
const MORE := [["chapter", KEY_J], ["mail", KEY_P]]      # menus without a button in the row, and the key each has unless the project gives it one
## The five menu buttons: [id, name, the action whose key it shows]. Stocks is a sixth, only in a game against other companies.
const NAV := [["build", "Build", "build"], ["company", "Company", "company"], ["market", "Market", "market"], ["character", "Character", "gear"], ["map", "Map", "map"], ["stocks", "Stocks", "stocks"]]
## The two buttons that hold several pages: [page id, name, the panel it shows, that panel's tab or ""]
const PAGES := {"company": [["company", "Overview", "company", ""], ["assets", "Buildings", "assets", ""], ["bank", "Bank", "bank", ""]],
	"character": [["kit", "Class", "gear", "kit"], ["gear", "Gear", "gear", ""], ["skills", "Skills", "skills", ""], ["cards", "Cards", "cards", ""]]}
const OLD_KEYS := ["cards", "gear", "skills", "bank", "assets"]      # keys from before the five buttons: each still opens its page


func _ready() -> void:
	theme = UiSkin.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_scale()
	UiW.Btn.complain = show_reply
	rules = UiRules.new(self)
	goals = UiGoals.new(self)
	facts = UiFacts.new(self)
	venture = UiVenture.new(self)
	ensure_keys()
	school = UiSchool.new(self)
	_hud = UiHud.new(self)
	add_child(_hud)
	_pips = UiDeckPips.new(self)
	add_child(_pips)
	_mini = UiMapMini.new(self)
	add_child(_mini)
	_stage = UiStage.new()
	add_child(_stage)
	_cards = UiCards.new(self)         # below the panels: gear can be changed between two depths
	add_child(_cards)
	_notes = UiNotes.new(self)
	add_child(_notes)
	for p: Array in [["build", UiBuild.new(self, 480)], ["market", UiMarket.new(self, 480)], ["bank", UiBank.new(self, 480)],
			["stocks", UiStocks.new(self, 480)], ["assets", UiAssets.new(self, 480)], ["company", UiCompany.new(self, 480)], ["gear", UiGear.new(self, 480)], ["skills", UiSkills.new(self, 480)], ["cards", UiDeck.new(self, 480)], ["target", UiTarget.new(self, 340)],
			["chapter", UiChapter.new(self, 480)], ["venture", UiVenturePanel.new(self, 480)], ["mail", UiMail.new(self, 480)], ["files", preload("res://ui/p_files.gd").new(self, 480)], ["portal", UiPortal.new(self, 480)], ["town", UiTown.new(self, 480)], ["forge", UiForge.new(self, 520)], ["catchup", UiCatchup.new(self, 480)]]:
		var n: UiPanel = p[1]
		_panels[p[0]] = n
		add_child(n)
	_nav = GridContainer.new()
	_nav.columns = NAV.size()
	_nav.add_theme_constant_override("h_separation", 3)
	_nav.add_theme_constant_override("v_separation", 3)
	_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_nav)
	_nav.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_nav.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place(_nav, 1, 1, 1, 1, -8, -8, -8, -8)
	for n: Array in NAV:
		var id: String = n[0]
		var b := UiW.Nav.new(id, n[1], func() -> void: toggle(id), n[2])
		_nav_btns[id] = b
		_nav.add_child(b)
	_map = UiMap.new(self)
	add_child(_map)
	_rip = UiRip.new(self)
	add_child(_rip)
	add_child(school)                  # over the map: a lesson goes on while you look at it
	_toast = UiSkin.col([], 6)
	add_child(_toast)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_wheel = Wheel.new(self)
	add_child(_wheel)
	_title = UiTitle.new(self)
	add_child(_title)
	move_child(_toast, -1)
	_menu = UiPause.new(self)
	add_child(_menu)
	_settings = UiSettings.new(self)
	add_child(_settings)
	resized.connect(_layout)
	_layout()
	_show_game(false)


## Everything that depends on how much room there is. Big menus on a small screen get the compact buttons.
func _layout() -> void:
	for id: String in _panels:
		var n: UiPanel = _panels[id]
		if id == "target":
			_place(n, 0, 0, 0, 0, 8, TOP, 348, TOP)
			continue
		if id == "skills" or id == "cards":
			n.custom_minimum_size.x = size.x - 16.0 if size.x < 1160.0 or together() and id == "skills" else minf(size.x - 356.0, 1040.0)      # leaves your health in view when there is room
		n.grow_horizontal = Control.GROW_DIRECTION_BEGIN      # whatever is wider than planned grows into the screen, never off its right edge
		_place(n, 1, 0, 1, 1, -8 - n.custom_minimum_size.x, TOP, -8, -maxf(low(), 106.0) if id == "skills" and together() else -low())      # the tree is as wide as the screen: it ends above your health
	_nav_rows()
	_notes.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_place(_notes, 1, 1, 1, 1, -8, -low() - 8.0, -8, -low() - 8.0)
	_place(_toast, 0.5, 1, 0.5, 1, 0, -210, 0, -210)
	_dirty = true


## The menu buttons keep their names at every size. When one row of them does not fit beside your health, they stand in two.
func _nav_rows() -> void:
	var n := maxi(_shown_nav(), 1)
	var cols := n if nav_wide() <= size.x - BODY_W - 16.0 else ceili(n / 2.0)
	if _nav.columns != cols:
		_nav.columns = cols
		_place(_nav, 1, 1, 1, 1, -8, -8, -8, -8)      # back into its corner: it grows up and left from there
		_layout.call_deferred()           # the panels end above the buttons


## How far above the bottom the panels end: above the menu buttons, however many rows they take.
func low() -> float:
	return LOW if _nav == null or _nav.columns >= _shown_nav() else LOW + 59.0


## How wide the menu buttons are when they stand in one row.
func nav_wide() -> float:
	var w := 0.0
	for b: UiW.Nav in _nav_btns.values():
		w += b.custom_minimum_size.x + 3.0 if b.visible else 0.0
	return w


func _shown_nav() -> int:
	var n := 0
	for b: UiW.Nav in _nav_btns.values():
		n += 1 if b.visible else 0
	return n


## The chapter, mail and map keys, for as long as the project itself has none for them.
static func ensure_keys() -> void:
	for m: Array in MORE + [["map", KEY_M], ["assets", KEY_U], ["orders", KEY_T], ["cards", KEY_6]]:
		if not InputMap.has_action(m[0]):
			InputMap.add_action(m[0])
			var e := InputEventKey.new()
			e.physical_keycode = m[1]
			InputMap.action_add_event(m[0], e)


## Menu size from the settings. The whole 2D layer grows, so text stays sharp and mouse positions stay right.
func apply_scale() -> void:
	var k := clampf(float(Settings.v("ui_scale")), 0.8, 1.5)
	if not is_equal_approx(get_window().content_scale_factor, k):
		get_window().content_scale_factor = k


static func _place(c: Control, al: float, at: float, ar: float, ab: float, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	c.offset_bottom = b


# ---- what the lead calls ----

## my_pid: me as a fighter. my_cid: my company, worked out from the state when left out (versus: the same number).
func setup(my_pid: int, my_cid := 0) -> void:
	pid = my_pid
	cid = my_cid if my_cid > 0 else my_pid
	state = {}
	net = {}
	target = 0
	picked = ""
	crop = ""
	raid = {}
	mark = null
	_at_region = ""
	close_map()
	_map.fresh()
	ledger.clear()
	goals.reset()
	ensure_keys()
	_cards.fresh()
	_rip.fresh()
	_notes.fresh()
	_caught_up = false
	if hosting:
		_cards.push({"kind": "invite"})
	while not _stack.is_empty():
		close_panel(_stack[-1])
	_title.visible = false
	_menu.visible = false
	_settings.visible = false
	_hud.fresh()
	_show_game(true)
	_dirty = true


## Back to the title screen, with the reason if there is one.
func show_menu(why := "") -> void:
	while not _stack.is_empty():
		close_panel(_stack[-1])
	stop_building()
	close_map()
	_menu.visible = false
	_settings.visible = false
	_stage.put({}, Vector2.ZERO, 0.0)
	_cards.fresh()
	_notes.fresh()
	hosting = false
	code = ""
	code_note = ""
	school.end()
	_show_game(false)
	_title.visible = true
	_title.refresh()
	_title.say(why)


## The code friends type to join, and a line for when the router did not play along. Call it whenever either changes.
func set_code(new_code: String, note := "") -> void:
	code = new_code
	code_note = note
	hosting = hosting or new_code != "" or note != ""      # two empty ones only clear it
	if _menu:
		_fill_menu()


func show_state(s: Dictionary) -> void:
	state = s
	if Sim.firm(s, pid) > 0:
		cid = Sim.firm(s, pid)


func show_fighter(n: Dictionary) -> void:
	net = n


func show_event(e: Dictionary) -> void:
	var mine := Sim.mine(e, pid, cid)
	var ours := int(e.get("cid", 0)) == cid
	match String(e.get("kind", "")):
		"cash":
			if mine:
				var why := String(e.get("why", ""))
				ledger.append([float(state.get("t", 0.0)), why, float(e.get("n", 0))])
				if ledger.size() > 400:
					ledger.pop_front()
				if why.contains("Hospital"):
					bill = absf(float(e.get("n", 0)))
					bill_at = Time.get_ticks_msec() / 1000.0
		"won":
			_hud.banner("MARKET DOMINATED" if mine else "%s WINS" % UiSkin.co_name(state, int(e.get("cid", 0))).to_upper(), UiSkin.BONE if mine else UiSkin.RED)
		"boss":
			var what := String(e.get("what", ""))
			if what == "phase" and venture.fighting():      # in a siege the thin line under his health says what changed
				what = ""
			var who := UiRules.foe(String(e.get("boss", state.get("boss_kind", "warden")))).to_upper()
			if what == "dead" and not school.trying():
				UiFacts.remember(String(e.get("boss", state.get("boss_kind", "warden"))))
			if what == "wake":             # his own moment: the black band with his shape and his name
				_hud.intro(String(e.get("boss", state.get("boss_kind", "warden"))))
			_hud.banner({"phase": who + " IS FURIOUS", "dead": who.trim_prefix("THE ") + " LIQUIDATED"}.get(what, ""), UiSkin.BONE if what == "dead" else UiSkin.BLOOD.lightened(0.25))
		"takeover":
			if int(e.get("of", 0)) == cid:
				_hud.banner("YOU HAVE BEEN ACQUIRED", UiSkin.RED)
			elif int(e.get("by", 0)) == cid:
				_hud.banner("TAKEOVER COMPLETE", UiSkin.BONE)
		"level":
			if mine:                     # no banner: the glow on you, and a small note by the level number
				_hud.level_up(int(e.get("level", 1)))
		"spend":                         # about the shared money: for everybody in the company, whoever spent
			if ours:
				_hud.spent(e)
		"ask_spend":
			if ours:
				_hud.ask(e)
		"ask_spend_done":
			if ours:
				_hud.ask_done(e)
		"rule":
			show_reply(String(e.get("text", "")), true)
		"ping":
			show_ping(e)
		"kit":                           # 5.7: my class item is being made, is ready, or brought a new rank
			if mine and String(e.get("text", "")) != "" and e.get("what", "") in ["order", "ready", "take"]:
				show_reply(String(e["text"]), true)
		"work":
			if mine and String(e.get("text", "")) != "":
				show_reply(String(e["text"]), true)
		"klass":
			if mine and e.get("what", "") == "change":
				show_reply("You are now %s" % Gear.a_klass(String(e.get("id", ""))), true)
		"guide":
			if mine and e.get("what", "") == "done" and e.get("gift", false):
				show_reply(String(e.get("text", "")), true)
		"grave":
			if mine and e.get("what", "") == "taken":
				show_reply("You got your %s back" % Defs.fmt(float(e.get("n", 0))), true)
			elif mine and e.get("what", "") == "lost":
				show_reply("The %s you dropped is gone for good" % Defs.fmt(float(e.get("n", 0))))
		"hunt":
			if mine and e.get("what", "") == "start":
				show_reply("Creatures worth %s are near. Follow the marker" % Defs.fmt(float(e.get("n", 0))) if not e.has("lead") else String(e.get("text", "")), true)
		"special":                       # 5.9: a leader's move is mine, or I put one on
			if int(e.get("pid", 0)) == pid:
				if e.get("what", "") == "won":
					show_reply(String(e.get("text", "")), true)
				elif e.get("what", "") == "set":
					show_reply("%s is on your %s" % [Fighter.Specials.title(String(e.get("id", ""))), String(Gear.WEAPONS.get(e.get("on", ""), Gear.GUNS.get(e.get("on", ""), {})).get("title", "weapon")).to_lower()], true)
		"nest":
			if e.get("what", "") == "dead" and (mine or e.get("dealt", {}).has(cid)):
				show_reply("The nest is gone. The plots around it are for sale now", true)
		"cache":
			if mine:
				var got: Array[String] = []
				if float(e.get("cash", 0)) > 0.0:
					got.append(Defs.fmt(float(e["cash"])))
				if not e.get("goods", {}).is_empty():
					got.append(UiSkin.goods_list(e["goods"]))
				if not e.get("item", {}).is_empty():
					got.append(facts.title(e["item"]))
				show_reply("In the crate: %s" % (", ".join(got) if not got.is_empty() else "nothing but dust"), true)
		"box":
			_box(e)
		"raid":
			_raid(e)
		"siege":
			_siege(e)
		"base":
			_base(e)
		"file":                          # the company files: the whole team finds them together
			if ours and e.get("what", "") == "found":
				_hud.banner("THE LAIR IS OPEN" if e.get("opens", false) else String(e.get("count", "")).to_upper(), UiSkin.BONE, "The last file you needed. Go and wake the Warden" if e.get("opens", false) \
					else "Three of these open the Warden's siege" if int(e.get("n", 0)) == 1 and e.get("locked", false) else String(e.get("text", "")))
				show_reply("Read it with %s, under Venture" % UiSkin.key("chapter"), true)
			elif e.get("what", "") == "sealed" and int(e.get("pid", 0)) == pid:
				show_reply(String(e.get("text", "")))
		"cannon":                        # 5.14: a shot was called, or a shell did nothing
			if ours and e.get("what", "") == "call":
				if int(e.get("pid", 0)) == pid:
					show_reply(String(e.get("text", "")), true)
				elif int(e.get("gunner", 0)) == pid:
					show_reply("%s calls a shot on the %s%s" % [UiSkin.pl_name(state, int(e.get("pid", 0))), String(e.get("name", "target")).to_lower(), "" if _map.visible else ". %s: man the cannon" % UiSkin.key("cannon")], true)
			elif e.get("what", "") == "shrug" and int(e.get("pid", 0)) == pid:
				show_reply(String(e.get("text", "")))
		"travel":
			if int(e.get("pid", 0)) == pid and e.get("what", "") == "cancel":
				show_reply({"moved": "Travel stopped: you moved", "hurt": "Travel stopped: you were hit", "fought": "Travel stopped: you are fighting", "gone": "Travel stopped: the warp pad is gone"}.get(String(e.get("why", "")), "Travel stopped"))
		"deck":
			if int(e.get("pid", 0)) == pid:
				_deck(e)
		"rift":
			if mine or facts.inside():
				match String(e.get("what", "")):
					"open", "deeper": _hud.banner("DEPTH %d" % facts.depth(), UiSkin.BONE, "An elite is waiting at the bottom" if facts.depth() % 3 == 0 else "")
		"town":
			_town(e)
		"quest":
			_quest(e)
		"mastery":
			if int(e.get("pid", 0)) == pid:
				var at := int(e.rank)
				_hud.banner(String(Gear.Signature.ALL[e.id].title).to_upper() + ("" if at == 1 else ", RANK 2" if at == 2 else ", MASTERED"), UiSkin.AMBER,
					"%s: %s" % [Gear.WEAPONS.get(e.id, Gear.GUNS.get(e.id, {})).title, Gear.Signature.ALL[e.id].twist if at == 3 else Gear.Signature.say(e.id, at)])
			elif mine:
				_hud.say("%s learned %s" % [UiSkin.pl_name(state, int(e.get("pid", 0))), Gear.Signature.ALL[e.id].title])
	_hud.event(e)
	goals.event(e)
	school.event(e)
	_cards.event(e)
	_rip.event(e)
	_pips.event(e)
	_notes.event(e)


func _town(e: Dictionary) -> void:
	var me_ := int(e.get("pid", 0)) == pid
	match String(e.get("what", "")):
		"open":
			_hud.banner("THE PORTAL LEADS TO A TOWN", UiSkin.AMBER, "Shops, a blacksmith and people with work for you. Go to the portal")
		"enter":
			if me_:
				_hud.place(Town.TITLE, Town.ABOUT)
			elif int(e.get("cid", 0)) == cid:
				_hud.say("%s went to the town" % UiSkin.pl_name(state, int(e.get("pid", 0))))
		"dose":
			if me_:
				show_reply("%s: %s" % [Town.DOSES[e.id].title, Town.DOSES[e.id].about], true)
		"meal":
			if int(e.get("cid", 0)) == cid:
				show_reply("%s for everybody: %s" % [Town.MEALS[e.id].title, Town.MEALS[e.id].about] if me_ else "%s bought %s for the party: %s" % [UiSkin.pl_name(state, int(e.get("pid", 0))), String(Town.MEALS[e.id].title).to_lower(), Town.MEALS[e.id].about], true)
		"hungry":
			if int(e.get("cid", 0)) == cid:
				show_reply("The party's meal has worn off")
		"sober":
			if me_:
				show_reply("Your dose has worn off")


func _quest(e: Dictionary) -> void:
	if int(e.get("pid", 0)) != pid or not Town.QUESTS.has(e.get("id", "")):
		return
	var q: Dictionary = Town.QUESTS[e.id]
	match String(e.get("what", "")):
		"accept":
			show_reply("Quest: %s" % q.title, true)
		"ready":
			show_reply("%s is done. Take it to %s in the town" % [q.title, Town.PEOPLE[q.to].title], true)
		"done":
			var got: Dictionary = e.get("got", {})
			var what := String(q.title)
			if got.has("ability"):
				what = Town.ABILITIES[got.ability].title
			elif got.has("item"):
				what = facts.title(got.item)
			elif got.has("spell"):
				what = Gear.SPELLS[got.spell].title
			elif got.has("boon"):
				what = Boons.TOWN[got.boon].title
			_hud.banner(what.to_upper(), UiSkin.AMBER, Town.reward_text(e.id, Gear.klass_of(my())) if not got.has("ability") else Town.ABILITIES[got.ability].about)
			show_reply("%s: \"%s\"" % [Town.PEOPLE[q.to].title, q.done], true)


## Something happened to my cards
func _deck(e: Dictionary) -> void:
	var who := UiSkin.pl_name(state, int(e.get("by", 0)))
	match String(e.get("what", "")):
		"merge": show_reply("%s is level %d now" % [Deck.title(e.id), int(e.get("lv", 2))], true)
		"scrap": show_reply("%s became %d essence" % [Deck.title(e.id), int(e.get("n", 0))], true)
		"traded": show_reply("You and %s traded cards" % who, true)
		"refused": show_reply("%s does not want to trade" % who)


## A team mate (or you) pointed at something: a mark on the small map and the big one in their colour with their name, and a short line.
## The mark in the world is the view's. show_event calls this for every "ping" event, so nobody else has to.
func show_ping(e: Dictionary) -> void:
	if int(e.get("cid", cid)) == cid:
		_hud.ping(e)


## True while the order wheel is up (the orders key is held).
func wheel_open() -> bool:
	return _wheel.active


func _wheel_ok() -> bool:
	return _hud.visible and together() and not practice and not _title.visible and not _menu.visible and not _settings.visible and not _map.visible and not _cards.visible and not on_stage() and not me().is_empty()


## The orders key went down or up. down: open the wheel at the mouse, or in the middle of the free screen when the mouse is over a menu.
func hold_orders(down: bool) -> void:
	if down and not _wheel.active and _wheel_ok():
		var m := get_local_mouse_position()
		var free := Rect2(0, UiHud.BAR, free_right(), size.y - UiHud.BAR - low())
		_wheel.open(m if free.has_point(m) and not mouse_over_ui() and not (pad != null and pad.on) else free.get_center())
	elif not down and _wheel.active:
		_wheel.release()


func _state_fighters() -> int:
	return state.get("fighters", {}).size()


## The turns of a siege, across the screen. Won and lost get a card of their own (UiCards).
func _siege(e: Dictionary) -> void:
	var fam := String(e.get("family", ""))
	match String(e.get("what", "")):
		"start": _hud.intro("warden", "The siege begins. He hardens against whatever hurts him most.")
		"harden":
			if UiVenture.FAM.has(fam):
				_hud.warn_hard(fam, float(e.get("in", e.get("left", UiVenture.rule("WARN", 4.0)))))
		"stage":
			if int(e.get("stage", 0)) >= 2:       # a note, not a banner: the middle of the fight stays free
				var few := Sim.Files.has(state, "anchors")
				if _state_fighters() >= SimSiege.BIG_TEAM:
					show_reply("He takes root. Split up and break %s within %d s" % ["both anchors" if few else "all three anchors", int(SimSiege.ANCHOR_WITHIN)])
				else:
					show_reply("He takes root. Break his only anchor: he regrows while it stands" if few else "He takes root. Break the three anchors: he regrows while one stands")
		"anchor":
			if not e.get("up", false):          # one fell. Rising ones come with the stage
				var left := int(e.get("left", venture.anchors().size()))
				var within := ceili(float(e.get("within", 0.0)))
				show_reply("Anchor down. %d left, %d seconds" % [left, within] if left > 0 and within > 0 else "Anchor down. %d left" % left if left > 0 else "The last anchor is down. He regrows no more", true)
		"breaker":
			if e.get("do", "") == "tip":        # once a company, the first time there is something to break
				show_reply("Pam: he has hardened. Hold %s and order a breaker shell, it cracks him open" % UiSkin.cap("orders"), true)
			else:
				show_reply(String(e.get("text", "")), true)
		"retreat": show_reply(String(e.get("text", "Retreat. Everybody out")))
		"ready", "auto_shells": show_reply(String(e.get("text", "")), true)
		"pack", "anchors_back": show_reply(String(e.get("text", "")))


## The box a boss leaves (sim/box.gd). What I got is put into my hands by the pack screen; a friend's pack is one short line.
func _box(e: Dictionary) -> void:
	var text := String(e.get("text", ""))
	match String(e.get("what", "")):
		"drop":
			if Sim.Box.waits(Sim.Box.all(state).get(int(e.get("id", 0)), {}), pid):
				show_reply("The boss left a severance package. There is a pack of cards in it for each of you", true)
		"got":
			if int(e.get("pid", 0)) != pid:      # mine is put into my hands (ui/rip.gd)
				show_reply("%s took a %s" % [UiSkin.pl_name(state, int(e.get("pid", 0))), text], true)
		"home":
			if pid in e.get("who", []):
				show_reply(text, true)


## 5.12: the raid on the ore depot. Taking it gets a card of its own (UiCards).
func _base(e: Dictionary) -> void:
	var text := String(e.get("text", ""))
	match String(e.get("what", "")):
		"wake":
			_hud.banner("THE ORE DEPOT", UiSkin.RED, "Break into the yard, then shell the front door")
		"broken":
			if text != "" and (String(e.get("of", "")) != "wall" or e.get("how", "") != "shell"):
				show_reply(text, true)
		"room": show_reply(text)         # 5.17: what is in the room somebody has just opened
		"shrug", "sortie", "ward": show_reply(text)
		"clue", "unward", "beaten": show_reply(text, true)
		"ring":
			if text != "":
				show_reply(text)
		"mark":
			if int(e.get("pid", 0)) == pid:
				show_reply(text, e.get("fires", false))
		"won": _hud.banner("THE ORE DEPOT IS YOURS", UiSkin.BONE)
		"mend", "mended": show_reply(text)
		"mend_off", "picked", "held", "fixed": show_reply(text, true)
		"storm": _hud.banner("HOLD THE DEPOT", UiSkin.RED, "They want it back. Don't leave them alone on the yard")
		"shut": _hud.banner("THE DEPOT IS SHUT", UiSkin.RED, "The cannon has no reach round it. Drive them off, then repair it")


func _raid(e: Dictionary) -> void:
	var on := int(e.get("on", 0))
	var from := int(e.get("from", 0))
	match String(e.get("what", "")):
		"warn":
			raid = {"on": on, "from": from, "at": e.get("at"), "bid": int(e.get("bid", 0)), "until": float(state.get("t", 0.0)) + float(e.get("left", 15.0))}
		"over":
			raid = {}
			if on == cid:
				show_reply("The raid is over", true)
			elif from == cid:
				show_reply("Your squad is done at %s" % UiSkin.co_name(state, on), true)


## Called every frame with Fighter.stage while an ultimate runs, and {} otherwise. center and radius in screen units.
func show_stage(stage: Dictionary, center: Vector2, radius: float) -> void:
	_stage.put(stage, center, radius)
	if not stage.is_empty():
		close_map()
	var clear := _hud.visible and stage.is_empty()
	if _nav.visible != clear:
		_nav.visible = clear
		_toast.visible = clear          # notes would cover the circles
		_hud.slow()


## True while the circles are up: a click there belongs to the ultimate.
func on_stage() -> bool:
	return _stage.busy()


## Shows a short reason or note. "" does nothing.
func show_reply(text: String, good := false) -> void:
	school.answer(text)
	if text == "":
		return
	var line := UiSkin.BONE if good else UiSkin.AMBER
	for k in _toast.get_children():
		if k.get_meta("t", "") == text:
			_toast.remove_child(k)
			k.queue_free()
	while _toast.get_child_count() >= 3:
		var old := _toast.get_child(0)
		_toast.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", UiSkin.note(line, 16, 9))
	p.add_child(UiSkin.row([UiW.Glyph.new("ok" if good else "warn", 18, line), UiSkin.lab(text, UiSkin.TEXT, 15, true)], 8))
	p.set_meta("t", text)
	_toast.add_child(p)
	UiSkin.enter(p, Vector2(0, 12))
	var tw := p.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)


## Text beside the mouse while placing something: the price, or why it can't go there. "" hides it.
func set_cursor_tip(text: String, ok := true) -> void:
	_tip = text
	_tip_ok = ok


func set_target(bid: int) -> void:
	if bid != 0 and not state.get("builds", {}).has(bid):
		bid = 0
	target = bid
	var p: UiPanel = _panels["target"]
	if bid == 0:
		close_panel(p)
	else:
		open_panel(p)


func mouse_over_ui() -> bool:
	if pad != null and pad.aiming():
		return false
	if _title.visible or _menu.visible or _settings.visible or school.over_ui(get_global_mouse_position()):
		return true
	if not _hud.visible:
		return false
	if _map.visible or _rip.visible:
		return true
	var m := get_global_mouse_position()
	if _cards.visible or _notes.over(m) or _nav.get_global_rect().has_point(m) or _hud.over(m):
		return true
	for p in _stack:
		if p.visible and p.get_global_rect().has_point(m):
			return true
	return false


## The build tray or crop brush is open, so left click belongs to building.
func is_building() -> bool:
	return holding() or (_panels.has("build") and _panels["build"].visible)


func holding() -> bool:
	return picked != "" or crop != ""


func panel_open() -> bool:
	return not _stack.is_empty() or _menu.visible or _settings.visible or _map.visible or _rip.visible


## Is something open that the "what E does here" prompt (main.gd) would be drawn over? Any page (also Skills and the target page,
## which stand on the left), the map, settings, the pause menu and the orders wheel. Asked every frame, so no signal can be missed.
func covers_prompt() -> bool:
	if panel_open() or wheel_open() or _cards.visible:
		return true
	for id: String in _panels:
		if _panels[id].visible:
			return true
	return false


## Right click, and Esc: puts down what you are placing, else closes the top menu. True when it did something.
func right_click() -> bool:
	if _settings.visible:
		_settings.close()
		return true
	if _title.visible:
		return _title.back()
	if not _hud.visible:
		return false
	if _menu.visible:
		_menu.visible = false
		_changed()
		return true
	if _rip.visible:
		_rip.close()
		return true
	if _map.visible:
		close_map()
		return true
	if holding():
		stop_building()
		return true
	if not _stack.is_empty():
		close_panel(_stack[-1])
		return true
	return _cards.close()


func open_settings(tab := "") -> void:
	_settings.open(tab)


# ---- used by the panels ----

## My company.
func me() -> Dictionary:
	return state.get("companies", {}).get(cid, {})


## Me as a player: what I hold (weapon, armor, gun, item, gun_item, spells, kit), my name and colour.
func my() -> Dictionary:
	return state.get("players", state.get("companies", {})).get(pid, {})


func together() -> bool:
	return Sim.together(state)


func cmd(what: String, args := {}) -> void:
	goals.sent(what, args)
	if send.is_valid():
		send.call(what, args)
	_wait = minf(_wait, 0.05)


func in_hospital() -> bool:
	var d: Variant = net.get("down", false)
	return d if d is bool else float(d) > 0.0


func pick_build(kind: String) -> void:
	if kind == "field":                   # a field is planted by its seed
		pick_crop(crop if crop != "" else _seed)
		return
	if crop != "":
		crop = ""
		crop_picked.emit("")
	picked = "" if kind == picked else kind
	build_picked.emit(picked)
	_tuck()
	_dirty = true


func pick_crop(good: String) -> void:
	crop = "" if good == crop else good
	if crop != "":
		_seed = crop
	picked = "" if crop == "" else "field"
	build_picked.emit(picked)
	crop_picked.emit(crop)
	_tuck()
	_dirty = true


## The Build menu steps aside while you place something, so it never covers the land. It comes back when you stop.
func _tuck() -> void:
	var p: UiPanel = _panels["build"]
	if p in _stack:
		p.visible = not holding()
		if p.visible:
			p.redo()


func stop_building() -> void:
	if crop != "":
		pick_crop(crop)
	elif picked != "":
		pick_build(picked)
	_tip = ""


func map_open() -> bool:
	return _map.visible


## The big map. Everything else closes, and it closes when anything else opens.
func open_map() -> void:
	if _map.visible or practice or not _stage_clear():
		return
	while not _stack.is_empty():
		_drop(_stack[-1])
	stop_building()
	_map.open()
	_mini.slow()
	_changed()


## The big map for aiming the headquarters cannon: a click fires, right click or Esc leaves.
## gun: "cannon" at headquarters, or "mortar" beside the mortar while the ore depot stands (5.12)
func open_cannon(gun := "cannon") -> void:
	if _map.visible and _map.aim:
		return
	open_map()
	if _map.visible:
		_map.aim_on(gun)


func close_map() -> void:
	if _map.visible:
		_map.close()
		_changed()


## Puts your marker on the land, in metres. null takes it away. The screen points at it until you get there.
func set_mark(at: Variant, name_ := "") -> void:
	mark = at
	mark_name = name_


func toggle(id: String) -> void:
	if id == "map":
		if _map.visible:
			close_map()
		else:
			open_map()
		return
	if PAGES.has(id):      # a button with pages: shut whichever is open, else back to the page it was left on
		var shown := page_open(id)
		if shown != "":
			close_panel(_panels[_page(id, shown)[2]])
		else:
			show_page(id, String(_last[id]))
		return
	var p: UiPanel = _panels[_panel_id(id)]
	if id == "build" and holding() and p in _stack:
		stop_building()
	elif p.visible:
		close_panel(p)
	else:
		open_panel(p)


## The menu button a panel belongs to: "company" or "character" for the pages, "" for a panel without pages.
func group_of(panel: String) -> String:
	for g: String in PAGES:
		for pg: Array in PAGES[g]:
			if pg[2] == panel:
				return g
	return ""


func _page(group: String, id: String) -> Array:
	for pg: Array in PAGES[group]:
		if pg[0] == id:
			return pg
	return PAGES[group][0]


## A pack in your hands: this one, or the best one you have. Says why when it can't be opened here.
func open_pack(id := 0) -> void:
	var why := SimPacks.can_open(state, pid)
	if why != "":
		show_reply(why)
		return
	_rip.open(id)
	_changed()


## The page of a big menu that is on screen now, "" when the menu is shut.
func page_open(group: String) -> String:
	for pg: Array in PAGES[group]:
		var p: UiPanel = _panels[pg[2]]
		if p.visible and (pg[2] != "gear" or (pg[0] == "kit") == (p.tab == "kit")):
			return pg[0]
	return ""


## Opens one page of Company or Character.
func show_page(group: String, id: String) -> void:
	var pg := _page(group, id)
	var tab := String(pg[3])
	if pg[0] == "gear":
		tab = _gear_tab
	open(pg[2], tab)


## The page row for a panel: [[page id, name, lit, the tab id tests look for]] or [] for a panel that stands alone.
func pages_of(p: UiPanel) -> Array:
	var name_ := String(_panels.find_key(p))
	var g := group_of(name_)
	if g == "":
		return []
	var out := []
	var now := page_open(g)
	for pg: Array in PAGES[g]:
		if pg[0] == "cards" and not together():
			continue
		out.append([pg[0], pg[1], pg[0] == now, pg[3], g])
	return out


## Together has no chapters and no stock market: the chapter key opens the venture, and Stocks is not there.
func _panel_id(id: String) -> String:
	return "venture" if id == "chapter" and together() else id


func _stage_clear() -> bool:
	return _hud.visible and not _stage.busy()


func open_mail(id: int) -> void:
	open("mail")
	_panels["mail"].pick = id
	_panels["mail"].redo()


func open_item(id: int) -> void:
	open("gear", "items")
	_panels["gear"].item = id
	_panels["gear"].redo()


## What E does where you stand, when it is something the menus take care of: [key action, text] or []. The portal, and people in the town.
func prompt() -> Array:
	var who := facts.folk()
	if who != "":
		return ["use", "Go home" if who == "gate" else "Talk to %s, %s" % [Town.PEOPLE[who].title, String(Town.PEOPLE[who].job).to_lower()]]
	if not facts.at_portal() or facts.rift().get("phase", "") == "boss" and rules.boss_awake():
		return []
	return ["use", "The portal: %sthe Rift and the bosses" % ("the town, " if SimTown.open(state) else "")]


## Opens a panel by name: build market bank stocks company gear skills chapter mail portal town forge, or the map.
func open(id: String, tab := "") -> void:
	if id == "map":
		open_map()
		return
	id = _panel_id(id)
	if id == "stocks" and together() or id == "cards" and not together():
		return
	open_panel(_panels[id])
	if tab != "":
		_panels[id].tab = tab
		_panels[id].redo()


func open_panel(p: UiPanel) -> void:
	_map.close()
	if p != _panels["target"]:
		for o: UiPanel in _stack.duplicate():
			if o != p and o != _panels["target"]:
				_just_dropped = group_of(String(_panels.find_key(o)))
				_drop(o)
	var paging := not p.visible and _just_dropped == group_of(String(_panels.find_key(p))) and _just_dropped != ""
	_just_dropped = ""
	_stack.erase(p)
	_stack.append(p)
	if not p.visible and not paging:      # from one page of a menu to the next the window stays where it is
		p.visible = true
		p.come_in()
	p.visible = true
	_keep_page.call_deferred(p)
	p.opened()
	p.redo()
	_changed()


## Remembers where Company and Character were left, so their buttons come back to it.
func _keep_page(p: UiPanel) -> void:
	var name_ := String(_panels.find_key(p))
	var g := group_of(name_)
	if g == "" or not p.visible:
		return
	if name_ == "gear" and p.tab != "kit" and p.tab != "":
		_gear_tab = p.tab
	var now := page_open(g)
	if now != "":
		_last[g] = now


func close_panel(p: UiPanel) -> void:
	if p.visible:
		_drop(p)
		_changed()


func _drop(p: UiPanel) -> void:
	_stack.erase(p)
	p.visible = false
	if p == _panels["target"]:
		target = 0
	if p == _panels["build"]:
		stop_building()


func _changed() -> void:
	for id: String in _nav_btns:
		_nav_btns[id].on = nav_on(id)
		_nav_btns[id].queue_redraw()
	_dirty = true
	panel_changed.emit(not _stack.is_empty() or _map.visible or _rip.visible)


func nav_on(id: String) -> bool:
	if id == "map":
		return _map.visible
	return page_open(id) != "" if PAGES.has(id) else _panels[id].visible


## The menu button behind which a step of the guide waits: old panel names are folded into the five buttons.
func nav_for(id: String) -> String:
	var g := group_of(id)
	return g if g != "" else id


## Right edge of the space no panel covers.
func free_right() -> float:
	for p in _stack:
		if p != _panels["target"] and p.visible:
			return size.x - p.custom_minimum_size.x - 16.0
	return size.x


func left_taken() -> bool:
	return _panels["target"].visible or _panels["skills"].visible or _panels["cards"].visible


func tip() -> Array:
	return [_tip, _tip_ok] if holding() else ["", true]


# ---- running ----

func _process(dt: float) -> void:
	if not _hud.visible or me().is_empty():
		if _wheel.active:
			_wheel.release(true)
		return
	var held := InputMap.has_action("orders") and Input.is_action_pressed("orders")
	if held != _orders_held:              # only the moment it goes down or up: a test may open the wheel by hand
		_orders_held = held
		hold_orders(held)
	if _wheel.active and not _wheel_ok():
		_wheel.release(true)
	if _wheel.active == _toast.visible and _nav.visible:      # notes would cover the lower choices
		_toast.visible = not _wheel.active
	_wait -= dt
	if _wait <= 0.0 or _dirty:
		_wait = 0.2
		_dirty = false
		if target != 0 and not state["builds"].has(target):
			set_target(0)
		if _panels["portal"].visible and not facts.at_portal():
			close_panel(_panels["portal"])      # you walked away, or went in
		if _panels["forge"].visible and Sim.Smith.at_forge(state, pid, practice) != "":
			close_panel(_panels["forge"])
		if _panels["town"].visible and facts.folk() != _panels["town"].who:
			close_panel(_panels["town"])
		goals.tick()
		_cards.tick()
		_walk()
		_mini.slow()
		_nav.visible = _stage_clear() and not (_cards.visible and size.y < 600.0)      # big menus on a small screen: the card needs the room
		_nav_rows()
		if not _caught_up and not practice and _stack.is_empty() and _stage_clear() and not _cards.visible and UiCatchup.waiting(my()):
			_caught_up = true             # once each time you sit down: the host clears the page when it hears it was seen
			open("catchup")
		_notes.tick(not _cards.visible and not practice and facts.calm())
		for p in _stack:
			p.tick()
		_badges()
		_hud.slow()
		var right := free_right()
		_toast.offset_left = (right - size.x) * 0.5 if right > 420.0 else 0.0
		_toast.offset_right = _toast.offset_left
		_notes.offset_right = right - size.x - 8.0 if right > 420.0 else -8.0
		_notes.offset_left = _notes.offset_right
	_hud.fast()


## About five times a second: the marker goes when you reach it, and a new region says its name once you are well inside.
func _walk() -> void:
	var at := facts.me_at()
	if at.x < 0.0 or World.off_land(at):
		return
	if mark is Vector2 and at.distance_to(mark) < 5.0:
		set_mark(null)
	var r := facts.region_at(at)
	var id := String(r.get("id", ""))
	if id == "" or id == _at_region:
		_next_region = ""
		return
	if _at_region == "":                  # where the game starts needs no introduction
		_at_region = id
		return
	if id != _next_region:
		_next_region = id
		_region_t = Time.get_ticks_msec() / 1000.0
	elif Time.get_ticks_msec() / 1000.0 - _region_t > 1.0:
		_at_region = id
		_next_region = ""
		_hud.place(String(r["title"]), String(r.get("about", "")))


## A number on a menu button means something waits for you there.
func _badges() -> void:
	var m := me()
	var vote: Dictionary = state.get("vote", {})
	var n := {"character": int(my().get("points", m.get("points", 0))) + (Packs.of(my()).size() + SimDeck.asked(state, pid).size() if together() else 0), "company": rules.offers().size() + (1 if not together() and not vote.is_empty() and not vote.get("yes", {}).has(cid) else 0)}
	var want := goals.want()
	for id: String in _nav_btns:
		var b: UiW.Nav = _nav_btns[id]
		var hint: bool = nav_for(String(want.get("nav", ""))) == id and not nav_on(id)
		b.visible = (not practice or id == "character") and not (id == "build" and (facts.inside() or facts.in_town())) and not (id == "stocks" and together())
		if b.badge != int(n.get(id, 0)) or b.hint != hint:
			b.badge = int(n.get(id, 0))
			b.hint = hint
			b.queue_redraw()


## Right click over a menu never reaches the game, so it is caught here. Over the world, main.gd asks right_click() first.
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and not _settings.asking() and mouse_over_ui():
		right_click()
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	if e.is_action("close"):
		if not right_click() and _hud.visible and not _title.visible:
			open_menu()
		accept_event()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT and right_click():
		accept_event()
		return
	if _title.visible or not _hud.visible or _menu.visible or _settings.visible:
		return
	if e is InputEventKey and not _hud.asked().is_empty() and (e as InputEventKey).physical_keycode in [UiHud.KEY_YES, UiHud.KEY_NO]:
		_hud.answer((e as InputEventKey).physical_keycode == UiHud.KEY_YES)      # the host's yes or no to a friend's big purchase
		accept_event()
		return
	if e.is_action("use") and (_panels["portal"].visible or facts.at_portal() and not is_building()):
		toggle("portal")
		accept_event()
		return
	if e.is_action("use") and facts.folk() != "" and not is_building():
		if facts.folk() == "gate":
			cmd("town", {"do": "leave"})
		else:
			toggle("town")
		accept_event()
		return
	if e.is_action("map") and not practice:
		toggle("map")
		accept_event()
		return
	for id: String in OLD_KEYS:           # I, O, N and U from before the five buttons: each opens its own page, or shuts it
		if InputMap.has_action(id) and e.is_action(id) and _nav_btns[group_of(id)].visible:
			toggle(id)
			accept_event()
			return
	for m: Array in MORE:
		if not practice and InputMap.has_action(m[0]) and e.is_action(m[0]):
			toggle(m[0])
			accept_event()
			return
	for id: String in _nav_btns:
		if InputMap.has_action(id) and e.is_action(id) and _nav_btns[id].visible:
			toggle(id)
			accept_event()
			return


func _show_game(on: bool) -> void:
	_hud.visible = on
	_nav.visible = on
	_toast.visible = true


func open_menu() -> void:
	_fill_menu()
	_menu.visible = true
	_changed()


## The Esc menu itself is ui/pause_menu.gd.
func _fill_menu() -> void:
	_menu.fill()


func pause_menu() -> UiPause:
	return _menu


## A callback left in a static variable outlives the script it belongs to and crashes the game on quitting.
func _exit_tree() -> void:
	UiW.Btn.complain = Callable()
