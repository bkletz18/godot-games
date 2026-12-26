class_name UiMap
extends Control
## The whole world on one screen: the company's survey on a torn sheet, inside the same frame as every menu. What belongs to people is a
## square stamp on it, what belongs to the Land a diamond. The land is drawn into a picture of its own (map_land.gd and map.gdshader), and that and the buildings are
## drawn again only when they or the view change, and what moves about twenty times a second. Closed, it does nothing at all.

const MOST := 26.0                    # pixels a cell, all the way in
const NEAR := 9.0                     # from here on buildings and ore are pictures instead of squares
const HEAD := 58.0                    # the strip with the name and the buttons
const FOOT := 92.0                    # the strip that says what the mouse points at
const BIG := 2.0                      # screen pixels in one of the map's own
const OF_THE_LAND := ["nest", "boss", "portal", "anchor", "melee", "warn"]

var ui: UiRoot
var mid := Vector2.ZERO               # the cell in the middle
var k := 0.0                          # pixels a cell. 0 = never opened

var _land := ColorRect.new()
var _vp := SubViewport.new()          # the picture of the land
var _pic := TextureRect.new()
var _turn := -1
var _mat: ShaderMaterial
var _still := Control.new()           # buildings and names
var _live := Control.new()            # whatever moves
var _bar: HBoxContainer
var _title: Label
var _place: Label                     # the region in the middle of the window
var _info: HBoxContainer
var _info_t: Label
var _info_a: Label
var _info_b: Label
var _legend: VBoxContainer
var _from := Vector2.ZERO             # where the mouse went down
var _drag := false
var _held := false
var _wait := 0.0
var _look := 0.0
var _builds_key := 0
var _spots: Array = []                # [where in cells, name] of everything you can point at
var _over := ""
var _hp := 0.0
var _hurt := -9.0
var _box: PanelContainer              # what a plant of yours should make, after a click on it
const CALL_R := 15.0                  # pixels: the sign of a called shot (5.14)
var aim := false                      # aiming the headquarters cannon: a click fires
var piece := "cannon"                   # or the mortar at the ore depot (5.12)


func _init(ui_: UiRoot) -> void:
	ui = ui_
	visible = false
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS


func _ready() -> void:
	UiRoot._place(self, 0, 0, 1, 1, 0, UiHud.BAR + 1.0, 0, 0)
	_mat = ui.land.material()
	_land.material = _mat
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.add_child(_land)
	add_child(_vp)
	_pic.texture = _vp.get_texture()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for c: Control in [_pic, _still, _live]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_still.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_still.draw.connect(_draw_still)
	_live.draw.connect(_draw_live)
	# the frame: a strip above with the name and the buttons, one below with what is under the mouse and what the inks mean
	for down: bool in [false, true]:
		var strip := ColorRect.new()
		strip.color = Color(UiSkin.PANEL, 1.0)
		strip.mouse_filter = Control.MOUSE_FILTER_STOP
		strip.mouse_default_cursor_shape = Control.CURSOR_ARROW
		add_child(strip)
		UiRoot._place(strip, 0, 1 if down else 0, 1, 1 if down else 0, 0, -FOOT if down else 0.0, 0, 0.0 if down else HEAD)
	var edge := Control.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(edge)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.draw.connect(func() -> void:
		edge.draw_rect(Rect2(0, HEAD - 2.0, edge.size.x, 2.0), UiSkin.LINE)
		edge.draw_rect(Rect2(0, edge.size.y - FOOT, edge.size.x, 2.0), UiSkin.LINE)
		UiSkin.draw_frame(edge, Rect2(Vector2.ZERO, edge.size), "frame", 3.0))
	_title = UiSkin.name_lab("Map")
	_place = UiSkin.lab("", UiSkin.DIM, 17, true)
	var top := UiSkin.row([_title, _place], 16)
	add_child(top)
	UiRoot._place(top, 0, 0, 0, 0, 40, 6, 400, HEAD - 4.0)
	_bar = UiSkin.row([], 2)
	for b: Array in [["plus", func() -> void: zoom_by(1.5, size * 0.5), "Closer. The mouse wheel does the same"], ["minus", func() -> void: zoom_by(1.0 / 1.5, size * 0.5), "Further away"],
			["point", func() -> void: _to_me(), "Go to where you are"], ["map", func() -> void: _whole(), "Show the whole world"], ["close", func() -> void: ui.close_map(), "Close. Right click or Esc does the same"]]:
		_bar.add_child(UiW.Tool.new(b[0], b[1], b[2], 38.0))
	add_child(_bar)
	UiRoot._place(_bar, 1, 0, 1, 0, -40, 10, -40, 48)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_info_t = UiSkin.lab("", UiSkin.BONE, 17, true)
	_info_a = UiSkin.para("", UiSkin.TEXT)
	_info_b = UiSkin.para("")
	for l: Label in [_info_a, _info_b]:   # two lines each, whatever they say
		l.max_lines_visible = 2
		l.add_theme_constant_override("line_spacing", -1)
	var said := UiSkin.col([_info_t, _info_a], 0)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.size_flags_stretch_ratio = 1.35
	_info = UiSkin.row([said, _info_b], 18)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend = UiSkin.col([])
	var low := UiSkin.row([_info, _legend], 24)
	add_child(low)
	UiRoot._place(low, 0, 1, 1, 1, 40, -FOOT + 6.0, -40, -6)
	_box = _plate()
	_box.visible = false
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.mouse_default_cursor_shape = Control.CURSOR_ARROW
	add_child(_box)
	resized.connect(func() -> void:
		if visible:
			_view())
	set_process(false)


static func _plate() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiSkin.art("box"))
	return p


# ---- opening, looking around ----

func open() -> void:
	visible = true
	set_process(true)
	get_viewport().disable_3d = true      # nobody sees the world behind it, so it isn't drawn
	_held = false
	_drag = false
	_hp = float(ui.net.get("hp", 0.0))
	_hurt = -9.0
	_fill_legend()
	if k <= 0.0:
		k = clampf(size.x / (Defs.LAND.x * 0.52), _least(), MOST)      # the first time: your region and some of the next
	_to_me()


## Aiming the headquarters cannon: close enough to see what you shoot at, on the Warden while he is fought.
func aim_on(gun_ := "cannon") -> void:
	aim = true
	piece = gun_
	_box.visible = false
	_fill_legend()
	k = clampf(maxf(k, 7.0), _least(), MOST)
	var w := ui.venture.warden()
	var wanted := SimSiege.calls(ui.state) if piece == "cannon" else []
	if not wanted.is_empty():             # 5.14: the shot that was called first
		mid = (wanted[0]["at"] as Vector2) / Defs.CELL
		k = clampf(maxf(k, 15.0), _least(), MOST)
	elif ui.venture.fighting() and w.has("x"):
		mid = UiFacts.spot(w) / Defs.CELL
	elif Sim.Raid.stands(ui.state) and (piece == "mortar" or not ui.venture.marks().is_empty()):
		mid = Sim.Raid.middle(ui.state) / Defs.CELL
		k = clampf(maxf(k, 11.0), _least(), MOST)
	_view()


