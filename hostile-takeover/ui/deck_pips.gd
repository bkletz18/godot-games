class_name UiDeckPips
extends Control
## The cards on your moves while you fight: a small picture for each move that has a stack, dark while it rests, lit up when it goes off.

const PIC := Vector2(30, 40)
var ui: UiRoot
var _pics := {}
var _rest := {}                        # move -> [when it went off, seconds of rest]


func _init(ui_: UiRoot) -> void:
	ui = ui_
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)


func event(e: Dictionary) -> void:
	if e.get("kind", "") == "card" and e.get("what", "") == "use" and int(e.get("cid", 0)) == ui.pid:
		_rest[e.get("slot", "")] = [Time.get_ticks_msec() / 1000.0, float(e.get("rest", 0.0))]


## Held on to: a picture nobody holds is gone before it is drawn
func _art(id: String) -> Texture2D:
	if not _pics.has(id):
		_pics[id] = load(UiCard.DIR + "art/%s.webp" % id)
	return _pics[id]


func _process(_d: float) -> void:
	visible = ui._hud.visible and ui.together() and not ui._panels["cards"].visible and not ui._map.visible and not Deck.of(ui.my()).get("on", {}).is_empty()
	if visible:
		position = Vector2(24, ui.size.y - 134.0 - PIC.y)
		queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var x := 0.0
	for s: String in Deck.SLOTS:
		var on := Deck.stack(ui.my(), s)
		if on.is_empty():
			continue
		var r := Rect2(Vector2(x, 0), PIC)
		var went: Array = _rest.get(s, [-99.0, 0.0])
		var age: float = now - went[0]
		var left := clampf(1.0 - age / maxf(went[1], 0.01), 0.0, 1.0)
		var lit := clampf(1.0 - age / 0.35, 0.0, 1.0)
		r = r.grow(4.0 * lit)
		var tier := 0
		for k: Dictionary in on:
			tier = maxi(tier, Deck.tier(k.id))
		for i in on.size() - 1:            # the boosters, as edges behind it
			draw_rect(Rect2(r.position + Vector2(3, -3) * (on.size() - 1 - i), r.size), Deck.COLORS[Deck.tier(on[on.size() - 1 - i].id)].darkened(0.45))
		draw_rect(r.grow(1.5), Deck.COLORS[tier].lerp(Color.WHITE, lit))
		draw_texture_rect_region(_art(on[0].id), r, Rect2(60, 60, 360, 480))
		if left > 0.0:
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * left)), Color(0.03, 0.02, 0.02, 0.72))
		if lit > 0.0:
			draw_rect(r, Color(1.0, 0.95, 0.8, lit * 0.6))
		draw_string_outline(UiSkin.font("b"), Vector2(x - 6, PIC.y + 14), Deck.SLOT[s].title, HORIZONTAL_ALIGNMENT_CENTER, PIC.x + 12, 11, 4, Color(0, 0, 0, 0.8))
		draw_string(UiSkin.font("b"), Vector2(x - 6, PIC.y + 14), Deck.SLOT[s].title, HORIZONTAL_ALIGNMENT_CENTER, PIC.x + 12, 11, UiSkin.TEXT)
		x += PIC.x + 20.0
