class_name UiHud
extends Control
## Everything on screen while you play. Top: the company. Middle top: what threatens you. Bottom left: your body.
## Bottom middle: spells round the ultimate. What you never need at a glance is on hover instead.

const BAR := 48.0
const Console := preload("res://ui/console.gd")

var ui: UiRoot
var _top: Control
var _fight: Control
var _goal_x: UiW.Tool
var _menu_x: UiW.Tool
var _mail_x: UiW.Tool
var _map_x: UiW.Tool
var _chap := Control.new()        # the chapter line under the top bar
var _tips: Array[Control] = []       # hover areas in the top bar
var _goals_end := 0.0
var _team_end := 0.0                   # where the team list stops, 0 when there is none
var _banner := ""
var _banner_sub := ""
var _banner_col := UiSkin.VIOLET
var _banner_at := -99.0
var _place := ""            # the region you just walked into
var _place_sub := ""
var _place_at := -99.0
var _pops: Array = []       # cash changes: [amount, why, when]
var _hp_slow := 1.0
var _boss_slow := 1.0
var _xp_at := -99.0
var _xp_n := 0
var _ult_at := -99.0
var _ult_was := 0.0
var _ready_was: Array[bool] = [true, true, true, true]
var _ready_at: Array[float] = [-9.0, -9.0, -9.0, -9.0]
var _flags: Array[Rect2] = []       # pointers drawn this frame, so they never cover each other
var siege: UiSiege
var console: Console                  # orbs and sockets, on a wide screen
var _lv_at := -99.0                  # a level was gained: a small note by the level number
var _lv := 0
var _guide_was: Variant = null       # state.guide_done as last seen, null before the first look
var _hills_at := -99.0               # the hills goal just appeared: it glows for a while
var _feed: Array = []                # short lines about the team: [text, colour, when, key, cost, n]
var _asks: Array = []                # spending the host is asked about: [{"id","pid","cost","text","until"}]
var _waiting := {}                   # my own request the host has not answered: {"id","text"}
var _pings := {}                     # pid -> the ping event, with "born": when it came
var _intro := {}                     # the boss being introduced: {"kind","name","line","at"}
var _intro_box: Control              # the black band, with his picture inside
var _intro_pic: TextureRect
var _intro_words: Control
var _down_tone: ColorRect            # turns the world to three tones while you are down
var _down_k := 0.0
var _ult_known := false              # the ultimate has been full once: no need to say how it fills
static var cuts: Array[String] = []  # every text _fit had to shorten since this was last emptied (test/ui_hud.gd reads it)

const POWER_ROOM := 44.0               # room after the stamina bar for the three power pips
const LOW_SCREEN := 560.0              # lower than this (in menu pixels) and the down band and the short notes share a place
const INTRO_LEAST := 120.0             # the intro band is never lower than this
const INTRO_TIME := 2.8              # seconds a boss's intro stays: he roars that long, so it covers no attack
const INTRO_TALL := 0.26             # the band, as a part of the screen's height
const INTRO_TOP := 0.17              # and where it begins
const INTRO_LINES := {"warden": "This land was never for sale.", "repo": "He is here about the payments.", "foreman": "His shift never ended.", "board": "They would like a word."}
const INTRO_TONES := {"warden": [0.17, 0.42], "foreman": [0.2, 0.5], "repo": [0.2, 0.48], "board": [0.2, 0.48]}      # where ink ends and bone begins, by picture
const DOWN_IN := 0.9                 # seconds until the world behind a fallen player is all ink, blood and bone
const DOWN_TONES := [0.1, 0.3]
const LEVEL_NOTE := 7.0              # seconds the level note stays
const HILLS_GLOW := 12.0             # seconds the new hills goal glows
const FEED_STAY := 6.0               # seconds a team line stays
const FEED_LOW := 2                  # team lines shown at once on a low screen
const FEED_MOST := 4
const SPEND_MERGE := 2.5             # purchases by one player within this many seconds become one line
const SEEN := "user://seen.cfg"      # small things explained once
const KEY_YES := KEY_Y               # the host's answer to "may I spend"
const KEY_NO := KEY_N


func _init(ui_: UiRoot) -> void:
	ui = ui_
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_down_tone = ColorRect.new()          # first, so it reads the world and nothing of the HUD
	_down_tone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_down_tone.material = UiSkin.tone(DOWN_TONES[0], DOWN_TONES[1], 0.0, 0.8)
	(_down_tone.material as ShaderMaterial).set_shader_parameter("screen", true)
	_down_tone.visible = false
	add_child(_down_tone)
	_down_tone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	console = Console.new(self)           # its two orbs lie under everything the fight draws
	for i in 2:
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if i == 0:
			_top = c
			c.draw.connect(_draw_top)
		else:
			_fight = c
			c.draw.connect(_draw_fight)
	for i in 4:
		var t := Control.new()
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		_tips.append(t)
		add_child(t)
	_menu_x = UiW.Tool.new("menu", func() -> void: ui.open_menu(), "Menu and settings")
	add_child(_menu_x)
	_mail_x = UiW.Tool.new("mail", func() -> void: ui.toggle("mail"), "Mail")
	add_child(_mail_x)
	_map_x = UiW.Tool.new("map", func() -> void: ui.toggle("map"), "Map")
	add_child(_map_x)
	_chap.mouse_filter = Control.MOUSE_FILTER_STOP
	_chap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_chap.position = Vector2(8, BAR + 8)
	_chap.size = Vector2(316, 34)
	_chap.draw.connect(_draw_chapter)
	for sg: Signal in [_chap.mouse_entered, _chap.mouse_exited]:
		sg.connect(_chap.queue_redraw)
	_chap.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if not klass_step().is_empty():      # the class step opens the Class page
				ui.open("gear", "kit")
			else:
				ui.toggle("chapter"))
	add_child(_chap)
	_goal_x = UiW.Tool.new("close", func() -> void:
		ui.goals.hidden = true
		_goal_x.visible = false
		slow(), "Hide the first steps", 30.0)
	add_child(_goal_x)
	_intro_box = Control.new()
	_intro_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_box.clip_contents = true
	_intro_box.visible = false
	_intro_box.draw.connect(func() -> void:
		_intro_box.draw_rect(Rect2(Vector2.ZERO, _intro_box.size), UiSkin.BG)
		var red := _intro_box.size.x * 0.45
		_intro_box.draw_polygon(PackedVector2Array([Vector2(red, 0), Vector2(_intro_box.size.x, 0), _intro_box.size, Vector2(red, _intro_box.size.y)]), PackedColorArray([UiSkin.BG, Color("3a0c15"), Color("3a0c15"), UiSkin.BG])))
	add_child(_intro_box)
	_intro_pic = TextureRect.new()
	_intro_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_intro_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_intro_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_intro_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_pic.material = UiSkin.tone(0.2, 0.46, 0.0, 0.8)
	_intro_box.add_child(_intro_pic)
	_intro_words = Control.new()
	_intro_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_words.draw.connect(_draw_intro)
	_intro_box.add_child(_intro_words)
	siege = UiSiege.new(self)
	var seen := ConfigFile.new()
	_ult_known = seen.load(SEEN) == OK and bool(seen.get_value("hud", "ult_full", false))


func fresh() -> void:
	siege.fresh()
	_pops.clear()
	_feed.clear()
	_asks.clear()
	_waiting = {}
	_pings.clear()
	_lv_at = -99.0
	_guide_was = null
	_hills_at = -99.0
	_banner_at = -99.0
	_place_at = -99.0
	_intro = {}
	_down_k = 0.0
	_xp_n = 0
	_ult_was = 0.0


## Is a sheet with the next step up at the left: the guide's, or a lesson's?
func card_on() -> bool:
	return _goal_x.visible or ui.school.shown()


func over(m: Vector2) -> bool:
	return m.y < BAR or (_chap.visible and _chap.get_global_rect().has_point(m)) or (_goal_x.visible and _goal_x.get_global_rect().has_point(m))


## Something is written across the screen right now.
func loud() -> bool:
	return _now() - _banner_at < 3.6 or intro_on()


## He is about to harden against a family: the thin line under his health says so.
func warn_hard(family: String, left: float) -> void:
	siege.warned(family, left)


func slow() -> void:
	_top.queue_redraw()
	_chap.queue_redraw()
	_watch_guide()
	_sync_asks()


## Together the hills goal stays away until the first steps are done (state.guide_done), so there is one goal at a time.
## Rules without that field: until the first-steps card is gone.
func hills_shown() -> bool:
	if not ui.together():
		return true
	var done: Variant = ui.state.get("guide_done")
	return bool(done) if done is bool else not ui.goals.active() or ui.goals.to_hills()


## The moment the first steps end: the hills goal comes in with its name across the screen and glows for a while.
func _watch_guide() -> void:
	if not ui.together() or ui.me().is_empty():
		return
	var now := hills_shown()
	if _guide_was is bool and not _guide_was and now and ui.venture.held("hills") != "ours":
		_hills_at = _now()
		place("The Iron Hills", "Your next goal. The Warden holds them: take them from him.")
	_guide_was = now


## A level gained: no banner. The ring by your health flashes and a small note says what you got.
func level_up(lv: int) -> void:
	_lv = lv
	_lv_at = _now()


# ---- the team: who spent what, who pinged, and the host's yes or no ----

func say(text: String, col := UiSkin.TEXT, key := "", cost := 0) -> void:
	if text == "":
		return
	_feed.append([text, col, _now(), key, cost, 1])
	while _feed.size() > FEED_MOST:
		_feed.pop_front()


## "Sam spent $2,900 on a factory". Several from one player at once become "Sam spent $4,100 on 3 things".
func spent(e: Dictionary) -> void:
	var p := int(e.get("pid", 0))
	var who := "You" if p == ui.pid else UiSkin.pl_name(ui.state, p)
	var cost := int(e.get("cost", 0))
	var key := "spend%d" % p
	for l: Array in _feed:
		if l[3] == key and _now() - float(l[2]) < SPEND_MERGE:
			l[4] += cost
			l[5] += 1
			l[0] = "%s spent %s on %d things" % [who, Defs.fmt(l[4]), l[5]]
			l[2] = _now()
			return
	var text := String(e.get("text", ""))
	if p == ui.pid or text == "":
		text = "%s spent %s on %s" % [who, Defs.fmt(cost), String(e.get("what", "something"))]
	say(text, UiSkin.pl_color(ui.state, p), key, cost)


## A ping: a mark on both maps for Sim.PING_TIME seconds, and one short line.
func ping(e: Dictionary) -> void:
	if not e.get("at") is Vector2:
		return
	var p := int(e.get("pid", 0))
	var d := e.duplicate()
	d["born"] = _now()
	_pings[p] = d
	var who := "You" if p == ui.pid else String(e.get("name", UiSkin.pl_name(ui.state, p)))
	var what := String(e.get("label", ""))
	var far := roundi((e["at"] as Vector2).distance_to(ui.facts.me_at()))
	var thing := "the %s" % what.to_lower().trim_prefix("the ") if what != "" else "a spot"
	for l: Array in _feed.duplicate():      # one line a player: a new ping replaces the old one
		if l[3] == "ping%d" % p:
			_feed.erase(l)
	say("%s pinged %s, %d m" % [who, thing, far], ping_color(e), "ping%d" % p)


static func ping_color(e: Dictionary) -> Color:
	return Defs.COLORS[posmod(int(e.get("color", 0)), Defs.COLORS.size())]


## The pings that still show: [{"pid","at","name","color": Color,"what","left": 0..1}]
func pings() -> Array:
	var out := []
	var stay := float(UiFacts.num("sim", "PING_TIME", 6.0))
	for p: int in _pings.keys():
		var e: Dictionary = _pings[p]
		var age := _now() - float(e["born"])
		if age >= stay:
			_pings.erase(p)
			continue
		out.append({"pid": p, "at": e["at"], "name": String(e.get("name", UiSkin.pl_name(ui.state, p))), "color": ping_color(e), "what": String(e.get("what", "ground")), "left": 1.0 - age / stay, "age": age})
	return out


func am_host() -> bool:
	return ui.pid == 1 and ui.together()


## A friend wants to spend a lot and the host has switched asking on.
func ask(e: Dictionary) -> void:
	var p := int(e.get("pid", 0))
	if am_host():
		for a: Dictionary in _asks:
			if int(a["id"]) == int(e.get("id", 0)):
				return
		_asks.append({"id": int(e.get("id", 0)), "pid": p, "cost": int(e.get("cost", 0)), "text": String(e.get("text", "")), "until": float(e.get("until", float(ui.state.get("t", 0.0)) + 30.0))})
	elif p == ui.pid:
		_waiting = {"id": int(e.get("id", 0)), "text": "Waiting for the host: %s on %s" % [Defs.fmt(int(e.get("cost", 0))), String(e.get("what", "that"))]}


