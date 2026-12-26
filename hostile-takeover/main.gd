extends Node
## Connects the pieces: the session (rules and friends), your fighter, the world view and the menus.

const RESPAWN := 6.0
const Lesson := preload("res://sim/school.gd")
const UiSchool := preload("res://ui/school.gd")
const Gesture := preload("res://combat/gesture.gd")

var _flask_top := 0                    # the most flasks this fighter has carried
var session := Session.new()
var world: World
var view: WorldView
var ui: UiRoot
var audio: Audio
var fighter: Fighter

var _panel_open := false
var _building := ""
var _crop := ""
const Pad := preload("res://ui/pad.gd")
var pad: Control                      # the controller
var _pressed := {}
var _down_for := 0.0
var _gear := ""
var _painted := Vector2i(-1, -1)
var _practice := false
var _practice_boss := "warden"
var _lesson := {}                     # {"lesson", "klass"} while one is being started
var _practice_klass := ""             # the class picked on the practice page, "" for none
var _lock := 0                            # the creature you are locked on to, 0 = free aim
var _no_guard := false                    # this right click closed a menu, so it doesn't also guard or strike
var _gesture := Gesture.new()             # what the mouse draws round the fighter, for the shape of a blow
var _slow_left := 0.0                     # real seconds of slow time left (solo only, see Fighter.slow_time)
var _ult_full := false
var _slow_act := ""                       # the fighter's act that the slow time belongs to ("draw", "call"): it ends when the act does
var _rift := ""
var _ask_class := false                   # set when a game starts, see UiGear.ask_once
var _fence_from := Vector2i(-1, -1)
var _help := ""
var _prompt := PanelContainer.new()
var _prompt_text := Label.new()


func _ready() -> void:
	Settings.load_all()
	RenderingServer.set_default_clear_color(Color("08080d"))
	add_child(session)
	process_mode = Node.PROCESS_MODE_PAUSABLE      # a solo game stops while the Esc menu is open: the world, the fighter and the sounds
	view = WorldView.new()
	add_child(view)
	audio = Audio.new()
	add_child(audio)
	add_child(ViewFps.new())
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = UiRoot.new()
	ui.send = session.command
	layer.process_mode = Node.PROCESS_MODE_ALWAYS    # the menus go on while the world waits
	layer.add_child(ui)
	_prompt.add_theme_stylebox_override(&"panel", UiSkin.prompt_box())      # ink, a bronze line and a blood rule under it: the menus' look
	_prompt_text.add_theme_font_override(&"font", UiSkin.font("b"))
	_prompt_text.add_theme_color_override(&"font_color", UiSkin.BONE)
	_prompt_text.add_theme_font_size_override(&"font_size", 17)
	_prompt.add_child(_prompt_text)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.visible = false
	layer.add_child(_prompt)
	pad = Pad.new(self, ui)
	ui.pad = pad
	layer.add_child(pad)
	ui.menu_choice.connect(_on_menu)
	ui.build_picked.connect(func(kind: String) -> void:
		_building = kind
		_crop = ""
		view.set_mode("build" if kind != "" else "play"))
	ui.crop_picked.connect(func(good: String) -> void:
		_crop = good)
	ui.panel_changed.connect(func(open: bool) -> void:
		_panel_open = open
		if ui.pause_menu().visible:
			_prompt.visible = false
		session.set_paused(ui.pause_menu().visible))      # only a solo game really stops, see Session.can_pause
	session.started.connect(_on_started)
	session.events.connect(_on_events)
	session.reply.connect(ui.show_reply)
	session.ended.connect(_on_ended)
	session.code_ready.connect(ui.set_code)
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if fighter != null and ui.pause_menu().ask(true):      # in a siege: the menu asks first, staying is the default
			session.set_paused(true)
			return
		session.save()
		get_tree().quit()


func _on_menu(what: String, info: Dictionary) -> void:
	var problem := ""
	_practice = what == "practice"
	_practice_boss = String(info.get("boss", "warden"))
	_practice_klass = String(info.get("klass", "")) if _practice else ""
	_lesson = info if what == "lesson" else {}
	match what:
		"solo": problem = session.play(info, false)
		"host": problem = session.play(info, true)
		"join": problem = session.join(String(info.get("code", info.get("address", ""))), info)
		"practice": problem = session.play({"name": info.get("name", "Acme"), "ceo": info.get("ceo", "mage"), "rivals": 0, "practice": true}, false)
		"lesson": problem = session.play({"name": "Acme Training", "ceo": "engineer", "seed": Lesson.SEED, "klass": info.get("klass", UiSchool.SKILL), "lesson": info.lesson}, false)
		"continue": problem = session.resume(info.get("open", false), int(info.get("slot", 1)))
		"menu": session.stop()
		"quit":
			session.save()
			get_tree().quit()
	if problem != "":
		ui.show_reply(problem)


