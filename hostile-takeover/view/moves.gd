extends RefCounted
## The moves of 5.6 as you see them, for every player alike: the line a drawn attack leaves on the ground, the Swordsman's dash, the Gunner's
## marks and shots, Thousand Cuts, Bullet Storm, the bomber of Carpet Bomb and the shots that hang beside whoever caught them.
## It reads a fighter's net copy ("act", "act_t", "klass", "pts", "marks", "caught", "armed") and the host's "move" events. Any of them may be missing.

const MergerView := preload("mergers.gd")      # 6.4
const Six := preload("six.gd")          # 6.1: what the Engineer, the Medic and the Mage do
const COL := {"engineer": Six.LIME, "medic": Six.GREEN, "mage": Six.ICE, "blade": Color(0.82, 0.93, 1.0), "gun": Color(1.0, 0.80, 0.28), "blast": Color(1.0, 0.45, 0.12), "": Color(1.0, 0.6, 0.95)}
const LINE_WIDE := 0.5                 # metres, the line on the ground
const STORM_GUNS := 6                  # guns in the air round a Gunner in the storm
const STORM_R := 1.9
const STORM_HIGH := 2.3
const BOMBER_HIGH := 3.0               # low enough to stay on the screen: the camera looks down from the south
const BOMBER_WIDE := 5.0               # its wings, metres
const BOMBER_COL := Color(0.72, 0.74, 0.8)      # pale, so it shows over dark ground
const CATCH_R := 0.95                  # how far from you a caught shot hangs
const SHEATHE_FROM := 3.4              # the ring that closes in on the moment to click, metres
const SHEATHE_TO := 1.2
const GRADES := ["", "SHEATHED", "CLEAN", "PERFECT"]
const FLASH_COL := Color(0.86, 0.97, 1.0)      # 5.8: the flash: the streak, and the mark on whoever a click would take you to
const FLASH_STREAK := 0.2              # seconds the streak stays
const WAVE_FROM := 1.2                 # 5.11: metres a Flying slash has gone before it is drawn, so the swing shows
const GHOSTS := 4                      # 5.11: pictures of himself a flash leaves behind, for one fighter
const GHOST_LIFE := 0.26
const GHOST_WAIT := 0.03               # seconds until he has left the place, or it would lie over himself
const FLASH_RING := 0.7                # metres the mark stands off the creature's edge

var six: Six
var mergers: MergerView
var _view: Node3D
var _rng := RandomNumberGenerator.new()
var _bombers: Array[Dictionary] = []   # {"pts","wait","t","age","c"}
var _waves: Array[Dictionary] = []     # 5.9: Flying slashes on their way: {"at","dir","len","wide","d","lvl"}
var _tosses: Array[Dictionary] = []    # Sticky charges in the air: {"at","to","t","age","lvl"}
var _ghosts: Array[Dictionary] = []    # pictures of a hero that fade: {"node","age","c"}. The nodes are kept for the next flash
var _dashes: Array[Dictionary] = []    # lines that fade after a dash or a trail: {"pts","age","life","c","w"}


func _init(view: Node3D) -> void:
	_view = view
	six = Six.new(view)
	mergers = MergerView.new(view)


## A line lying on the ground this frame: soft lights close enough together to run into one another
func ground(pts: PackedVector2Array, c: Color, wide: float) -> void:
	var fx: Node3D = _view.fx
	var gap := maxf(0.3, wide * 0.7)
	var size := Vector2(wide * 2.4, wide * 2.4)
	var left := 0.0
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		while left <= d and d > 0.0:
			fx.decal(pts[i - 1].lerp(pts[i], left / d), size, c, 1, 0.0, 0.06)
			left += gap
		left -= d
	if pts.size() > 0:
		fx.decal(pts[pts.size() - 1], size * 1.6, c, 4, 0.0, 0.06)      # where it ends


## A new game: what stood in the old one is gone
func clear() -> void:
	_ghosts.clear()
	six.clear()
	mergers.clear()


