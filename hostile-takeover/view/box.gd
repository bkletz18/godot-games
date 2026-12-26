extends RefCounted
## The severance package as you see it: the strongbox (model "package"), the lamps on its lock plate, one for each rarity of card, and the draw:
## a light climbs out of it step by step, each step in its tier's colour, reaches for the next one and falls back when it gets no further.
## Then the pack itself hangs in that light for a moment, with its name for whoever drew it. It reads state.boxes. The rules are sim/box.gd.

const Box := preload("res://sim/box.gd")
const FROM := 0.45                     # seconds until the light leaves the box
const EACH := 0.5                      # and from one step to the next
const FOUND := 2.7                     # when the thing shows. Box.SHOW is when it is yours
const RISE := 0.5                     # metres from step to step
const HANGS := 3.6                     # seconds it hangs there
const TOP := 3                         # Legendary, of Deck.TIERS
const GOLD := Color("ffb02e")
const WAX := Color(0.95, 0.22, 0.16)

var _view: Node3D
var _boxes := {}                       # id -> {"node","open","t","draws": {pid: {"t","step","found","node"}}}
var _rng := RandomNumberGenerator.new()


func _init(view: Node3D) -> void:
	_view = view
	_rng.seed = 11


func clear() -> void:
	for id: int in _boxes.keys():
		_drop(id)


func _drop(id: int) -> void:
	var v: Dictionary = _boxes[id]
	for d: Dictionary in v.draws.values():
		if is_instance_valid(d.node):
			d.node.queue_free()
	if is_instance_valid(v.node):
		v.node.queue_free()
	_boxes.erase(id)


## Is this player's draw still running, as this machine shows it?
func showing(pid: int) -> bool:
	return _boxes.values().any(func(v: Dictionary) -> bool: return v.draws.has(pid) and v.draws[pid].t < HANGS + FOUND)


func step(state: Dictionary, delta: float) -> void:
	var all := Box.all(state)
	for id: int in _boxes.keys():
		if not all.has(id) or not _view.here_too(Vector2(all[id].x, all[id].y)) or Vector2(all[id].x, all[id].y) != _boxes[id].at:
			_drop(id)
	for id: int in all:
		var at := Vector2(all[id].x, all[id].y)
		if _view.here_too(at):
			_one(state, id, all[id], at, delta)


func _one(state: Dictionary, id: int, b: Dictionary, at: Vector2, delta: float) -> void:
	var fx: ViewFx = _view.fx
	if not _boxes.has(id):
		var used: bool = b["for"].values().any(func(g: Dictionary) -> bool: return not g.is_empty())
		_boxes[id] = {"node": null, "open": false, "t": 9.0 if used or b.home or b.left < Box.STAYS - 1.5 else 0.0, "at": at, "draws": {}}
	var v: Dictionary = _boxes[id]
	var was: float = v.t
	v.t += delta
	var busy := false
	for pid: int in b["for"]:
		busy = busy or not b["for"][pid].is_empty() and not b["for"][pid].got
	var alive: bool = v.draws.values().any(func(d: Dictionary) -> bool: return d.t < FOUND + HANGS)
	var open := busy or alive
	if v.node == null or open != v.open:
		if v.node != null:
			v.node.queue_free()
		v.node = BuildModels.make("package", 1 if open else 0, WAX)
		_view._root.add_child(v.node)
		v.open = open
		if open:
			fx.burst(at, 1.0, 26, 5.0, 0.9, 0.12, WAX, 0, 9.0)
			fx.dust(at, 8, 1.2)
			Audio.cue("chest", at)
	var fall := clampf(v.t / 0.5, 0.0, 1.0)
	v.node.position = Vector3(at.x, (1.0 - fall * fall) * 13.0, at.y)
	if was < 0.5 and v.t >= 0.5:
		fx.ring(at, 6.0, 0.5, WAX)
		fx.dust(at, 18, 2.4)
		_view.shake(0.5)
		Audio.cue("slam", at)
	BuildModels.set_state(v.node, true)
	BuildModels.step(v.node, fx.now)
	var mine := Box.waits(b, _view.me)
	var beat := 0.5 + 0.5 * sin(fx.now * 3.0)
	BuildModels.set_edge(v.node, GOLD, 0.22 + 0.25 * beat if mine else 0.0)
	fx.decal(at, Vector2(3.4, 2.3) * (0.4 + 0.6 * fall), Color(0, 0, 0, 0.85), 0)
	if fall < 1.0:
		return
	# the lamps: a slow run from left to right while it waits
	var run := fposmod(fx.now * 3.2, 9.0)
	for t in Deck.TIERS.size():
		var lit := clampf(1.0 - absf(run - t) * 0.8, 0.0, 1.0) if mine else 0.0
		for d: Dictionary in v.draws.values():
			lit = maxf(lit, 1.0 if t <= int(d.step) and d.t < FOUND + HANGS else 0.0)
		fx.glow(2, Vector3(at.x - 0.45 + 0.3 * t, 1.02, at.y + 0.62), 0.22 + 0.2 * lit, 0.22 + 0.2 * lit, Color(Deck.COLORS[t], 0.25 + 0.75 * lit))
	if mine:
		fx.decal(at + Vector2(0, 0.3), Vector2(5.6, 4.2), Color(GOLD, 0.22 + 0.14 * beat), 5, at.x)
		_view._wants.append({"id": "box%d" % id, "at": at + Vector2(0, 1.4), "h": 1.8, "c": GOLD, "e": 1.0 + 0.6 * beat, "r": 7.0, "w": 2.0})
	var who: Array = b["for"].keys().filter(func(pid: int) -> bool: return not b["for"][pid].is_empty())
	for i in who.size():
		_draw(state, id, v, b["for"][who[i]], int(who[i]), at + Vector2((i - (who.size() - 1) * 0.5) * 0.8, 0.0), delta)