func close() -> void:
	aim = false
	_box.visible = false
	if visible:
		get_viewport().disable_3d = false
	visible = false
	set_process(false)


func fresh() -> void:
	k = 0.0
	_builds_key = 0


## Where you are, or home while you are somewhere the map doesn't show.
func me() -> Vector2:
	var at := ui.facts.me_at()
	if World.side(at) == 2 and at.x >= 0.0:      # inside the ore depot: the building on the map
		return Sim.Raid.middle(ui.state)
	if at.x < 0.0 or World.in_rift(at):
		var home: Variant = ui.facts.office(ui.cid)
		return home if home != null else UiFacts.portal()
	return at


func _to_me() -> void:
	mid = me() / Defs.CELL
	_view()


func _least() -> float:
	return minf((size.x - 28.0) / Defs.LAND.x, (size.y - HEAD - FOOT - 20.0) / Defs.LAND.y)


## The part of this control the map shows in, between the strips.
func window() -> Rect2:
	return Rect2(0, HEAD, size.x, size.y - HEAD - FOOT)


func _whole() -> void:
	k = _least()
	_view()


func zoom_by(f: float, at: Vector2) -> void:
	var was := cell(at)
	k = clampf(k * f, _least(), MOST)
	mid += was - cell(at)                 # the spot under the mouse stays there
	_view()


## The cell under a spot of this control, and back.
func cell(p: Vector2) -> Vector2:
	return mid + (p - size * 0.5) / k


func pixel(c: Vector2) -> Vector2:
	return (c - mid) * k + size * 0.5


func _view() -> void:
	if size.x < 10.0:
		return
	k = clampf(k, _least(), MOST)
	var half := size * 0.5 / k
	var lead := Vector2(14, HEAD + 10.0)      # the edge of the world can come this far in, clear of the strips
	var tail := Vector2(14, FOOT + 10.0)
	var here := ui.facts.region_at(mid * Defs.CELL)
	_place.text = String(here.get("title", "")) if k > _least() * 1.2 else ""
	for i in 2:                           # never past the edge, and centred when everything fits
		var room := size[i] - lead[i] - tail[i]
		mid[i] = (Defs.LAND[i] - (lead[i] - tail[i]) / k) * 0.5 if room >= Defs.LAND[i] * k else clampf(mid[i], half[i] - lead[i] / k, Defs.LAND[i] - half[i] + tail[i] / k)
	var dot := 1.0 / (k * _sharp())       # whole pixels, so the drawing stands still under the signs
	_mat.set_shader_parameter("at", ((mid - half) / dot).round() * dot)
	_mat.set_shader_parameter("span", half * 2.0)
	_mat.set_shader_parameter("big", BIG * _sharp())
	var px := (size * _sharp()).round()
	_mat.set_shader_parameter("px", px)
	_vp.size = Vector2i(px)
	_land.size = px
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_still.queue_redraw()
	_live.queue_redraw()


## Screen pixels in one of ours, so lines stay one real pixel wide on a big screen.
func _sharp() -> float:
	return clampf(get_viewport().get_screen_transform().get_scale().x, 0.5, 4.0) if is_inside_tree() else 1.0


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed:
				zoom_by(1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2, e.position)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_held = true
				_drag = false
				_from = e.position
			elif _held:
				_held = false
				if not _drag:
					_pick(e.position)
		else:
			return
		accept_event()
	elif e is InputEventMouseMotion:
		if _held and (_drag or e.position.distance_to(_from) > 6.0):
			mid -= (e.position - _from) / k if not _drag else e.relative / k
			_drag = true
			_view()
		_look = 0.0


## A click puts your marker there, on the thing you pointed at when there is one. On the marker itself it takes it away.
func _pick(p: Vector2) -> void:
	if not window().has_point(p):
		return
	if aim:                               # the cannon: wherever the mouse is
		var to := cell(p)
		var wanted := _call_near(p)
		if not wanted.is_empty():         # 5.14: one press answers a call
			ui.cmd("cannon", {"call": int(wanted["id"])})
		elif to.x >= 0.0 and to.y >= 0.0 and to.x < Defs.LAND.x and to.y < Defs.LAND.y:
			for m: Dictionary in ui.venture.marks():      # a click near a mark means the mark
				if pixel(m["at"] / Defs.CELL).distance_to(p) < 16.0:
					to = m["at"] / Defs.CELL
			ui.cmd(piece, {"at": to * Defs.CELL})
		return
	if _box.visible:                      # a click beside the choices puts them away
		_box.visible = false
		return
	var plant := _plant(p)
	if plant != 0:
		_ask(plant, p)
		return
	if ui.mark is Vector2 and pixel(ui.mark / Defs.CELL).distance_to(p) < 16.0:
		ui.set_mark(null)
		return
	var at := cell(p)
	if at.x < 0.0 or at.y < 0.0 or at.x >= Defs.LAND.x or at.y >= Defs.LAND.y:
		return
	var s := _near(p)
	if not s.is_empty():
		ui.set_mark(s[0] * Defs.CELL, s[1])
	elif not ui.facts.region_at(at * Defs.CELL).get("open", true):
		ui.show_reply("%s is closed" % ui.facts.region_at(at * Defs.CELL)["title"])
	else:
		ui.set_mark(at * Defs.CELL)
	_live.queue_redraw()


## 5.14: the called shot under this point while the cannon is aimed, or {}.
func _call_near(p: Vector2) -> Dictionary:
	var out := {}
	var near := CALL_R + 8.0
	if aim and piece == "cannon":
		for c: Dictionary in SimSiege.calls(ui.state):
			var d := pixel((c["at"] as Vector2) / Defs.CELL).distance_to(p)
			if d < near:
				near = d
				out = c
	return out


## A refinery, food plant or factory of yours under this point, or 0.
func _plant(p: Vector2) -> int:
	var builds: Dictionary = ui.state.get("builds", {})
	for bid: int in builds:
		var b: Dictionary = builds[bid]
		if int(b.get("cid", 0)) != ui.cid or UiAssets.goods_at(String(b["kind"])).is_empty():
			continue
		var r := Rect2(pixel(Vector2(b["x"], b["y"])), Vector2(Defs.BUILDS[b["kind"]]["size"]) * k)
		if r.grow(maxf(0.0, 9.0 - r.size.x * 0.5)).has_point(p):      # far out it is a few pixels: a near miss counts
			return bid
	return 0


