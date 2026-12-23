extends Node
## Holds the running game and tells everyone else when something changes.

signal state_changed(state: State)
signal game_loaded
signal day_ended(report: Dictionary)
signal upgraded(id: String)
signal popup(text: String, world_position: Vector2, color: Color)
signal toast(text: String)
signal goal_reached(text: String)
## Asks the menus to open a window: "storage", "market", "store" or "backpack".
signal window_wanted(kind: String, info: Dictionary)

enum State { MENU, PLAYING, PHONE, SUMMARY, PERK, WINDOW, BUILD, ROUTES, RAID }

const AUTOSAVE_EVERY := 15.0
const TEST_MONEY := 999999
const TEST_LEVEL := 15

var state: State = State.MENU
var eco := Economy.new()
## The kind of thing you have selected in your backpack, or "" for whatever is worth most.
var selected := ""

## When play last resumed, so the key that closed a window doesn't also use something.
var resumed_at := 0
## Which phone tab to open next, or -1 for the last one used.
var phone_tab := -1
## Which world view tab to open next, or "" for the last one used.
var build_tab := ""
## The break-in that is about to start: a town id, "home" or "hq".
var raid_target := ""

var _autosave := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true


func _process(delta: float) -> void:
	if eco.testing:
		eco.money = TEST_MONEY
	if state != State.PLAYING and state != State.ROUTES:
		return
	if eco.picks_waiting > 0 and state == State.PLAYING:
		set_state(State.PERK)
		return
	if eco.step(delta):
		finish_day()
		return
	_check_goals()
	if selected != "" and eco.bag[selected] == 0:
		selected = ""
	_autosave += delta
	if _autosave > AUTOSAVE_EVERY:
		save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state != State.MENU:
		save()


func set_state(new_state: State) -> void:
	state = new_state
	get_tree().paused = state != State.PLAYING and state != State.RAID
	resumed_at = Time.get_ticks_msec()
	state_changed.emit(state)


func open_window(kind: String, info := {}) -> void:
	set_state(State.WINDOW)
	window_wanted.emit(kind, info)


func open_phone(tab: int) -> void:
	phone_tab = tab
	set_state(State.PHONE)


func open_build(tab: String) -> void:
	build_tab = tab
	set_state(State.BUILD)


func open_raid(id: String) -> void:
	eco.empire.start_raid(id, eco)
	raid_target = id
	set_state(State.RAID)


func start(load_save: bool) -> void:
	eco = Economy.new()
	selected = ""
	if load_save:
		var data := Saves.read()
		if not data.is_empty():
			Saves.keep_old(data)
			eco.from_dict(data)
			while eco.goal < Goals.LIST.size() and Goals.is_done(eco.goal, eco):
				eco.goal += 1
	eco.leveled_up.connect(func(level: int) -> void:
		toast.emit("Level %d!" % level)
		Sfx.play("goal"))
	eco.empire_news.connect(func(text: String) -> void: toast.emit(text))
	game_loaded.emit()
	set_state(State.PLAYING)


func start_test() -> void:
	## A separate game with everything unlocked. It has its own save file, so your real one is never touched.
	Saves.path = Saves.TEST_PATH
	start(Saves.has_save())
	eco.testing = true
	eco.rank = maxi(eco.rank, TEST_LEVEL)
	eco.money = TEST_MONEY
	save()


func save() -> void:
	_autosave = 0.0
	Saves.write(eco.to_dict())


func finish_day() -> void:
	var report := eco.end_day()
	save()
	set_state(State.SUMMARY)
	day_ended.emit(report)


func buy(id: String) -> bool:
	if not eco.buy(id):
		return false
	upgraded.emit(id)
	_check_goals()
	save()
	return true


func pick_perk(id: String) -> void:
	eco.pick_perk(id)
	save()
	Sfx.play("buy")
	set_state(State.PERK if eco.picks_waiting > 0 else State.PLAYING)


func selling() -> String:
	## What you'd sell right now.
	if selected != "" and eco.bag[selected] > 0:
		return selected
	var best := ""
	for g in Economy.GOODS:
		if eco.bag[g] > 0 and not is_promised(g) and (best == "" or eco.price(g) > eco.price(best)):
			best = g
	return best


func is_promised(g: String) -> bool:
	## True when all you're carrying is needed for an order, so it isn't sold by accident.
	var needed := 0
	for o: Dictionary in eco.orders:
		if o.good == g:
			needed += int(o.n)
	return needed > 0 and eco.bag[g] <= needed


func _check_goals() -> void:
	while eco.goal < Goals.LIST.size() and Goals.is_done(eco.goal, eco):
		goal_reached.emit(Goals.LIST[eco.goal].text)
		eco.goal += 1
