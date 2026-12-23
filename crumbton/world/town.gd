class_name Town
extends Node2D
## Builds the fixed parts of the town and connects each spot to the economy.
## Things you can place are in PlacedLayer, and the inside of your home is in HomeRoom.

const SIZE := Vector2i(1536, 900)
const INSIDE := Rect2(455, 200, 114, 86)
const SPOTS := {"field": Vector2(130, 178), "hopper": Vector2(470, 214), "oven": Vector2(512, 198), "market": Vector2(866, 226), "store": Vector2(676, 270)}
const OVENS: Array[Vector2] = [Vector2(512, 210), Vector2(472, 274), Vector2(552, 274)]
const OVEN_SPOTS: Array[Vector2] = [Vector2(512, 216), Vector2(491, 270), Vector2(533, 270)]
const TRACTOR_HOME := Vector2(200, 156)
const STORE := Vector2(676, 288)
const FIND_SPOTS: Array[Vector2] = [Vector2(300, 215), Vector2(345, 235), Vector2(410, 130), Vector2(590, 130), Vector2(745, 150),
	Vector2(985, 220), Vector2(110, 425), Vector2(285, 500), Vector2(575, 480), Vector2(755, 500), Vector2(980, 470), Vector2(30, 200)]

# Colour of the light through the day: [share of the day, colour]
const SKY: Array[Array] = [[0.0, Color("fbe6cf")], [0.1, Color("fff4e2")], [0.55, Color("ffffff")],
	[0.72, Color("ffd9a3")], [0.82, Color("d99a90")], [0.92, Color("6d6aa8")], [1.0, Color("4a4f8c")]]

var player := Player.new()
var placed := PlacedLayer.new(self)
var room := HomeRoom.new(self)
var plan := PlanLayer.new()
var plan_cam := Camera2D.new()
var inside_home := false

var _things := Node2D.new()      # y-sorted: whatever is lower on screen is in front
var _night := ColorRect.new()
var _lights := Node2D.new()
var _bakery := Sprite2D.new()
var _room: Array[Sprite2D] = []  # only seen from inside
var _ovens: Array[Sprite2D] = []
var _mouths: Array[Sprite2D] = []
var _oven_walls := {}
var _tractor := Sprite2D.new()
var _tractor_at := TRACTOR_HOME
var _robots: Array[Sprite2D] = []
var _barn := Sprite2D.new()
var _people: Array[Townsperson] = []
var _sam := Character.new()
var _maya := Character.new()
var _drone := Sprite2D.new()
var _fountain := Sprite2D.new()
var _fountain_wall: StaticBody2D
var _smoke := CPUParticles2D.new()
var _rain := CPUParticles2D.new()
var _piles: Dictionary[String, Sprite2D] = {}
var _sparkles: Array[Sprite2D] = []
var _fences := {}                # land you don't own yet -> the walls and signs around it
var _crates: Dictionary[String, Sprite2D] = {}
var _empty_crate := Art.crate()
var _full_crate := Art.crate("crate_wheat")
var _flour_bin := Art.crate("flour_bin")
var _holding := ""               # what a held sell key is selling


func _ready() -> void:
	var grass := Sprite2D.new()
	grass.texture = Art.picture("ground_grass")
	grass.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	grass.region_enabled = true
	grass.region_rect = Rect2(Vector2.ZERO, SIZE)
	grass.centered = false
	grass.z_index = -3
	grass.modulate = Color("e6ecd8")
	add_child(grass)
	var ground := Sprite2D.new()
	ground.texture = Art.ground(SIZE.x, SIZE.y)
	ground.centered = false
	ground.z_index = -2
	add_child(ground)
	add_child(placed)
	add_child(room)
	_things.y_sort_enabled = true
	add_child(_things)
	add_child(plan)
	plan_cam.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(plan_cam)
	_build_night()
	_build_farm()
	_build_bakery()
	_build_market()
	_build_streets()
	_add_edges()
	_things.add_child(player)
	Game.game_loaded.connect(_on_game_loaded)
	Game.upgraded.connect(func(id: String) -> void:
		_refresh_buildings()
		if Catalog.UPGRADES[id].group == "home":
			placed.sync()
			room.furnish())
	Game.state_changed.connect(_on_state)
	Game.day_ended.connect(func(_r: Dictionary) -> void: _on_new_day())
	_on_game_loaded()