## pid: me as a fighter. My company is session.my_cid.
func _on_started(pid: int, seed_number: int) -> void:
	world = World.new(seed_number)
	var cid := session.my_cid
	var look := Sim.look(session.state, pid)
	_gear = _gear_key(look)
	_lock = 0
	_rift = ""
	_sync_rift()
	fighter = Fighter.new(pid, look)
	_flask_top = fighter.flasks
	fighter.pos = _home() + Vector2.from_angle(pid * 2.4) * (1.2 if pid > 1 else 0.0)
	_down_for = 0.0
	view.setup(world, pid, cid)
	ui.setup(pid, cid)
	ui.practice = _practice
	ui.pause_menu().solo = session.can_pause()
	ui.pause_menu().joined = session.role == Session.Role.GUEST
	_ask_class = not _practice and _lesson.is_empty()
	if _practice:
		var p: Dictionary = session.state.players[pid]
		p.weapon = "sabre"
		p.armor = "vest"
		p["gun"] = "pistol"
		session.state.companies[cid].stock["ammo"] = 200
		_gear = ""
		fighter.pos = _portal() + Vector2(0, 14)
		fighter.set_ease(Settings.v("fights"))
		if session.sim != null:
			session.sim.boss_hp = Fighter.EASE.get(Settings.v("fights"), Fighter.EASE.normal).boss
		session.command("wake", {"practice": true, "boss": _practice_boss})
		if Gear.STARTERS.has(_practice_klass):      # 5.7: a class for the practice fight, with its two starting items (after "wake": that is what tells the rules it is practice)
			session.command("klass_change", {"id": _practice_klass})
			if Gear.main_hand(_practice_klass) == "gun":
				fighter.hand = "gun"
	elif not _lesson.is_empty():
		ui.show_state(session.state)
		ui.school.begin(self, String(_lesson.lesson), String(_lesson.get("klass", UiSchool.SKILL)), String(_lesson.get("pick", "")))


func _on_ended(why: String) -> void:
	fighter = null
	_slow_left = 0.0
	_slow_act = ""
	Engine.time_scale = 1.0
	_prompt.visible = false
	ui.set_code("", "")
	view.clear()
	ui.show_menu(why)


func _on_events(list: Array) -> void:
	for e: Dictionary in list:
		if e.kind == "warp" and int(e.get("pid", e.get("cid", 0))) == session.my_pid and fighter:
			_sync_rift()
			_lock = 0
			fighter.warp(e.at)
		elif e.kind == "revive" and int(e.get("pid", 0)) == session.my_pid and fighter:      # a team mate got me up
			fighter.revive(float(e.hp)) if e.has("hp") else fighter.revive()
		elif e.kind == "camp" and e.get("what", "") == "mend" and int(e.get("pid", 0)) == session.my_pid and fighter and not fighter.down:
			fighter.heal(float(e.get("heal", 0.0)) * fighter.max_hp)       # the camp sends a share of full health
			fighter.flasks = mini(fighter.flasks + int(e.get("flask", 0)), _most_flasks())
		elif e.kind == "foe_hit" and (e.get("how", "") == "gun" or e.has("fired")) and int(e.get("pid", 0)) == session.my_pid and fighter and not e.has("lvl") and not e.has("beam"):
			fighter.shot_landed()            # bullets and shells that land build power, as blows do
		elif fighter and int(e.get("pid", 0)) == session.my_pid and (e.kind == "foe_hit" and e.has("special") or e.kind == "move" and e.get("what", "") == "stick_burst" and int(e.get("hit", 0)) > 0):
			fighter.special_landed()         # 5.9: a Flying slash or a Sticky charge that hit
		elif fighter and e.kind == "move" and e.get("what", "") == "load" and int(e.get("pid", 0)) == session.my_pid:
			fighter.loaded(String(e.gun))    # 5.10: the host put a bullet back in for a blade hit
		elif fighter and (e.kind == "move" or e.kind == "card") and e.has("for"):
			fighter.helped(e)                # 6.1: a Medic's shield, mending or Nobody Dies. And what a card gives
		if fighter and e.kind == "foe_hit" and e.get("item", "") == fighter.own_id and int(e.get("pid", 0)) == session.my_pid and fighter.own_id != "" and not e.has("plain"):
			fighter.own_landed(float(e.get("n", 0.0)))             # 6.3: an item's own attack that hit
		elif fighter and e.kind == "own" and int(e.get("up", 0)) == session.my_pid and fighter.down:
			fighter.revive()                 # a Defibrillator
		if fighter and e.kind == "foe_hit" and int(e.get("pid", 0)) == session.my_pid and e.get("how", "") in ["gun", "melee", "heavy"] and float(e.get("n", 0.0)) > 0.0:
			fighter.hit_landed()             # 5.10: a swap right after it gives stamina
		view.play_event(e)
		audio.on_event(e, session.my_cid, session.my_pid)
		ui.show_event(e)