## What should it make? One more click and it is done, from wherever you stand.
func _ask(bid: int, p: Vector2) -> void:
	var b: Dictionary = ui.state["builds"][bid]
	for n in _box.get_children():
		_box.remove_child(n)
		n.queue_free()
	var grid := UiAssets.recipes(ui, String(b["kind"]), [bid], func() -> void: _box.visible = false)
	grid.custom_minimum_size.x = minf(470.0, size.x - 40.0)
	_box.add_child(UiSkin.col([UiSkin.lab("%s: what should it make?" % Defs.BUILDS[b["kind"]]["title"], UiSkin.TEXT, 15, true), grid], 6))
	_box.visible = true
	_box.reset_size()
	_box.position = Vector2(clampf(p.x + 14.0, 8.0, maxf(8.0, size.x - _box.size.x - 8.0)), clampf(p.y - 20.0, HEAD + 6.0, maxf(HEAD + 6.0, size.y - _box.size.y - 8.0)))


func _near(p: Vector2) -> Array:
	var best := []
	var least := 20.0
	for s: Array in _spots:
		var d := pixel(s[0]).distance_to(p)
		if d < least:
			least = d
			best = s
	return best


# ---- running ----

func _process(dt: float) -> void:
	ui.land.follow(ui)
	if _turn != ui.land.turn:
		_turn = ui.land.turn
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var hp := float(ui.net.get("hp", 0.0))
	if hp < _hp - 0.5:
		_hurt = Time.get_ticks_msec() / 1000.0
	_hp = hp
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.016 if aim else 0.05    # the circle follows the mouse
		_live.queue_redraw()
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		_under()
		var key := hash([ui.state["builds"].keys(), ui.state["claims"].size(), ui.facts.seen_plots(), ui.land.fields.size()])
		if key != _builds_key:
			_builds_key = key
			_still.queue_redraw()


## What the mouse points at, in the corner.
func _under() -> void:
	var p := get_local_mouse_position()
	if not window().has_point(p):
		return
	var at := cell(p)
	var c := Vector2i((at / Defs.CLAIM).floor())
	var on := Checks.claim_ok(c.x, c.y)
	var thing := _near(p)
	if thing.size() == 2 and Vector2i((thing[0] / Defs.CLAIM).floor()) != c:
		thing = []                        # a building next door says nothing about this plot
	var reg := ui.facts.region_at(at * Defs.CELL)
	var plant := _plant(p)
	var key := "%s|%s|%s|%s|%s|%d" % [c, thing, ui.state["claims"].size(), int(float(ui.me()["cash"]) / 50.0), ui.facts.seen(at * Defs.CELL), plant]
	if key == _over:
		return
	_over = key
	var t := ""
	var a := ""
	var b := ""
	var bc := UiSkin.DIM
	if not on:
		t = "The edge of the world"
		a = "Nothing out there has a price yet."
	elif not reg.get("open", true):
		t = reg["title"]
		a = String(reg.get("about", ""))
		b = "Closed for now"
	else:
		t = String(thing[1]) if not thing.is_empty() else String(reg.get("title", "Open land"))
		var far := roundi((at * Defs.CELL).distance_to(me()))
		if not ui.facts.seen(at * Defs.CELL):
			a = "You haven't been here. Walk close to see what the land holds."
		elif c == Defs.PORTAL_CLAIM:
			a = "The portal stands here. Nobody can own it."
		else:
			var plot := ui.rules.plot("%d,%d" % [c.x, c.y])
			var who: int = plot["owner"]
			a = ("Your land. " if who == ui.cid else "%s owns this. " % UiSkin.co_name(ui.state, who) if who != 0 else "Free land. ") + "It has %s." % plot["has"]
			if who == 0:
				var o := ui.rules.land_offer(c)
				b = o["text"]
				bc = UiSkin.BONE if o["ok"] else UiSkin.DIM
		if far > 8:
			b += ("\n" if b != "" else "") + "%d m away, about %s on foot" % [far, UiFacts.walk(far)]
		if plant != 0:
			var made := String(ui.state["builds"][plant].get("make", ""))
			b = "Makes %s. Click to change it" % (UiSkin.good(made).to_lower() if made != "" else "nothing")
			bc = UiSkin.BONE
	_info_t.text = t
	_info_a.text = a
	_info_b.text = b
	_info_b.visible = b != ""
	_info_b.add_theme_color_override("font_color", bc)


func _fill_legend() -> void:
	for n in _legend.get_children():
		_legend.remove_child(n)
		n.queue_free()
	var list: Array = []
	for g: String in Defs.DEPOSITS:
		var r := Swatch.new(UiSkin.ORE[g])
		list.append(UiSkin.row([r, UiSkin.lab(UiSkin.good(g), UiSkin.DIM)], 5))
	list.append(UiSkin.row([Swatch.new(UiSkin.SHEET["paper"]["c_soil"]), UiSkin.lab("Fertile soil", UiSkin.DIM)], 5))
	var top := UiSkin.row(list, 12)
	var low := UiSkin.lab("Wheel: zoom.  Drag: move.  Click: %s.  %s: close" % [("fire the cannon" if piece == "cannon" else "aim the mortar") if aim else "set a marker", UiSkin.key("map")], UiSkin.DIM)
	low.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.alignment = BoxContainer.ALIGNMENT_END
	var all := UiSkin.col([top, low], 5)
	if size.x < 940.0:                    # big menus on a small screen: only the colours fit beside the other box
		all.remove_child(low)
		low.queue_free()
		all.remove_child(top)
		var two := GridContainer.new()
		two.columns = 3
		two.add_theme_constant_override("h_separation", 12)
		for r: Control in list:
			top.remove_child(r)
			two.add_child(r)
		top.queue_free()
		all.add_child(two)
	_legend.alignment = BoxContainer.ALIGNMENT_CENTER
	_legend.size_flags_horizontal = Control.SIZE_SHRINK_END
	_legend.add_child(all)


