extends UiW.Shade
## Loaded by name of the file (UiRoot.UiPause), so the game needs no new entry in its list of classes.
## Esc with nothing open: back to work, settings, keys, leave. Alone the world waits while this is open. With friends it never does.
## Leaving in the middle of a siege asks first and says what is lost.

const SIEGE_LOSS := "The siege waits for you, but only from the start of this stage. What you did to the Warden in this stage is lost."      # SimSiege.loaded
const SIEGE_LOSS_GUEST := "You leave your friends in the middle of the siege. Your seat and your gear wait for you."
const FRIENDS_TOO := "The game closes for your friends too."

var ui: UiRoot
var solo := false                      # main.gd sets it: this game stops while the menu is open
var joined := false                    # main.gd sets it: I am a guest in somebody else's game
var _ask := ""                         # "" the menu, "leave" or "quit": the question before leaving a siege
var _box := PanelContainer.new()


func _init(ui_: UiRoot) -> void:
	super()
	ui = ui_
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	visibility_changed.connect(func() -> void:
		if not visible:
			_ask = "")
	fill.call_deferred()


## What leaving right now would cost, or "" when it costs nothing.
func leave_cost() -> String:
	if ui.practice or not ui.together() or ui.state.get("siege", {}).get("phase", "") != "fight":
		return ""
	if joined:
		return SIEGE_LOSS_GUEST
	var friends := 0
	for p: Dictionary in ui.state.get("players", {}).values():
		if p.get("on", false):
			friends += 1
	return SIEGE_LOSS + (" " + FRIENDS_TOO if ui.hosting and friends > 1 else "")


## "Leave the game" on the menu, or the window's close button (quit = true). Asks only when something would be lost.
## True when it asked, so the caller must not leave yet.
func ask(quit := false) -> bool:
	if leave_cost() == "":
		return false
	_ask = "quit" if quit else "leave"
	fill()
	if not visible:
		ui.open_menu()
	return true


func asking() -> bool:
	return visible and _ask != ""


func _leave() -> void:
	if not ask():
		_go()


func _go() -> void:
	var quit := _ask == "quit"
	_ask = ""
	if quit:
		ui.menu_choice.emit("quit", {})
	else:
		ui._title.choose("menu")


func _stay() -> void:
	_ask = ""
	fill()


func fill() -> void:
	for k in _box.get_children():
		_box.remove_child(k)
		k.queue_free()
	if _ask != "" and leave_cost() == "":      # the siege ended while the question stood
		_ask = ""
	if _ask != "":
		_question()
	else:
		_menu()
	_box.reset_size()


func _menu() -> void:
	_box.custom_minimum_size.x = 460 if ui.hosting else 340
	var t := UiSkin.lab("Paused" if solo else "Menu", UiSkin.TEXT, 28)
	t.add_theme_font_override("font", UiSkin.font("t"))
	var line := "The game is paused. Nothing moves until you go back." if solo else "The land keeps moving while this is open." if ui.together() else "The market keeps running, and so do your rivals."
	var v := UiSkin.col([t, UiSkin.para(line, UiSkin.BONE if solo else UiSkin.DIM, 15), UiTitle.gap(4),
		UiW.Btn.new("Back to work", func() -> void: ui.right_click(), "go").big(0, 46),
		UiW.Btn.new("Settings", func() -> void: ui.open_settings("play")).big(0, 46),
		UiW.Btn.new("Keys", func() -> void: ui.open_settings("keys")).big(0, 46),
		UiW.Btn.new("Leave the game", _leave, "bad").big(0, 46)], 10)
	_box.add_child(v)
	if ui.hosting:
		v.add_child(UiSkin.rule())
		v.add_child(UiSkin.lab("Friends join with this code", UiSkin.DIM, 15))
		v.add_child(UiCards.code_row(ui, 24))
		if ui.code_note != "":
			v.add_child(UiSkin.para(ui.code_note, UiSkin.AMBER))
		if ui.together():
			v.add_child(UiSkin.rule())
			v.add_child(spend_row(ui))


## The host's switch: friends must ask before they spend a lot of the shared money.
static func spend_row(ui_: UiRoot) -> Control:
	var rules: Dictionary = ui_.state.get("rules", {})
	var words := UiSkin.col([UiSkin.lab("Ask before big spending", UiSkin.TEXT, 15, true),
		UiSkin.para("Friends need your yes to spend %s or more" % UiSkin.money(float(rules.get("ask_over", 2000))))], 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sw := UiW.Switch.new(bool(rules.get("ask_spend", false)), func(on: bool) -> void: ui_.cmd("rule", {"ask_spend": on}))
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return UiSkin.row([words, sw], 12)


func _question() -> void:
	_box.custom_minimum_size.x = 460
	var quit := _ask == "quit"
	var t := UiSkin.lab("Leave in the middle of the siege?", UiSkin.TEXT, 24)
	t.add_theme_font_override("font", UiSkin.font("t"))
	var cost := UiSkin.para(leave_cost(), UiSkin.AMBER, 16)
	var rest := UiSkin.para("Your company and everything else is saved." if not joined else "", UiSkin.DIM, 15)
	rest.visible = not joined
	var stay := UiW.Btn.new("Stay and fight", _stay, "go").big(0, 50, 18)
	_box.add_child(UiSkin.col([UiSkin.row([UiW.Glyph.new("warn", 24, UiSkin.AMBER), t], 10), cost, rest, UiTitle.gap(4), stay,
		UiW.Btn.new("Close the game anyway" if quit else "Leave anyway", _go, "bad").big(0, 42)], 10))