## Called for every fighter that is drawn, every frame. True when the hero himself is not to be seen (in the middle of Thousand Cuts)
func fighter(v: RefCounted, net: Dictionary, act: String, delta: float, own: bool) -> bool:
	var fx: Node3D = _view.fx
	var klass := String(net.get("klass", ""))
	var c: Color = COL.get(klass, COL[""])
	var mine: Color = v.color
	var got: Variant = net.get("pts")
	var pts: PackedVector2Array = got if got is PackedVector2Array else PackedVector2Array()
	var now: float = fx.now
	var caught := int(net.get("caught", 0))
	for i in mini(caught, 3):              # what was caught hangs beside them, turning slowly
		var a := now * 2.2 + i * TAU / 3.0
		var p := Vector3(v.at.x + cos(a) * CATCH_R, 1.5 + 0.12 * sin(now * 5.0 + i), v.at.y + sin(a) * CATCH_R * 0.6)
		fx.glow(2, p, 0.55, 0.55, Color(0.75, 1.0, 0.45))
		fx.glow(2, p, 0.24, 0.24, Color.WHITE)
	six.fighter(v, net, own)
	mergers.fighter(v, net, act, own)
	if own and float(net.get("flash", 0.0)) > 0.0:
		_flash_mark(v, net, c)
	if bool(net.get("armed", false)) and fmod(now, 0.5) < 0.25:
		fx.decal(v.at, Vector2(2.2, 2.2), Color(COL.blast, 0.7), 4, 0.0, 0.06)      # bombs are lying: a click sets them off
	match act:
		"draw":
			var pulse := 0.75 + 0.25 * sin(now * 9.0)
			if klass == "gun":
				_marks(net, c, pulse)
			elif pts.size() > 0:
				ground(pts, Color(c, 0.9 * pulse), LINE_WIDE)
				ground(pts, Color(mine, 0.5), LINE_WIDE * 0.35)
			if _view.fighters.size() > 1:      # with friends nothing slows, so they draw behind a shield
				fx.glow(1, Vector3(v.at.x, 1.3, v.at.y + 0.5), 2.7, 2.6, Color(c, 0.7), 0.6)
			fx.decal(v.at, Vector2(2.6, 2.6), Color(c, 0.5 * pulse), 4, 0.0, 0.06)
		"volley":
			_marks(net, c, 1.0)
		"flash":                               # 5.8: light trails behind him while he is on the way
			if float(net.get("act_t", 0.0)) < Fighter.FLASH_TIME + 0.05:
				var back := Vector2.from_angle(float(net.get("dir", 0.0)))
				if v.how == "gun":             # he goes backwards
					back = -back
				for h: float in [0.35, 0.95]:  # 5.11: thin and behind him, so his body reads first
					var a3 := Vector3(v.at.x - back.x * 0.7, h, v.at.y - back.y * 0.7 + 0.1)
					fx.line(12, a3 - Vector3(back.x, 0, back.y) * 1.6, a3, 0.08, Color(c, 0.55))
		"dash":
			if pts.size() > 1:
				ground(pts, Color(c, 0.9), LINE_WIDE)
			var back := Vector2.from_angle(float(net.get("dir", 0.0)))
			var a3 := Vector3(v.at.x, 1.1, v.at.y + 0.1)
			fx.line(13, a3 - Vector3(back.x, 0, back.y) * 4.5, a3, 0.8, c)
			fx.line(12, a3 - Vector3(back.x, 0, back.y) * 6.0, a3, 0.3, Color.WHITE)
			fx.spark(a3, Vector3(-back.x, 0.6, -back.y) * 3.0, 0.3, 0.1, c, 2)
		"call":
			var pulse := 0.7 + 0.3 * sin(now * 12.0)
			if pts.size() > 0:
				ground(pts, Color(c, 0.85 * pulse), 1.3)
				fx.mark(pts[pts.size() - 1], 2.0, now * 2.0, 0.07, {"shape": 11, "r": 1.5, "col": c, "fade": pulse})
		"cuts":
			if _rng.randf() < delta * 40.0:
				fx.spark(Vector3(v.at.x + _rng.randf_range(-0.6, 0.6), _rng.randf_range(0.3, 1.9), v.at.y + 0.2), Vector3(0, 1.0, 0), 0.25, 0.09, c, 2)
			return true
		"sheathe":
			var t := float(net.get("act_t", 0.0))
			if own and t < Fighter.SHEATHE_WINDOW:      # the ring closes on the moment to click
				var k := clampf(t / Fighter.SHEATHE_AT, 0.0, 1.6)
				fx.mark(v.at, SHEATHE_TO + 1.0, 0.0, 0.07, {"shape": 11, "r": SHEATHE_TO, "col": Color.WHITE, "fade": 0.9})
				fx.mark(v.at, SHEATHE_FROM + 1.0, 0.0, 0.07, {"shape": 11, "r": maxf(0.3, lerpf(SHEATHE_FROM, SHEATHE_TO, k)), "col": c, "fade": 1.0})
		"storm":
			var look := Vector2.from_angle(float(net.get("dir", 0.0)))
			var side := look.orthogonal()
			for i in STORM_GUNS:
				var a := (i - (STORM_GUNS - 1) * 0.5) / STORM_GUNS * 2.4
				var p: Vector2 = v.at - look * 0.5 * cos(a) + side * sin(a) * STORM_R
				var h := STORM_HIGH + 0.5 * cos(a) + 0.1 * sin(now * 6.0 + i)
				var from := Vector3(p.x, h, p.y + 0.1)
				var tip := from + Vector3(look.x, -0.08, look.y) * 0.9
				fx.line(12, from, tip, 0.2, Color(0.85, 0.88, 0.95))      # the gun
				fx.glow(2, from, 0.5, 0.5, Color(c, 0.8))
				if _rng.randf() < delta * 22.0:    # and what it fires
					var off := _rng.randf_range(-Fighter.STORM_HALF, Fighter.STORM_HALF)
					var way := look.rotated(off)
					var far := _rng.randf_range(Fighter.STORM_LEN * 0.6, Fighter.STORM_LEN)
					fx.cut(11, tip, Vector3(v.at.x + way.x * far, 0.9, v.at.y + way.y * far), 0.12, 0.09, c)
					fx.spark(tip, Vector3.ZERO, 0.05, 0.7, Color(1.0, 0.9, 0.6), 3)
			fx.beam(v.at, look.angle(), Fighter.STORM_LEN, Fighter.STORM_LEN * tan(Fighter.STORM_HALF) * 2.0, Color(c, 0.22))
			_view._wants.append({"id": "storm%d" % v.pid, "at": v.at + look * 2.0, "h": 2.0, "c": c, "e": 4.0, "r": 9.0, "w": 1.5})
	return false