class Swatch extends Control:
	var col: Color

	func _init(c: Color) -> void:
		col = c
		custom_minimum_size = Vector2(14, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		UiSkin.plate(self, Rect2(Vector2.ZERO, size), col, UiSkin.BRONZE, 3, 2.0)


# ---- drawing: what stands still ----

func _draw_still() -> void:
	var c := _still
	if ui.me().is_empty() or k <= 0.0:
		return
	_spots.clear()
	var view := Rect2(Vector2.ZERO, size).grow(60.0)
	if k >= 11.0:                         # what the ground holds, by its picture
		for f: Array in ui.land.fields:
			var p := pixel(f[0])
			if int(f[2]) >= 6 and view.has_point(p) and ui.facts.seen(f[0] * Defs.CELL):
				var box := Rect2((p - Vector2(15, 15)).round(), Vector2(30, 30))
				UiSkin.draw_art(c, box, "slot")
				c.draw_texture_rect(UiSkin.tex("icon_" + String(f[1])), box.grow(-4.0), false)
	var offices := []
	var list: Dictionary = ui.state["builds"]
	for bid: int in list:
		var b: Dictionary = list[bid]
		var z: Vector2i = Defs.BUILDS[b["kind"]]["size"]
		var r := Rect2(pixel(Vector2(b["x"], b["y"])), Vector2(z) * k)
		var own := int(b["cid"])
		if not view.intersects(r) or own != ui.cid and not ui.facts.seen((Vector2(b["x"], b["y"]) + Vector2(z) * 0.5) * Defs.CELL):
			continue
		if b["kind"] == "hq":
			offices.append([own, r])
			continue
		var col := UiSkin.co_color(ui.state, own)
		if b["kind"] == "field":
			var q := r.grow(-maxf(k * 0.12, 0.3))
			c.draw_rect(q, Color("4d4a2a"))
			if q.size.y >= 9.0:           # furrows
				for y in range(3, int(q.size.y) - 1, 5):
					c.draw_rect(Rect2(q.position.x + 2.0, floorf(q.position.y) + y, q.size.x - 4.0, 2.0), Color("8f8450"))
		elif b["kind"] == "fence":
			c.draw_rect(r.grow(-k * 0.3), UiSkin.BRONZE)
		elif k >= NEAR:
			UiSkin.plate(c, r.grow(-1.0), Color(UiSkin.BG, 0.94), col, 4, 2.0)
			_art(c, "build_" + String(b["kind"]), r)
		else:
			var q := r.grow(-maxf(k * 0.12, 0.25))
			c.draw_rect(q, UiSkin.BG)
			c.draw_rect(q.grow(-maxf(0.5, k * 0.2)), col.lerp(UiSkin.BONE, 0.25))
		if b["kind"] != "fence":
			_spots.append([Vector2(b["x"], b["y"]) + Vector2(z) * 0.5, String(Defs.BUILDS[b["kind"]]["title"])])
	for o: Array in offices:
		_office(c, o[0], o[1])
	_names(c)


func _art(c: Control, id: String, r: Rect2) -> void:
	var t := UiSkin.tex(id)
	var f := minf(r.size.x / t.get_width(), r.size.y / t.get_height()) * 1.02
	var z := t.get_size() * f
	c.draw_texture_rect(t, Rect2(r.get_center() - z * 0.5, z), false)


## A headquarters is always big enough to find, with the company's name when there is room for it.
func _office(c: Control, own: int, r: Rect2) -> void:
	var col := UiSkin.co_color(ui.state, own)
	var at := r.get_center()
	var name_ := "Your headquarters" if own == ui.cid else UiSkin.co_name(ui.state, own)
	if k >= NEAR:
		UiSkin.plate(c, r.grow(-1.0), Color(UiSkin.BG, 0.94), col, 5, 2.0)
		_art(c, "build_hq", r)
	else:
		_badge(c, at, "home", col)
	if (k >= 4.2 or own == ui.cid) and window().grow(14.0).has_point(at):
		UiSkin.tag(c, Vector2(at.x, minf(r.position.y, at.y - 13.0) - 4.0), name_, col, 14, window().grow(-4.0))
	_spots.append([(Vector2(r.get_center()) - size * 0.5) / k + mid, name_])


## A stamp, the same size at every zoom: a square for what belongs to people, a diamond for the Land and its creatures.
static func _badge(c: Control, at: Vector2, icon: String, col: Color, rad := 12.0) -> void:
	at = at.round()
	if icon in OF_THE_LAND:
		for e: Array in [[rad * 1.5 + 2.0, UiSkin.BG], [rad * 1.5, col], [rad * 1.5 - 2.8, Color("171213")]]:
			UiSkin.diamond(c, at, e[0], e[1])
		UiGlyph.draw(c, icon, Rect2(at - Vector2.ONE * rad * 0.68, Vector2.ONE * rad * 1.36), col.lightened(0.25))
		return
	var r := Rect2(at - Vector2.ONE * rad, Vector2.ONE * rad * 2.0)
	c.draw_rect(r.grow(2.0), UiSkin.BG)
	c.draw_rect(r, col)
	c.draw_rect(r.grow(-2.0), Color("171213"))
	UiGlyph.draw(c, icon, r.grow(-rad * 0.3), col.lightened(0.25))


## The names of the regions: large while you look from far away, gone once you are close.
func _names(c: Control) -> void:
	for r: Dictionary in ui.facts.regions():
		var q: Rect2 = Rect2(r["rect"])
		var box := Rect2(pixel(q.position * Defs.CLAIM), q.size * Defs.CLAIM * k)
		var open_: bool = r["open"]
		var a := 1.0 if not open_ else clampf((8.0 - k) / 2.5, 0.0, 1.0)
		if a <= 0.0 or not box.intersects(Rect2(Vector2.ZERO, size)):
			continue
		var px := clampi(roundi(box.size.x / 11.0), UiSkin.NAME_PX, 46)
		var name_ := String(r["title"])
		var about := String(r.get("about", ""))
		if UiSkin.font("n").get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x - 10.0:      # the smallest map
			name_ = name_.trim_prefix("The ")
		var wide := UiSkin.font("n").get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := box.get_center() - Vector2(0, 8)
		if open_:                         # under its own land, off the sheet, where it covers nothing. On the land when the next region is open too
			var under: Dictionary = ui.facts.region_at((q.get_center() + Vector2(0, q.size.y)) * Defs.CLAIM * Defs.CELL)
			at.y = box.end.y + px * 0.8 if not under.get("open", true) else box.end.y - 40.0
			if at.y > window().end.y - 14.0:      # no room above the strip: the strip at the top says it too
				continue
			if at.y > window().end.y - 40.0:
				about = ""
		UiSkin.on_map(c, at, name_, Color(UiSkin.BONE if open_ else UiSkin.BRONZE, a), px, "n")
		if open_ and at.y > box.end.y and box.size.y * 0.5 < px + 70.0:
			about = ""                    # the next name is too close under it
		if open_:
			c.draw_rect(Rect2((at + Vector2(-wide * 0.5, 7)).round(), Vector2(roundf(wide), 2)), Color(UiSkin.BLOOD, a))
		var y := at.y + 25.0
		for s in _wrap(about, maxf(wide, box.size.x - 28.0)):
			UiSkin.on_map(c, Vector2(at.x, y), s, Color(UiSkin.TEXT if open_ else UiSkin.DEAD, a), 14, "")
			y += 17.0


## Lines no wider than w, about equally long, so no word stands alone at the end.
static func _wrap(s: String, w: float) -> Array[String]:
	var out := _lines(s, w)
	if out.size() > 1:
		var even := _lines(s, minf(w, UiSkin.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x / out.size() * 1.12))
		if even.size() == out.size():
			return even
	return out


static func _lines(s: String, w: float) -> Array[String]:
	var out: Array[String] = []
	var line := ""
	for t in s.split(" ", false):
		var more := t if line == "" else line + " " + t
		if line != "" and UiSkin.font().get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > w:
			out.append(line)
			line = t
		else:
			line = more
	if line != "":
		out.append(line)
	return out


# ---- drawing: what moves ----

func _draw_live() -> void:
	var c := _live
	if ui.me().is_empty() or k <= 0.0:
		return
	if not ui.land.done:
		UiSkin.on_map(c, size * 0.5, "Drawing the map", UiSkin.DIM, 18)
		return
	var now := Time.get_ticks_msec() / 1000.0
	var st := ui.state
	_spots = _spots.filter(func(s: Array) -> bool: return s.size() == 2)       # those that move carry a third entry
	for t: Dictionary in ui.facts.trucks():
		if t.has("x"):
			_sign(c, UiFacts.spot(t), "truck", UiSkin.co_color(st, ui.cid), "Your truck", 8.0 if k < NEAR else 11.0)
	for n: Dictionary in ui.facts.nests():
		_sign(c, UiFacts.spot(n), "nest", UiSkin.RED, "Creature nest")
	_sign(c, UiFacts.portal() + Vector2(0, 8), "portal", UiSkin.VIOLET, "The portal", 13.0)
	if ui.together():
		var pad := Sim.Warp.pad_at(st, ui.cid)
		if pad != Vector2.INF:
			_sign(c, pad, "warp_pad", UiSkin.co_color(st, ui.cid), "The warp pad", 11.0)
	if ui.rules.boss_awake():
		_ring(c, pixel((UiFacts.portal() + Vector2(0, 8)) / Defs.CELL), 24.0 + 4.0 * sin(now * 5.0), UiSkin.VIOLET)
	if ui.together() and Sim.Raid.stands(st):      # 5.12
		var at := Sim.Raid.middle(st)
		depot(c, ui, func(m: Vector2) -> Vector2: return pixel(m / Defs.CELL), k)
		if k < 9.0:
			_sign(c, at, "defend", UiSkin.RED, "The ore depot", 13.0)
		elif not aim:
			_spots.append([at / Defs.CELL, "The ore depot", true])
		UiSkin.tag(c, pixel(at / Defs.CELL) + Vector2(0, -Sim.Raid.SIZE.y * 0.5 * k - 10.0), "Ore depot: " + ui.venture.depot_line().to_lower(), UiSkin.RED.lightened(0.35), 14)
	if ui.together() and Sim.Files.on(st):
		var file := ui.venture.file_near()      # over the sign of the nest, depot or pack that holds it
		if not file.is_empty():
			_ring(c, pixel(file.at / Defs.CELL), 20.0 + 2.0 * sin(now * 4.0), UiSkin.AMBER)
			UiSkin.tag(c, pixel(file.at / Defs.CELL) + Vector2(0, 38), "Company file", UiSkin.AMBER, 14)
	var want: Dictionary = ui.venture.depot_call() if ui.together() else {}
	if not want.is_empty():
		_sign(c, Sim.Raid.middle(st), "defend", UiSkin.RED if want["red"] else UiSkin.AMBER, "The ore depot. %s" % want["line"], 13.0)
	var lair: Variant = ui.venture.lair() if ui.together() and ui.venture.held("hills") != "ours" else null
	if lair is Vector2:
		if ui.venture.step()["id"] == "camp":      # where a camp may stand: between the two rings
			for rad: float in [22.0, 60.0]:
				_ring(c, pixel(lair / Defs.CELL), rad / Defs.CELL * k, UiSkin.AMBER)
			UiSkin.tag(c, pixel(lair / Defs.CELL) + Vector2(0, -41.0 / Defs.CELL * k), "A camp fits between the rings", UiSkin.AMBER, 14)
		_sign(c, lair, "boss", UiSkin.RED, "The Warden's lair" if not Sim.Work.has(st, "thick") else "The Warden's lair. Hardened against %s" % UiVenture.word(String(st.work.family)), 13.0)
	var pack: Dictionary = st.get("hunt", {}).get(ui.cid, {})
	if not pack.is_empty():
		var lead := String(pack.get("lead", ""))      # 5.9: a leader and its move, by name
		_sign(c, UiFacts.spot(pack), "melee" if lead == "" else "boss", UiSkin.AMBER,
			"Pack worth %s" % UiSkin.money(float(pack.get("pay", 0.0))) if lead == "" else "%s, carries %s" % [Fighter.Specials.carrier(lead), Fighter.Specials.title(lead)])
	var g: Dictionary = st.get("graves", {}).get(ui.pid, {})
	if not g.is_empty():
		_sign(c, UiFacts.spot(g), "grave", UiSkin.AMBER, "You dropped %s here" % UiSkin.money(float(g.get("cash", 0.0))))
	var wave := ui.rules.wave()
	if not wave.is_empty() and wave["mine"] and wave["at"] != null:
		_sign(c, wave["at"], "warn", UiSkin.RED, "An attack comes from here")
	var raid := ui.facts.raid_on_me()
	if not raid.is_empty() and raid["at"] != null:
		_sign(c, raid["at"], "people", UiSkin.RED, "Thugs come from here")
	for f: Dictionary in ui.facts.friends():
		var col: Color = f["color"]
		var p := pixel(f["at"] / Defs.CELL)
		_arrow(c, p, f["dir"], col, 9.0)
		var name_: String = f["name"]
		if window().has_point(p):
			UiSkin.tag(c, p + Vector2(0, -14), name_ + (" is down" if f["down"] else ""), col, 14, window().grow(-4.0))
		_spots.append([f["at"] / Defs.CELL, name_, true])
	if ui.mark is Vector2:
		var p := pixel(ui.mark / Defs.CELL)
		var from := pixel(me() / Defs.CELL)
		c.draw_dashed_line(from, p, UiSkin.BG, 4.0, 8.0, false, false)      # a red line drawn on the plan, to a wax seal
		c.draw_dashed_line(from, p, UiSkin.BLOOD, 2.0, 8.0, false, false)
		seal(c, p, 11.0)
	if not ui.facts.inside():
		var p := pixel(me() / Defs.CELL)
		var rad := 18.0 + 2.0 * sin(now * 3.0)      # your ring, as it lies round your feet
		_ring(c, p, rad, UiSkin.co_color(st, ui.cid))
		_arrow(c, p, float(ui.net.get("dir", 0.0)), UiSkin.BONE.lightened(0.3), 11.0)
	for d: Dictionary in ui._hud.pings():       # what a team mate pointed at, in their colour with their name
		var p := pixel((d["at"] as Vector2) / Defs.CELL)
		ping_mark(c, p, d, 13.0)
		if window().has_point(p):
			UiSkin.tag(c, p + Vector2(0, -20), String(d["name"]), d["color"], 14, window().grow(-4.0))
		_spots.append([(d["at"] as Vector2) / Defs.CELL, "%s pinged this" % String(d["name"]), true])
	_plot_under(c)
	_draw_cannon(c, now)
	if now - _hurt < 3.0:                 # the world doesn't wait while you read
		var s := "Something is hitting you!"
		var w := UiSkin.font("b").get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 40.0
		UiSkin.plate(c, Rect2(size.x * 0.5 - w * 0.5, HEAD + 10.0, w, 38), Color("2a1118"), UiSkin.RED, 9, 2.0)
		c.draw_string(UiSkin.font("b"), Vector2(size.x * 0.5 - w * 0.5, HEAD + 35.0), s, HORIZONTAL_ALIGNMENT_CENTER, w, 18, UiSkin.TEXT)


## Corners round the plot under the mouse: what the strip below is about.
func _plot_under(c: Control) -> void:
	var m := get_local_mouse_position()
	if aim or _drag and _held or not window().has_point(m) or k < 3.5:
		return
	var at := (cell(m) / Defs.CLAIM).floor()
	if not Checks.claim_ok(int(at.x), int(at.y)) or not ui.facts.seen(cell(m) * Defs.CELL) or not ui.facts.region_at(cell(m) * Defs.CELL).get("open", true):
		return
	var r := Rect2(pixel(at * Defs.CLAIM).round(), (Vector2.ONE * Defs.CLAIM * k).round())
	var arm := clampf(r.size.x * 0.22, 6.0, 22.0)
	for x: float in [0.0, 1.0]:
		for y: float in [0.0, 1.0]:
			var p := r.position + r.size * Vector2(x, y)
			var u := Vector2(1.0 - 2.0 * x, 1.0 - 2.0 * y)
			for wide: float in [6.0, 2.0]:
				var ink := UiSkin.BG if wide > 2.0 else UiSkin.BONE
				var o := (wide - 2.0) * 0.5
				c.draw_rect(Rect2(p - u * o, Vector2(arm + o * 2.0, wide) * u).abs(), ink)
				c.draw_rect(Rect2(p - u * o, Vector2(wide, arm + o * 2.0) * u).abs(), ink)


## A line round something, with ink under it so it shows on the paper and off it.
static func _ring(c: Control, p: Vector2, rad: float, col: Color) -> void:
	var n := clampi(int(rad), 32, 96)
	c.draw_arc(p, rad, 0, TAU, n, UiSkin.BG, 5.0, true)
	c.draw_arc(p, rad, 0, TAU, n, col, 2.0, true)


## Your marker: a blob of red wax with a bone cross pressed into it. Its middle is the spot.
static func seal(c: Control, p: Vector2, r: float) -> void:
	for e: Array in [[r + 2.0, UiSkin.BG], [r, Color("6a111c")], [r - 1.5, Color("b3202f")], [r * 0.62, UiSkin.WAX]]:
		var blob := PackedVector2Array()
		for i in 24:
			blob.append(p + Vector2.from_angle(TAU * i / 24.0) * float(e[0]) * (1.0 + 0.07 * sin(i * 2.1) + 0.05 * cos(i * 1.3)))
		c.draw_colored_polygon(blob, e[1])
	var a := r * 0.34
	c.draw_line(p - Vector2(a, a), p + Vector2(a, a), UiSkin.BONE, 2.0, true)
	c.draw_line(p + Vector2(-a, a), p + Vector2(a, -a), UiSkin.BONE, 2.0, true)


## Cannon shells on their way, for everybody. While aiming: what the crew can see to shoot at, the blast under the mouse, shells and reload.
func _draw_cannon(c: Control, now: float) -> void:
	var st := ui.state
	var gun: Dictionary = st.get("cannon", {}) if st.get("cannon", {}) is Dictionary else {}
	var t := float(st.get("t", 0.0))
	var fo := UiSkin.font("b")
	for x: Variant in gun.get("shells", []):
		if not (x is Dictionary and x.get("at") is Vector2):
			continue
		var p := pixel(x["at"] / Defs.CELL)
		var rad := maxf(float(x.get("r", 7.0)) / Defs.CELL * k, 7.0)
		var left := maxf(0.0, float(x.get("t", t)) - t)
		var beat := 0.5 + 0.5 * sin(now * 10.0)
		c.draw_circle(p, rad, Color(UiSkin.BLOOD, 0.4 + 0.2 * beat), true, -1.0, true)
		_ring(c, p, rad, UiSkin.RED.lerp(Color.WHITE, beat * 0.4))
		UiSkin.on_map(c, p + Vector2(0, 5), str(ceili(left)), Color.WHITE, 15)
		UiSkin.tag(c, p + Vector2(0, -rad - 6.0), "%s's shell" % UiSkin.pl_name(st, int(x.get("pid", 0))), UiSkin.RED, 14)
	var over := _call_near(get_local_mouse_position())
	var told := {}                        # several calls on one thing are one sign with a number
	for x: Dictionary in SimSiege.calls(st):
		var key := "%s%d" % [x["of"], int(x["tid"])]
		told[key] = [x, int(told[key][1]) + 1 if told.has(key) else 1]
	var under := false                    # names go above and below in turn: targets often stand close together
	for e: Array in told.values():
		under = not under
		var x: Dictionary = e[0]
		var p := pixel((x["at"] as Vector2) / Defs.CELL)
		var hit: bool = not over.is_empty() and over["of"] == x["of"] and int(over["tid"]) == int(x["tid"])
		call_mark(c, p, CALL_R if aim else CALL_R * 0.75, UiSkin.pl_color(st, int(x["pid"])), hit)
		var name_ := "%s: %s%s" % [UiSkin.pl_name(st, int(x["pid"])), String(x["name"]).to_lower(), "" if int(e[1]) == 1 else " x%d" % int(e[1])]
		if window().has_point(p):
			UiSkin.tag(c, p + Vector2(0, CALL_R + 22.0 if under else -CALL_R - 7.0), name_ if not hit else "Click: fire at the %s" % String(x["name"]).to_lower(), UiSkin.AMBER if hit else UiSkin.pl_color(st, int(x["pid"])), 14, window().grow(-4.0))
	if ui.venture.fighting():
		for a: Dictionary in ui.venture.anchors():
			_badge(c, pixel(UiFacts.spot(a) / Defs.CELL), "anchor", UiSkin.VIOLET, 10.0)
	if not aim:
		return
	if piece == "mortar":
		_draw_mortar(c)
		return
	# what the crew has eyes on: creatures near any of you, and the Warden while he is fought
	var eyes: Array = [me()]
	for f: Dictionary in ui.facts.friends():
		eyes.append(f["at"])
	var fought := ui.venture.fighting()
	var foes: Dictionary = st.get("foes", {})
	for fid: int in foes:
		var f: Dictionary = foes[fid]
		if int(f.get("cid", 0)) != 0 or String(f.get("act", "")) in ["dead", "sleep"] or not f.has("x"):
			continue
		var at := UiFacts.spot(f)
		var boss := fought and fid == int(ui.venture.siege().get("fid", 0))
		var seen := boss
		for e: Vector2 in eyes:
			seen = seen or e.distance_to(at) < 45.0
		if not seen:
			continue
		var p := pixel(at / Defs.CELL)
		if boss:
			_badge(c, p, "boss", UiSkin.RED, 12.0)
			UiSkin.tag(c, p + Vector2(0, -21), "The Warden", UiSkin.RED)
		else:
			c.draw_circle(p, 4.5, UiSkin.BG, true, -1.0, true)
			c.draw_circle(p, 3.2, UiSkin.RED.lightened(0.15), true, -1.0, true)
	# the blast under the mouse
	var m := get_local_mouse_position()
	var ready := float(gun.get("ready", 0.0)) - t
	var has := int(ui.me().get("stock", {}).get("shell", 0))
	var need := int(UiVenture.rule("CANNON_SHELLS", 4))
	var why := String(ui.facts.ask("siege", "can_fire", [st, ui.pid], ""))
	var can := why == ""
	var col := UiSkin.AMBER if can else UiSkin.DEAD
	for far: Array in _reach():           # 5.14: how far it reaches
		c.draw_arc(pixel(far[0] / Defs.CELL), float(far[1]) / Defs.CELL * k, 0, TAU, 128, Color(UiSkin.AMBER, 0.55), 2.0, true)
	var no_hit := ""
	if window().has_point(m) and over.is_empty():
		no_hit = SimSiege.can_hit(st, ui.cid, cell(m) * Defs.CELL)
		if no_hit != "":
			col = UiSkin.DEAD
	if window().has_point(m) and over.is_empty():
		var rad := float(UiVenture.rule("CANNON_R", 7.0)) / Defs.CELL * k
		c.draw_circle(m, rad, Color(col, 0.18), true, -1.0, true)
		_ring(c, m, rad, col)
		for u: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			c.draw_line(m + u * 4.0, m + u * (rad + 10.0), UiSkin.BG, 5.0)
			c.draw_line(m + u * 5.0, m + u * (rad + 9.0), col, 2.0)
		var far := roundi((cell(m) * Defs.CELL).distance_to(me()))
		UiSkin.tag(c, m + Vector2(0, rad + 38.0), "%d m" % far if no_hit == "" else ("Out of reach" if no_hit.begins_with("Too far") else "Nobody sees this spot"), col if no_hit == "" else UiSkin.RED)
	# the plate: shells, reload, what a click does
	var w := minf(size.x - 40.0, 600.0)
	var r := Rect2((size.x - w) * 0.5, HEAD + (54.0 if now - _hurt < 3.0 else 10.0), w, 62.0)
	UiSkin.draw_art(c, r, "box")
	UiGlyph.draw(c, "blast", Rect2(r.position + Vector2(12, 10), Vector2(22, 22)), col)
	c.draw_string(UiSkin.font("t"), r.position + Vector2(44, 28), "HEADQUARTERS CANNON", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiSkin.TEXT)
	var say := "Ready"
	var say_col := UiSkin.BONE
	if has < need:
		say = "Needs %d shells" % need
		say_col = UiSkin.RED
	elif ready > 0.0:
		say = "Reloading  %d" % ceili(ready)
		say_col = UiSkin.AMBER
	elif not can:
		say = "Go back to headquarters"
		say_col = UiSkin.RED
	c.draw_string(fo, r.position + Vector2(0, 28), say, HORIZONTAL_ALIGNMENT_RIGHT, w - 14.0, 16, say_col)
	if ready > 0.0 and has >= need:           # the reload as a bar along the bottom
		var full := float(UiVenture.rule("CANNON_RELOAD", 8.0))
		c.draw_rect(Rect2(r.position.x + 10.0, r.end.y - 5.0, (w - 20.0) * clampf(1.0 - ready / full, 0.0, 1.0), 3.0), UiSkin.AMBER)
	var low := "%d shell%s in storage, %d a shot.   Click a called shot or any spot: fire.   Right click or %s: back" % [has, "" if has == 1 else "s", need, UiSkin.key("close")]
	c.draw_string(UiSkin.font(), r.position + Vector2(14, 50), low, HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 14, UiSkin.RED.lightened(0.3) if has < need else UiSkin.DIM)


## 5.12: the plan of the ore depot, on both maps: walls and gate as lines, guns, spawners and the core in their colours, and what was pinged there.
## put: metres -> a spot of this control. cell_: pixels a cell
static func depot(c: Control, ui_: UiRoot, put: Callable, cell_: float) -> void:
	var b := Sim.Raid.base(ui_.state)
	for i in Sim.Raid.PARTS.size():
		if Sim.Raid.inner(i) or not Sim.Raid.alive(b, i):
			continue
		var r := Sim.Raid.rect(b, i)
		var kind := Sim.Raid.kind(i)
		var a: Vector2 = put.call(r.position)
		var box := Rect2(a, r.size / Defs.CELL * cell_)
		var hurt: float = 1.0 - float(b["hp"][i]) / Sim.Raid.HP[kind]
		match kind:
			"wall", "gate", "steel", "blast":
				c.draw_rect(box, (Color("9a8f86") if kind == "wall" else Color("5f5752") if kind == "steel" else UiSkin.AMBER).darkened(hurt * 0.6))
			_:
				var mid_ := box.get_center()
				var rad := maxf(box.size.x * 0.5, 3.0)
				c.draw_circle(mid_, rad + 1.0, UiSkin.BG, true, -1.0, true)
				c.draw_circle(mid_, rad, UiSkin.RED.darkened(hurt * 0.5), true, -1.0, true)
	for m: Dictionary in ui_.venture.marks():
		var p: Vector2 = put.call(m["at"])
		var col := UiSkin.pl_color(ui_.state, int(m.get("pid", 0)))
		var rad := maxf(cell_ * 0.8, 7.0) + 2.0 * sin(Time.get_ticks_msec() / 160.0)
		c.draw_arc(p, rad, 0, TAU, 24, UiSkin.BG, 4.0, true)
		c.draw_arc(p, rad, 0, TAU, 24, col, 2.0, true)
		for u: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			c.draw_line(p + u * (rad - 3.0), p + u * (rad + 4.0), col, 2.0, true)


## The mortar aimed from the map, by whoever stands beside it: what is under the mouse, the shells, and what a click does.
func _draw_mortar(c: Control) -> void:
	var st := ui.state
	var b := Sim.Raid.base(st)
	var why := Sim.Raid.can_aim(st, ui.pid)
	var bid := Sim.Raid.mortar_of(st, ui.cid)
	var col := UiSkin.AMBER if why == "" else UiSkin.DEAD
	if bid != 0:
		c.draw_arc(pixel(Sim.build_pos(st["builds"][bid]) / Defs.CELL), SimSiege.MORTAR_RANGE / Defs.CELL * k, 0, TAU, 72, Color(UiSkin.AMBER, 0.5), 1.5, true)
	var m := get_local_mouse_position()
	var what := ""
	if Rect2(Vector2.ZERO, size).has_point(m) and not b.is_empty():
		var at := cell(m) * Defs.CELL
		var i := Sim.Raid.part_at(b, at)
		if i >= 0:
			at = Sim.Raid.at_of(b, i)
			what = "%s: shells do nothing" % Sim.Raid.NAMES[Sim.Raid.kind(i)] if Sim.Raid.roofed(i) else "%s, about %d shells" % [Sim.Raid.NAMES[Sim.Raid.kind(i)], ceili(float(b["hp"][i]) / SimSiege.SHELL_DMG)]
		var p := pixel(at / Defs.CELL)
		c.draw_circle(p, SimSiege.SHELL_R / Defs.CELL * k, Color(col, 0.18), true, -1.0, true)
		c.draw_arc(p, SimSiege.SHELL_R / Defs.CELL * k, 0, TAU, 40, col, 2.0, true)
		if what != "":
			UiSkin.on_map(c, p + Vector2(0, SimSiege.SHELL_R / Defs.CELL * k + 18.0), what, col.lightened(0.3), 14)
	var w := minf(size.x - 320.0, 600.0)
	var r := Rect2((size.x - w) * 0.5, 12.0, w, 62.0)
	UiSkin.plate(c, r, Color(UiSkin.BG, 0.92), col.darkened(0.2), 9, 2.0)
	UiGlyph.draw(c, "blast", Rect2(r.position + Vector2(12, 10), Vector2(22, 22)), col)
	c.draw_string(UiSkin.font("t"), r.position + Vector2(44, 28), "MORTAR", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiSkin.TEXT)
	c.draw_string(UiSkin.font("b"), r.position + Vector2(0, 28), "Ready" if why == "" else why, HORIZONTAL_ALIGNMENT_RIGHT, w - 14.0, 16, UiSkin.BONE if why == "" else UiSkin.RED)
	c.draw_string(UiSkin.font(), r.position + Vector2(14, 50), "%d shells.   Click a target: %d shells go there.   Right click or %s: back" % [Sim.Raid.shells(st, ui.cid), Sim.Raid.JOB, UiSkin.key("close")], HORIZONTAL_ALIGNMENT_LEFT, w - 28.0, 14, UiSkin.DIM)


func _sign(c: Control, at: Vector2, icon: String, col: Color, name_: String, rad := 12.0) -> void:
	_spots.append([at / Defs.CELL, name_, true])
	var p := pixel(at / Defs.CELL)
	if Rect2(Vector2.ZERO, size).grow(20.0).has_point(p):
		_badge(c, p, icon, col, rad)


## 5.14: the cannon's reach as circles: [middle, metres]
func _reach() -> Array:
	var out := []
	var home: Variant = SimSiege.hq_at(ui.state, ui.cid)
	if home != null:
		out.append([home, SimSiege.CANNON_FAR])
	var camp := Checks.camp_at(ui.state, ui.cid)
	if camp != Vector2.INF:
		out.append([camp, SimSiege.CANNON_CAMP])
	if Sim.Raid.ours(ui.state) and not Sim.Spoils.shut(ui.state):
		out.append([Sim.Raid.middle(ui.state), SimSiege.CANNON_CAMP])
	return out


## 5.14: a called shot on a map: a cross in a ring, in the colour of whoever called it.
static func call_mark(c: Control, p: Vector2, r: float, col: Color, hit := false) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)
	c.draw_circle(p, r, Color(UiSkin.AMBER if hit else UiSkin.BLOOD, 0.45 + 0.2 * beat), true, -1.0, true)
	for e: Array in [[UiSkin.BG, 5.0], [UiSkin.AMBER if hit else col, 2.5]]:
		c.draw_arc(p, r, 0, TAU, 32, e[0], e[1], true)
		for u: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
			c.draw_line(p + u * r * 0.35, p + u * (r + 5.0), e[0], e[1], true)