func _on_game_loaded() -> void:
	placed.clear()
	leave_home()
	player.position = Vector2(130, 262)
	player.cam.reset_smoothing.call_deferred()
	Game.eco.sold.connect(_on_delivery_sold)
	Game.eco.cafe_sold.connect(func(p: Dictionary, coins: int) -> void:
		Game.popup.emit("+$%d" % coins, Vector2(p.x, p.y - 70), Art.MINT))
	refresh_town()
	_refresh_buildings()
	room.furnish()


func _on_new_day() -> void:
	_refresh_buildings()
	enter_home()
	player.position = room.bedside()


func enter_home() -> void:
	player.drive(false)
	inside_home = true
	player.indoors = true
	player.position = room.door() - Vector2(0, 14)
	player.facing = "up"
	room.cam.make_current()


func leave_home() -> void:
	inside_home = false
	player.indoors = false
	player.position = placed.my_home() + Vector2(0, 12)
	player.facing = "down"
	player.cam.make_current()
	player.cam.reset_smoothing()


func refresh_town() -> void:
	## Call after placing, moving or removing anything, or buying land.
	placed.sync()
	for piece in Economy.LAND:
		var fenced: bool = _fences.has(piece.id)
		if piece.id in Game.eco.land:
			if fenced:
				for n: Node in _fences[piece.id]:
					n.remove_from_group(&"interactables")
					n.queue_free()
				_fences.erase(piece.id)
		elif not fenced:
			_fences[piece.id] = _for_sale(piece)


func _for_sale(piece: Dictionary) -> Array[Node]:
	var at: Vector2 = {"south": Vector2(660, 582), "east": Vector2(1042, 420), "far": Vector2(1042, 584)}[piece.id]
	var sign_post := prop(Art.picture("b_signpost"), at)
	sign_post.z_index = 21
	return [wall(piece.area), sign_post, spot(at + Vector2(-8, -10), 42, func() -> String:
		if Game.eco.rank < piece.level:
			return "%s: for sale from level %d" % [piece.title, piece.level]
		return "Buy the %s for %s" % [piece.title.to_lower(), Hud.money_text(piece.cost)],
		func() -> bool:
			if Game.eco.buy_land(piece.id):
				Game.toast.emit("%s is yours. Press B to build on it" % piece.title)
				Sfx.play("goal")
				refresh_town()
				Game.save()
			else:
				Sfx.play("no")
			return false)]


func _on_state(state: int) -> void:
	var planning := state == Game.State.BUILD
	if planning and inside_home:
		leave_home()
	if planning != plan.active:
		plan.active = planning
		_rain.visible = not planning
		_night.visible = not planning
		_lights.visible = not planning
		if planning:
			plan_cam.position = player.position
			plan_cam.make_current()
		elif not inside_home:
			player.cam.make_current()
			player.cam.reset_smoothing()


# ---------------------------------------------------------------- building helpers

func prop(texture: Texture2D, at: Vector2) -> Sprite2D:
	## Adds a sprite standing on the ground at that point.
	var s := Sprite2D.new()
	_stand(s, texture, at)
	_things.add_child(s)
	return s


func add_thing(n: Node2D) -> void:
	_things.add_child(n)


func _stand(s: Sprite2D, texture: Texture2D, at: Vector2) -> void:
	s.texture = texture
	s.centered = false
	s.offset = Vector2(-texture.get_width() / 2, -texture.get_height() + 1)
	s.position = at