## While the flash is open: a ring that runs out round your own feet, and a bright mark on the enemy a click would take you to
func _flash_mark(v: RefCounted, net: Dictionary, c: Color) -> void:
	var fx: Node3D = _view.fx
	var left := clampf(float(net.get("flash", 0.0)) / Fighter.FLASH_WINDOW, 0.0, 1.0)
	fx.mark(v.at, 2.6, fx.now * 3.0, 0.07, {"shape": 11, "r": 0.7 + 0.5 * left, "col": Color(FLASH_COL, 0.4), "fade": 0.35 + 0.35 * left})
	var f: RefCounted = _view.foes.get(int(net.get("flash_fid", 0)))
	if f == null:
		return
	var rad: float = Attacks.radius_of({"kind": f.kind}) + FLASH_RING
	var pulse := 0.75 + 0.25 * sin(fx.now * 16.0)
	fx.mark(f.at, rad * 2.0 + 1.0, -fx.now * 4.0, 0.07, {"shape": 11, "r": rad, "col": FLASH_COL, "fade": pulse})
	fx.mark(f.at, rad * 2.0 + 1.0, fx.now * 4.0, 0.07, {"shape": 11, "r": rad * 0.72, "col": c, "fade": pulse})
	fx.decal(f.at, Vector2(rad * 2.4, rad * 2.4), Color(FLASH_COL, 0.35 * pulse), 4, 0.0, 0.06)
	fx.glow(2, Vector3(f.at.x, f.top + 0.55, f.at.y), 0.7 * pulse, 0.7 * pulse, FLASH_COL)
	fx.glow(2, Vector3(f.at.x, f.top + 0.55, f.at.y), 0.3, 0.3, Color.WHITE)
	var way: Vector2 = f.at - v.at
	if way.length() > rad + 1.2:           # a thin line of light on the ground from you to it
		ground(PackedVector2Array([v.at + way.normalized() * 0.9, f.at - way.normalized() * rad]), Color(FLASH_COL, 0.3 * pulse), 0.16)