## A ping on a map: a dot in the player's colour inside a ring that pulses outward, an X in it for a creature and a square for a building.
static func ping_mark(c: Control, p: Vector2, d: Dictionary, r: float) -> void:
	var col: Color = d["color"]
	var beat := fmod(float(d.get("age", 0.0)) * 1.4, 1.0)
	c.draw_arc(p, r * (0.8 + 1.1 * beat), 0, TAU, 28, Color(col, 1.0 - beat), 2.0, true)
	c.draw_circle(p, r * 0.72 + 1.5, UiSkin.BG, true, -1.0, true)
	c.draw_circle(p, r * 0.72, col, true, -1.0, true)
	var e := r * 0.3
	match String(d.get("what", "ground")):
		"foe":
			c.draw_line(p - Vector2(e, e), p + Vector2(e, e), UiSkin.BG, 2.0, true)
			c.draw_line(p + Vector2(-e, e), p + Vector2(e, -e), UiSkin.BG, 2.0, true)
		"build":
			c.draw_rect(Rect2(p - Vector2(e, e), Vector2(e, e) * 2.0), UiSkin.BG, false, 2.0)
		_:
			c.draw_circle(p, e * 0.8, UiSkin.BG, true, -1.0, true)


static func _arrow(c: Control, p: Vector2, dir: float, col: Color, r: float) -> void:
	var u := Vector2.from_angle(dir)
	for s: float in [r + 3.0, r]:
		c.draw_colored_polygon(PackedVector2Array([p + u * s, p + u.rotated(2.45) * s, p - u * s * 0.35, p + u.rotated(-2.45) * s]), UiSkin.BG if s > r else col)