## One player's draw. g: {"id","tier","at","got"}
func _draw(state: Dictionary, id: int, v: Dictionary, g: Dictionary, pid: int, at: Vector2, delta: float) -> void:
	var fx: ViewFx = _view.fx
	if not v.draws.has(pid):
		v.draws[pid] = {"t": 99.0 if g.got else clampf(Box.SHOW - (float(g.at) - float(state.t)), 0.0, Box.SHOW), "step": -1, "found": false, "node": null}
	var d: Dictionary = v.draws[pid]
	d.t += delta
	if d.t > FOUND + HANGS:
		if d.node != null:
			d.node.queue_free()
			d.node = null
		return
	var tier := clampi(int(g.tier), 0, TOP)
	var own: bool = pid == _view.me
	var up := clampi(int(floor((d.t - FROM) / EACH)), -1, tier)
	if up > d.step:
		d.step = up
		var c := Deck.COLORS[up]
		fx.burst(at, 1.0 + RISE * up, 5 + 3 * up, 2.5 + 0.5 * up, 0.5, 0.1, c, 0, 3.0)
		fx.ring(at, 1.4 + 0.5 * up, 0.35, c)
		if own:
			Audio.cue("ult_beat", at, pow(2.0, [0, 4, 7, 12][up] / 12.0))
	var gone := clampf((d.t - FOUND - HANGS + 0.6) / 0.6, 0.0, 1.0)
	var k := 1.0 - gone
	var z := at.y + 0.1
	var dim := 1.0 - 0.75 * clampf((d.t - FOUND) * 3.0, 0.0, 1.0)      # so the pack in it can be seen
	for s in d.step + 1:                      # the steps it has climbed
		var c := Deck.COLORS[s]
		var fresh := clampf(1.0 - (d.t - FROM - EACH * s) * 3.0, 0.0, 1.0)
		var wide: float = 0.85 - 0.06 * s + 0.35 * fresh
		fx.glow(2, Vector3(at.x, 1.15 + RISE * s, z), wide * 1.5, RISE * 2.2, Color(c, (0.5 + 0.5 * fresh) * k * dim))
	if d.step >= 0:
		var high: float = RISE * (d.step + 1)
		fx.glow(0, Vector3(at.x, 1.0 + high * 0.5, z), 0.9, high + 0.5, Color(Deck.COLORS[d.step], 0.7 * k * dim))
	var since: float = d.t - FROM - EACH * (tier + 1)
	if since > 0.0 and d.t < FOUND and tier < TOP:      # it reaches for the next one, and falls back
		var reach: float = sin(clampf(since / maxf(0.3, FOUND - FROM - EACH * (tier + 1)), 0.0, 1.0) * PI) * (0.6 + 0.4 * sin(fx.now * 31.0))
		fx.glow(2, Vector3(at.x, 1.15 + RISE * (tier + 0.5 + 0.5 * reach), z), 0.6, RISE * 1.6, Color(Deck.COLORS[tier + 1], 0.55 * maxf(0.0, reach)))
	var col := Deck.COLORS[maxi(0, d.step)]
	_view._wants.append({"id": "draw%d_%d" % [id, pid], "at": at + Vector2(0, 1.0), "h": 2.2, "c": col, "e": (1.5 + 0.6 * d.step) * k * dim, "r": 7.0 + d.step, "w": 2.5})
	if _rng.randf() < delta * (6.0 + 5.0 * d.step):
		fx.spark(Vector3(at.x + _rng.randf_range(-0.4, 0.4), 1.1, z), Vector3(0, 2.2, 0), 1.1, 0.09, col, 0, -0.5)
	if d.t < FOUND:
		return
	# found at the top of its light, it sinks to where it and its name both fit on the screen
	var h := 2.0 + RISE * lerpf(tier, minf(tier, 1.0), smoothstep(0.1, 0.6, d.t - FOUND))
	if not d.found:
		d.found = true
		var pic: String = Box.prize(g.id).get("icon", "pack_basic")
		d.node = _view._stand(pic)
		var info := Art.info(pic)
		d["size"] = Vector3(info.w, info.h, 1) * 1.4 / maxf(info.w, info.h)
		fx.burst(at, h, 14 + 12 * tier, 3.0 + tier, 0.9, 0.13, col, 0, 5.0)
		fx.ring(at, 2.5 + 1.1 * tier, 0.6, col)
		_view.flash(at, h, col, 3.0 + 2.0 * tier, 8.0 + 2.0 * tier, 0.7)
		if tier == TOP:
			_view.shake(0.5)
			fx.glow(0, Vector3(at.x, 6.0, z), 1.6, 12.0, col)
		if own:
			Audio.cue("item_%d" % clampi(tier, 1, 3), at)
			if tier == TOP:
				Audio.cue("chapter")
	var pop := clampf((d.t - FOUND) * 5.0, 0.0, 1.0)
	d.node.scale = d.size * (0.3 + 0.7 * pop) * maxf(0.01, k)
	d.node.position = Vector3(at.x, h - 0.5 + 0.07 * sin(fx.now * 2.4), z + 0.25)
	d.node.set_instance_shader_parameter("i_fx", Vector4(0, 0.25, 0, 0.5))
	d.node.set_instance_shader_parameter("i_edge", Color(col, 0.15))
	fx.glow(2, Vector3(at.x, h + 0.2, z - 0.3), 2.6, 2.6, Color(col, 0.22 * k))
	d["h"] = h


## Names over what was drawn, from the overlay's own drawing
func paint(o: Control) -> void:
	for v: Dictionary in _boxes.values():
		for pid: int in v.draws:
			var d: Dictionary = v.draws[pid]
			var g: Dictionary = Box.all(_view._state).get(_boxes.find_key(v), {}).get("for", {}).get(pid, {})
			if not d.found or d.t > FOUND + HANGS or g.is_empty():
				continue
			var p: Vector2 = _view.world_to_screen(Vector2(d.node.position.x, d.node.position.z), float(d.h) + 1.6)
			p.y = maxf(p.y, 150.0)                # never under the bar and the news at the top
			var c := Color(Deck.COLORS[int(g.tier)], clampf((FOUND + HANGS - d.t) * 2.0, 0.0, 1.0))
			var title: String = Box.prize(g.id).get("title", "")
			if pid == _view.me:
				o._text(p, title, 24, c.lightened(0.25), o.bold)
				o._text(p + Vector2(0, 22), Box.prize(g.id).get("about", ""), 15, Color(UiSkin.TEXT, c.a), o.bold)
			else:
				o._text(p, title, 14, c)