## What only the player who did it sees and hears at once (the fighter's own "fx"): the window opening, the streak, the strike
func fx_own(what: String, at: Vector2, e: Dictionary, c: Color) -> void:
	var fx: Node3D = _view.fx
	match what:
		"flash_open":
			fx.ring(at, 1.2, 0.18, Color(FLASH_COL, 0.7))
			fx.spark(Vector3(at.x, 2.1, at.y + 0.1), Vector3.ZERO, 0.16, 1.0, FLASH_COL, 3)
			Audio.cue("lock", at, 0.5)
		"flash":
			_streak(at, e.get("to", at), c)
			if e.get("gun", false):
				_view.told_flash(_view.me)
			Audio.cue("thrust", at, 0.35)
		"flash_cut":
			if e.get("hit", false):
				_view.shake(0.22)


## The line of light a flash leaves between where it began and where it ended
func _streak(from: Vector2, to: Vector2, c: Color) -> void:
	var fx: Node3D = _view.fx
	var way := (to - from).normalized() * minf(0.8, from.distance_to(to) * 0.3)      # 5.11: it stops short of him, and lies low
	var a := Vector3(from.x, 0.5, from.y + 0.1)
	var b := Vector3(to.x - way.x, 0.5, to.y - way.y + 0.1)
	fx.cut(12, a, b, 0.06, FLASH_STREAK, Color(c.lightened(0.4), 0.6))
	fx.burst(from, 0.4, 6, 2.5, 0.3, 0.08, FLASH_COL, 2)
	fx.dust(from, 4, 0.8)


## 5.11: leaves pictures of the hero as he is right now along a flash
func ghosts(v: RefCounted) -> void:
	var node: MeshInstance3D = v.node
	if not node.has_meta("pose"):          # a drawn hero has no body to leave
		return
	var mine := 0
	for g: Dictionary in _ghosts:
		if g.pid == v.pid and g.age < GHOST_LIFE:
			mine += 1
	if mine > int(v.t / Fighter.FLASH_TIME * GHOSTS):      # evenly along the way
		return
	var g := {}
	for old: Dictionary in _ghosts:
		if old.age >= GHOST_LIFE:
			g = old
			break
	if g.is_empty():
		if _ghosts.size() >= GHOSTS * 4:
			return
		g.node = _view._stand("ghost_hero")
		g.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghosts.append(g)
	g.merge({"age": 0.0, "pid": v.pid, "c": (v.color as Color).lightened(0.35)}, true)
	var n: MeshInstance3D = g.node
	n.mesh = node.mesh
	n.transform = node.transform
	var pose: Vector4 = node.get_meta("pose")
	n.set_instance_shader_parameter("i_pose", Vector4(pose.x, pose.y, pose.z, 0.0))
	n.set_instance_shader_parameter("i_tint", Color(g.c, 0.0))
	n.visible = false


## The Gunner's marks: a ring on each marked creature, wider for every mark it carries
func _marks(net: Dictionary, c: Color, k: float) -> void:
	var fx: Node3D = _view.fx
	var got: Variant = net.get("marks")
	if not (got is PackedInt32Array or got is Array):
		return
	var seen := {}
	for fid: Variant in got:
		seen[fid] = int(seen.get(fid, 0)) + 1
	for fid: Variant in seen:
		var f: RefCounted = _view.foes.get(fid)
		if f == null:
			continue
		for i in int(seen[fid]):
			fx.mark(f.at, 2.2 + i * 0.5, fx.now * (1.5 + i), 0.08, {"shape": 11, "r": 1.0 + i * 0.4, "col": c, "fade": k})
		fx.glow(2, Vector3(f.at.x, f.top + 0.5, f.at.y), 0.5, 0.5, c)


