class_name UiMail
extends UiPanel
## Mail: newest on top, the one you picked at the bottom with its answers.

var pick := -1


func opened() -> void:
	pick = -1
	for m: Dictionary in _list():        # start with the first one nobody has read
		if not m.get("read", false):
			pick = int(m["id"])
			break
	if pick < 0 and not _list().is_empty():
		pick = int(_list()[0]["id"])


func _list() -> Array:
	var l: Array = ui.facts.mails().duplicate()
	l.reverse()
	return l


func _mail(id: int) -> Dictionary:
	for m: Dictionary in ui.facts.mails():
		if int(m["id"]) == id:
			return m
	return {}


func sig() -> String:
	var s := str(pick)
	for m: Dictionary in ui.facts.mails():
		s += ",%s%s%s" % [m["id"], m.get("read", false), m.get("chosen", "")]
	return s


func build() -> void:
	head("mail", "Mail")
	if ui.facts.mails().is_empty():
		empty("mail", Defs.mail_note(ui.together()))
		return
	var m := _mail(pick)
	if m.is_empty():
		pick = int(_list()[0]["id"])
		m = _mail(pick)
	for k: Dictionary in _list():
		_line(k)
	_letter(m)
	if not m.get("read", false):
		_read.call_deferred(pick)


func _read(id: int) -> void:
	if visible:
		ui.cmd("mail_read", {"id": id})


func _line(m: Dictionary) -> void:
	var id := int(m["id"])
	var who := ui.facts.sender(String(m.get("from", "board")))
	var new_: bool = not m.get("read", false)
	var ago := UiSkin.lab("", UiSkin.DIM, 13)
	live(func() -> void: ago.text = UiFacts.ago(float(ui.state["t"]) - float(m.get("t", 0.0))))
	var top := UiSkin.row([UiSkin.grow(who[0], UiSkin.TEXT if new_ else UiSkin.DIM, 14, true), ago], 8)
	var low := UiSkin.row([UiSkin.grow(String(m.get("subject", "")), UiSkin.TEXT if new_ else UiSkin.DIM, 14)], 6)
	if UiFacts.open_choice(m):
		low.add_child(UiSkin.lab("Wants an answer", UiSkin.AMBER, 13, true))
	var v := UiSkin.col([top, low], 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dot := UiW.Glyph.new("dot", 12, UiSkin.AMBER if new_ else Color.TRANSPARENT)
	var l := UiW.Line.new([dot, UiSkin.face(who[1], 38), v], func() -> void:
		pick = id
		_redo_soon(), 8, 4)
	l.on = pick == id
	body.add_child(l)


func _letter(m: Dictionary) -> void:
	var who := ui.facts.sender(String(m.get("from", "board")))
	var text := UiSkin.para(String(m.get("text", "")), UiSkin.TEXT, 15)
	# the letter itself is paper: it is what the company wrote. The answers under it are yours
	var sheet: Array = [UiSkin.row([UiSkin.face(who[1], 56), _two(String(m.get("subject", "")), "From " + (who[0] if who[0] != "The bank" and who[0] != "The board" and who[0] != "The land" else String(who[0]).to_lower()))], 12), text]
	var kids: Array = [UiSkin.paper(sheet, 10)]
	var id := int(m["id"])
	var chosen := String(m.get("chosen", ""))
	for c: Dictionary in m.get("choices", []):
		var cid_ := String(c["id"])
		if chosen == "":
			var b := UiW.Btn.new(String(c["text"]), func() -> void: ui.cmd("mail_choose", {"id": id, "choice": c["id"]})).big(0, 42, 15).wide()
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			kids.append(b)
		elif chosen == cid_:
			kids.append(note("ok", "You answered: " + String(c["text"]), UiSkin.BONE))
	foot.add_child(UiSkin.col(kids, 8))


static func _two(a: String, b: String) -> Control:
	var v := UiSkin.col([UiSkin.para(a, UiSkin.TEXT, 17), UiSkin.lab(b, UiSkin.DIM)], 2)
	v.get_child(0).add_theme_font_override("font", UiSkin.font("b"))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v