func ask_done(e: Dictionary) -> void:
	var id := int(e.get("id", 0))
	for a: Dictionary in _asks.duplicate():
		if int(a["id"]) == id:
			_asks.erase(a)
	var mine := int(e.get("pid", 0)) == ui.pid
	if mine:
		_waiting = {}
	if mine or am_host() or String(e.get("why", "")) in ["late", "gone"]:
		var text := String(e.get("text", ""))
		if mine and not (String(e.get("why", "")) == "yes" and not bool(e.get("ok", false))):      # "yes, but it failed" keeps the rules' own sentence
			text = {"yes": "The host said yes", "no": "The host said no", "late": "The host did not answer. Nothing was bought"}.get(String(e.get("why", "")), text)
		say(text, UiSkin.BONE if bool(e.get("ok", false)) else UiSkin.AMBER)


## The card follows state.asks where the rules keep it, so it also comes back after a reconnect and goes when it ran out.
func _sync_asks() -> void:
	var all: Variant = ui.state.get("asks")
	if not all is Array:
		return
	if am_host():
		_asks.clear()
		for a: Variant in all:
			if a is Dictionary:
				_asks.append({"id": int(a.get("id", 0)), "pid": int(a.get("pid", 0)), "cost": int(a.get("cost", 0)), "text": String(a.get("text", "")), "until": float(a.get("until", 0.0))})
	elif not _waiting.is_empty():
		var still := false
		for a: Variant in all:
			still = still or (a is Dictionary and int(a.get("id", 0)) == int(_waiting["id"]))
		if not still:
			_waiting = {}


## The request the host is looking at now, {} when there is none.
func asked() -> Dictionary:
	return _asks[0] if not _asks.is_empty() and am_host() else {}


## Yes or no from the host, by key. True when there was something to answer.
func answer(ok: bool) -> bool:
	var a := asked()
	if a.is_empty():
		return false
	ui.cmd("spend_answer", {"id": int(a["id"]), "ok": ok})
	_asks.erase(a)
	return true


## Words broken into lines no wider than w.
static func lines_of(s: String, w: float, px := 14, f := "") -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for t in s.split(" ", false):
		var more := t if line == "" else line + " " + t
		if line != "" and _wide(more, px, f) > w:
			out.append(line)
			line = t
		else:
			line = more
	if line != "":
		out.append(line)
	return out


func fast() -> void:
	_fight.queue_redraw()
	_show_intro()
	_show_down()


## A boss wakes: for a moment a black band with him as one huge shape in ink, blood and bone, his name in blackletter and one short line.
## It is up only while he roars, takes no click and stays clear of the bars at the bottom and the plate at the top.
func intro(kind: String, line := "") -> void:
	if intro_on() and String(_intro.get("kind", "")) == kind:
		if line != "":
			_intro["line"] = line          # the siege's own line wins over the dry one
		return
	_intro = {"kind": kind, "name": UiRules.foe(kind), "line": line if line != "" else String(INTRO_LINES.get(kind, "")), "at": _now()}
	var path := "res://assets/art/foe_%s_idle.png" % kind
	_intro_pic.texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	var tones: Array = INTRO_TONES.get(kind, [0.2, 0.46])
	(_intro_pic.material as ShaderMaterial).set_shader_parameter("lo", tones[0])
	(_intro_pic.material as ShaderMaterial).set_shader_parameter("hi", tones[1])
	_banner_at = -99.0


func intro_on() -> bool:
	return not _intro.is_empty() and _intro_age() < INTRO_TIME


## Seconds since the intro began. A test can hold it still with "age".
func _intro_age() -> float:
	return float(_intro.get("age", _now() - float(_intro.get("at", 0.0))))


func _show_intro() -> void:
	var on := intro_on() and not ui.in_hospital() and not ui.on_stage() and ui.free_right() >= 460.0
	if _intro_box.visible != on:
		_intro_box.visible = on
	if not on:
		return
	var age := _intro_age()
	var al := minf(age * 6.0, 1.0) * clampf((INTRO_TIME - age) * 2.5, 0.0, 1.0)
	var open_ := minf(age * 5.0, 1.0)      # the band opens from its middle line
	var w := ui.free_right()
	var top := maxf(roundf(size.y * INTRO_TOP), (siege.low if siege.low > 0.0 else BAR + 100.0) + 10.0)      # under his bars
	if size.y * 0.5 - 44.0 - top < INTRO_LEAST:      # a small screen has no room between his bars and your head: for these seconds the band lies over his bars
		top = BAR + 8.0
	var tall := clampf(roundf(size.y * INTRO_TALL), INTRO_LEAST, maxf(size.y * 0.5 - 44.0 - top, INTRO_LEAST))      # and above your own head
	_intro_box.position = Vector2(0, top + tall * 0.5 * (1.0 - open_))
	_intro_box.size = Vector2(w, tall * open_)
	_intro_box.modulate.a = al
	var t := _intro_pic.texture
	if t != null:
		var h := tall * 1.9
		var pw := h * t.get_width() / float(t.get_height())
		_intro_pic.size = Vector2(pw, h)
		_intro_pic.position = Vector2(w * 0.72 - pw * 0.5 + (1.0 - minf(age * 1.4, 1.0)) * 50.0, -tall * 0.2 - tall * 0.5 * (1.0 - open_))
	(_intro_pic.material as ShaderMaterial).set_shader_parameter("fade", al)
	_intro_words.position = Vector2(0, -tall * 0.5 * (1.0 - open_))
	_intro_words.size = Vector2(w, tall)
	_intro_words.queue_redraw()
	_intro_box.queue_redraw()


func _draw_intro() -> void:
	if _intro.is_empty():
		return
	var c := _intro_words
	var w := c.size.x
	var big := 96 if w > 1100.0 and c.size.y >= 150.0 else 68      # under a boss's skull the band is lower
	var x := maxf(w * 0.07, 24.0)
	var y := c.size.y * 0.5
	var base := minf(y + big * 0.22, c.size.y - 58.0)
	for e: float in [0.0, c.size.y - 3.0]:
		c.draw_rect(Rect2(0, e, w, 3), UiSkin.WAX)
	_t(c, Vector2(x, base), String(_intro["name"]), UiSkin.BONE, big, "n")
	var nw := _wide(String(_intro["name"]), big, "n")
	c.draw_rect(Rect2(x, base + 12.0, minf(nw, w * 0.5), 2), UiSkin.BLOOD)
	var line := String(_intro["line"])
	var px := 20
	while px > 14 and _wide(line, px, "b") > w * 0.6:      # a long line gets smaller letters before it is ever cut
		px -= 2
	_t(c, Vector2(x, base + 19.0 + px), _fit(line, w - x * 2.0, px, "b"), UiSkin.TEXT, px, "b")


## Down: the world behind the words drops to the three tones.
func _show_down() -> void:
	var down := ui.in_hospital() and not ui.on_stage()
	_down_k = clampf(_down_k + (1.0 if down else -3.0) * get_process_delta_time() / DOWN_IN, 0.0, 1.0)
	var hide := down and size.y < LOW_SCREEN      # on a low screen the short notes would lie on the words of the down band
	if ui._toast.visible == hide:
		ui._toast.visible = not hide
	var on := _down_k > 0.0
	if _down_tone.visible != on:
		_down_tone.visible = on
	if on:
		(_down_tone.material as ShaderMaterial).set_shader_parameter("amount", _down_k)


func banner(t: String, c: Color, sub := "") -> void:
	if t != "":
		_banner = t
		_banner_sub = sub
		_banner_col = c
		_banner_at = _now()


## The name of a region, as you walk in.
func place(t: String, sub: String) -> void:
	_place = t
	_place_sub = sub
	_place_at = _now()


func event(e: Dictionary) -> void:
	if not Sim.mine(e, ui.pid, ui.cid):
		return
	if e.get("kind", "") == "cash" and absf(float(e.get("n", 0))) >= 1.0:
		# the same thing again within a moment adds up instead of filling the screen
		if not _pops.is_empty() and _pops[0][1] == String(e.get("why", "")) and _now() - float(_pops[0][2]) < 2.0:
			_pops[0][0] += float(e["n"])
			_pops[0][2] = _now()
			return
		_pops.push_front([float(e["n"]), String(e.get("why", "")), _now(), bool(e.get("once", false))])
		_pops.resize(mini(_pops.size(), 3))
	elif e.get("kind", "") == "xp":
		_xp_n = int(e.get("n", 0)) + (_xp_n if _now() - _xp_at < 2.0 else 0)
		_xp_at = _now()


static var film := -1.0                # a clip's own clock (test/ui_clip.gd draws slower than it plays)
static func _now() -> float:
	return film if film >= 0.0 else Time.get_ticks_msec() / 1000.0


static func _wide(s: String, px := 14, f := "") -> float:
	return UiSkin.font(f).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