## A full belt: what the fighter woke with, which already counts the difficulty and skills.
func _most_flasks() -> int:
	_flask_top = maxi(_flask_top, fighter.flasks)
	return _flask_top


## Close enough to the sleeping Warden to start the siege, and nothing in the way? "" = yes
func _siege_here() -> bool:
	var st: Dictionary = session.state
	if not Sim.together(st) or not st.get("siege", {}).is_empty() and st.siege.get("phase", "") == "fight":
		return false
	return SimSiege.can_start(st, session.my_pid) == ""


## The box of a beaten boss that I can open from here, 0 for none
func _box_here() -> int:
	return 0 if fighter == null or fighter.down else Sim.Box.near(session.state, session.my_pid, fighter.pos)


## Near enough to headquarters to man its cannon?
func _at_cannon() -> bool:
	var st: Dictionary = session.state
	if _practice or fighter == null or fighter.down or not Sim.together(st):
		return false
	var home: Variant = SimSiege.hq_at(st, session.my_cid)
	return home != null and fighter.pos.distance_to(home) <= SimSiege.CANNON_REACH


## 5.12: beside the mortar while the ore depot stands?
func _at_mortar() -> bool:
	return not _practice and fighter != null and not fighter.down and Sim.Raid.can_aim(session.state, session.my_pid) == ""


## Where fast travel goes from here: "hq" beside the warp pad, "camp" beside headquarters while a pad stands, "" anywhere else.
func _travel_to() -> String:
	if _practice or fighter == null or fighter.down:
		return ""
	return Sim.Warp.way(session.state, session.my_pid)


## {} or my trip as the host keeps it: {"to", "at": when it arrives}
func _travelling() -> Dictionary:
	return Sim.Warp.going(session.state, session.my_pid)


## Changes whenever something the fighter carries or knows changes. c: Sim.look
func _gear_key(c: Dictionary) -> String:
	return "%s|%s|" % [c.get("kit", []), [c.get("boons", []), c.get("town", {}).get("has", []), c.get("town", {}).get("dose", ""), c.get("meal", {}).get("id", "")]] + "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [c.weapon, c.armor, c.get("gun", ""), c.get("spells", []), "", [c.get("forged", {}), c.get("skills", {})], c.get("item", 0), c.get("gun_item", 0), hash(c.get("items", []))]


## The rocks inside the Rift depend on its seed and depth, so this machine lays them out itself.
func _sync_rift() -> void:
	var r: Dictionary = session.state.get("rift", {})
	if r.is_empty():
		return
	var key := "%d|%d" % [r.seed, r.depth]
	if key != _rift:
		_rift = key
		world.set_rift(int(r.seed), int(r.depth))


