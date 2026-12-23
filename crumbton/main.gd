extends Control
## Puts the pixel-art town in a low-resolution view and the menus on top at full resolution.

const PIXEL_SIZE := 3            # each game pixel is this many screen pixels

var town := Town.new()
var pixel := PIXEL_SIZE

var _view := SubViewport.new()
var _box := SubViewportContainer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.set_default_clear_color(Color("22332f"))
	_box.stretch = true
	_box.stretch_shrink = PIXEL_SIZE
	_box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_box)
	_view.snap_2d_transforms_to_pixel = true
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_box.add_child(_view)
	town.process_mode = Node.PROCESS_MODE_PAUSABLE
	_view.add_child(town)
	var raid := Raid.new()
	_view.add_child(raid)

	var hud := Hud.new()
	hud.town = town
	hud.to_screen = to_screen
	add_child(hud)
	var popups := PopupPool.new()
	popups.to_screen = to_screen
	add_child(popups)
	var build := BuildView.new()
	build.town = town
	build.to_world = to_world
	add_child(build)
	add_child(RoutesView.new())
	var raid_hud := RaidHud.new()
	raid_hud.raid = raid
	raid_hud.town = town
	raid_hud.to_world = to_world
	add_child(raid_hud)
	add_child(Phone.new())
	add_child(DaySummary.new())
	add_child(PerkPicker.new())
	add_child(Windows.new())
	add_child(TitleScreen.new())
	Saves.save_failed.connect(hud.show_toast)
	Game.state_changed.connect(func(s: int) -> void:
		pixel = 1 if s == Game.State.BUILD else PIXEL_SIZE
		_box.stretch_shrink = pixel)


func to_screen(at: Vector2) -> Vector2:
	return (_view.canvas_transform * at) * float(pixel)


func to_world(at: Vector2) -> Vector2:
	return _view.canvas_transform.affine_inverse() * (at / float(pixel))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"phone"):
		if Game.state == Game.State.PLAYING:
			Game.set_state(Game.State.PHONE)
		elif Game.state == Game.State.PHONE:
			Game.set_state(Game.State.PLAYING)
	elif event.is_action_pressed(&"close") and Game.state == Game.State.PHONE:
		Game.set_state(Game.State.PLAYING)
	elif event.is_action_pressed(&"build") and Game.state == Game.State.PLAYING:
		Game.set_state(Game.State.BUILD)
	elif event.is_action_pressed(&"routes") and Game.state == Game.State.PLAYING:
		Game.set_state(Game.State.ROUTES)
	elif event.is_action_pressed(&"plan_farm") and Game.state == Game.State.PLAYING:
		Game.open_build("farm")
	elif event.is_action_pressed(&"inventory") and Game.state == Game.State.PLAYING:
		Game.open_window("backpack")
	elif event.is_action_pressed(&"mute"):
		Sfx.enabled = not Sfx.enabled
		Game.toast.emit("Sound on" if Sfx.enabled else "Sound off")
	elif event.is_action_pressed(&"fullscreen"):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