func _t(c: Control, at: Vector2, s: String, col := UiSkin.TEXT, px := 14, f := "", w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	c.draw_string(UiSkin.font(f), at, s, al, w, px, col)
	return _wide(s, px, f)


## Shortens with dots so a long name never runs into the next figure.
func _fit(s: String, w: float, px := 14, f := "") -> String:
	if _wide(s, px, f) <= w:
		return s
	if cuts.size() < 40 and not cuts.has(s):      # for the tests: a line that had to be cut is a line somebody can't read
		cuts.append(s)
	while s.length() > 1 and _wide(s + "...", px, f) > w:
		s = s.left(-1)
	return s.strip_edges() + "..."


func _g(c: Control, id: String, at: Vector2, px: float, col: Color) -> void:
	UiGlyph.draw(c, id, Rect2(at, Vector2(px, px)), col)


# ---- top bar and first steps: about 5 times a second ----

func _draw_top() -> void:
	var c := _top
	var m := ui.me()
	if m.is_empty():
		return
	var st := ui.state
	var w := size.x
	var slim := w < 1160.0
	var lip := UiSkin.part("lip")
	if lip != null:
		c.draw_texture_rect(lip, Rect2(0, 0, w, lip.get_height()), true)
	else:
		c.draw_rect(Rect2(0, 0, w, BAR), UiSkin.PANEL)
	c.draw_rect(Rect2(0, 0, 5, BAR - 4.0), UiSkin.co_color(st, ui.cid))
	_menu_x.position = Vector2(w - 42, 7)
	var race := not ui.together()         # anger, worth and rank belong to the game against other companies
	for i in _tips.size():
		_tips[i].visible = not ui.practice and (i < 2 or race)
	_mail_x.visible = not ui.practice
	_map_x.visible = not ui.practice and w >= 1000.0      # with very big menus the key has to do
	var tools := 140.0 if _map_x.visible else 100.0
	_map_x.position = Vector2(w - 122, 7)
	_map_x.tooltip_text = "Map (%s)" % UiSkin.key("map")
	_chap.visible = not ui.practice and not ui.left_taken() and not ui.facts.inside() and not ui.on_stage() and hills_shown()
	if ui.practice:             # no company to run here
		_goal_x.visible = false
		_goals_end = BAR + 8.0
		_g(c, "boss", Vector2(16, 13), 22, UiSkin.VIOLET)
		var pw := _t(c, Vector2(46, 31), "Practice fight", UiSkin.TEXT, 17, "b")
		_t(c, Vector2(62 + pw, 31), "Nothing here counts. %s to leave" % UiSkin.key("close"), UiSkin.DIM)
		return
	# cash, and where it is going
	var x := 18.0
	x += _t(c, Vector2(x, 33), UiSkin.money(m["cash"]), UiSkin.TEXT if float(m["cash"]) >= 0.0 else UiSkin.RED, 25, "b") + 14.0
	x = maxf(x, 116.0)
	var even := ui.together() and m.has("steady")      # one big sale must not move this figure: only what comes in minute after minute
	var p := float(m["steady"]) if even else float(m["profit"])
	_g(c, "up" if p > 0.5 else ("down" if p < -0.5 else "same"), Vector2(x, 18), 13, UiSkin.updown(p))
	x += 18.0 + _t(c, Vector2(x + 18, 31), "%s a minute" % UiSkin.money(absf(p)), UiSkin.updown(p), 14, "b")
	_hover(0, 0, x, "Your cash, and your steady income a minute: what you sell and pay again and again.\nA single sale or a bounty shows as its own note and does not move it." if even else "Your cash, and your profit a minute after wages and upkeep.")
	# power
	x = maxf(x + 26.0, 280.0 if slim else 310.0)
	var made := int(m["pow_made"])
	var used := int(m["pow_used"])
	var low := used > made
	var px := x
	_g(c, "power", Vector2(x, 15), 18, UiSkin.RED if low else UiSkin.BONE)
	x += 24.0 + _t(c, Vector2(x + 24, 31), "%d of %d power" % [used, made], UiSkin.RED if low else UiSkin.TEXT, 14, "b")
	if low and not (full_head() and _now() - _skull_seen < 0.5):      # a boss's horns reach up to here: the red number says enough then
		x += 8.0 + _t(c, Vector2(x + 8, 31), "Slow!" if slim else "Everything runs at %d%%" % roundi(100.0 * made / maxf(used, 1)), UiSkin.RED)
	_hover(1, px, x, "Power used, of the power you make.\nUse more than you make and everything you own slows down. Build a generator.")
	_mail_x.position = Vector2(w - 82, 7)
	var new_ := ui.facts.unread()
	if new_ > 0:                # behind the button's own drawing, so it sits at its corner
		UiSkin.plate(c, Rect2(w - 82, 7, 34, 34), Color(UiSkin.AMBER, 0.16), UiSkin.AMBER.darkened(0.3), 6)
	_mail_x.badge = new_
	_mail_x.tooltip_text = "Mail (%s)%s" % [UiSkin.key("mail"), ". %d unread" % new_ if new_ > 0 else ""]
	if not race:
		_draw_goals(c)
		return
	# anger
	x = maxf(x + 26.0, 420.0 if slim else 500.0)
	px = x
	var a := float(st["anger"])
	var ac := UiSkin.BONE if a < 35.0 else (UiSkin.AMBER if a < 70.0 else UiSkin.RED)
	_g(c, "anger", Vector2(x, 15), 18, ac)
	x += 24.0 + _t(c, Vector2(x + 24, 31), "Land is %s" % ("calm" if a < 15.0 else "uneasy" if a < 35.0 else "angry" if a < 70.0 else "furious"), UiSkin.TEXT, 14, "b") + 10.0
	var aw := 70.0 if slim else 110.0
	c.draw_rect(Rect2(x, 21, aw, 8), Color("1c1516"))
	c.draw_rect(Rect2(x, 21, aw * a / 100.0, 8), ac)
	x += aw
	_hover(2, px, x, "How angry the land is: %d of 100.\nDrills and factories raise it. The angrier it is, the bigger the attacks. At 100 a boss wakes." % roundi(a))
	# the race
	var rank := 1
	for k: int in st["companies"]:
		if float(st["companies"][k]["worth"]) > float(m["worth"]):
			rank += 1
	var story := 0.0            # the worth this chapter asks for
	for q: Dictionary in ui.facts.progress():
		if q["id"] == "worth":
			story = float(q["need"])
	var goal := maxf(story if story > 0.0 else float(st.get("goal", 1.0)), 1.0)
	var gw := 110.0 if slim else 170.0
	var gx := w - tools - gw
	var gt := "%s of %s" % [UiSkin.money(m["worth"]), UiSkin.money(goal)]
	_t(c, Vector2(gx - 40, 21), gt if not slim else UiSkin.money(m["worth"]), UiSkin.TEXT, 14, "b", gw + 40, HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(Rect2(gx, 29, gw, 8), Color("1c1516"))
	c.draw_rect(Rect2(gx, 29, gw * clampf(float(m["worth"]) / goal, 0, 1), 8), UiSkin.VIOLET)
	var from := gx
	if not slim:
		var rt := "#%d" % rank
		from = gx - 62.0
		_t(c, Vector2(from, 34), rt, UiSkin.AMBER if rank == 1 else UiSkin.TEXT, 22, "t")
	_hover(3, from, w - tools + 8.0, "What your company is worth, and what it needs %s.\nYou are number %d of %d." % ["for this chapter" if story > 0.0 else "to win", rank, st["companies"].size()])
	_draw_goals(c)


func _hover(i: int, from: float, to: float, text: String) -> void:
	_tips[i].position = Vector2(from - 6.0, 0)
	_tips[i].size = Vector2(to - from + 12.0, BAR)
	_tips[i].tooltip_text = text


## One line that never goes away: what this chapter wants next. A click opens all of it.
func _draw_chapter() -> void:
	var c := _chap
	if ui.me().is_empty():
		return
	var hot := _chap.get_global_rect().has_point(get_global_mouse_position())
	if ui.together():
		_draw_venture(c, hot)
		return
	var list := ui.facts.progress()
	var left := list.filter(func(g: Dictionary) -> bool: return not g["done"])
	var ready := left.is_empty() and not list.is_empty()
	_strip(c, hot, 1.0, ready)
	var kw := UiW.Key.paint(c, Vector2(8, 5), UiSkin.cap("chapter"), 13, UiSkin.BONE)
	var x := kw + 16.0
	var text := "Chapter %d: %s" % [ui.facts.chapter(), ui.facts.story(ui.facts.chapter())["title"]]
	var num := "%d of %d" % [list.size() - left.size(), list.size()] if not list.is_empty() else ""
	if ready:
		num = ""
		text = "Ready for %s" % UiFacts.boss_title(ui.facts.boss()).replace("The ", "the ")
	elif not _goal_x.visible and not left.is_empty():
		text = String(left[0]["text"])
		if float(left[0]["need"]) > 1.0:
			num = UiFacts.amount(left[0])
			if float(left[0]["need"]) >= 1000.0:      # the line already says how much
				num = UiSkin.money(float(left[0]["have"])) + " now"
	var nw := _wide(num, 14, "b")
	_t(c, Vector2(x, 22), _fit(text, c.size.x - x - nw - 20.0, 14, "b"), UiSkin.PAPER_RED if ready else UiSkin.PAPER_INK, 14, "b")
	_t(c, Vector2(c.size.x - nw - 10.0, 22), num, Color("5c4636"), 14, "b")


## The goal line is a strip of the company's paper. Under the mouse it lifts a little, and a new goal has a red edge that beats.
func _strip(c: Control, hot: bool, beat := 0.0, lined := false) -> void:
	var r := Rect2(Vector2.ZERO, c.size)
	var t := UiSkin.part("paper")
	if t != null:
		c.draw_texture_rect_region(t, r, Rect2(40, 44, minf(r.size.x * 0.5, 112.0), minf(r.size.y * 0.5, 100.0)), Color(1.08, 1.06, 1.02) if hot else Color.WHITE)
	else:
		c.draw_rect(r, UiSkin.PAPER)
	c.draw_rect(Rect2(0, r.size.y - 2, r.size.x, 2), Color("8a6c4c"))
	c.draw_rect(Rect2(r.size.x - 2, 0, 2, r.size.y), Color("8a6c4c"))
	if lined or hot:
		c.draw_rect(Rect2(1, 1, r.size.x - 2, r.size.y - 2), Color(UiSkin.BLOOD, 0.45 + 0.55 * beat) if lined else Color(UiSkin.PAPER_INK, 0.6), false, 2.0)


## The guide's class step, while it is the thing to do: only once the tutorial is over and the hills line is past the factory. {} otherwise.
func klass_step() -> Dictionary:
	if not ui.together() or ui.practice or ui.goals.active() or ui.venture.raiding() or not ui.venture.step()["id"] in ["depot", "camp", "mortar", "start"]:
		return {}
	return Guide.klass_step(ui.state, ui.pid)


## Together: the next step for the hills, always in sight. A click opens the Venture panel.
func _draw_venture(c: Control, hot: bool) -> void:
	var st := ui.venture.step()
	if ui.goals.active() and not ui.goals.to_hills() and st["id"] in UiVenture.STEPS:      # one piece of advice at a time: the first steps come first
		st = {"id": "later", "line": "The Warden holds them. Later"}
	var ks := klass_step()                # 5.7: after the factory, one class item comes before the camp
	if not ks.is_empty():
		st = {"id": "klass", "line": String(ks["text"])}
	var raid := ui.venture.raiding()      # 5.12: at its walls what is left of the depot comes before all of that
	if raid:
		st = {"id": "raid", "line": ui.venture.depot_line()}
	var call := ui.venture.depot_call() if not raid else {}      # and once it is ours, whoever wants it back
	if not call.is_empty():
		st = {"id": "raid" if call["red"] else "depot", "line": call["line"]}
	var hotc := Color("6b5443") if st["id"] == "later" else UiSkin.PAPER_RED if st["id"] in ["fight", "regroup", "raid"] else UiSkin.PAPER_INK
	var glow := clampf(1.0 - (_now() - _hills_at) / HILLS_GLOW, 0.0, 1.0)      # it just became the goal
	var beat := glow * (0.5 + 0.5 * sin(_now() * 5.0))
	_strip(c, hot, beat, glow > 0.0)
	if glow > 0.0:
		c.queue_redraw()
	var x := UiW.Key.paint(c, Vector2(8, 5), UiSkin.cap("chapter"), 13, UiSkin.BONE) + 16.0
	x += _t(c, Vector2(x, 22), "Class" if st["id"] == "klass" else "Depot" if raid or not call.is_empty() else "Hills", Color("5c4636").lerp(UiSkin.PAPER_RED, glow), 14, "b") + 8.0
	_t(c, Vector2(x, 22), _fit(String(st["line"]), c.size.x - x - 10.0, 14, "b"), hotc, 14, "b")


## In the Rift: how deep, how many are left, and what is in the bag.
func _draw_rift(c: Control) -> void:
	var f := ui.facts
	var bag := f.bag()
	var party: Array = f.rift().get("party", [])
	var items := f.bag_items()
	var r := Rect2(8, BAR + 8, 316, 146.0 + (24.0 if party.size() > 1 else 0.0))
	UiSkin.plate(c, r, UiSkin.PANEL, UiSkin.VIOLET.darkened(0.35), 10)
	_t(c, r.position + Vector2(14, 34), "Depth %d" % f.depth(), UiSkin.VIOLET, 24, "t")
	var left := int(f.rift().get("left", 0))
	var phase := String(f.rift().get("phase", ""))
	var s := "Clear" if phase == "choose" else ("An elite" if phase == "boss" and left <= 1 else "%d left" % left)
	_t(c, r.position + Vector2(0, 33), s, UiSkin.BONE if phase == "choose" else UiSkin.TEXT, 18, "b", r.size.x - 14, HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(Rect2(r.position + Vector2(14, 47), Vector2(r.size.x - 28, 1)), UiSkin.LINE)
	_g(c, "bag", r.position + Vector2(13, 58), 20, UiSkin.DIM)
	var x := r.position.x + 44.0
	var y := r.position.y + 58.0
	if UiFacts.count(bag) == 0 and items.is_empty():
		_t(c, Vector2(x, y + 16), "Your bag is empty", UiSkin.DIM)
	for g: String in bag:
		if int(bag[g]) > 0:
			c.draw_texture_rect(UiSkin.tex("icon_" + g), Rect2(x, y - 2, 26, 26), false)
			x += 34.0 + _t(c, Vector2(x + 30, y + 17), str(int(bag[g])), UiSkin.TEXT, 16, "b") + 8.0
	if not items.is_empty():
		_t(c, Vector2(r.position.x + 44, y + 42), "%d weapon%s with traits" % [items.size(), "" if items.size() == 1 else "s"], UiFacts.TIER_COL[items.map(UiFacts.tier).max()], 14, "b")
	var wait: bool = phase == "choose" and f.chest() != null
	_t(c, r.position + Vector2(14, 133), "Walk to the chest, then choose" if wait else "Fall, and you lose two thirds of it", UiSkin.AMBER if wait else UiSkin.DIM, 14, "b" if wait else "")
	if party.size() > 1:
		var names: Array[String] = []
		for k: int in party:
			if k != ui.pid:
				names.append(UiSkin.pl_name(ui.state, k))
		_t(c, r.position + Vector2(14, 157), _fit("With " + ", ".join(names), r.size.x - 28.0), UiSkin.TEXT)
	_goals_end = r.end.y + 8.0


func _draw_goals(c: Control) -> void:
	_goals_end = BAR + 8.0
	if ui.facts.inside():
		_goal_x.visible = false
		if not ui.left_taken() and not ui.on_stage():
			_draw_rift(c)
		if ui.school.shown():
			_goals_end = ui.school.bottom()
		return
	if _chap.visible:
		_goals_end = BAR + 50.0
	_goal_x.visible = ui.goals.active() and not ui.left_taken() and not ui.rules.boss_awake() and not ui.on_stage()
	if not _goal_x.visible:
		if ui.school.shown():
			_goals_end = ui.school.bottom()
		return
	var g := ui.goals.now()
	var how := ui.goals.how()
	var key := UiSkin.key(how[1]) if how[1] != "" else ""
	var kw := UiW.Key.cap_width(key, 15) + 10.0 if key != "" else 0.0
	var r := Rect2(8, BAR + (50 if _chap.visible else 8), 316, 0)      # together the hills line waits until these are done
	var f := UiSkin.font("b")
	var tw := r.size.x - 34.0 - kw
	var th := f.get_multiline_string_size(how[0], HORIZONTAL_ALIGNMENT_LEFT, tw, 15).y
	r.size.y = 70.0 + maxf(th, 26.0)
	UiSkin.draw_art(c, r, "paper")          # the company wrote this: paper
	_goal_x.position = Vector2(r.end.x - 36, r.position.y + 6)
	# progress as a row of marks
	var n := ui.goals.list.size()
	for i in n:
		var ok: bool = ui.goals.done.has(ui.goals.list[i]["id"])
		var cur: bool = ui.goals.list[i]["id"] == g["id"]
		c.draw_rect(Rect2(r.position + Vector2(16 + i * 22, 15), Vector2(18, 5)), UiSkin.PAPER_INK if ok else (UiSkin.PAPER_RED if cur else Color("b39a78")))
	_t(c, r.position + Vector2(16, 42), g["text"], Color("5c4636"), 14)
	if key != "":
		UiW.Key.paint(c, r.position + Vector2(16, 53), key, 15, UiSkin.BONE)
	c.draw_multiline_string(f, r.position + Vector2(16 + kw, 71), how[0], HORIZONTAL_ALIGNMENT_LEFT, tw, 15, -1, UiSkin.PAPER_INK)
	_goals_end = r.end.y + 8.0


# ---- fighter, boss, banners: every frame ----

func _bar(c: Control, r: Rect2, v: float, col: Color, ghost := -1.0) -> void:
	UiSkin.tube(c, r, v, col, ghost)


var _chain := 0
var _chain_at := -9.0


func _draw_fight() -> void:
	var c := _fight
	var n := ui.net
	console.hide()
	if ui.on_stage():
		return              # the ultimate needs the whole screen
	if not n.is_empty():
		if console.on():
			console.draw(c, n)
			if not console.aside():
				_draw_tabs(c, size.y - 6.0, _now() - _lv_at, n)
		else:
			_draw_body(c, n)
			_draw_spells(c, n)
		_draw_chain(c, int(n.get("chain", 0)))
		if _now() - _banner_at > 3.4 and not ui.in_hospital():
			_draw_pointers(c, n)
	_draw_middle(c)
	_draw_side(c)
	_draw_team(c)
	_draw_pops(c)
	_draw_place_name(c)
	_draw_banner(c)
	if ui.in_hospital():
		_draw_down(c)
	if ui.holding():
		_draw_place(c)


## Left and right edge of the free middle, or nothing when a menu fills it.
func _middle() -> Vector2:
	var side: bool = card_on() or (ui.facts.inside() or _chap.visible) and (size.x < 1240.0 or ui.free_right() < size.x)      # with a menu open the middle starts beside the chapter line
	var l := 356.0 if ui.left_taken() else (332.0 if side else 8.0)
	var r := ui.free_right()
	if r >= size.x and (ui._mini.visible or _corner_taken()) and (side or ui.left_taken() or size.x < 1000.0 or _corner_taken()):
		r = _corner().position.x - 8.0        # the small map and the camp plate keep their corner
	elif r >= size.x and not side and not ui.left_taken():
		return Vector2(8, size.x - 8.0)
	return Vector2(l, r) if r - l > 300.0 else Vector2.ZERO


func _draw_middle(c: Control) -> void:
	var span := _middle()
	if span == Vector2.ZERO:
		return
	var y := BAR + 10.0
	if ui.holding() and _card_on_top():
		y += 112.0
	var sy := siege.draw(c, span, y)
	y = sy if sy >= 0.0 else _draw_boss(c, span, y)
	y = siege.incoming(c, span, y)
	var wave := ui.rules.wave()
	if not wave.is_empty() and not ui.practice:
		var mine: bool = wave["mine"]
		var col := UiSkin.RED if mine else UiSkin.DIM
		var s: String = wave["title"]
		var clock := UiSkin.clock(wave["left"])
		var w := maxf(_wide(s, 16, "b") + _wide(clock, 20, "t") + 78.0, _wide(wave["detail"]) + 62.0)
		w = minf(w, span.y - span.x - 16.0)
		var r := Rect2((span.x + span.y - w) * 0.5, y, w, 52)
		var beat := 0.5 + 0.5 * sin(_now() * 7.0) if mine else 0.0
		UiSkin.plate(c, r, UiSkin.PANEL, col.lerp(Color.WHITE, beat * 0.35), 9, 2.0 if mine else 1.0)
		_g(c, "warn", r.position + Vector2(12, 14), 24, col)
		_t(c, r.position + Vector2(46, 22), _fit(s, w - 60.0 - _wide(clock, 20, "t"), 16, "b"), UiSkin.TEXT, 16, "b")
		_t(c, r.position + Vector2(0, 24), clock, col if mine else UiSkin.TEXT, 20, "t", w - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_t(c, r.position + Vector2(46, 42), _fit(wave["detail"], w - 58.0), UiSkin.DIM)
		y = r.end.y + 8.0
	var raid := ui.facts.raid_on_me()
	if not raid.is_empty() and not ui.practice:
		y = _draw_raid(c, span, y, raid)
	# the newest headline, for a few seconds. All of them are in the market menu
	var news: Array = ui.state.get("news", [])
	if not news.is_empty() and not ui.practice:
		var age := float(ui.state["t"]) - float(news[-1]["t"])
		if age < 7.0:
			var al := clampf((7.0 - age) * 1.5, 0.0, 1.0) * minf(age * 5.0 + 0.3, 1.0)
			var txt := _fit(news[-1]["text"], minf(span.y - span.x, 610.0) - 90.0)
			var nw := _wide(txt) + 76.0
			var r := Rect2((span.x + span.y - nw) * 0.5, y, nw, 28)
			UiSkin.plate(c, r, Color(UiSkin.BG, 0.88 * al), Color(UiSkin.LINE, al), 6)
			_t(c, r.position + Vector2(12, 19), "NEWS", Color(UiSkin.AMBER, al), 13, "b")
			_t(c, r.position + Vector2(62, 19), txt, Color(UiSkin.TEXT, al))


## Thugs on their way: who sends them, what they are after and how long you have.
func _draw_raid(c: Control, span: Vector2, y: float, raid: Dictionary) -> float:
	var who := UiSkin.co_name(ui.state, raid["from"])
	var b: Dictionary = ui.state["builds"].get(raid["bid"], {})
	var s := "%s is raiding you" % who if raid["here"] else "%s sends thugs" % who
	var low := "They are after your %s" % String(Defs.BUILDS[b["kind"]]["title"]).to_lower() if not b.is_empty() else "Follow the red marker"
	var clock := "" if raid["here"] else UiSkin.clock(raid["left"])
	var cw := _wide(clock, 20, "t")
	var w := minf(maxf(_wide(s, 16, "b") + cw + 78.0, _wide(low) + 62.0), span.y - span.x - 16.0)
	var r := Rect2((span.x + span.y - w) * 0.5, y, w, 52)
	UiSkin.plate(c, r, Color("2a1118"), UiSkin.RED.lerp(Color.WHITE, 0.2 + 0.2 * sin(_now() * 7.0)), 9, 2.0)
	_g(c, "people", r.position + Vector2(12, 14), 24, UiSkin.RED)
	_t(c, r.position + Vector2(46, 22), _fit(s, w - 60.0 - cw, 16, "b"), UiSkin.TEXT, 16, "b")
	_t(c, r.position + Vector2(0, 24), clock, UiSkin.RED, 20, "t", w - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_t(c, r.position + Vector2(46, 42), _fit(low, w - 58.0), UiSkin.TEXT)
	return r.end.y + 8.0


## Who else is at the table: colour, name, health, down or up. Only when there is more than one of us.
func _draw_team(c: Control) -> void:
	_team_end = 0.0
	var team: Array = ui.facts.team() if ui.together() and not ui.practice else []
	if team.size() < 2 or ui.left_taken() or ui.on_stage():
		return
	if size.x < 1160.0 and not asked().is_empty():      # a low screen: the host's card takes the list's place while it is up
		return
	var r := Rect2(8, _goals_end, 326, 10.0 + 22.0 * team.size())      # wide enough for "Explosives expert"
	UiSkin.plate(c, r, Color(UiSkin.PANEL, 0.88), Color("54403a"), 8)
	for i in team.size():
		var m: Dictionary = team[i]
		var y := r.position.y + 8.0 + 22.0 * i
		c.draw_circle(Vector2(r.position.x + 15, y + 8), 5.0, m["color"])
		_t(c, Vector2(r.position.x + 28, y + 13), _fit(String(m["name"]) + (" (you)" if m["me"] else ""), 96.0, 13, "b"), UiSkin.TEXT if not m["down"] else UiSkin.DIM, 13, "b")
		if m["down"]:
			_t(c, Vector2(r.position.x + 130, y + 13), "Down", UiSkin.RED, 13, "b")
		elif float(m["hp"]) >= 0.0:
			_bar(c, Rect2(r.position.x + 130, y + 4, 62, 8), float(m["hp"]), UiSkin.RED.lerp(UiSkin.BONE, float(m["hp"])))
		_t(c, Vector2(r.position.x + 202, y + 13), _fit(String(m["klass"]) if m["klass"] != "" else "No class", 116.0, 13), UiSkin.TEXT if m["klass"] != "" else UiSkin.DEAD, 13)
	_team_end = r.end.y + 8.0


func _draw_pops(c: Control) -> void:
	var x := 356.0 if ui.left_taken() else 12.0
	if ui._panels["skills"].visible or ui.practice:
		return
	var y := BAR + 8.0 if ui.left_taken() else maxf(_goals_end, _team_end)
	if card_on() or _chap.visible or _team_end > 0.0:
		x = 12.0 if not ui.left_taken() else x
	var low := y
	for i in _pops.size():
		var age: float = _now() - float(_pops[i][2])
		if age < 3.0:
			var al := clampf(3.0 - age, 0, 1)
			var a := UiSkin.signed(_pops[i][0])
			var w1 := _wide(a, 15, "b")
			var once: bool = _pops[i].size() > 3 and _pops[i][3]        # a single sale or a bounty: its own note, lined in gold
			UiSkin.plate(c, Rect2(x, y + i * 29, w1 + _wide(_pops[i][1]) + 32.0, 26), Color(UiSkin.BG, 0.82 * al), Color(UiSkin.AMBER, 0.8 * al) if once else Color.TRANSPARENT, 5)
			_t(c, Vector2(x + 10, y + 18 + i * 29), a, Color(UiSkin.updown(_pops[i][0]), al), 15, "b")
			_t(c, Vector2(x + 20 + w1, y + 18 + i * 29), _pops[i][1], Color(UiSkin.TEXT, al))
			low = y + (i + 1) * 29.0
	_draw_feed(c, x, maxf(low, y))


## Short lines about the team under the cash notes: who spent what, who pinged, what the host answered.
func _draw_feed(c: Control, x: float, y: float) -> void:
	var room := (ui.free_right() if ui.free_right() < size.x else size.x) - x - 12.0
	y = _draw_ask(c, x, y)
	if not _waiting.is_empty():
		var s := _fit(String(_waiting["text"]), room - 44.0, 14, "b")
		var r := Rect2(x, y, _wide(s, 14, "b") + 42.0, 26)
		UiSkin.plate(c, r, Color(UiSkin.BG, 0.88), UiSkin.AMBER.darkened(0.3), 5)
		_g(c, "time", r.position + Vector2(8, 5), 16, UiSkin.AMBER)
		_t(c, r.position + Vector2(32, 18), s, UiSkin.TEXT, 14, "b")
		y += 29.0
	var skip := maxi(_feed.size() - FEED_LOW, 0) if size.x < 1160.0 else 0      # a low screen has room for the newest few
	for l: Array in _feed.duplicate():
		var age := _now() - float(l[2])
		if age >= FEED_STAY:
			_feed.erase(l)
			continue
		skip -= 1
		if skip >= 0:
			continue
		var al := clampf(FEED_STAY - age, 0.0, 1.0) * minf(age * 6.0 + 0.2, 1.0)
		var s := _fit(String(l[0]), room - 36.0)
		var r := Rect2(x, y, _wide(s) + 36.0, 26)
		UiSkin.plate(c, r, Color(UiSkin.BG, 0.82 * al), Color.TRANSPARENT, 5)
		c.draw_circle(r.position + Vector2(13, 13), 5.0, Color(l[1] as Color, al))
		_t(c, r.position + Vector2(26, 18), s, Color(UiSkin.TEXT, al))
		y += 29.0


## The host's card: a friend wants to spend a lot. Two keys answer it. It never takes the mouse. Left, under the team's lines.
func _draw_ask(c: Control, x: float, y: float) -> float:
	var a := asked()
	if a.is_empty() or ui.in_hospital():
		return y
	var w := 316.0
	var rows: Array[String] = lines_of(String(a["text"]), w - 28.0, 15, "b")
	var h := 22.0 + 20.0 * rows.size() + 40.0
	var r := Rect2(x - 4.0, y + 2.0, w, h)
	UiSkin.plate(c, r, UiSkin.PANEL, UiSkin.pl_color(ui.state, int(a["pid"])), 10, 2.0)
	for i in rows.size():
		_t(c, r.position + Vector2(14, 26 + 20.0 * i), rows[i], UiSkin.TEXT, 15, "b")
	var ky := r.position.y + 16.0 + 20.0 * rows.size()
	var kx := r.position.x + 14.0
	kx += UiW.Key.paint(c, Vector2(kx, ky), OS.get_keycode_string(KEY_YES), 14, UiSkin.BONE) + 7.0
	kx += _t(c, Vector2(kx, ky + 18), "Yes", UiSkin.BONE, 15, "b") + 20.0
	kx += UiW.Key.paint(c, Vector2(kx, ky), OS.get_keycode_string(KEY_NO), 14, UiSkin.RED) + 7.0
	kx += _t(c, Vector2(kx, ky + 18), "No", UiSkin.RED, 15, "b") + 14.0
	var left := maxf(float(a["until"]) - float(ui.state.get("t", 0.0)), 0.0)
	var more := "%d more, %d s" % [_asks.size() - 1, ceili(left)] if _asks.size() > 1 else "%d s, then no" % ceili(left)
	_t(c, Vector2(r.position.x, ky + 17), more, UiSkin.DIM, 13, "", w - 14.0, HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(Rect2(r.position.x + 10, r.end.y - 5, (w - 20.0) * clampf(left / 30.0, 0.0, 1.0), 2), UiSkin.AMBER)
	return r.end.y + 6.0


## The corner under the small map: the camp's stock, the trucks and the orders (UiSiege.draw_side).
func _corner() -> Rect2:
	var px := 176.0 if size.x >= 1160.0 else 138.0
	if ui._mini.visible:
		return Rect2(ui._mini.position, Vector2(ui._mini.size.x, ui._mini.size.y + (siege.side.size.y + 8.0 if siege.side.size.y > 0.0 else 0.0)))
	return Rect2(size.x - px - 10.0, BAR + 10.0, px, siege.side.size.y)


## The camp plate is up while the small map is not (switched off in the settings).
func _corner_taken() -> bool:
	return siege.side.size.y > 0.0 and not ui._mini.visible


func _draw_side(c: Control) -> void:
	siege.side = Rect2() if not _side_ok() else siege.side
	if not _side_ok():
		return
	var px := 176.0 if size.x >= 1160.0 else 138.0
	var at := Vector2(ui._mini.position.x, ui._mini.position.y + ui._mini.size.y + 8.0) if ui._mini.visible else Vector2(size.x - px - 10.0, BAR + 10.0)
	siege.draw_side(c, Rect2(at, Vector2(ui._mini.size.x if ui._mini.visible else px, 0)))


## Room for the camp plate: nothing else wants that corner.
func _side_ok() -> bool:
	return siege.side_wanted() and ui.free_right() >= size.x and not ui._cards.visible and not ui.map_open() and not ui.on_stage() and not ui.in_hospital()


func _draw_banner(c: Control) -> void:
	var age := _now() - _banner_at
	if age > 3.6 or ui.in_hospital():
		return
	var al := minf(age * 5.0, 1.0) * clampf((3.6 - age) * 1.6, 0.0, 1.0)
	var y := maxf(size.y * 0.3, siege.low + 54.0)      # never over the Warden's bars
	var w := ui.free_right()
	if w < 460.0:
		return
	var tall := 92.0 if _banner_sub != "" else 66.0
	var open_ := minf(age * 4.0, 1.0)
	UiSkin.band(c, Rect2(w * 0.5 - w * 0.42 * open_, y - 46, w * 0.84 * open_, tall), 0.86 * al, Color(_banner_col, al * 0.8))
	var top := UiSkin.part("crest")
	if top != null:
		c.draw_texture(top, Vector2(roundf((w - top.get_width()) * 0.5), y - 46.0 - 19.0), Color(1, 1, 1, al))
	_t(c, Vector2(0, y + 2), _banner.capitalize(), Color(_banner_col, al), 46 if w >= size.x and w > 1100.0 else 36, "n", w, HORIZONTAL_ALIGNMENT_CENTER)
	if _banner_sub != "":
		_t(c, Vector2(0, y + 28), _banner_sub, Color(UiSkin.TEXT, al), 16, "b", w, HORIZONTAL_ALIGNMENT_CENTER)


## Walking into another region: its name and what to expect, without the bar across the screen that a boss gets.
func _draw_place_name(c: Control) -> void:
	var age := _now() - _place_at
	if age > 5.0 or ui.in_hospital() or loud() or siege.low > 0.0:      # the Warden's plate has that place while a siege is on
		return
	var span := _middle()
	if span == Vector2.ZERO:
		return
	var w := span.x + span.y              # twice the middle of the free part
	var al := minf(age * 2.0, 1.0) * clampf((5.0 - age) * 1.2, 0.0, 1.0)
	var y := size.y * 0.27
	if ui.holding() and _card_on_top():
		y += 30.0
	var px := 48 if span.y - span.x > 520.0 else 36
	var tw := _wide(_place, px, "n")
	UiSkin.on_map(c, Vector2(w * 0.5, y), _place, Color(UiSkin.BONE, al), px, "n")
	c.draw_rect(Rect2(w * 0.5 - tw * 0.5 * minf(age * 2.0, 1.0), y + 11, tw * minf(age * 2.0, 1.0), 2), Color(UiSkin.BLOOD, al * 0.9))
	for s in UiMap._wrap(_place_sub, minf(span.y - span.x - 20.0, 620.0)):
		UiSkin.on_map(c, Vector2(w * 0.5, y + 34), s, Color(UiSkin.TEXT, al), 15)
		y += 20.0


# ---- your body ----

const BAR_SIGN := 16.0               # room for the small sign in front of the stamina and the mana bar
const TAB_H := 24.0                  # the tabs on top of the body plate: your class, a level gained
const NAME_UP := 14.0                # a boss's name is in blackletter, 36 px: this much more room on its line


## Your class and how far along it is, from what the rules stored (Gear.standing):
## {"title": "Swordsman" or "No class", "family", "is": bool, "rank": 0..3, "note": "To rank 2: 1 of 2 items" (the way to the next rank) or "Rank 3"}. {} in versus.
func klass_now() -> Dictionary:
	if not ui.together():
		return {}
	var st := Gear.standing(ui.my())
	if ui.practice and st.id == "":
		return {}
	var note := "Rank 3"
	if int(st.next) > 0:
		var from: int = Gear.RANK_ITEMS[int(st.rank) - 1] if int(st.rank) > 0 else 0
		note = "To rank %d: %d of %d items" % [int(st.next), int(st.n) - from, int(st.need) - from]
	return {"title": st.title if st.id != "" else "No class", "family": st.id, "is": st.id != "", "rank": int(st.rank), "n": int(st.n), "note": note if st.id != "" else ""}


## "Gunner  To rank 2: 1 of 2 items", right beside the health bar. Character, under Class, says what the items do.
func klass_line() -> String:
	var k := klass_now()
	return "" if k.is_empty() else ("%s  %s" % [k["title"], k["note"]]).strip_edges()


## The special move on what is in your hand (5.9): {"id", "title", "sign", "col", "lit": enough power for it}. {} in versus
func special_now() -> Dictionary:
	var id := String(ui.net.get("special", ""))
	if not ui.together() or not Fighter.Specials.MOVES.has(id):
		return {}
	var need: int = Fighter.POWER_MAX if Fighter.Specials.is_first(id) else Fighter.Specials.FROM_POWER
	return {"id": id, "title": Fighter.Specials.title(id), "sign": Fighter.Specials.MOVES[id].sign, "col": Fighter.Specials.color(id), "lit": float(ui.net.get("power", 0.0)) + 0.001 >= need}


## The two lines beside the marker of my pack: a leader's name and the move it carries, or what the pack is worth
static func pack_lines(pack: Dictionary, far: float) -> Array:
	var lead := String(pack.get("lead", ""))
	var pay := UiSkin.money(float(pack.get("pay", 0.0)))
	if Fighter.Specials.LEADERS.has(lead):
		return ["%s, %s" % [Fighter.Specials.carrier(lead), pay], "Carries %s, %d m" % [Fighter.Specials.title(lead), roundi(far)]]
	return ["Pack, %s" % pay, "%d left, %d m" % [int(pack.get("left", 0)), roundi(far)]]


## On top of the plate with your bars: your class and its items, and for a few seconds the level you just gained.
## With the console they stand on each other in the corner beside it, and a click is never near them.
func _draw_tabs(c: Control, top: float, up: float, n := {}) -> void:
	var x := 8.0
	var tall := not n.is_empty()
	var k := klass_now()
	if not k.is_empty():
		var col: Color = UiGear.FAM_COL.get(k["family"], UiSkin.DIM)
		var s := String(k["title"])
		var num := String(k["note"])
		var w := 34.0 + _wide(s, 13, "b") + 8.0 + _wide(num, 13) + 10.0
		UiSkin.plate(c, Rect2(x, top - TAB_H - 2.0, w, TAB_H), Color(UiSkin.BG, 0.9), UiSkin.LINE, 6)
		_g(c, UiSiege.SIGNS.get(k["family"], "people"), Vector2(x + 8, top - TAB_H + 2.0), 16, col)
		var tw := _t(c, Vector2(x + 30, top - 9.0), s, col if k["is"] else UiSkin.DIM, 13, "b")
		_t(c, Vector2(x + 38 + tw, top - 9.0), num, UiSkin.TEXT, 13)
		if tall:
			top -= TAB_H + 5.0
		else:
			x += w + 6.0
	var sp := special_now()
	if not sp.is_empty():                 # 5.9: what the heavy key gives once the power marks are full enough
		var col: Color = sp["col"] if sp["lit"] else UiSkin.DIM
		var cap := UiSkin.cap("heavy")
		var kw := UiW.Key.cap_width(cap, 12)
		var w := 6.0 + kw + 26.0 + _wide(String(sp["title"]), 13, "b") + 10.0
		UiSkin.plate(c, Rect2(x, top - TAB_H - 2.0, w, TAB_H), Color(UiSkin.BG, 0.9), sp["col"] if sp["lit"] else UiSkin.LINE, 6)
		UiW.Key.paint(c, Vector2(x + 5, top - TAB_H - 1.0), cap, 12, UiSkin.TEXT if sp["lit"] else UiSkin.DIM)
		_g(c, String(sp["sign"]), Vector2(x + kw + 9, top - TAB_H + 2.0), 16, col)
		_t(c, Vector2(x + kw + 30, top - 9.0), String(sp["title"]), col, 13, "b")
		if tall:
			top -= TAB_H + 5.0
		else:
			x += w + 6.0
	if up < LEVEL_NOTE:
		var al := clampf(LEVEL_NOTE - up, 0.0, 1.0) * minf(up * 5.0 + 0.2, 1.0)
		var s := "Level %d. 1 skill point: press %s" % [_lv, UiSkin.key("skills")]
		var w := _wide(s, 13, "b") + 20.0
		UiSkin.plate(c, Rect2(x, top - TAB_H - 2.0, w, TAB_H), Color(UiSkin.BG, 0.9 * al), Color(UiSkin.BONE, al), 6)
		_t(c, Vector2(x + 10, top - 9.0), s, Color(UiSkin.TEXT, al), 13, "b")


## Power in the weapon: three marks, the next one fills as hits land. All red at the top level
func pips(c: Control, n: Dictionary, at: Vector2, step: float) -> void:
	var pw := clampf(float(n.get("power", 0.0)), 0.0, float(Fighter.POWER_MAX))
	var top := int(pw + 0.001) >= Fighter.POWER_MAX
	for i in Fighter.POWER_MAX:
		var p := at + Vector2(i * step, 0)
		UiSkin.diamond(c, p, 7.0, UiSkin.BG)
		UiSkin.diamond(c, p, 6.0, UiSkin.BRONZE)
		UiSkin.diamond(c, p, 4.5, Color("1d1614"))
		var part := clampf(pw - i, 0.0, 1.0)
		if part >= 0.999:
			UiSkin.diamond(c, p, 4.5 + (0.8 * sin(_now() * 9.0) if top else 0.0), UiSkin.TITLE_RED if top else UiSkin.BONE)
		elif part > 0.0:
			UiSkin.diamond(c, p, 1.0 + 2.5 * part, UiSkin.TAN)


func _draw_body(c: Control, n: Dictionary) -> void:
	var m := ui.me()
	var h := size.y
	# a longer bar means more of it: 2 px a point, within reason
	var most := 210.0 if size.x < 1160.0 else 300.0
	var hp_w := clampf(float(n["max"]) * 1.9, 130.0, most)
	var st_w := clampf(float(n.get("max_sta", 100.0)) * 1.9, 130.0, most)
	var mn_w := clampf(float(n.get("max_mana", 100.0)) * 1.9, 130.0, most)
	var gun := String(n.get("gun", ""))
	var x := 82.0
	var y := h - 108.0
	UiSkin.draw_art(c, Rect2(8, y - 8, maxf(maxf(hp_w, st_w + POWER_ROOM), maxf(mn_w, 246.0)) + 88.0, 108), "box", Color(1, 1, 1, 0.93))
	# level: the ring fills with experience
	var lv := int(m.get("level", 1))
	var at := Vector2(44, y + 28)
	var need := maxf(float(Gear.xp_for(lv)), 1.0)
	c.draw_circle(at, 26, Color("1d1714"), true, -1.0, true)
	c.draw_arc(at, 25, 0, TAU, 40, Color("3a2c28"), 5, true)
	var xp := clampf(float(m.get("xp", 0.0)) / need, 0.0, 1.0)
	if xp > 0.0:
		c.draw_arc(at, 25, -PI * 0.5, -PI * 0.5 + TAU * xp, 40, UiSkin.BONE, 5, true)
	var up := _now() - _lv_at           # a level just gained: the ring flashes, and a small note sits on the plate
	if up < LEVEL_NOTE:
		var k := clampf(1.0 - up / 1.2, 0.0, 1.0)
		c.draw_arc(at, 27.0 + up * 26.0 * k, 0, TAU, 40, Color(UiSkin.BONE, k), 4.0, true)
		c.draw_arc(at, 25, 0, TAU, 40, UiSkin.BONE.lerp(Color.WHITE, 0.5 + 0.5 * sin(up * 9.0)), 5, true)
	_t(c, at + Vector2(-26, 8), str(lv), UiSkin.TEXT, 21, "t", 52, HORIZONTAL_ALIGNMENT_CENTER)
	var fresh := _now() - _xp_at
	if up < LEVEL_NOTE:
		_t(c, Vector2(14, y + 76), "Level up", UiSkin.AMBER, 14, "b", 60, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_t(c, Vector2(14, y + 76), "+%d xp" % _xp_n if fresh < 2.0 else "Level", UiSkin.BONE if fresh < 2.0 else UiSkin.DIM, 14, "b" if fresh < 2.0 else "", 60, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_tabs(c, y - 8.0, up)
	# health, stamina, mana
	var hp := float(n["hp"]) / maxf(float(n["max"]), 1.0)
	_hp_slow = maxf(hp, _hp_slow - 0.008)
	_bar(c, Rect2(x, y + 2, hp_w, 20), hp, UiSkin.HEALTH if hp > 0.3 or fmod(_now(), 0.5) < 0.25 else Color("e0626a"), _hp_slow)
	var ward := float(n.get("shield", 0.0))
	if ward > 0.0:
		c.draw_rect(Rect2(x, y - 3, hp_w * clampf(ward / 40.0, 0, 1), 4), Color("8fe9ff"))
	_t(c, Vector2(x + 8, y + 17), "%d" % ceili(n["hp"]), UiSkin.BONE, 15, "b")
	var sta := float(n["sta"])
	# a small sign in front of each of the two thin bars says which is which: a runner's bolt for stamina, a star for mana
	_g(c, "power", Vector2(x - 1, y + 27), 13, UiSkin.STAMINA.lightened(0.25) if sta > 20.0 else UiSkin.AMBER)
	_g(c, "spells", Vector2(x - 1, y + 43), 13, UiSkin.MANA.lightened(0.3))
	_bar(c, Rect2(x + BAR_SIGN, y + 29, st_w - BAR_SIGN, 9), sta / maxf(float(n.get("max_sta", 100.0)), 1.0), UiSkin.STAMINA if sta > 20.0 else UiSkin.AMBER)
	var got := clampf(float(n.get("swap_glow", 0.0)), 0.0, 1.0)      # stamina for a swap right after a hit: the bar lights up
	if got > 0.0:
		c.draw_rect(Rect2(x + BAR_SIGN - 1, y + 28, st_w - BAR_SIGN + 2, 11), Color(1, 1, 1, got * 0.75))
	_bar(c, Rect2(x + BAR_SIGN, y + 45, mn_w - BAR_SIGN, 9), float(n["mana"]) / maxf(float(n.get("max_mana", 100.0)), 1.0), UiSkin.MANA)
	pips(c, n, Vector2(x + st_w + 22.0, y + 33.5), 12.0)
	# flasks
	var fl := int(n["flasks"])
	var fx := x + UiW.Key.paint(c, Vector2(x, y + 65), UiSkin.cap("flask"), 13, UiSkin.TEXT if fl > 0 else UiSkin.DEAD) + 8.0
	for i in maxi(fl, 3):
		var on := i < fl
		var col := UiSkin.AMBER if on else Color("463a35")
		c.draw_rect(Rect2(fx + 3, y + 64, 6, 5), Color("b89f84") if on else col)
		UiSkin.plate(c, Rect2(fx, y + 69, 12, 18), col if on else Color("29221f"), Color("d9c0a0") if on else col, 3)
		fx += 17.0
	# gun
	var gx := x + 116.0
	if gun == "":
		_t(c, Vector2(gx, y + 82), "No gun yet", UiSkin.DEAD)
		return
	var mag := int(n.get("mag", 0))
	var full := maxi(int(n.get("mag_max", 1)), 1)
	var load := float(n.get("reload", 0.0))
	var stock := SimSiege.ammo_for(ui.state, ui.pid)      # storage, and the camp's crate in the hills
	var held := String(n.get("hand", "")) == "gun"      # the gun is the one in hand: its picture is lit
	gx += UiW.Key.paint(c, Vector2(gx, y + 65), UiSkin.cap("swap"), 13, UiSkin.TEXT if mag > 0 else UiSkin.DEAD) + 6.0
	c.draw_texture_rect(UiSkin.tex("gear_" + gun), Rect2(gx, y + 61, 30, 30), false, Color(0.6, 0.6, 0.66) if mag <= 0 else (Color.WHITE if held else Color(0.72, 0.68, 0.64)))
	if held:
		c.draw_rect(Rect2(gx, y + 92, 30, 2), UiSkin.BONE)
	gx += 36.0
	if load > 0.0:
		_bar(c, Rect2(gx, y + 74, 62, 8), load, UiSkin.AMBER)
		_t(c, Vector2(gx, y + 70), "Reloading", UiSkin.AMBER, 13)
	elif mag == 0:
		var dry := stock <= 0
		_t(c, Vector2(gx, y + 82), "No ammo" if dry else "%s reload" % UiSkin.cap("reload"), UiSkin.RED if dry else UiSkin.AMBER, 14, "b")
	else:
		var t := _t(c, Vector2(gx, y + 83), str(mag), UiSkin.TEXT.lerp(UiSkin.AMBER, clampf(float(n.get("load_glow", 0.0)) * 1.5, 0.0, 1.0)), 19, "b")      # it lights up when a blade hit loads a bullet
		_t(c, Vector2(gx + t + 5, y + 83), "/ %d" % stock, UiSkin.DIM if stock > full else UiSkin.RED)


func _draw_spells(c: Control, n: Dictionary) -> void:
	var small := size.x < 1160.0
	var px := 52.0 if small else 58.0
	var ult := float(n.get("ult", 0.0))
	var w := px * 4.0 + 24.0 + 96.0
	var cx := size.x * 0.5
	var y := size.y - px - 10.0
	if small:             # no room between the bars and the buttons: sit above the bars and the tabs on them
		cx = 8.0 + w * 0.5
		y -= 122.0 + TAB_H + 6.0
	else:
		cx = minf(cx, size.x - 8.0 - maxf(ui.nav_wide(), 300.0) - 10.0 - w * 0.5)
	var ids: Array = n.get("spells", ui.my().get("spells", Gear.SPELLS.keys().slice(0, 4)))
	var cheap := 1.0 + Gear.stat(ui.me().get("skills", {}), "spell_cost")
	for i in 4:
		var x := cx - w * 0.5 + i * (px + 8.0) + (96.0 if i > 1 else 0.0) - (4.0 if i > 1 else 0.0)
		var r := Rect2(x, y, px, px)
		var id := String(ids[i]) if i < ids.size() and ids[i] != null else ""
		if not Gear.SPELLS.has(id):
			UiSkin.draw_art(c, r, "slot", Color(1, 1, 1, 0.85))
			_t(c, Vector2(x, y + px * 0.5 + 5), UiSkin.cap("spell_%d" % (i + 1)), UiSkin.DEAD, 14, "b", px, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var cost := float(Gear.SPELLS[id]["mana"]) * cheap
		var got := clampf(float(n["mana"]) / maxf(cost, 1.0), 0.0, 1.0)
		var ok := got >= 1.0
		if ok and not _ready_was[i]:
			_ready_at[i] = _now()
		_ready_was[i] = ok
		var flash := clampf(1.0 - (_now() - _ready_at[i]) * 2.5, 0.0, 1.0)
		UiSkin.draw_art(c, r, "slot")
		c.draw_texture_rect(UiSkin.tex("spell_" + id), r.grow(-6), false, Color.WHITE if ok else Color(0.55, 0.5, 0.5))
		if not ok:            # fills up from the bottom as mana comes back
			c.draw_rect(Rect2(x + 2, y + 2, px - 4, (px - 4) * (1.0 - got)), Color(0.03, 0.02, 0.02, 0.74))
			c.draw_rect(Rect2(x + 2, y + 2 + (px - 4) * (1.0 - got), px - 4, 2), UiSkin.MANA.lightened(0.2))
		if flash > 0.0:
			UiSkin.plate(c, r, Color(1, 1, 1, flash * 0.35), UiSkin.BONE.lerp(Color.WHITE, flash), 8, 2.0)
		UiW.Key.paint(c, Vector2(x - 3, y - 9), UiSkin.cap("spell_%d" % (i + 1)), 12, UiSkin.TEXT if ok else UiSkin.DIM)
	_draw_ult(c, Vector2(cx, y + px * 0.5 - 2.0), 33.0 if small else 36.0, ult, String(n.get("klass", "")))


## Hits in a row without being hurt. It jumps a little with every one.
func _draw_chain(c: Control, n: int) -> void:
	if n != _chain:
		if n > _chain:
			_chain_at = _now()
		_chain = n
	if n < 3:
		return
	var pop := clampf(1.0 - (_now() - _chain_at) * 5.0, 0.0, 1.0)
	var col := UiSkin.TEXT.lerp(UiSkin.AMBER, clampf((n - 3) / 9.0, 0.0, 1.0))
	var at := Vector2(size.x * 0.5 + 150.0, size.y * 0.5 - 40.0)
	_t(c, at, str(n), col, 34 + int(pop * 12.0), "t")
	_t(c, at + Vector2(0, 20), "hits in a row", UiSkin.DIM, 13)


## 5.6: the meter has three bars. One buys a drawn attack, all three the ultimate of your class
const ULT_NAMES := {"blade": "Thousand Cuts", "gun": "Bullet Storm", "blast": "Carpet Bomb", "engineer": "Mech Drop", "medic": "Nobody Dies", "mage": "Storm Dragon"}
const DRAW_NAMES := {"blade": "Dash cut", "gun": "Marked shots", "blast": "Bomb line", "engineer": "Live wire", "medic": "Rounds", "mage": "Ice wall"}
const ULT_GAP := 0.09                  # radians between two bars

func _draw_ult(c: Control, at: Vector2, rad: float, ult: float, klass := "", wide := false) -> void:
	var now := _now()
	var full := ult >= 100.0
	if full and _ult_was < 100.0:
		_ult_at = now
		if not _ult_known and not ui.practice and not ui.school.trying():
			_ult_known = true
			var seen := ConfigFile.new()
			seen.load(SEEN)
			seen.set_value("hud", "ult_full", true)
			seen.save(SEEN)
	_ult_was = ult
	var pulse := 0.5 + 0.5 * sin(now * 6.0)
	if full:
		for i in 12:
			var a := now * 0.8 + i * TAU / 12.0
			var u := Vector2.from_angle(a)
			c.draw_line(at + u * (rad + 6.0), at + u * (rad + 13.0 + 7.0 * pulse), Color(UiSkin.BLOOD, 0.9), 3.0, true)
		c.draw_circle(at, rad + 5.0 + 3.0 * pulse, Color(UiSkin.BLOOD, 0.3 + 0.2 * pulse), true, -1.0, true)
		var burst := now - _ult_at
		if burst < 0.7:
			c.draw_arc(at, rad + burst * 260.0, 0, TAU, 64, Color(UiSkin.BLOOD, 1.0 - burst / 0.7), 6.0, true)
	c.draw_circle(at, rad, UiSkin.BLOOD if full else Color("1d1614"), true, -1.0, true)
	c.draw_arc(at, rad - 3.0, 0, TAU, 48, Color("5c0f18") if full else Color("3a2c28"), 6.0, true)
	var bars := Fighter.BARS
	for i in bars:                        # three bars round the ring, filling one after another
		var from := -PI * 0.5 + TAU * i / bars + ULT_GAP * 0.5
		var part := clampf(ult / 100.0 * bars - i, 0.0, 1.0)
		if not full:
			c.draw_arc(at, rad - 3.0, from - ULT_GAP, from, 6, Color("1d1614"), 7.0, true)
		if part > 0.0 and not full:
			c.draw_arc(at, rad - 3.0, from, from + (TAU / bars - ULT_GAP) * part, 20, UiSkin.BONE if part >= 1.0 else UiSkin.TAN, 6.0, true)
	if wide and UiSkin.part("medal") != null:
		var md := UiSkin.part("medal")
		c.draw_texture(md, at - md.get_size() * 0.5)
	_t(c, at + Vector2(-rad, 8), "%d%%" % int(ult), UiSkin.BONE if full else UiSkin.DIM, 18 if full else 16, "b", rad * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	if wide:                              # side by side over the stamina bar: left the drawn attack, right the ultimate
		var y := size.y - Console.TOP - Console.RISE - 28.0
		if klass == "":
			_sign(c, Vector2(at.x, y), "ultimate", "Ultimate", full, false, pulse)
			return
		_sign(c, Vector2(at.x - 5.0, y), "draw", DRAW_NAMES.get(klass, "Drawn attack"), ult >= Fighter.DRAW_COST - 0.01, true, pulse, "1 bar", 1)
		_sign(c, Vector2(at.x + 5.0, y), "ultimate", ULT_NAMES.get(klass, "Ultimate"), full, true, pulse, "%d of %d bars" % [floori(ult / Fighter.DRAW_COST + 0.01), bars], -1)
		return
	if klass == "":
		_sign(c, at + Vector2(0, -rad - 40.0), "ultimate", "Ultimate", full, false, pulse)
		return
	# 5.17: the two attacks stand above the ring, each with its key, and light up on their own
	var can := ult >= Fighter.DRAW_COST - 0.01
	_sign(c, at + Vector2(0, -rad - 72.0), "ultimate", ULT_NAMES.get(klass, "Ultimate"), full, true, pulse, "%d of %d bars" % [floori(ult / Fighter.DRAW_COST + 0.01), bars])
	_sign(c, at + Vector2(0, -rad - 42.0), "draw", DRAW_NAMES.get(klass, "Drawn attack"), can, true, pulse, "needs 1 bar")


## side: 1 = at is its right edge, -1 = its left one, 0 = its middle.
## One attack of the meter: its key, its name, and READY or what is missing. Bright only when a press does something
func _sign(c: Control, at: Vector2, action: String, title: String, ready: bool, short: bool, pulse: float, lack := "", side := 0) -> void:
	var key := UiSkin.cap(action)
	var held := action == "draw"
	var said := ("%s   %s" % [title, "hold and draw" if held else "READY"]) if ready else ("%s   %s" % [title, lack] if short else title)
	var kw := UiW.Key.cap_width(key, 13)
	var w := kw + _wide(said, 14, "b") + 28.0
	var r := Rect2(at.x - w * (0.5 + side * 0.5), at.y, w, 26.0)
	var back := Color(UiSkin.BG, 0.8)
	if ready:
		back = Color("5b4a1c") if held else UiSkin.WAX.lerp(UiSkin.BLOOD, pulse)
	UiSkin.plate(c, r, back, UiSkin.BONE if ready else Color("3a2c28"), 5)
	UiW.Key.paint(c, r.position + Vector2(7, 4), key, 13, UiSkin.BONE if ready else UiSkin.DEAD)
	_t(c, r.position + Vector2(kw + 16.0, 18), said, UiSkin.BONE if ready else UiSkin.DIM, 14, "b")


# ---- where things are ----

## Where a spot in the world is on the screen: [position, is it in view].
func _screen(at: Vector2, me: Vector2) -> Array:
	var cam := get_viewport().get_camera_3d()
	var area := Rect2(Vector2(70, BAR + 70), size - Vector2(140, BAR + 250))
	var foot := Vector3(at.x, UiRules.ground_y(at), at.y)
	area.size.x = maxf(minf(area.end.x, ui.free_right() - 70.0) - area.position.x, 0.0)      # what a side menu covers is not in view
	if ui.left_taken():
		area = area.grow_individual(-286.0, 0, 0, 0)
		area.size.x = maxf(area.size.x, 0.0)
	if cam != null and not cam.is_position_behind(foot):
		var p := cam.unproject_position(foot + Vector3(0, 0.8, 0))
		return [p, area.has_point(p) and not (ui._mini.visible and ui._mini.get_rect().grow_individual(90, 0, 0, 80).has_point(p)) and not (card_on() and p.x < 440.0 and p.y < _goals_end + 90.0)]      # not behind the guide
	return [size * 0.5 + (at - me).normalized() * 4000.0, false]


func _draw_pointers(c: Control, n: Dictionary) -> void:
	var me := Vector2(float(n.get("x", 0.0)), float(n.get("y", 0.0)))
	_flags.clear()
	if ui._mini.visible:
		_flags.append(ui._mini.get_rect())
	if siege.side.size.y > 0.0:
		_flags.append(siege.side)
	var graves: Dictionary = ui.state.get("graves", {})
	var g: Dictionary = graves.get(ui.pid, {})
	if not g.is_empty():
		var at := Vector2(float(g["x"]), float(g["y"]))
		_pointer(c, at, me, "grave", UiSkin.money(float(g.get("cash", 0.0))), "%d m" % roundi(at.distance_to(me)), UiSkin.AMBER)
	var pack: Dictionary = ui.state.get("hunt", {}).get(ui.cid, {})
	if not pack.is_empty():
		var spot := Vector2(float(pack["x"]), float(pack["y"]))
		if spot.distance_to(me) > 7.0:
			var said := pack_lines(pack, spot.distance_to(me))
			_pointer(c, spot, me, "boss" if pack.has("lead") else "melee", said[0], said[1], UiSkin.AMBER)
	var wave := ui.rules.wave()
	if not wave.is_empty() and wave["mine"] and wave["at"] != null:
		_pointer(c, wave["at"], me, "warn", "Attack", "from here", UiSkin.RED)
	if ui.facts.inside():
		var box: Variant = ui.facts.chest()
		if box != null and ui.facts.rift().get("phase", "") == "choose":
			_pointer(c, box, me, "bag", "Chest", "walk to it", UiSkin.AMBER)
		return
	if ui.venture.fighting():             # he has taken root: the way to the nearest anchor that stands. The others are on the small map
		var to := Vector2.INF
		for a: Dictionary in ui.venture.anchors():
			if to == Vector2.INF or UiFacts.spot(a).distance_to(me) < to.distance_to(me):
				to = UiFacts.spot(a)
		if to != Vector2.INF and to.distance_to(me) > 9.0:
			_pointer(c, to, me, "anchor", "Nearest anchor", "Up the ramp, %d m" % roundi(to.distance_to(me)), UiSkin.VIOLET)
	var sign_ := ui.school.point()
	if not sign_.is_empty():
		_pointer(c, sign_[0], me, sign_[1], sign_[2], sign_[3], UiSkin.AMBER)
	if ui.mark is Vector2:
		var far := (ui.mark as Vector2).distance_to(me)
		_pointer(c, ui.mark, me, "mark", ui.mark_name if ui.mark_name != "" else "Your marker", "%d m, %s" % [roundi(far), UiFacts.walk(far)], UiSkin.BONE)
	var least := 60.0                     # the nearest nest you know of, never two signs for one hill
	var nest := {}
	for x: Dictionary in ui.facts.nests():
		var far := UiFacts.spot(x).distance_to(me)
		if far < least:
			least = far
			nest = x
	if not nest.is_empty() and least > 9.0 and not ui.venture.fighting() and not ui.venture.raiding() and not (ui.mark is Vector2 and UiFacts.spot(nest).distance_to(ui.mark) < 4.0):
		_pointer(c, UiFacts.spot(nest), me, "nest", "Creature nest", "Break it for cash, %d m" % roundi(least), UiSkin.RED)
	var raid := ui.facts.raid_on_me()
	if not raid.is_empty():
		var b: Dictionary = ui.state["builds"].get(raid["bid"], {})
		if raid["at"] != null:
			_pointer(c, raid["at"], me, "people", "Raid", "from here", UiSkin.RED)
		if not b.is_empty():
			_pointer(c, (Vector2(b["x"], b["y"]) + Vector2(Defs.BUILDS[b["kind"]]["size"]) * 0.5) * Defs.CELL, me, "defend", String(Defs.BUILDS[b["kind"]]["title"]), "they want this", UiSkin.AMBER)
	if ui.goals.to_portal():
		_pointer(c, UiFacts.portal(), me, "portal", "The portal", "%d m" % roundi(UiFacts.portal().distance_to(me)), UiSkin.VIOLET)
	var call := ui.venture.depot_call()
	if not call.is_empty() and not ui.school.on():
		var yard := Sim.Raid.middle(ui.state)
		if yard.distance_to(me) > 16.0:
			_pointer(c, yard, me, "defend", call["top"], "%s, %d m" % [call["low"], roundi(yard.distance_to(me))], UiSkin.RED if call["red"] else UiSkin.AMBER)
		var from: Variant = Sim.Spoils.storm(ui.state).get("from")
		if from is Vector2 and not Sim.Spoils.storm(ui.state).get("on", false):
			_pointer(c, from, me, "people", "They come from here", String(call["low"]).to_lower(), UiSkin.RED)
	elif ui.together() and not ui.school.on() and (ui.goals.to_hills() or ui.venture.step()["id"] in ["depot", "camp"]) and not ui.venture.on() and not ui.venture.depot().is_empty() and not ui.venture.depot().get("free", false) and ui.venture.camp_id() == 0:
		var to := Sim.Raid.middle(ui.state)      # 5.12: the depot comes before the lair
		if to.distance_to(me) > 24.0 and not (ui.mark is Vector2 and to.distance_to(ui.mark) < 4.0):
			_pointer(c, to, me, "defend", "The ore depot", "%d m, %s" % [roundi(to.distance_to(me)), UiFacts.walk(to.distance_to(me))], UiSkin.AMBER)
	elif ui.together() and not ui.school.on() and (ui.goals.to_hills() or ui.venture.step()["id"] in ["camp", "mortar", "start"]) and not ui.venture.on():
		var hills := ui.venture.hills_at()
		if hills != Vector2.ZERO and hills.distance_to(me) > 24.0 and not (ui.mark is Vector2 and hills.distance_to(ui.mark) < 4.0):
			_pointer(c, hills, me, "boss", "The Warden's lair" if ui.venture.lair() is Vector2 else "The Iron Hills", "%d m, %s" % [roundi(hills.distance_to(me)), UiFacts.walk(hills.distance_to(me))], UiSkin.RED)


const EDGE := 10.0                   # how far an edge marker keeps from the edge of the free screen


func _pointer(c: Control, at: Vector2, me: Vector2, icon: String, top: String, low: String, col: Color) -> void:
	var s := _screen(at, me)
	var w := maxf(_wide(top, 15, "b"), _wide(low)) + 50.0
	var p: Vector2 = s[0]
	if s[1]:
		var bob := sin(_now() * 4.0) * 4.0
		var r := Rect2(p - Vector2(w * 0.5, 84.0 - bob), Vector2(w, 44))
		UiSkin.plate(c, r, Color(UiSkin.PANEL, 0.94), col, 8, 2.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(p.x - 9, r.end.y), Vector2(p.x + 9, r.end.y), Vector2(p.x, r.end.y + 12)]), col)
		_label(c, r, icon, top, low, col)
		return
	# at the edge of the free part of the screen, on the line towards it
	var left := 356.0 if ui.left_taken() else (336.0 if card_on() else 14.0)
	var right := ui.free_right()
	if right - left < w + 80.0:
		return            # a menu covers that side
	var high := BAR + (150.0 if ui.rules.wave().is_empty() else 170.0) + (50.0 if ui.rules.boss_awake() else 0.0)
	var area := Rect2(left + w * 0.5 + EDGE, high, right - left - w - EDGE * 2.0, maxf(size.y - high - 270.0, 20.0))      # the edge of what no menu covers
	var mid := area.get_center()
	var u := (p - mid).normalized()
	var k := INF
	if absf(u.x) > 0.001:
		k = minf(k, area.size.x * 0.5 / absf(u.x))
	if absf(u.y) > 0.001:
		k = minf(k, area.size.y * 0.5 / absf(u.y))
	var q := mid + u * k
	var r := Rect2(q - Vector2(w * 0.5, 22), Vector2(w, 44))
	# never on top of yourself: with a menu open the free part is narrow, and you stand close to its edge
	var body := Rect2(_screen(me, me)[0] - Vector2(46, 96), Vector2(92, 132))
	if body.intersects(r):
		q.y = body.position.y - 30.0 if u.y <= 0.3 or body.end.y + 30.0 > area.end.y + 22.0 else body.end.y + 30.0
		r.position.y = q.y - 22.0
	for f in _flags:
		if f.grow(6.0).intersects(r):
			q.y = f.end.y + 34.0
			r.position.y = q.y - 22.0
	_flags.append(r)
	UiSkin.plate(c, r, Color(UiSkin.PANEL, 0.94), col, 8, 2.0)
	_label(c, r, icon, top, low, col)
	var e := minf((w * 0.5 + 16.0) / maxf(absf(u.x), 0.001), 38.0 / maxf(absf(u.y), 0.001))
	var tip := q + u * e + u * sin(_now() * 6.0) * 3.0
	c.draw_colored_polygon(PackedVector2Array([tip + u * 11.0, tip + u.rotated(2.3) * 12.0, tip + u.rotated(-2.3) * 12.0]), col)


func _label(c: Control, r: Rect2, icon: String, top: String, low: String, col: Color) -> void:
	_g(c, icon, r.position + Vector2(9, 10), 24, col)
	_t(c, r.position + Vector2(40, 19), top, UiSkin.TEXT, 15, "b")
	_t(c, r.position + Vector2(40, 36), low, UiSkin.DIM)


## The bar of a boss: the skull on it with eyes that burn hotter with every phase, his health in spiked iron, how close he is to a stagger, and his name under it.
## On a low screen without the skull. right: what stands at the right of his name ("lock", "stag", "" or a function (x, y, w, free) that draws it). Ends head_h() under y.
var _skull_at := -9.0
var _skull_seen := -9.0
var _skull_hp := 1.0


func full_head() -> bool:
	return size.y >= 640.0


func head_h() -> float:
	return 88.0 if full_head() else 60.0 + NAME_UP


func boss_head(c: Control, x: float, y: float, w: float, name_: String, hp: float, slow_: float, phase: int, posture: float, stag: bool, marks: Array, locked: bool, right := Callable()) -> void:
	var now := _now()
	_skull_seen = now
	if hp < _skull_hp - 0.0005:
		_skull_at = now
	_skull_hp = hp
	var hit := clampf(1.0 - (now - _skull_at) * 4.0, 0.0, 1.0)
	var big := full_head()
	var by := y + (27.0 if big else 27.0 + NAME_UP)
	var bar := Rect2(x + 26.0, by, w - 52.0, 15.0)
	var nw := _wide(name_, 36, "n")
	var nx := x + (w - nw) * 0.5 if big else x
	var ny := by + 52.0 if big else y + 27.0
	if big:
		UiSkin.band(c, Rect2(x - 12.0, by + 26.0, w + 24.0, 34.0), 0.86, Color.TRANSPARENT)
		var t := UiSkin.part("skull")
		if t != null:
			var at := Vector2(roundf(x + (w - t.get_width()) * 0.5), by - 77.0) + Vector2(sin(now * 70.0) * 2.0, 1.5) * hit
			c.draw_texture_rect_region(t, Rect2(at, Vector2(t.get_width(), 90)), Rect2(0, 0, t.get_width(), 90), Color.WHITE.lerp(Color(1.5, 1.2, 1.15), hit))
			var hot: Color = [UiSkin.AMBER, Color("f0692c"), Color("ff3a2e")][clampi(phase - 1, 0, 2)]
			if stag:
				hot = Color("fff1d6")
			var glow := 0.75 + 0.25 * sin(now * (2.0 + phase * 1.5)) + hit * 0.4
			for s: float in [-1.0, 1.0]:
				var e := at + Vector2(128.0 + s * 12.5, 59.0)
				for k in 4:
					c.draw_circle(e, 11.0 - k * 2.4, Color(hot, 0.13 * glow), true, -1.0, true)
				c.draw_colored_polygon(PackedVector2Array([e + Vector2(-s * 6.0, 3.0), e + Vector2(s * 1.0, -1.5), e + Vector2(s * 7.0, -4.0), e + Vector2(s * 4.0, 2.0)]), Color(hot, minf(glow, 1.0)))
				c.draw_rect(Rect2(e + Vector2(-1, -1), Vector2(2, 2)), Color("fff1d6"))
	_bar(c, bar, hp, UiSkin.HEALTH, slow_)
	for m: Variant in marks:
		var mx := roundf(bar.position.x + bar.size.x * float(m))
		var col := Color("705f58") if hp < float(m) else Color("fff1d6")
		c.draw_rect(Rect2(mx - 1.5, by - 1.0, 3, bar.size.y + 2.0), Color(UiSkin.BG, 0.85))
		UiSkin.diamond(c, Vector2(mx, by - 4.0), 6.0, UiSkin.BG)
		UiSkin.diamond(c, Vector2(mx, by - 4.0), 4.5, col)
	var pv := 1.0 if stag else clampf(posture / 100.0, 0.0, 1.0)
	var pr := Rect2(bar.position.x + 8.0, by + bar.size.y + 5.0, bar.size.x - 16.0, 5.0)
	c.draw_rect(pr.grow(1), UiSkin.BG)
	c.draw_rect(pr, Color("2a2126"))
	c.draw_rect(Rect2(pr.position.x + pr.size.x * (1.0 - pv) * 0.5, pr.position.y, pr.size.x * pv, pr.size.y), UiSkin.BONE if stag else UiSkin.AMBER)
	_t(c, Vector2(nx, ny), name_, UiSkin.BONE, 36, "n")
	var px := x + 32.0 if big else x + nw + 20.0
	var free := (w - nw) * 0.5 - 24.0 if big else w - nw - 70.0      # room right of the name
	var ry := ny - 10.0
	for i in 3:
		var p := Vector2(px + i * 17.0, ry - 1.0 if big else y + NAME_UP + 10.0)
		UiSkin.diamond(c, p, 7.0, UiSkin.BRONZE if i < phase else UiSkin.LINE)
		UiSkin.diamond(c, p, 5.5, UiSkin.BLOOD if i < phase else Color("1d1614"))
	var ty := ry + 5.0 if big else y + NAME_UP + 16.0
	if stag:
		var s := "STAGGERED! HIT HARD" if _wide("STAGGERED! HIT HARD", 15, "b") <= free else "STAGGERED!"
		_t(c, Vector2(x, ty), s, UiSkin.AMBER, 15, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)
	elif right.is_valid():
		right.call(x, ty - 16.0, w, free)
	elif locked:
		var lw := _wide("Locked on", 14, "b")
		_g(c, "lock", Vector2(x + w - lw - 24, ty - 14.0), 18, UiSkin.BONE)
		_t(c, Vector2(x, ty), "Locked on", UiSkin.BONE, 14, "b", w, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var s := "to lock on"
		var kw := UiW.Key.cap_width(UiSkin.key("lock"), 12)
		if _wide(s) + kw + 7.0 <= free:
			_t(c, Vector2(x, ty), s, UiSkin.DIM, 14, "", w, HORIZONTAL_ALIGNMENT_RIGHT)
			UiW.Key.paint(c, Vector2(x + w - _wide(s) - kw - 7, ty - 16.0), UiSkin.key("lock"), 12)


func _draw_boss(c: Control, span: Vector2, y: float) -> float:
	var id := int(ui.state.get("boss", 0))
	var b: Dictionary = ui.state.get("foes", {}).get(id, {})
	if b.is_empty() or b.get("act", "") in ["dead", "sleep"]:
		_boss_slow = 1.0
		_skull_hp = 1.0
		return y
	var w := minf(span.y - span.x - 24.0, 580.0)
	var x := roundf((span.x + span.y - w) * 0.5)
	if not full_head():
		UiSkin.plate(c, Rect2(x - 12, y - 4, w + 24, head_h() + 6.0), Color(UiSkin.BG, 0.84), UiSkin.LINE, 9)
	var hp := float(b["hp"]) / maxf(float(b["max"]), 1.0)
	_boss_slow = maxf(hp, _boss_slow - 0.005)
	boss_head(c, x, y, w, UiRules.foe(String(b.get("kind", ui.state.get("boss_kind", "warden")))), hp, _boss_slow, maxi(int(b.get("phase", 1)), 1), float(b.get("posture", 0.0)),
		float(b.get("stag", 0.0)) > 0.0, [], int(ui.net.get("lock", 0)) == id)
	y += head_h() + 6.0
	if String(b.get("kind", "")) == "repo" and ui.facts.beaten_n() == 0:      # the first one teaches: what to press, for as long as it takes
		var tip := "Gold ring: %s as it touches you.   Red: roll away with %s" % [UiSkin.key("guard"), UiSkin.key("roll")]
		var tw := minf(_wide(tip, 15, "b") + 28.0, span.y - span.x)
		UiSkin.plate(c, Rect2((span.x + span.y - tw) * 0.5, y, tw, 28), Color(UiSkin.BG, 0.88), UiSkin.AMBER.darkened(0.4), 6)
		_t(c, Vector2((span.x + span.y - tw) * 0.5 + 14, y + 19), _fit(tip, tw - 28.0, 15, "b"), UiSkin.TEXT, 15, "b")
		return y + 36.0
	return y


func _draw_down(c: Control) -> void:
	var w := ui.free_right()
	if w < 460.0:
		return
	var y := size.y * 0.42
	c.draw_rect(Rect2(0, y - 78, size.x, 162), Color(UiSkin.BG, 0.9))
	for e: float in [-78.0, 82.0]:
		c.draw_rect(Rect2(0, y + e, size.x, 2), UiSkin.WAX)
	_t(c, Vector2(0, y + 2), "Down" if ui.venture.fighting() else "Let go", UiSkin.TITLE_RED, 84, "n", w, HORIZONTAL_ALIGNMENT_CENTER)
	var g: Dictionary = ui.state.get("graves", {}).get(ui.pid, {})
	var s := "The board is reviewing your performance"
	var low := "You'll be back at headquarters shortly."
	if ui.practice:
		low = "%s offers you another interview." % UiRules.foe(ui.state.get("boss_kind", "warden"))
	elif ui.facts.inside() or not ui._cards._trip.is_empty():
		s = "The Rift keeps two thirds of your bag"
		low = "Everything at home is safe."
	elif not g.is_empty():
		s = "You dropped %s where you fell" % Defs.fmt(float(g.get("cash", 0.0)))
		low = "Walk back and pick it up. Fall again first and it is gone."
	elif ui.venture.fighting():
		var fed := int(ui.venture.store().get("ration", 0)) >= 5
		s = "Down, in the middle of a siege"
		low = "You wake at %s shortly." % ("the camp" if fed else "headquarters") if ui.venture.alone() else "A team mate who stands by you for 3 s gets you up. Otherwise you wake at %s." % ("the camp" if fed else "headquarters")
	elif _now() - ui.bill_at < 8.0:
		s = "Hospital bill: %s" % Defs.fmt(ui.bill)
	_t(c, Vector2(0, y + 38), s, UiSkin.BONE, 19, "b", w, HORIZONTAL_ALIGNMENT_CENTER)
	_t(c, Vector2(0, y + 64), low, UiSkin.TEXT, 15, "", w, HORIZONTAL_ALIGNMENT_CENTER)


# ---- placing something ----

## Your own land is usually in the lower half of the screen, so the card goes to the top unless there is no room.
func _card_on_top() -> bool:
	var s := _middle()
	return s.y - s.x >= 440.0


## In the middle of the free part: what you hold, whether it can go where you point, and why.
func _draw_place(c: Control) -> void:
	var right := ui.free_right()
	var left := 356.0 if ui.left_taken() else 8.0
	var kind := ui.picked
	var title := ""
	var pic := ""
	var price := ""
	var hint := ""
	var line := ""
	var mark := "ok"
	var col := UiSkin.BONE
	var old := ui.rules.crop_here(ui.rules.corner("fence")) if ui.crop != "" and not ui.mouse_over_ui() else ""
	if old != "":
		title = "Plant %s" % UiSkin.good(ui.crop).to_lower()
		pic = "crop_%s_2" % ui.crop
		line = "Already %s" % UiSkin.good(old).to_lower() if old == ui.crop else "Change %s to %s" % [UiSkin.good(old).to_lower(), UiSkin.good(ui.crop).to_lower()]
		hint = "Costs nothing. Growing starts over."
	else:
		title = "New plot" if kind == "claim" else String(Defs.BUILDS[kind]["title"])
		pic = "" if kind == "claim" else UiBuild.pic(kind)
		hint = UiBuild.where(ui, kind)
		if ui.mouse_over_ui():
			line = "Point at the ground"
			mark = "info"
			col = UiSkin.DIM
		else:
			var at := ui.rules.corner(kind)
			var s := ui.rules.spot(kind, at) if at.x >= 0 else {"ok": false, "why": "That's off the map", "line": "", "good": 0.0}
			var good := float(s.get("good", 1.0))
			if not s["ok"]:
				line = String(s["why"]) if String(s["why"]) != "" else String(s.get("line", ""))
				mark = "warn" if s.has("buy") else "no"
				col = UiSkin.AMBER if s.has("buy") else UiSkin.RED
			else:
				line = String(s.get("line", ""))
				if line == "":
					line = "Fits here"
				var cut := line.find(". ")          # the first sentence large, the rest in place of the hint
				if cut > 0:
					hint = line.substr(cut + 2).trim_suffix(".") + "."
					line = line.left(cut)
				if good < 0.45:
					mark = "warn"
					col = UiSkin.AMBER
		if ui.crop != "":
			title = "Plant %s" % UiSkin.good(ui.crop).to_lower()
			pic = "crop_%s_2" % ui.crop
			hint = "Hold and drag to plant a whole row."
		if kind != "claim":
			price = Defs.fmt(ui.rules.cost(kind))
	if ui.tip()[0] != "":
		line = ui.tip()[0]
		mark = "ok" if ui.tip()[1] else "no"
		col = UiSkin.BONE if ui.tip()[1] else UiSkin.RED
	var w := minf(560.0, right - left - 16.0)
	var small := size.x < 1160.0
	var r := Rect2((left + right - w) * 0.5, size.y - (330.0 if small else 240.0), w, 104)
	if _card_on_top():
		var span := _middle()
		w = minf(560.0, span.y - span.x - 8.0)
		r = Rect2((span.x + span.y - w) * 0.5, BAR + 8.0, w, 104)
	UiSkin.plate(c, r, UiSkin.PANEL, col, 10, 2.0)
	var x := r.position.x + 14.0
	if pic != "":
		c.draw_texture_rect(UiSkin.tex(pic), Rect2(x, r.position.y + 24, 56, 56), false)
	else:
		_g(c, "land", Vector2(x + 6, r.position.y + 30), 44, UiSkin.BONE)
	x += 70.0
	var tw := _t(c, Vector2(x, r.position.y + 25), title, UiSkin.TEXT, 16, "b")
	_t(c, Vector2(x + tw + 10, r.position.y + 25), price, UiSkin.DIM, 15)
	# how to stop, always in the same corner
	var stop := "stop"
	var sx := r.end.x - 14.0 - _wide(stop)
	_t(c, Vector2(sx, r.position.y + 24), stop, UiSkin.DIM)
	UiW.Key.paint(c, Vector2(sx - UiW.Key.cap_width("Right click", 12) - 6, r.position.y + 9), "Right click", 12, UiSkin.DIM)
	_g(c, mark, Vector2(x, r.position.y + 38), 20, col)
	var room := r.end.x - x - 40.0
	var fs := 16 if _wide(line, 16, "b") <= room else 14
	_t(c, Vector2(x + 28, r.position.y + 54), _fit(line, room, fs, "b"), col.lightened(0.25) if col != UiSkin.DIM else UiSkin.TEXT, fs, "b")
	c.draw_multiline_string(UiSkin.font(), Vector2(x, r.position.y + 78), hint, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - 12, 14, 2, UiSkin.DIM)