func wall(r: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.position = r.get_center()
	body.add_child(shape)
	add_child(body)
	return body


func light(at: Vector2, size := 80, color := Color("ffcf7d")) -> PointGlow:
	var g := PointGlow.new(color, size, at)
	_lights.add_child(g)
	return g


func spot(at: Vector2, radius: float, prompt: Callable, action: Callable, repeats := false) -> Interactable:
	var s := Interactable.new(at, radius, repeats)
	s.prompt = prompt
	s.action = action
	add_child(s)
	return s


func storage(spot: Interactable, title: String, store: Callable, goods: Array[String]) -> void:
	## Lets you see what's inside, and press Q to move things in and out.
	spot.contents = func() -> Dictionary: return {"title": title, "store": store.call()}
	spot.look = func() -> void: Game.open_window("storage", {"title": title, "store": store.call(), "goods": goods})


func _add_edges() -> void:
	wall(Rect2(-20, 0, 24, SIZE.y))
	wall(Rect2(SIZE.x - 4, 0, 24, SIZE.y))
	wall(Rect2(0, -20, SIZE.x, 56))
	wall(Rect2(0, SIZE.y - 4, SIZE.x, 24))


func _build_night() -> void:
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_night.material = multiply
	_night.size = SIZE
	_night.z_index = 10
	add_child(_night)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	_lights.z_index = 11
	_lights.child_entered_tree.connect(func(n: Node) -> void: (n as CanvasItem).use_parent_material = true)
	add_child(_lights)
	_rain.amount = 600
	_rain.lifetime = 0.6
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(280, 150)
	_rain.direction = Vector2(-0.2, 1)
	_rain.spread = 0.0
	_rain.initial_velocity_min = 260.0
	_rain.initial_velocity_max = 300.0
	_rain.color = Color(0.75, 0.87, 1.0, 0.55)
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 2.0
	_rain.z_index = 12
	add_child(_rain)


# ---------------------------------------------------------------- the farm

func _build_farm() -> void:
	var soil := Art.soil()
	for i in Economy.FIELD_PLOTS * (Economy.MOST_FIELDS + 1):
		var at := Game.eco.plot_position(i)
		if i >= Economy.FIELD_PLOTS:
			_things.add_child(FarmPlot.new(i, at))
			continue
		var bed := Sprite2D.new()
		bed.texture = soil
		bed.position = at + Vector2(0, -9)
		bed.z_index = -1
		bed.set_meta(&"plot", i)
		bed.add_to_group(&"beds")
		add_child(bed)
		_things.add_child(FarmPlot.new(i, at))
	_things.add_child(_barn)
	wall(Rect2(62, 90, 88, 34))
	light(Vector2(106, 78), 60)
	_crates["farm"] = prop(Art.crate(), Vector2(238, 292))
	wall(Rect2(227, 283, 22, 8))
	_things.add_child(_tractor)
	spot(TRACTOR_HOME + Vector2(0, 4), 30, func() -> String:
		return "Drive the %s" % ("combine" if Game.eco.up.tractor > 1 else "tractor") if Game.eco.up.tractor > 0 and not player.driving else "",
		func() -> bool:
			player.drive(true)
			return false).add_to_group(&"tractor_spot")
	player.worked_field.connect(_machine_work)
	player.got_off.connect(func() -> void: _tractor_at = player.position + Vector2(0, -2))
	for body: Character in [_sam, _maya]:
		body.collision_layer = 0
		body.collision_mask = 0
	_sam.look = Art.PEOPLE[3]
	_sam.extra = "straw"
	_sam.who = "sam"
	_sam.position = Vector2(60, 180)
	_things.add_child(_sam)
	_drone.texture = Art.drone()
	_drone.z_index = 3
	add_child(_drone)

	var field := Interactable.new(Vector2.ZERO, 0.0, true)
	field.steps_aside = true
	field.prompt = _field_prompt
	field.action = _work_field
	add_child(field)
	field.add_to_group(&"field_spot")
	storage(spot(Vector2(238, 296), 30, _farm_crate_prompt, _use_farm_crate),
		"Farm crate", func() -> Dictionary: return Game.eco.farm_stock, Economy.CROPS)


func _plots_near_player(most: int) -> Array[int]:
	## The closest plots in reach that have something to do.
	var e := Game.eco
	var reach := 26.0 + e.stat("reach")
	var found: Array[int] = []
	for i in e.my_plots():
		if e.plots[i] >= 0.0 and e.plots[i] < 1.0:
			continue
		if player.position.distance_to(Game.eco.plot_position(i) + Vector2(0, -6)) < reach:
			found.append(i)
	found.sort_custom(func(p: int, q: int) -> bool:
		return player.position.distance_squared_to(Game.eco.plot_position(p)) < player.position.distance_squared_to(Game.eco.plot_position(q)))
	return found.slice(0, most)


func _field_prompt() -> String:
	var near := _plots_near_player(1)
	if near.is_empty():
		return ""
	var i := near[0]
	if Game.eco.plots[i] < 0.0:
		return "Plant %s (hold)" % Catalog.GOODS[Game.eco.plot_plan[i] if Game.eco.plot_plan[i] != "" else Game.eco.seed_choice].title.to_lower()
	return "Harvest (hold)" if Game.eco.bag_room(Game.eco.plot_crop[i]) > 0 else "Your backpack is full"


func _machine_work() -> void:
	## The tractor harvests and replants everything it drives over. The crops go straight to the farm crate.
	var e := Game.eco
	var reach := Vector2(40, 30) if e.up.tractor > 1 else Vector2(22, 18)
	for i in e.my_plots():
		var off := (e.plot_position(i) + Vector2(0, -8) - player.position - Vector2(0, -8)).abs()
		if off.x < reach.x and off.y < reach.y and (e.plots[i] >= 1.0 or e.plots[i] < 0.0):
			var n := e.work_plot(i, false)
			if n > 0:
				Game.popup.emit("+%d" % n, e.plot_position(i) + Vector2(0, -20), Art.HONEY)
				Sfx.play("pick")


func _work_field() -> bool:
	var worked := false
	for i in _plots_near_player(1 + int(Game.eco.stat("multi"))):
		var n := Game.eco.work_plot(i, true)
		if n > 0:
			Game.popup.emit("+%d" % n, Game.eco.plot_position(i) + Vector2(0, -20), Art.HONEY)
			Sfx.play("pick")
		elif n == 0:
			Sfx.play("drop")
		worked = worked or n >= 0
	if not worked:
		Sfx.play("no")
	return worked


func carrying(goods: Array[String]) -> int:
	var n := 0
	for g in goods:
		n += Game.eco.bag[g]
	return n


func store_all(goods: Array[String], store: Dictionary, at: Vector2) -> bool:
	var n := 0
	for g in goods:
		n += Game.eco.move(g, Game.eco.bag, store)
	if n > 0:
		Game.popup.emit("-%d" % n, at, Art.HONEY)
	Sfx.play("drop" if n > 0 else "no")
	return n > 0


func take_all(goods: Array[String], store: Dictionary, at: Vector2) -> bool:
	var n := 0
	for g in goods:
		n += Game.eco.move(g, store, Game.eco.bag)
	if n > 0:
		Game.popup.emit("+%d" % n, at, Color.WHITE)
	else:
		Game.toast.emit("Your backpack is full")
	Sfx.play("pick" if n > 0 else "no")
	return n > 0


func _farm_crate_prompt() -> String:
	if carrying(Economy.CROPS) > 0:
		return "Store %d crops" % carrying(Economy.CROPS)
	return "Take crops" if Economy.count(Game.eco.farm_stock) > 0 else ""


func _use_farm_crate() -> bool:
	if carrying(Economy.CROPS) > 0:
		return store_all(Economy.CROPS, Game.eco.farm_stock, Vector2(238, 262))
	return take_all(Economy.CROPS, Game.eco.farm_stock, Vector2(238, 262))


# ---------------------------------------------------------------- the bakery

func _build_bakery() -> void:
	wall(Rect2(449, 168, 126, 30))
	wall(Rect2(449, 168, 6, 120))
	wall(Rect2(569, 168, 6, 120))
	wall(Rect2(449, 282, 51, 6))
	wall(Rect2(524, 282, 51, 6))
	var room := Sprite2D.new()
	_stand(room, Art.bakery_room(), Vector2(512, 287))
	room.z_index = -1
	add_child(room)
	_room = [room, prop(Art.low_wall(51), Vector2(474, 288)), prop(Art.low_wall(51), Vector2(549, 288))]
	for k in 3:
		_ovens.append(Sprite2D.new())
		_mouths.append(Sprite2D.new())
		_things.add_child(_ovens[k])
		_things.add_child(_mouths[k])
		var o := spot(OVEN_SPOTS[k], 22 if k == 0 else 17, _oven_prompt.bind(k), _use_oven.bind(k))
		o.look = func() -> void: Game.open_window("ovens")
		o.look_text = "Choose what each oven bakes"
	_crates["hopper"] = prop(Art.crate(), Vector2(470, 222))
	wall(Rect2(458, 200, 24, 18))
	prop(Art.crate("shelf"), Vector2(551, 222))
	wall(Rect2(542, 200, 24, 18))
	for g: String in ["bread", "cake"]:
		_piles[g] = prop(Art.good_icon(g), Vector2(544 if g == "bread" else 558, 223))
		_piles[g].offset.y -= 17
	wall(Rect2(492, 196, 40, 12))
	_maya.look = Art.PEOPLE[4]
	_maya.extra = "chef"
	_maya.who = "maya"
	_maya.position = Vector2(532, 238)
	_things.add_child(_maya)
	_things.add_child(_bakery)
	_smoke.position = Vector2(553, 148)
	_smoke.amount = 14
	_smoke.lifetime = 2.6
	_smoke.direction = Vector2(0.3, -1)
	_smoke.gravity = Vector2(6, -8)
	_smoke.initial_velocity_min = 8.0
	_smoke.initial_velocity_max = 14.0
	_smoke.scale_amount_min = 3.0
	_smoke.scale_amount_max = 6.0
	_smoke.color = Color(0.95, 0.93, 0.9, 0.5)
	_smoke.z_index = 5
	add_child(_smoke)
	light(Vector2(476, 266), 80)
	light(Vector2(548, 266), 80)

	storage(spot(Vector2(470, 228), 20,
		func() -> String: return "Drop off %d crops" % carrying(Economy.CROPS) if carrying(Economy.CROPS) > 0 else "",
		func() -> bool: return store_all(Economy.CROPS, Game.eco.pantry, Vector2(470, 196))),
		"Bakery pantry", func() -> Dictionary: return Game.eco.pantry, Economy.CROPS)
	storage(spot(Vector2(554, 228), 20,
		func() -> String: return "Take baked goods" if Economy.count(Game.eco.shelf) > 0 else "",
		func() -> bool: return take_all(Economy.BAKED, Game.eco.shelf, Vector2(554, 196))),
		"Bakery shelf", func() -> Dictionary: return Game.eco.shelf, Economy.BAKED)


func _all_crops() -> Dictionary:
	## Crops in the pantry and your backpack together, since the oven uses both.
	var have := {}
	for g in Economy.CROPS:
		have[g] = Game.eco.pantry[g] + Game.eco.bag[g]
	return have


func recipe_text(g: String) -> String:
	var parts: Array[String] = []
	var needs := Catalog.GOODS[g].ingredients
	for i: String in needs:
		parts.append("%d %s" % [needs[i], i])
	return " + ".join(parts)


func _oven_prompt(k: int) -> String:
	var e := Game.eco
	if k >= e.oven_total():
		return ""
	var o: Dictionary = e.ovens[k]
	if o.good != "":
		return "Baking %d %s, %ds left" % [o.n, o.good, ceili(o.left)] if o.left > 0.0 else "Take out %d %s" % [o.n, o.good]
	var swap := "   [R] next recipe" if e.unlocked_goods(Economy.BAKED).size() > 1 else ""
	var g := e.recipe_for(k)
	var n := e.batch_with(g, _all_crops())
	if n == 0:
		return "Each %s needs %s%s" % [g, recipe_text(g), swap]
	return "Bake %d %s (%s each)%s" % [n, g, recipe_text(g), swap]


func _use_oven(k: int) -> bool:
	var e := Game.eco
	var o: Dictionary = e.ovens[k]
	if o.good != "":
		if o.left > 0.0:
			return false
		var good: String = o.good
		var before: int = e.shelf[good]
		var got := e.empty_oven(k, true)
		Game.popup.emit("+%d %s" % [got, good], OVENS[k] + Vector2(0, -30), Color.WHITE)
		if e.shelf[good] > before:
			Game.toast.emit("Your backpack is full, so the rest went on the shelf")
		Sfx.play("pick")
		return true
	# Top the pantry up from your backpack, but only with what this batch needs
	var g := e.recipe_for(k)
	var n := e.batch_with(g, _all_crops())
	var needs := Catalog.GOODS[g].ingredients
	for i: String in needs:
		e.move(i, e.bag, e.pantry, maxi(0, n * needs[i] - e.pantry[i]))
	var started := e.start_oven(k, g) > 0
	Sfx.play("drop" if started else "no")
	return started


func _unhandled_input(event: InputEvent) -> void:
	var e := Game.eco
	if event.is_action_pressed(&"switch_recipe"):
		for k in e.oven_total():
			if player.position.distance_to(OVEN_SPOTS[k]) < 24.0:
				e.next_recipe(k)
				return
	elif event.is_action_pressed(&"next_seed"):
		var can := e.unlocked_goods(Economy.CROPS)
		if can.size() == 1:
			Game.toast.emit("You can grow strawberries from level 2")
		e.seed_choice = can[(can.find(e.seed_choice) + 1) % can.size()]


# ---------------------------------------------------------------- the market

func _build_market() -> void:
	prop(Art.stall(), Vector2(866, 222))
	wall(Rect2(820, 200, 92, 20))
	light(Vector2(866, 190), 130, Color("ffb86b"))
	var i := 0
	for g: String in ["wheat", "bread", "tart", "pizza"]:
		var s := prop(Art.good_icon(g), Vector2(836 + i * 20, 223))
		s.offset.y -= 20
		i += 1
	_fountain.visible = false
	_things.add_child(_fountain)
	var trader := Character.new()
	trader.look = Art.PEOPLE[5]
	trader.who = "trader"
	trader.position = Vector2(866, 217)
	trader.collision_layer = 0
	_things.add_child(trader)
	var market := spot(Vector2(866, 228), 48, _market_prompt, _sell, true)
	market.contents = func() -> Dictionary: return {"title": "Market stall", "store": Game.eco.market_stock}
	market.look = func() -> void: Game.open_window("market")


func _market_prompt() -> String:
	var g := Game.selling()
	if g == "":
		return "" if Economy.count(Game.eco.bag) == 0 else "That's promised to a neighbor. Press Q to sell it anyway"
	return "Sell %s for $%d (hold)" % [Catalog.GOODS[g].title.to_lower(), Game.eco.coins_for(g)]


func _sell() -> bool:
	if Input.is_action_just_pressed(&"interact"):
		_holding = Game.selling()
	# Holding the key only sells one kind, so you don't sell your crops by accident.
	if _holding == "" or Game.eco.bag[_holding] == 0 or (Game.selected == "" and Game.is_promised(_holding)):
		return false
	Game.eco.bag[_holding] -= 1
	var coins := Game.eco.sell_one(_holding)
	Game.popup.emit("+$%d" % coins, Vector2(866 + randf_range(-16, 16), 186), Art.MINT)
	Sfx.play("coin")
	return true


func _on_delivery_sold(good: String, coins: int) -> void:
	Game.popup.emit("+$%d" % coins, Vector2(818 + Economy.GOODS.find(good) * 8, 176), Art.MINT)


# ---------------------------------------------------------------- streets and houses

func _build_store() -> void:
	prop(Art.store_front(), STORE)
	wall(Rect2(STORE.x - 63, 210, 126, 77))
	light(STORE + Vector2(-36, -23), 80)
	light(STORE + Vector2(36, -23), 80)
	var keeper := Character.new()
	keeper.look = Art.PEOPLE[4]
	keeper.who = "shopkeeper"
	keeper.position = STORE + Vector2(-26, 6)
	keeper.collision_layer = 0
	_things.add_child(keeper)
	spot(STORE + Vector2(0, 8), 26, func() -> String: return "Shop at the general store",
		func() -> bool:
			Game.open_window("store")
			return false)


func _build_finds() -> void:
	var star := Art.sparkle()
	for i in FIND_SPOTS.size():
		var s := prop(star, FIND_SPOTS[i])
		_sparkles.append(s)
		spot(FIND_SPOTS[i], 24, func() -> String: return "Pick up what's shining" if i in Game.eco.finds else "",
			func() -> bool:
				var coins := Game.eco.take_find(i)
				Game.popup.emit("+$%d" % coins, FIND_SPOTS[i] + Vector2(0, -16), Art.MINT)
				Sfx.play("coin")
				return true)


func _build_streets() -> void:
	_build_store()
	_build_finds()
	wall(Rect2(645, 446, 90, 46))
	var lamp := Art.lamp()
	for x in [40, 180, 330, 420, 620, 730, 960, 1120, 1280, 1440]:
		prop(lamp, Vector2(x, 318))
		light(Vector2(x, 277), 100)
	for kind: String in ["truck", "van"]:
		var v := VehicleSprite.new(kind)
		v.position.y = 338
		_things.add_child(v)
		_lights.add_child(v.headlight)


func _refresh_buildings() -> void:
	var e := Game.eco
	var solar: bool = e.up.solar > 0
	_stand(_barn, Art.barn(e.up.farm_auto, solar), Vector2(106, 125))
	_stand(_bakery, Art.bakery_front(e.up.shop, solar), Vector2(512, 289))
	for k in 3:
		var there := k < e.oven_total()
		_ovens[k].set_meta(&"there", there)
		_stand(_ovens[k], Art.oven(e.up.oven if k == 0 else 0, e.up.bake_auto), OVENS[k])
		_stand(_mouths[k], Art.oven_mouth(false, e.up.oven if k == 0 else 0, e.up.bake_auto >= 2), OVENS[k] + Vector2(0, 0.5))
		if k > 0 and there and not _oven_walls.has(k):
			_oven_walls[k] = wall(Rect2(OVENS[k] - Vector2(16, 12), Vector2(32, 12)))
	if e.up.tractor > 0:
		_stand(_tractor, Art.picture("combine" if e.up.tractor > 1 else "tractor"), _tractor_at)
	for bed in get_tree().get_nodes_in_group(&"beds"):
		(bed as Sprite2D).visible = bed.get_meta(&"plot") in e.my_plots()
	while _people.size() < clampi(e.pop / 8, 4, 26):
		var p := Townsperson.new(_people.size())
		_people.append(p)
		_things.add_child(p)
	if e.up.fountain > 0 and _fountain_wall == null:
		_stand(_fountain, Art.fountain(), Vector2(800, 280))
		_fountain.visible = true
		_fountain_wall = wall(Rect2(774, 262, 52, 16))


# ---------------------------------------------------------------- every frame

static func sky(share: float) -> Color:
	for i in range(1, SKY.size()):
		if share <= SKY[i][0]:
			var a := SKY[i - 1]
			return (a[1] as Color).lerp(SKY[i][1], (share - a[0]) / (SKY[i][0] - a[0]))
	return SKY[-1][1]


func target_position(target: String) -> Vector2:
	## Where the goal arrow should point.
	if inside_home:
		return Vector2.ZERO
	if target == "order":
		return Vector2.ZERO if Game.eco.orders.is_empty() else placed.home_at(int(Game.eco.orders[0].house)) + Vector2(0, -76)
	if target == "home":
		return placed.my_home() + Vector2(0, -84)
	return SPOTS.get(target, Vector2.ZERO)


func _process(delta: float) -> void:
	var e := Game.eco
	var share := e.clock / Economy.DAY_LENGTH
	var ev := e.active_event()
	var raining: bool = ev != null and ev.growth_multiplier > 1.0
	_night.color = sky(share) * (Color("c3cfe0") if raining else Color.WHITE)
	_lights.modulate.a = smoothstep(0.72, 0.9, share) * 0.85
	_rain.emitting = raining and not inside_home
	_rain.position = player.position + Vector2(20, -60)

	for spot in get_tree().get_nodes_in_group(&"field_spot"):
		var s := spot as Interactable
		s.position = player.position
		s.radius = 14.0 if not inside_home and not player.driving and _near_field() else 0.0

	# Look inside the bakery when you walk in
	var inside := INSIDE.has_point(player.position)
	_bakery.modulate.a = move_toward(_bakery.modulate.a, 0.0 if inside else 1.0, delta * 5.0)
	for part in _room:
		part.visible = _bakery.modulate.a < 1.0
	_smoke.emitting = e.ovens.any(func(o: Dictionary) -> bool: return o.left > 0.0)
	var flicker := Color.WHITE.lerp(Color("ffe0b0"), 0.5 + 0.5 * sin(Time.get_ticks_msec() / 130.0))
	for k in 3:
		var o: Dictionary = e.ovens[k]
		var hot: bool = o.left > 0.0
		_ovens[k].visible = _bakery.modulate.a < 1.0 and k < e.oven_total()
		_mouths[k].visible = _ovens[k].visible and o.good != ""
		if _mouths[k].visible and (not _mouths[k].has_meta(&"hot") or _mouths[k].get_meta(&"hot") != hot):
			_mouths[k].set_meta(&"hot", hot)
			_mouths[k].texture = Art.oven_mouth(not hot, e.up.oven if k == 0 else 0, e.up.bake_auto >= 2)
		_mouths[k].modulate = flicker if hot else Color.WHITE
	_tractor.visible = e.up.tractor > 0 and not player.driving
	_tractor.position = _tractor_at
	for t in get_tree().get_nodes_in_group(&"tractor_spot"):
		(t as Interactable).position = _tractor_at + Vector2(0, 4)
	_fill(_crates["farm"], _full_crate if Economy.count(e.farm_stock) > 0 else _empty_crate)
	_fill(_crates["hopper"], _flour_bin if Economy.count(e.pantry) > 0 else _empty_crate)
	_piles["bread"].visible = e.shelf.bread > 0
	_piles["cake"].visible = e.shelf.cake + e.shelf.tart + e.shelf.pie > 0
	for i in _sparkles.size():
		_sparkles[i].visible = i in e.finds
		_sparkles[i].modulate.a = 0.65 + 0.35 * sin(Time.get_ticks_msec() / 220.0 + i)
	_maya.visible = e.up.bake_auto > 0 and e.workers_paid
	_move_farm_worker(delta)


func _near_field() -> bool:
	if Rect2(36, 160, 190, 136).has_point(player.position):
		return true
	for p: Dictionary in Game.eco.placed:
		if p.has("field") and Rect2(p.x - 96, p.y - 116, 192, 130).has_point(player.position):
			return true
	return false


func _fill(crate: Sprite2D, texture: Texture2D) -> void:
	if crate.texture != texture:
		_stand(crate, texture, crate.position)


func _move_farm_worker(delta: float) -> void:
	var e := Game.eco
	_sam.visible = e.up.farm_auto == 1 and e.workers_paid
	_drone.visible = e.up.farm_auto == 2 and e.workers_paid
	var crew: int = 1 + e.placed.filter(func(p: Dictionary) -> bool: return p.has("field")).size() if e.up.farm_auto >= 3 and e.workers_paid else 0
	while _robots.size() < crew:
		var bot := prop(Art.picture("robot"), Vector2(120, 170))
		_robots.append(bot)
	for f in _robots.size():
		_robots[f].visible = f < crew
		if f < crew and e.hands.has(f):
			var to := e.plot_position(e.hands[f]) + Vector2(0, 3)
			if _robots[f].position.distance_to(to) > 260.0:
				_robots[f].position = to
			_robots[f].flip_h = to.x < _robots[f].position.x - 1.0
			_robots[f].position = _robots[f].position.move_toward(to, 110.0 * delta)
	var goal := Game.eco.plot_position(e.hand_plot)
	if _sam.visible:
		var before := _sam.position
		_sam.position = _sam.position.move_toward(goal + Vector2(0, 4), 60.0 * delta)
		_sam.animate((_sam.position - before) / maxf(delta, 0.001), delta)
	elif _drone.visible:
		var hover := goal + Vector2(0, -30 + sin(Time.get_ticks_msec() / 250.0) * 2.0)
		_drone.position = _drone.position.lerp(hover, minf(1.0, delta * 6.0))