# ---- special moves (5.9) ----

## A blade of light flying along dir, drawn as a bow of four pieces, wide to both sides
func crescent(at: Vector2, dir: float, wide: float, c: Color, k: float) -> void:
	var fx: Node3D = _view.fx
	var way := Vector2.from_angle(dir)
	var last := Vector3.ZERO
	for i in 5:                           # each piece reaches over its neighbours, so they read as one edge
		var a := lerpf(-1.2, 1.2, i / 4.0)
		var p := at + way * (cos(a) - 0.6) * wide + way.orthogonal() * sin(a) * wide
		var p3 := Vector3(p.x, 0.95, p.y + 0.1)
		if i > 0:
			var over := (p3 - last) * 0.55
			fx.line(13, last - over, p3 + over, 0.7, Color(c, 0.8 * k), 0.2)
			fx.line(12, last - over, p3 + over, 0.2, Color(1, 1, 1, k), 0.2)
		last = p3
	fx.decal(at, Vector2(wide * 2.6, wide * 2.2), Color(c, 0.6 * k), 1)
	if _rng.randf() < 0.6:
		var side := way.orthogonal() * _rng.randf_range(-wide, wide)
		fx.spark(Vector3(at.x + side.x, 0.9, at.y + side.y), Vector3(-way.x * 2.0, 0.6, -way.y * 2.0), 0.3, 0.09, c, 2)


## A charge: a dark ball with a hot heart
func bomb(p: Vector3, c: Color, k: float) -> void:
	var fx: Node3D = _view.fx
	fx.glow(2, p, 1.5 * k, 1.5 * k, c)
	fx.glow(2, p, 0.5, 0.5, Color(1.0, 0.95, 0.8))
	fx.spark(p, Vector3(_rng.randf_range(-1.0, 1.0), 1.4, _rng.randf_range(-0.6, 0.6)), 0.3, 0.09, c, 0, 3.0)


## A charge that sticks or lies there: the ring fills until it bursts. A leader's is red, a player's in the colour of the class
func stuck(at: Vector2, z: Dictionary) -> Color:
	var fx: Node3D = _view.fx
	var foe: bool = z.get("foe", false)
	var c: Color = _view.DANGER if foe else COL.blast
	var k := clampf(1.0 - float(z.left) / (float(Attacks.STUCK.left) if foe else Fighter.STICK_FUSE), 0.0, 1.0)
	var beat := 0.7 + 0.3 * sin(fx.now * (14.0 + 26.0 * k))
	fx.mark(at, z.r * 2.0 + 0.4, 0.0, 0.09, {"shape": 14, "r": z.r, "col": c, "p": k})
	var f: RefCounted = _view.foes.get(int(z.get("stick", 0)))
	bomb(Vector3(at.x, 0.45 if f == null else f.top * 0.55, at.y + 0.3), c, beat * (0.8 + 0.5 * k))
	return c


