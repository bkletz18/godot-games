extends RefCounted
## What happened when in a run of a shared company, for the summary after the Warden falls and the text file the host keeps. No class_name, use Sim.Diary.
## Host only, in hid.diary (saved): {"stamp": when the run began, for the file's name,"marks": {step: state.t},"who": {pid: {"falls","quiet": longest seconds without doing anything,"last","down"}}}
## Nothing here is sent anywhere, and names are the ones the players typed.

const STEPS := [["factory", "First factory ran"], ["raid", "Depot raid began"], ["depot", "Depot taken"], ["siege", "Siege began"], ["won", "Warden fell"]]
const IDLE := ["", "idle", "roll", "down", "sheathe"]      # acts that are no hit, shot or spell
const EVERY := 15                      # rules' steps between two looks at the fighters
const PASSIVE := ["guide", "seen", "read"]      # commands that are not a deed


static func on(sim: Sim) -> bool:
	return Sim.together(sim.state) and String(sim.state.get("school", "")) == ""


static func of(sim: Sim) -> Dictionary:
	var d: Dictionary = sim.hid.get_or_add("diary", {"stamp": "", "marks": {}, "who": {}})
	if d.stamp == "":
		d.stamp = Time.get_datetime_string_from_system(false, true).replace(":", "-")
	return d


static func mark(sim: Sim, what: String) -> void:
	if not of(sim).marks.has(what):
		sim.hid.diary.marks[what] = sim.state.t


static func _one(sim: Sim, pid: int) -> Dictionary:
	return of(sim).who.get_or_add(pid, {"falls": 0, "quiet": 0.0, "last": sim.state.t, "down": false})


## A player did something: the quiet ends.
static func did(sim: Sim, pid: int, what := "") -> void:
	if not on(sim) or what in PASSIVE or not sim.state.players.has(pid):
		return
	var w := _one(sim, pid)
	w.quiet = maxf(w.quiet, sim.state.t - float(w.last))
	w.last = sim.state.t


static func saw(sim: Sim, e: Dictionary) -> void:
	if not on(sim):
		return
	match e.get("kind", ""):
		"base":
			if e.get("what", "") == "wake":
				mark(sim, "raid")
			elif e.get("what", "") == "won":
				mark(sim, "raid")
				mark(sim, "depot")
		"siege":
			if e.get("what", "") == "won":
				mark(sim, "won")
				for pid: int in of(sim).who:
					if sim.state.players.get(pid, {}).get("on", false):
						did(sim, pid)
				e["run"] = report(sim)


static func step(sim: Sim) -> void:
	if not on(sim):
		return
	var s := sim.state
	var d := of(sim)
	if not d.marks.has("factory"):
		for b: Dictionary in s.builds.values():
			if b.kind == "factory" and b.make != "" and (b.n > 0 or b.t > 0.0):
				mark(sim, "factory")
				break
	if not s.get("siege", {}).is_empty():
		mark(sim, "siege")
	for pid: int in s.players:
		var f: Variant = s.fighters.get(pid)
		var w := _one(sim, pid)
		if not s.players[pid].get("on", true) or not f is Dictionary:
			w.last = s.t                   # nobody is bored who isn't there
			continue
		if f.get("down", false) and not w.down:
			w.falls += 1
		w.down = f.get("down", false)
		if w.down:
			continue
		if not String(f.get("act", "")) in IDLE:
			did(sim, pid)
		else:
			w.quiet = maxf(w.quiet, s.t - float(w.last))


static func clock(sec: float) -> String:
	var n := maxi(0, roundi(sec))
	return "%d:%02d:%02d" % [n / 3600, n / 60 % 60, n % 60] if n >= 3600 else "%d:%02d" % [n / 60, n % 60]


## {"steps": [[line, seconds played]],"who": [[name, falls, longest quiet in seconds]]}
static func report(sim: Sim) -> Dictionary:
	var d := of(sim)
	var out := {"steps": [], "who": []}
	for x: Array in STEPS:
		if d.marks.has(x[0]):
			out.steps.append([x[1], d.marks[x[0]]])
	for pid: int in d.who:
		if sim.state.players.has(pid):
			out.who.append([String(sim.state.players[pid].name), int(d.who[pid].falls), float(d.who[pid].quiet)])
	return out


## The text file. Times are time played, pauses and breaks between two evenings are not in them.
static func text(sim: Sim) -> String:
	var r := report(sim)
	var out := "%s, version %s\nRun begun %s, %s played so far, %d players\n\n" % [ProjectSettings.get_setting("application/config/name", ""),
		ProjectSettings.get_setting("application/config/version", "?"), of(sim).stamp, clock(sim.state.t), r.who.size()]
	for x: Array in STEPS:
		out += "%-20s %s\n" % [x[1], clock(of(sim).marks[x[0]]) if of(sim).marks.has(x[0]) else "not yet"]
	out += "\nEach player: falls, longest time without a hit, shot, order, ping or building\n"
	for w: Array in r.who:
		out += "%-20s %d, %s\n" % [w[0], w[1], clock(w[2])]
	return out
