class_name UiMapMini
extends Control
## The small map in the top right corner: the land around you, and where things are. Only to look at: clicks go through it,
## because a corner that swallows a blow would be worse than no map. It leaves when a menu needs the room.

const ROUND := 14

var ui: UiRoot
var _land := ColorRect.new()
var _mat: ShaderMaterial
var _top := Control.new()
var _wait := 0.0
var _place := ""


func _init(ui_: UiRoot) -> void:
	ui = ui_
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_mat = ui.land.material()
	_mat.set_shader_parameter("corner", float(ROUND))
	_land.material = _mat
	for c: Control in [_land, _top]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top.draw.connect(_draw_top)


## About five times a second: is there room for it, and does anybody want it?
func slow() -> void:
	var on: bool = bool(Settings.v("minimap")) and not ui.practice and not ui.facts.inside() and not ui.on_stage() and not ui.map_open() and ui.free_right() >= ui.size.x and not ui._cards.visible and not World.in_rift(ui.facts.me_at())
	if on:
		var px := 176.0 if ui.size.x >= 1160.0 else 138.0
		size = Vector2(px, px)
		position = Vector2(ui.size.x - px - 10.0, UiHud.BAR + 10.0)
		_place = String(ui.facts.region_at(ui.facts.me_at()).get("title", ""))
	visible = on


func _process(dt: float) -> void:
	if not visible:
		return
	if not ui.land.follow(ui):
		return
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.066
	var span := _span()
	_mat.set_shader_parameter("at", ui.facts.me_at() / Defs.CELL - span * 0.5)
	_mat.set_shader_parameter("span", span)
	_mat.set_shader_parameter("px", size)
	_top.queue_redraw()


## Cells across: about 85 m each way.
func _span() -> Vector2:
	return Vector2.ONE * 86.0


func _draw_top() -> void:
	var c := _top
	if ui.me().is_empty() or not ui.land.done:
		return
	var st := ui.state
	var home: Variant = ui.facts.office(ui.cid)
	if home != null:
		_dot(c, home, "home", UiSkin.co_color(st, ui.cid), true)
	_dot(c, UiFacts.portal() + Vector2(0, 8), "portal", UiSkin.VIOLET, false)
	for n: Dictionary in ui.facts.nests():
		_dot(c, UiFacts.spot(n), "nest", UiSkin.RED, false)
	if ui.together() and Sim.Raid.stands(st):      # 5.12: the ore depot and what was pinged there
		UiMap.depot(c, ui, _spot, size.x / _span().x)
		if not Rect2(Vector2.ZERO, size).grow(-13.0).has_point(_spot(Sim.Raid.middle(st))):
			_dot(c, Sim.Raid.middle(st), "defend", UiSkin.RED, ui.venture.step()["id"] == "depot")
	var pack: Dictionary = st.get("hunt", {}).get(ui.cid, {})
	if not pack.is_empty():
		_dot(c, UiFacts.spot(pack), "boss" if pack.has("lead") else "melee", UiSkin.AMBER, true)
	if ui.venture.fighting():
		for a: Dictionary in ui.venture.anchors():
			_dot(c, UiFacts.spot(a), "anchor", UiSkin.VIOLET, true)
	var g: Dictionary = st.get("graves", {}).get(ui.pid, {})
	if not g.is_empty():
		_dot(c, UiFacts.spot(g), "grave", UiSkin.AMBER, true)
	if ui.mark is Vector2:
		_dot(c, ui.mark, "mark", UiSkin.BONE, true)
	var gun: Variant = st.get("cannon", {})
	if gun is Dictionary:                 # cannon shells on their way
		for x: Variant in gun.get("shells", []):
			if x is Dictionary and x.get("at") is Vector2:
				var p := _spot(x["at"])
				if Rect2(Vector2.ZERO, size).grow(-6.0).has_point(p):
					var rad := maxf(float(x.get("r", 7.0)) / Defs.CELL / _span().x * size.x, 5.0)
					var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 100.0)
					c.draw_circle(p, rad, Color(UiSkin.RED, 0.25 + 0.2 * beat), true, -1.0, true)
					c.draw_arc(p, rad, 0, TAU, 24, UiSkin.RED.lerp(Color.WHITE, beat * 0.5), 1.5, true)
				else:
					_dot(c, x["at"], "warn", UiSkin.RED, false)
	for d: Dictionary in ui._hud.pings():       # a ping waits at the edge while it is further off, with the name of whoever sent it
		var room := Rect2(Vector2.ZERO, size).grow(-12.0)
		var p := _spot(d["at"]).clamp(room.position, room.end)
		UiMap.ping_mark(c, p, d, 8.0)
		var name_ := ui._hud._fit(String(d["name"]), 70.0, 12, "b")
		var nw := UiHud._wide(name_, 12, "b")
		UiSkin.on_map(c, Vector2(clampf(p.x, nw * 0.5 + 4.0, size.x - nw * 0.5 - 4.0), p.y - 13.0 if p.y > 30.0 else p.y + 22.0), name_, (d["color"] as Color).lightened(0.35), 12)
	for f: Dictionary in ui.facts.friends():
		var p := _spot(f["at"])
		if Rect2(Vector2.ZERO, size).grow(-8.0).has_point(p):
			UiMap._arrow(c, p, f["dir"], f["color"], 7.0)
	UiMap._arrow(c, size * 0.5, float(ui.net.get("dir", 0.0)), Color.WHITE, 8.0)
	UiSkin.rounded(c, Rect2(Vector2.ZERO, size), Color.TRANSPARENT, Color("67554d"), ROUND)
	if _place != "":
		UiSkin.on_map(c, Vector2(12, size.y - 11), ui._hud._fit(_place, size.x - 50.0, 13, "b"), UiSkin.TEXT, 13, "b", false)
	var cap := UiSkin.cap("map")
	UiW.Key.paint(c, Vector2(size.x - UiW.Key.cap_width(cap, 12) - 8.0, size.y - 30.0), cap, 12, UiSkin.DIM)


func _spot(at: Vector2) -> Vector2:
	return (at - ui.facts.me_at()) / Defs.CELL / _span() * size + size * 0.5


## A sign on the small map. The ones you walk towards wait at the edge while they are further off.
func _dot(c: Control, at: Vector2, icon: String, col: Color, stay: bool) -> void:
	var p := _spot(at)
	var room := Rect2(Vector2.ZERO, size).grow(-13.0)
	if not room.has_point(p):
		if not stay:
			return
		p = p.clamp(room.position, room.end)
	c.draw_circle(p, 9.5, UiSkin.BG, true, -1.0, true)
	c.draw_circle(p, 8.5, col.darkened(0.7), true, -1.0, true)
	UiGlyph.draw(c, icon, Rect2(p - Vector2(6.5, 6.5), Vector2(13, 13)), col.lightened(0.3))
