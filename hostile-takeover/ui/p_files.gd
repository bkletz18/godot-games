extends UiPanel
## The company files (sim/files.gd): the list with where each one is, and the page you picked under it. No class_name on purpose, like ui/fresh.gd.

var pick := ""


func opened() -> void:
	var got := Sim.Files.found(ui.state)
	pick = got[-1] if not got.is_empty() else ""


func sig() -> String:
	var s := pick + str(Sim.Files.found(ui.state)) + str(Sim.Files.locked(ui.state))
	for id: String in Sim.Files.ALL:
		s += "1" if Sim.Files.moved(ui.state, id) else "0"
	return s


func build() -> void:
	head("mail", "Company files")
	var got := Sim.Files.found(ui.state)
	if not Sim.Files.on(ui.state):
		empty("mail", "There are no company files in this game.")
		return
	var need := Sim.Files.NEED - got.size()
	if Sim.Files.locked(ui.state):
		body.add_child(note("locked", "The Warden's lair is sealed. Any %d of the %d files open it: %d to go." % [Sim.Files.NEED, Sim.Files.MOST, need], UiSkin.AMBER))
	else:
		body.add_child(note("ok", "You have the whole story." if got.size() >= Sim.Files.MOST else "The way to the Warden is open. The other files are only for the story.", UiSkin.BONE))
	for id: String in Sim.Files.ALL:
		_line(id, id in got)
	if pick in got:
		_page(pick)


func _line(id: String, have: bool) -> void:
	var f: Dictionary = Sim.Files.ALL[id]
	var words := UiSkin.col([UiSkin.grow(f.title if have else "Not found yet", UiSkin.TEXT if have else UiSkin.DIM, 15, true),
		UiSkin.para("%s, %s" % [f.sort, f.from] if have else Sim.Files.where(ui.state, id), UiSkin.DIM, 14)], 1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UiW.Line.new([UiW.Glyph.new("mail" if have else "locked", 22, UiSkin.BONE if have else UiSkin.DEAD), words], func() -> void:
		if have:
			pick = id
			_redo_soon(), 8, 4)
	l.on = have and pick == id
	body.add_child(l)


func _page(id: String) -> void:
	var f: Dictionary = Sim.Files.ALL[id]
	foot.add_child(UiSkin.paper([UiSkin.para(f.title, UiSkin.TEXT, 18), UiSkin.lab("%s. %s" % [f.sort, f.from], UiSkin.DIM), UiSkin.para(f.text, UiSkin.TEXT, 15)], 8))