## The host's "move" events. at: where it happened, c: the colour of whoever did it, own: it was me
func event(e: Dictionary, at: Vector2, c: Color, own: bool, near: float) -> void:
	var fx: Node3D = _view.fx
	if six.event(e, at, c, own, near) or mergers.event(e, at, own, near):
		return
	match String(e.get("what", "")):
		"flash":                               # 5.8. Your own was drawn the moment you clicked (fx_own)
			if not own:
				_streak(at, e.get("to", at), c)
				if e.get("gun", false):
					_view.told_flash(_view._who(e))
				Audio.cue("thrust", at, 0.35)
		"dash":
			fx.ring(at, 2.0, 0.25, COL.blade)
			_keep(e.get("pts"), COL.blade, 0.45, LINE_WIDE)
			Audio.cue("thrust", at)
			if own:
				_view.shake(0.3)
		"barrier":                             # 6.2: the Engineer's firewall stops a shot
			_view.spells.wall_hit(at)
		"volley":
			Audio.cue("lock", at)
		"slash":                               # 5.9
			_waves.append({"at": at, "dir": float(e.get("dir", 0.0)), "len": float(e.get("len", 8.0)), "wide": float(e.get("wide", 1.1)), "d": 0.0, "lvl": int(e.get("lvl", 2))})
			fx.dust(at + Vector2.from_angle(float(e.get("dir", 0.0))) * 0.8, 6, 1.0)      # 5.11: his front foot comes down; no ring over him
			_view.flash(at, 1.4, COL.blade, 3.0, 8.0, 0.2)
			Audio.cue("finisher" if int(e.get("lvl", 2)) >= Fighter.POWER_MAX else "thrust", at)
			if own:
				_view.shake(0.3)
		"toss":
			_tosses.append({"at": at, "to": e.get("to", at), "t": maxf(0.05, float(e.get("t", 0.3))), "age": 0.0})
			Audio.cue("roll", at)
		"stick":
			fx.ring(at, 1.2, 0.2, COL.blast)
			fx.burst(at, 0.8, 8, 3.0, 0.3, 0.09, COL.blast, 2)
			Audio.cue("charge", at)
		"stick_burst":                         # the burst itself comes with the host's "boom"
			_view.flash(at, 1.4, COL.blast, 6.0, 10.0, 0.3)
			if own:
				_view.shake(0.3 * near)
		"jump", "skip":                        # a Ricochet turns to the next one; a leader's comes back for you
			var next: Vector2 = e.get("to", at)
			fx.ring(at, 1.3, 0.2, COL.gun)
			fx.burst(at, 1.0, 8, 5.0, 0.3, 0.1, COL.gun, 2)
			if e.what == "jump":
				fx.cut(13, Vector3(at.x, 1.0, at.y + 0.1), Vector3(next.x, 1.0, next.y + 0.1), 0.4, 0.28, COL.gun)
				fx.cut(12, Vector3(at.x, 1.0, at.y + 0.1), Vector3(next.x, 1.0, next.y + 0.1), 0.12, 0.24, Color.WHITE)
			Audio.cue("clang", at, 0.25)
		"bolt":
			var to: Vector2 = e.get("to", at)
			fx.cut(13, Vector3(at.x, 1.3, at.y + 0.1), Vector3(to.x, 1.0, to.y + 0.1), 0.35, 0.12, COL.gun)
			fx.cut(12, Vector3(at.x, 1.3, at.y + 0.1), Vector3(to.x, 1.0, to.y + 0.1), 0.12, 0.1, Color.WHITE)
			fx.burst(to, 1.0, 8, 5.0, 0.3, 0.1, COL.gun, 2)
			fx.ring(to, 1.2, 0.18, COL.gun)
			Audio.cue("gun_" + Gear.twin(String(e.get("gun", "pistol"))), at)
			if own:
				_view.shake(0.18)
		"trail":
			_keep(e.get("pts"), COL.blast, 1.6, LINE_WIDE)
			Audio.cue("charge", at)
		"cuts":
			fx.ring(at, 3.0, 0.3, COL.blade)
			fx.burst(at, 1.2, 20, 6.0, 0.4, 0.1, COL.blade, 2)
			_view.flash(at, 1.6, COL.blade, 6.0, 10.0, 0.35)
			Audio.cue("ult_start", at)
			if own:
				_view.overlay.word("THOUSAND CUTS", COL.blade, 1.0)
		"cut":
			var from: Vector2 = e.get("from", at)
			var over := at + (at - from).normalized() * 1.6 if at.distance_to(from) > 0.1 else at
			fx.cut(13, Vector3(from.x, 1.2, from.y + 0.1), Vector3(over.x, 1.2, over.y + 0.1), 0.55, 0.16, COL.blade)
			fx.cut(12, Vector3(from.x, 1.2, from.y + 0.1), Vector3(over.x, 1.2, over.y + 0.1), 0.16, 0.22, Color.WHITE)
			var tilt := _rng.randf_range(-1.2, 1.2)
			var across := Vector2.from_angle(tilt) * 1.8
			fx.cut(12, Vector3(at.x - across.x, 1.2 - across.y * 0.5, at.y + 0.15), Vector3(at.x + across.x, 1.2 + across.y * 0.5, at.y + 0.15), 0.22, 0.6, c.lightened(0.6), 0.03)
			fx.burst(at, 1.2, 5, 4.0, 0.25, 0.09, COL.blade, 2)
			Audio.cue("ult_beat", at, 0.04 * (int(e.get("n", 0)) % 8))
			if own:
				_view.shake(0.14)
		"sheathe":
			var grade := clampi(int(e.get("grade", 0)), 0, 3)
			fx.ring(at, 2.0 + grade, 0.4, COL.blade)
			_view.flash(at, 1.6, COL.blade, 6.0 + 2.0 * grade, 10.0 + 2.0 * grade, 0.5)
			Audio.cue("finisher" if int(e.get("hit", 0)) > 0 else "equip", at)
			if own:
				_view.shake(0.3 + 0.2 * grade)
				_view.hitstop(0.05 * grade)
				if grade > 0:
					_view.overlay.word(GRADES[grade], COL.blade.lerp(Color(1.0, 0.85, 0.4), grade / 3.0), 0.9)
		"storm":
			fx.ring(at, 3.0, 0.3, COL.gun)
			fx.burst(at, 1.6, 24, 6.0, 0.5, 0.1, COL.gun, 2)
			_view.flash(at, 1.8, COL.gun, 6.0, 10.0, 0.4)
			Audio.cue("ult_start", at)
			if own:
				_view.overlay.word("BULLET STORM", COL.gun, 1.0)
		"spray":
			Audio.cue("gun_" + Gear.twin(String(e.get("gun", "pistol"))), at, _rng.randf_range(-0.1, 0.1))
			if own:
				_view.shake(0.1)
		"bomber":
			var got: Variant = e.get("pts")
			if got is PackedVector2Array and got.size() > 1:
				_bombers.append({"pts": got, "wait": float(e.get("wait", 0.4)), "t": maxf(0.2, float(e.get("t", 1.0)) - float(e.get("wait", 0.4))), "age": 0.0, "c": c})
				_keep(got, COL.blast, float(e.get("t", 1.0)) + 0.4, 1.0)
			Audio.cue("alarm", at)
			if own:
				_view.overlay.word("CARPET BOMB", COL.blast, 1.0, "Click to set them off")
		"blow":
			Audio.cue("charge", at)
		"catch":
			fx.ring(at, 1.4, 0.2, Color(0.75, 1.0, 0.45))
			fx.burst(at, 1.4, 8, 3.0, 0.3, 0.09, Color(0.75, 1.0, 0.45), 2)
			Audio.cue("perfect", at, 0.1 * int(e.get("n", 1)))
		"throw":
			var way := Vector2.from_angle(float(e.get("dir", 0.0)))
			fx.cut(12, Vector3(at.x, 1.3, at.y + 0.1), Vector3(at.x + way.x * 5.0, 1.2, at.y + way.y * 5.0 + 0.1), 0.5, 0.2, Color(0.75, 1.0, 0.45))
			fx.ring(at, 1.8, 0.2, Color(0.75, 1.0, 0.45))
			Audio.cue("foe_shot", at, 0.2)
			if own:
				_view.shake(0.25 * near)