func _portal() -> Vector2:
	return (Vector2(Defs.PORTAL_CLAIM) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL


func _home() -> Vector2:
	for bid: int in session.state.builds:
		var b: Dictionary = session.state.builds[bid]
		if b.kind == "hq" and int(b.cid) == session.my_cid:
			return Vector2(b.x + 1.5, b.y + 4.0) * Defs.CELL
	return _portal()


func _blocked(at: Vector2) -> bool:
	if at.distance_to(_portal() + Vector2(0, -14.5)) < 3.0:
		return true
	var cell := Vector2i((at / Defs.CELL).floor())
	if world.blocked(cell.x, cell.y) or Sim.Raid.solid(session.state, cell) >= 0:      # 5.12: the walls of an enemy base too
		return true
	var b: Dictionary = _build_at(cell)
	return not b.is_empty() and b.kind != "field" and not (b.kind == "fence" and int(b.cid) == session.my_cid)


var _cells := {}                          # cell -> building id, rebuilt when buildings change
var _cells_key := -1


func _build_at(cell: Vector2i) -> Dictionary:
	var builds: Dictionary = session.state.builds
	var key := hash(builds.keys())
	if key != _cells_key:
		_cells_key = key
		_cells.clear()
		for bid: int in builds:
			var size: Vector2i = Defs.BUILDS[builds[bid].kind].size
			for y in size.y:
				for x in size.x:
					_cells[Vector2i(builds[bid].x + x, builds[bid].y + y)] = bid
	return builds.get(_cells.get(cell, 0), {})


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	## Right click closes what is open before anything else sees it.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if not event.pressed:
			_no_guard = false
		elif ui.right_click():
			_no_guard = true
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	for a: StringName in [&"attack", &"heavy", &"swap", &"guard", &"roll", &"flask", &"shoot", &"reload", &"ultimate", &"draw", &"spell_1", &"spell_2", &"spell_3", &"spell_4"]:
		if event.is_action_pressed(a):
			_pressed[a] = true
	if fighter == null:
		return
	if event.is_action_pressed(&"attack"):
		_click()
	elif event.is_action_pressed(&"use"):
		if fighter.act == "ride" or fighter.take_target() != 0:
			_pressed[&"use"] = true          # the Takeover comes before doors
		elif SimSiege.can_help(session.state, session.my_pid) != 0:
			pass                             # the key is held for a friend who is down
		elif _box_here() != 0:
			session.command("box", {"id": _box_here()})
		elif _siege_here() and _nearest(5.0) <= 0:
			session.command("siege", {"do": "start"})
		else:
			_open_nearest()
	elif event.is_action_pressed(&"hunt"):
		if not _practice:
			session.command("hunt", {})
	elif event.is_action_pressed(&"cannon"):
		if _at_cannon():
			ui.open_cannon()
		elif _at_mortar():
			ui.open_cannon("mortar")
	elif event.is_action_pressed(&"ride"):
		if fighter.act != "ride" and _travel_to() != "" and _travelling().is_empty():
			session.command("travel", {"to": _travel_to()})
		elif not _practice and not fighter.down and fighter.act != "ride" and _travelling().is_empty() and Sim.together(session.state):
			ui.show_reply("Stand by headquarters or a warp pad to travel")
	elif event.is_action_pressed(&"ping"):
		_ping_down()
	elif event.is_action_released(&"ping"):
		_ping_up()
	elif event.is_action_pressed(&"lock"):
		_lock = 0 if _lock != 0 else _pick_lock()
	elif _lock != 0 and event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_next_lock(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
	elif event.is_action_pressed(&"mute"):
		audio.toggle()
	elif event.is_action_pressed(&"fullscreen"):
		Settings.put("fullscreen", DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN)


# ---------------------------------------------------------------- ping

const PING_GRAB := 2.5                    # metres round the mouse within which a creature is what you mean

const PING_HOLD := 0.35                   # seconds the key is held before the ping becomes a call for the cannon (5.14)
var _ping_held := -1.0                    # how long it has been down, -1 = it is not, or the call went out already
var _ping_said := {}                      # what was under the mouse when it went down: a tap means that

## Where the player points, in metres on the ground. Everything that aims asks this one function, whatever is used to point.
func aim_point() -> Vector2:
	return view.mouse_ground(get_viewport().get_mouse_position())


## A tap marks what is under the mouse for everybody, a hold calls a shot of the headquarters cannon on it.
func _ping_down() -> void:
	if _practice or not Sim.together(session.state) or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	_ping_said = _pointed()
	_ping_held = 0.0


func _ping_up() -> void:
	if _ping_held >= 0.0:
		_ping_held = -1.0
		session.command("ping", _ping_said)


func _ping_hold(delta: float) -> void:
	if _ping_held < 0.0:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:      # typing swallowed the release
		_ping_held = -1.0
		return
	_ping_held += delta / maxf(Engine.time_scale, 0.01)      # real seconds, also while the world is slow
	if not Input.is_action_pressed(&"ping"):      # let go where nobody told us, over a menu
		_ping_up()
	elif _ping_held >= PING_HOLD:
		_ping_held = -1.0
		session.command("call", _pointed())


## What the player points at: the nearest creature, else the building there, else the spot on the ground.
func _pointed() -> Dictionary:
	var at := aim_point()
	var what := "ground"
	var id := 0
	var near := PING_GRAB
	for fid: int in session.state.foes:
		var f: Dictionary = session.state.foes[fid]
		var seen: Object = view.foes.get(fid)      # the mouse on its body counts too: on the ground that lies behind its feet
		var d := Geometry2D.get_closest_point_to_segment(at, Vector2(f.x, f.y), Vector2(f.x, f.y - (seen.top if seen else 2.0))).distance_to(at)
		if f.act != "dead" and not Attacks.on_side(f, session.my_cid) and d < near:
			near = d
			what = "foe"
			id = fid
	var depot := Sim.Raid.base(session.state)      # right on a part of the depot: that is meant, whoever stands beside it
	if id != 0 and Sim.Raid.stands(session.state) and Sim.Raid.part_at(depot, at, 0.0) >= 0:
		id = 0
		what = "ground"
	if id == 0 and not _build_at(Vector2i((at / Defs.CELL).floor())).is_empty():
		what = "build"
		id = int(_cells.get(Vector2i((at / Defs.CELL).floor()), 0))
	return {"at": [at.x, at.y], "what": what, "id": id}


# ---------------------------------------------------------------- target lock

func _can_lock(fid: int, far: float) -> bool:
	var f: Dictionary = session.state.foes.get(fid, {})
	return not f.is_empty() and not Attacks.on_side(f, session.my_cid) and f.act != "dead" and Vector2(f.x, f.y).distance_to(fighter.pos) < far


## The creature nearest the mouse, or else the one nearest you.
func _pick_lock() -> int:
	var mouse := aim_point()
	var best := 0
	var score := INF
	for fid: int in session.state.foes:
		if _can_lock(fid, 18.0):
			var f: Dictionary = session.state.foes[fid]
			var at := Vector2(f.x, f.y)
			var n := at.distance_to(mouse) + at.distance_to(fighter.pos) * 0.4
			if n < score:
				score = n
				best = fid
	return best


## Round the circle to the next creature on that side.
func _next_lock(way: int) -> void:
	var now: Dictionary = session.state.foes.get(_lock, {})
	if now.is_empty():
		return
	var from := (Vector2(now.x, now.y) - fighter.pos).angle()
	var best := _lock
	var least := INF
	for fid: int in session.state.foes:
		if fid != _lock and _can_lock(fid, 18.0):
			var f: Dictionary = session.state.foes[fid]
			var turn := fposmod(((Vector2(f.x, f.y) - fighter.pos).angle() - from) * way, TAU)
			if turn < least:
				least = turn
				best = fid
	_lock = best


## Where the ultimate's circles sit on the screen: over the target, but never off the edge.
func _stage_spot() -> Array:
	var screen := get_viewport().get_visible_rect().size
	var radius := screen.y * 0.3
	var at := screen * 0.5
	var f: Dictionary = session.state.foes.get(int(fighter.stage.get("fid", 0)), {})
	if not f.is_empty():
		at = view.world_to_screen(Vector2(f.x, f.y), 1.6)
	var edge := radius * 1.25
	return [Vector2(clampf(at.x, edge, screen.x - edge), clampf(at.y, edge + 20.0, screen.y - edge)), radius]


func _mouse_cell() -> Vector2i:
	return Vector2i((view.mouse_ground(get_viewport().get_mouse_position()) / Defs.CELL).floor())


func _corner(kind: String) -> Vector2i:
	## The top-left cell when the building is centred on the mouse.
	var size: Vector2i = Defs.BUILDS[kind].size
	return Vector2i((view.mouse_ground(get_viewport().get_mouse_position()) / Defs.CELL - Vector2(size - Vector2i.ONE) / 2.0).floor())


func _click() -> void:
	if not ui.is_building():
		return
	if _building == "claim":
		var c := _mouse_cell() / Defs.CLAIM
		session.command("claim", {"cx": c.x, "cy": c.y})
	elif _building == "fence":
		_fence_from = Vector2i(-1, -1)       # _draw_fence takes it from here
	elif _building == "field":
		_plant(true)
	elif _building != "":
		var at := _corner(_building)
		session.command("build", {"kind": _building, "x": at.x, "y": at.y})
	elif _crop == "":
		var b := _build_at(_mouse_cell())
		for bid: int in session.state.builds:
			if not b.is_empty() and is_same(session.state.builds[bid], b):
				ui.set_target(bid)


func _show_prompt() -> void:
	## Says what E does here.
	var text := ""
	if not fighter.down and fighter.stage.is_empty() and not ui.is_building() and not _panel_open and not ui.covers_prompt() and not ui.pause_menu().visible:
		var at_portal: Array = ui.prompt()
		var trip := _travelling()
		if fighter.act == "ride":
			text = "%s   Leap out and burst it   %d" % [UiSkin.key("use"), ceili(maxf(0.0, Fighter.TAKE_TIME - fighter.act_t))]
		elif fighter.take_target() != 0:
			text = "%s   Take over the %s" % [UiSkin.key("use"), String(state_foe(fighter.take_target()).get("kind", "brute"))]
		elif SimSiege.can_help(session.state, session.my_pid) != 0:
			text = _help_text(SimSiege.can_help(session.state, session.my_pid))
		elif _box_here() != 0:
			text = "%s   Open your severance package" % UiSkin.key("use")
		elif not trip.is_empty():
			text = "Travelling to %s in %d   Move to stay" % ["headquarters" if trip.get("to", "") == "hq" else "the camp", ceili(maxf(0.0, float(trip.get("at", 0.0)) - float(session.state.t)))]
		elif not at_portal.is_empty():
			text = "%s   %s" % [UiSkin.key(at_portal[0]), at_portal[1]]
		else:
			var bid := _nearest(5.0)
			if bid <= 0 and _siege_here():
				text = "%s   Wake the Warden and start the siege" % UiSkin.key("use")
			elif bid > 0:
				text = "%s   %s" % [UiSkin.key("use"), Defs.BUILDS[session.state.builds[bid].kind].title]
			# E is taken by the building's own menu, so the cannon and fast travel have keys of their own
			var wanted := SimSiege.calls(session.state).size()      # 5.14: shots your friends have called
			if _at_cannon() and (wanted > 0 or session.state.get("guide_done", false)):      # the key always works; the line waits for the end of the start guide
				text += ("\n" if text != "" else "") + "%s   Man the cannon%s" % [UiSkin.key("cannon"), "" if wanted == 0 else "   %d shot%s called" % [wanted, "" if wanted == 1 else "s"]]
			elif _at_mortar():
				text += ("\n" if text != "" else "") + "%s   Aim the mortar" % UiSkin.key("cannon")
			var to := _travel_to()
			if to != "":
				var wait: String = Sim.Warp.held(session.state, session.my_pid, to)
				text += ("\n" if text != "" else "") + ("%s   %s" % [UiSkin.key("ride"), "Travel to headquarters" if to == "hq" else "Travel to the camp"] if wait == "" else wait)
			elif bid > 0 and session.state.builds[bid].kind == "camp" and int(session.state.builds[bid].cid) == session.my_cid and Sim.Warp.pad_of(session.state, session.my_cid) == 0:
				text += "\nBuild a warp pad here to travel home and back"
	_prompt.visible = text != ""
	if text != "":
		_prompt_text.text = text
		_prompt.reset_size()
		var screen := get_viewport().get_visible_rect().size
		_prompt.position = Vector2((screen.x - _prompt.size.x) / 2.0, screen.y - 192.0 - text.count("\n") * _prompt_text.get_line_height())      # more lines grow upwards


## "Hold E   Get Sam up   11 s left", or how far along it is
func _help_text(who: int) -> String:
	var st: Dictionary = session.state
	var d: Dictionary = (st.siege.get("down", {}) if st.get("siege", {}).get("phase", "") == "fight" else st.get("fallen", {})).get(who, {})
	var title := UiSkin.pl_name(st, who)
	if int(d.get("by", 0)) == session.my_pid and float(d.get("hold", 0.0)) > 0.0:
		return "Getting %s up   %d%%   Keep holding %s" % [title, roundi(float(d.hold) * 100.0), UiSkin.key("use")]
	return "Hold %s   Get %s up   %d s left" % [UiSkin.key("use"), title, ceili(maxf(0.0, float(d.get("until", d.get("wake", 0.0))) - float(st.get("t", 0.0))))]


func state_foe(fid: int) -> Dictionary:
	return session.state.get("foes", {}).get(fid, {})


## The right mouse button is one of this action's keys
func _on_right(action: StringName) -> bool:
	for e: InputEvent in InputMap.action_get_events(action):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
			return true
	return false


## Solo only: the world slows for a blink at the big moments. With friends nothing ever slows
func _slow(what: String) -> void:
	var s: Array = Fighter.slow_time(what, session.can_pause())
	if float(s[1]) > 0.0:
		Engine.time_scale = float(s[0])
		_slow_left = float(s[1])


func _open_nearest() -> void:
	## E opens the panel of your closest building. At the portal the menus take E before it gets here.
	var bid := _nearest(9.0)
	if bid > 0:
		ui.set_target(bid)


func _nearest(best_d: float) -> int:
	var best := 0
	for bid: int in session.state.builds:
		var b: Dictionary = session.state.builds[bid]
		if int(b.cid) != session.my_cid or b.kind in ["field", "fence"]:
			continue
		var d := fighter.pos.distance_to((Vector2(b.x, b.y) + Vector2(Defs.BUILDS[b.kind].size) / 2.0) * Defs.CELL)
		if d < best_d:
			best = bid
			best_d = d
	return best


func _physics_process(delta: float) -> void:
	if fighter == null or session.state.is_empty():
		_pressed.clear()
		return
	var state := session.state
	if not state.get("players", {}).has(session.my_pid) or not state.companies.has(session.my_cid):
		_pressed.clear()
		return
	_ping_hold(delta)
	var c: Dictionary = state.companies[session.my_cid]
	var look := Sim.look(state, session.my_pid)
	_sync_rift()
	if _gear != _gear_key(look):
		_gear = _gear_key(look)
		fighter.set_gear(look)
	fighter.set_ease("easy" if ui.school.on() and not ui.school.trying() else Settings.v("fights"))      # a lesson forgives, whatever the setting. What is new is tried as it is
	if session.sim != null:
		session.sim.boss_hp = Fighter.EASE.get(Settings.v("fights"), Fighter.EASE.normal).boss
	var on_stage: bool = not fighter.stage.is_empty()
	if _lock != 0 and not _can_lock(_lock, 24.0):
		var was: Dictionary = state.foes.get(_lock, {})
		_lock = _pick_lock() if was.is_empty() or was.act == "dead" else 0      # it died: on to the next one
	var busy := not on_stage and (ui.is_building() or ui.mouse_over_ui())
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var move: Vector2 = Vector2.ZERO if typing else (pad.move if pad.on else Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"))
	var up: bool = move.y < -0.1 if pad.on else Input.is_action_pressed(&"move_up") and not Input.is_action_pressed(&"move_down")
	var cam := get_viewport().get_camera_3d()
	if cam:                               # walk the way the screen points
		var right := Vector2(cam.global_basis.x.x, cam.global_basis.x.z).normalized()
		move = right * move.x + right.orthogonal() * -move.y if right != Vector2.ZERO else move
		if move.length() > 0.01 and up:
			var forward := -Vector2(cam.global_basis.z.x, cam.global_basis.z.z).normalized()
			if move.dot(forward) < -0.01:
				move = move.bounce(forward)
	var spell := 0
	for i in 4:
		if _pressed.has(StringName("spell_%d" % (i + 1))):
			spell = i + 1
	var aim := aim_point()
	if _lock != 0:
		aim = Vector2(state.foes[_lock].x, state.foes[_lock].y)
	var tap: Variant = null
	if on_stage and _pressed.has(&"attack"):
		var spot := _stage_spot()
		tap = (get_viewport().get_mouse_position() - spot[0]) / float(spot[1])
	var shape := _gesture.feed(aim_point() - fighter.pos, delta) if Settings.v("blade_moves") else ""
	var no_guard := _no_guard and _on_right(&"guard")
	var no_heavy := busy or (_no_guard and _on_right(&"heavy"))
	var mouse := aim_point()
	var input := {"state": state, "move": move, "aim": aim, "mouse": mouse, "solo": session.can_pause(), "lock": _lock, "tap": tap,
		"draw": Input.is_action_pressed(&"draw") and not typing, "draw_hit": _pressed.has(&"draw") and not typing, "ammo": SimSiege.ammo_for(state, fighter.pid), "hold": Settings.v("hold_attack"), "shape": shape,
		"heavy": Input.is_action_pressed(&"heavy") and not no_heavy and not typing, "heavy_hit": _pressed.has(&"heavy") and not no_heavy and not typing,
		"swap_hit": _pressed.has(&"swap") and not typing, "use_hit": _pressed.has(&"use") and not typing, "help": Input.is_action_pressed(&"use") and not typing and SimSiege.can_help(state, session.my_pid) != 0,
		"shoot": Input.is_action_pressed(&"shoot") and not typing and not busy, "shoot_hit": _pressed.has(&"shoot") and not typing and not busy,
		"reload_hit": _pressed.has(&"reload") and not typing, "ult_hit": _pressed.has(&"ultimate") and not typing,
		"attack": Input.is_action_pressed(&"attack") and not busy, "attack_hit": _pressed.has(&"attack") and not busy,
		"guard": Input.is_action_pressed(&"guard") and not busy and not no_guard and not typing, "guard_hit": _pressed.has(&"guard") and not busy and not no_guard and not typing,
		"roll_hit": _pressed.has(&"roll") and not typing, "flask_hit": _pressed.has(&"flask") and not typing, "spell": 0 if typing else spell}
	_pressed.clear()
	var happened := fighter.step(delta, input, state.foes, _blocked, state.get("zones", []), state.get("shots", []))
	var to_host: Array = []
	for e: Dictionary in happened:
		if e.kind == "fx":
			view.play_event(e)
			audio.on_event(e, session.my_cid, session.my_pid)
			if e.what == "swap" and e.has("sta"):      # 5.10: the swap bonus
				view.overlay.number(e.at, 2.0, "+%d stamina" % roundi(e.sta), UiSkin.STAMINA.lightened(0.35), 16, 0.9)
			if e.what == "takeover" or e.what == "beam" or (e.what == "power" and int(e.get("lvl", 0)) >= Fighter.POWER_MAX):
				_slow("light" if e.what == "power" else e.what)
			elif e.what == "draw" or (e.what == "ult_go" and fighter.act == "call"):      # 5.6: alone, the world slows while you draw
				_slow(fighter.act)
				_slow_act = fighter.act if _slow_left > 0.0 else ""
		else:
			to_host.append(e)
	if _slow_act != "" and fighter.act != _slow_act:
		_slow_act = ""
		_slow_left = 0.0
		Engine.time_scale = 1.0
	if fighter.down:
		_down_for += delta
		if ui.school.on() and _down_for > ui.school.rest():
			_down_for = 0.0
			ui.school.up_again()
		if _down_for > RESPAWN and not fighter.stays_down():
			_down_for = 0.0
			fighter.respawn(_portal() + Vector2(0, 14) if _practice else _home())
			if _practice:
				session.command("wake", {"practice": true, "boss": _practice_boss})
	else:
		_down_for = 0.0
		if not _practice and fighter.pos.distance_to(_home()) < 9.0:
			fighter.refill(delta)
	session.fighter(fighter.to_net(), to_host)
	ui.school.frame(delta, happened)
	_paint()
	_draw_fence()


func _my_field(cell: Vector2i) -> int:
	for bid: int in session.state.builds:
		var b: Dictionary = session.state.builds[bid]
		if b.kind == "field" and int(b.cid) == session.my_cid and Rect2i(b.x, b.y, 2, 2).has_point(cell):
			return bid
	return 0


## Seeds in hand: an old field under the mouse changes its crop, free soil becomes a new field. say = tell why not.
func _plant(say: bool) -> void:
	_painted = _mouse_cell()
	var bid := _my_field(_painted)
	if bid != 0:
		var b: Dictionary = session.state.builds[bid]
		if (b.next if b.next != "" else b.make) != _crop:
			session.command("make", {"bid": bid, "good": _crop})
			audio.play("build")
		return
	var at := _corner("field")
	if say or Checks.can_build(session.state, world, session.my_cid, "field", at.x, at.y) == "":
		session.command("build", {"kind": "field", "x": at.x, "y": at.y, "good": _crop})


func _paint() -> void:
	## Hold and drag with seeds in hand to plant a whole row.
	if _crop == "" or not Input.is_action_pressed(&"attack") or ui.mouse_over_ui():
		_painted = Vector2i(-1, -1)
		return
	var cell := _mouse_cell()
	if cell != _painted:
		_plant(false)


func _draw_fence() -> void:
	## Hold and drag to put up a line of fence.
	if _building != "fence" or not Input.is_action_pressed(&"attack") or ui.mouse_over_ui():
		_fence_from = Vector2i(-1, -1)
		return
	var to := _mouse_cell()
	if to == _fence_from:
		return
	var cells: Array[Vector2i] = []
	if _fence_from.x < 0:
		cells.append(to)
	else:                                 # fill in what a fast mouse skipped, one side at a time so the line stays joined
		var at := _fence_from
		while at != to and cells.size() < 40:
			if absi(to.x - at.x) >= absi(to.y - at.y):
				at.x += signi(to.x - at.x)
			else:
				at.y += signi(to.y - at.y)
			cells.append(at)
	var first := _fence_from.x < 0
	_fence_from = to
	if not first:                         # crossing your own buildings while dragging is fine: just skip them
		cells = cells.filter(func(c: Vector2i) -> bool: return _build_at(c).is_empty())
	if cells.is_empty():
		return
	session.command("build", {"kind": "fence", "x": cells[0].x, "y": cells[0].y, "cells": cells})


func _process(delta: float) -> void:
	if _slow_left > 0.0:                  # counted in real time, or it would last longer the slower it is
		_slow_left -= delta / maxf(Engine.time_scale, 0.05)
		if _slow_left <= 0.0:
			Engine.time_scale = 1.0
	if fighter == null or session.state.is_empty():
		return
	var state := session.state
	view.lock = _lock
	view.allow_zoom = _lock == 0
	view.lesson = ui.school.on()
	view.cue = fighter.incoming() if not fighter.down else {}
	if not view.cue.is_empty():
		view.cue["window"] = fighter.parry_window()
	if fighter.ult >= 100.0 and not _ult_full:
		var e := {"kind": "fx", "what": "ult_ready", "at": fighter.pos}
		view.play_event(e)
		audio.on_event(e, session.my_cid, session.my_pid)
	_ult_full = fighter.ult >= 100.0
	view.set_local_fighter(fighter.to_net())
	view.show_state(state, delta)
	if ui.is_building():
		view.set_mode("build")
		if _building == "claim":
			view.set_ghost("claim", _mouse_cell() / Defs.CLAIM, true, "")
		elif _building != "":
			var at := _corner(_building)
			var why := Checks.can_build(state, world, session.my_cid, _building, at.x, at.y)
			view.set_ghost(_building if _building != "field" or _my_field(_mouse_cell()) == 0 else "", at, why == "", why)
		else:
			view.set_ghost("", Vector2i.ZERO, true, "")
	else:
		view.set_mode("play")
		view.set_ghost("", Vector2i.ZERO, true, "")
	var help: String = _building if ui.is_building() else ""
	if help == "claim":                   # looking for land: show what the plots next door hold
		help = "drill" if ui.goals.now().get("place", "").contains("ore") or ui.goals.now().get("place", "").contains("coal") else "farm" if ui.goals.now().get("place", "").contains("soil") else "drill"
	view.here = ui.goals.plot()
	if help != _help:
		_help = help
		view.set_help(help)
	var near_fight := false
	for f: Dictionary in state.foes.values():
		if not Attacks.on_side(f, session.my_cid) and Vector2(f.x, f.y).distance_to(fighter.pos) < 16.0:
			near_fight = true
	audio.set_mood(state.anger, int(state.boss) != 0, near_fight)
	ui.show_state(state)
	_show_prompt()                        # after the menus, so a card that opens now already covers it
	if _ask_class:                        # a game saved before classes were picked at the start: Gear asks once (ui/p_gear.gd)
		_ask_class = false
		UiGear.ask_once(ui)
	ui.show_fighter(fighter.to_net())
	if fighter.stage.is_empty():
		ui.show_stage({}, Vector2.ZERO, 0.0)
	else:
		var spot := _stage_spot()
		ui.show_stage(fighter.stage, spot[0], spot[1])