func _keep(got: Variant, c: Color, life: float, wide: float) -> void:
	if got is PackedVector2Array and got.size() > 1 and _dashes.size() < 12:
		_dashes.append({"pts": got, "age": 0.0, "life": life, "c": c, "w": wide})


## Once a frame: lines that fade, and bombers on their way
func step(delta: float) -> void:
	var fx: Node3D = _view.fx
	six.step(delta)
	mergers.step(delta)
	for g: Dictionary in _ghosts:
		if g.age < GHOST_LIFE:
			g.age += delta
			g.node.visible = g.age > GHOST_WAIT and g.age < GHOST_LIFE
			g.node.set_instance_shader_parameter("i_tint", Color(g.c, 0.42 * pow(maxf(0.0, 1.0 - g.age / GHOST_LIFE), 1.3)))
	for i in range(_dashes.size() - 1, -1, -1):
		var d: Dictionary = _dashes[i]
		d.age += delta
		if d.age >= d.life:
			_dashes.remove_at(i)
			continue
		ground(d.pts, Color(d.c, 0.7 * (1.0 - d.age / d.life)), d.w)
	for i in range(_waves.size() - 1, -1, -1):
		var w: Dictionary = _waves[i]
		w.d += Fighter.SLASH_SPEED * delta
		if w.d >= w.len:
			fx.burst(w.at + Vector2.from_angle(w.dir) * w.len, 0.9, 10, 3.5, 0.3, 0.1, COL.blade, 2)
			_waves.remove_at(i)
			continue
		if w.d < WAVE_FROM:                   # not over his own body
			continue
		var full: bool = w.lvl >= Fighter.POWER_MAX
		crescent(w.at + Vector2.from_angle(w.dir) * w.d, w.dir, w.wide, COL.blade, 1.0 - 0.4 * w.d / w.len)
		if full:                              # at full power a second one right behind it
			crescent(w.at + Vector2.from_angle(w.dir) * maxf(0.0, w.d - 0.9), w.dir, w.wide * 0.8, Color(1.0, 0.9, 0.6), 0.7)
	for i in range(_tosses.size() - 1, -1, -1):
		var b: Dictionary = _tosses[i]
		b.age += delta
		if b.age >= b.t:
			_tosses.remove_at(i)
			continue
		var k: float = b.age / b.t
		var p: Vector2 = b.at.lerp(b.to, k)
		bomb(Vector3(p.x, 1.2 + 1.4 * sin(k * PI) - 0.8 * k, p.y), COL.blast, 0.8)
		fx.decal(p, Vector2(0.9, 0.6), Color(0, 0, 0, 0.5), 0)
	for i in range(_bombers.size() - 1, -1, -1):
		var b: Dictionary = _bombers[i]
		b.age += delta
		var pts: PackedVector2Array = b.pts
		var way := (pts[1] - pts[0]).normalized()
		var whole := 0.0
		for j in range(1, pts.size()):
			whole += pts[j - 1].distance_to(pts[j])
		var speed: float = whole / b.t
		var gone: float = (b.age - b.wait) * speed      # metres past the start: it comes in from behind and flies on after the end
		if gone > whole + 26.0:
			_bombers.remove_at(i)
			continue
		var p := pts[0] + way * gone
		if gone > 0.0:
			var left := minf(gone, whole)
			p = pts[pts.size() - 1]
			for j in range(1, pts.size()):
				var seg := pts[j - 1].distance_to(pts[j])
				if left <= seg and seg > 0.0:
					p = pts[j - 1].lerp(pts[j], left / seg)
					way = (pts[j] - pts[j - 1]).normalized()
					break
				left -= seg
			if gone > whole:
				p += way * (gone - whole)
		var wing := way.orthogonal() * BOMBER_WIDE * 0.5
		var mid := Vector3(p.x, BOMBER_HIGH, p.y)
		var w3 := Vector3(wing.x, 0, wing.y)
		var f3 := Vector3(way.x, 0, way.y)
		fx.line(12, mid - f3 * 2.6, mid + f3 * 2.2, 0.7, BOMBER_COL, 0.5)             # body (0.5: a cut drawn wide open)
		fx.line(12, mid - w3 + f3 * 0.2, mid + w3 + f3 * 0.2, 0.55, BOMBER_COL.darkened(0.15), 0.5)      # wings
		fx.line(12, mid - w3 * 0.35 - f3 * 2.4, mid + w3 * 0.35 - f3 * 2.4, 0.4, BOMBER_COL.darkened(0.15), 0.5)
		fx.line(11, mid - f3 * 7.0, mid - f3 * 2.6, 0.9, Color(b.c, 0.6))             # what its engines leave behind
		fx.glow(2, mid, 2.4, 2.4, b.c)
		fx.decal(p, Vector2(BOMBER_WIDE * 1.3, BOMBER_WIDE * 0.9), Color(0, 0, 0, 0.55), 0)      # its shadow
		fx.decal(p, Vector2(BOMBER_WIDE, 1.6), Color(0, 0, 0, 0.5), 0)
