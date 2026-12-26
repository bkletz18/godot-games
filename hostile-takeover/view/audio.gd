class_name Audio
extends Node
## Every sound and all the music, made from numbers when the game starts (on a worker thread, so nothing waits for it).
## on_event(event, my_cid, my_pid) plays contract events and fighter fx. The view plays movement and attack sounds through Audio.cue().
## set_mood(anger 0..100, boss, fighting) fades the music's layers. toggle() mutes everything.

const RATE := 22050
const BEAT := 0.5                      # 120 a minute
const BARS := 4
const LAYERS: Array[String] = ["drone", "pulse", "tick", "arp", "drums", "bossbass", "bosslead", "riftpad", "riftbell", "riftbeat", "boardbass", "boardchoir", "boardlead"]
const NAMES: Array[String] = ["swing", "heavy", "charge", "clash", "block", "broken", "hurt", "hit", "crit", "roll", "step", "flask", "no", "bolt", "frost", "chain", "heal", "build", "cash", "wreck",
	"alarm", "cue", "cue_red", "foe_swing", "foe_heavy", "slam", "stomp", "spit", "spawn", "die", "stagger", "roar", "down", "tower", "win",
	"perfect", "early", "equip", "thrust", "saw", "clang", "gun_pistol", "gun_shotgun", "gun_rail", "gun_cannon", "dry", "reload", "reloaded", "boom", "ult_ready", "ult_start", "ult_beat", "finisher", "zap", "fence",
	"lance", "blink", "ward", "spikes", "void", "meteor", "level", "coins", "grave", "lock", "foe_draw", "foe_shot",
	"warp", "gate", "chest", "pickup", "item_0", "item_1", "item_2", "item_3", "truck", "truck_lost", "crate", "raid", "wall_hit", "elite_die", "chain_slam", "phase", "chapter", "mail", "rift_wave",
	"siege_start", "harden_warn", "hardened", "blocked", "shell_fire", "shell_land", "anchor_break", "siege_lost", "siege_won", "revive",
	"paper", "gavel", "glass", "flame", "wind", "spray", "clock", "thunder", "splat", "bell", "nail", "chainwhip", "heartbeat", "rip", "card", "card_2", "card_3"]
## 6.2: the newer spells are put together out of sounds that are there: [[sound, pitch]]
const SPELL_CUES := {"injunction": [["thrust", 1.2]], "blades": [["equip", 0.8], ["thrust", 0.8]], "verdict": [["charge", 0.7], ["ult_beat", 0.8]], "coins": [["coins", 1.2], ["swing", 1.3]],
	"smoke": [["roll", 0.7], ["spit", 0.6]], "bull": [["coins", 0.8], ["roar", 1.5]], "crash": [["gun_shotgun", 1.2], ["meteor", 1.3]], "mines": [["roll", 0.9], ["reload", 0.8]],
	"shock": [["boom", 1.15], ["swing", 0.6]], "coil": [["slam", 1.1], ["fence", 0.8]], "barrier": [["ward", 0.75], ["fence", 1.0]], "transfuse": [["heal", 0.75], ["void", 1.7]],
	"quarantine": [["spit", 0.6], ["void", 1.4]], "orb": [["frost", 0.8]], "blizzard": [["frost", 0.65], ["void", 1.5]], "void": [["void", 1.25], ["fence", 0.7]]}
const LOUD := {"clash": 2.0, "cue": -1.0, "cue_red": -1.5, "step": -22.0, "swing": -8.0, "cash": -17.0, "tower": -13.0, "roar": 3.0, "no": -12.0, "spawn": -8.0, "roll": -8.0, "hit": -5.0, "stomp": -5.0,
	"charge": -13.0, "foe_swing": -7.0, "flask": -7.0, "heal": -7.0, "build": -6.0, "spit": -7.0, "alarm": -7.0,
	"perfect": 0.0, "early": -9.0, "equip": -8.0, "thrust": -7.0, "saw": -12.0, "clang": -8.0, "gun_pistol": -5.0, "gun_shotgun": -1.0, "gun_rail": -1.0, "gun_cannon": 0.0, "dry": -9.0, "reload": -9.0, "reloaded": -7.0,
	"ult_ready": -5.0, "ult_beat": -4.0, "finisher": 2.0, "zap": -8.0, "fence": -10.0, "lance": -5.0, "blink": -5.0, "ward": -7.0, "void": -4.0, "coins": -6.0, "grave": -7.0, "lock": -14.0, "foe_draw": -10.0, "foe_shot": -5.0,
	"siege_start": -2.0, "harden_warn": -3.0, "hardened": 0.0, "blocked": -5.0, "shell_fire": -5.0, "shell_land": -1.0, "anchor_break": 0.0, "siege_lost": -2.0, "siege_won": 0.0, "revive": -3.0,
	"warp": 1.0, "gate": -5.0, "chest": -4.0, "pickup": -13.0, "item_0": -10.0, "item_1": -8.0, "item_2": -6.0, "item_3": -4.0, "truck": -15.0, "truck_lost": -4.0, "crate": -8.0, "raid": -6.0, "wall_hit": -5.0, "elite_die": -4.0, "chain_slam": 1.0, "phase": 0.0, "chapter": -3.0, "mail": -14.0, "rift_wave": -7.0,
	"paper": -11.0, "gavel": -3.0, "glass": -8.0, "flame": -12.0, "wind": -10.0, "spray": -14.0, "clock": -8.0, "thunder": -5.0, "splat": -7.0, "bell": -8.0, "nail": -7.0, "chainwhip": -6.0, "heartbeat": -4.0, "rip": -3.0, "card": -8.0, "card_2": -5.0, "card_3": -1.0}
const STEADY: Array[String] = ["cue", "cue_red", "win", "alarm", "ult_beat", "ult_ready", "level", "perfect", "item_0", "item_1", "item_2", "item_3", "chapter", "mail", "raid",
	"siege_start", "harden_warn", "hardened", "siege_lost", "siege_won", "revive", "card_2", "card_3"]      # always the same pitch, so the ear can trust them
const SFX_DB := -5.0
const MUSIC_DB := -11.0

static var ear := Vector2.ZERO         # where you stand; the view keeps it up to date
static var town := false               # you are in the town. The view sets this too
static var rift := 0                   # depth of the Rift you are in, 0 = at home. The view sets this and the next one
static var boss := ""                  # the kind of the boss that is awake
static var _me: Audio

var muted := false
var _wav: Dictionary = {}              # name -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _gain := PackedFloat32Array()
var _want := PackedFloat32Array()
var _last: Dictionary = {}
var _jobs: Array[int] = []
var _done: Dictionary = {}
var _lock := Mutex.new()
var _next := 0
var _calm := 99.0
var _heard := Vector2(-1, -1)          # sounds and music volume in use


func _ready() -> void:
	_me = self
	for b: String in ["Sfx", "Music"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_volumes()
	if AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Sfx")) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -2.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), lim)
	for i in 18:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_players.append(p)
	_gain.resize(LAYERS.size())
	_want.resize(LAYERS.size())
	_want[0] = 1.0
	_jobs.append(WorkerThreadPool.add_task(_make_sounds))
	_jobs.append(WorkerThreadPool.add_task(_make_music))


## The settings screen's two sliders. Cheap enough to look at every frame
func _volumes() -> void:
	var s: float = Settings.v("sounds")
	var m: float = Settings.v("music")
	if s == _heard.x and m == _heard.y:
		return
	_heard = Vector2(s, m)
	for q: Array in [["Sfx", s, SFX_DB], ["Music", m, MUSIC_DB]]:
		var i := AudioServer.get_bus_index(q[0])
		AudioServer.set_bus_volume_db(i, q[2] + linear_to_db(maxf(q[1], 0.0001)))
		AudioServer.set_bus_mute(i, q[1] <= 0.001)


func _exit_tree() -> void:
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j)
	_jobs.clear()
	if _me == self:
		_me = null


static func cue(id: String, at: Variant = null, pitch: float = 0.0) -> void:
	if _me:
		_me.play(id, at, pitch)


## pitch 0 = as recorded, varied a little so repeats don't sound like a machine
func play(id: String, at: Variant = null, pitch: float = 0.0) -> void:
	if muted or not _wav.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -999)) < 45:
		return
	var db: float = LOUD.get(id, 0.0)
	if at is Vector2:
		var d: float = ear.distance_to(at)
		if d > 45.0 or World.in_rift(at) != World.in_rift(ear):      # the other side of the portal is out of earshot
			return
		db -= maxf(0.0, d - 6.0) * 0.75
	_last[id] = now
	var p := _players[_next]
	for i in _players.size():             # prefer one that's free
		if not _players[(_next + i) % _players.size()].playing:
			p = _players[(_next + i) % _players.size()]
			break
	_next = (_next + 1) % _players.size()
	p.stream = _wav[id]
	p.volume_db = db
	p.pitch_scale = pitch if pitch > 0.0 else (1.0 if id in STEADY else randf_range(0.94, 1.06))
	p.play()


func on_event(e: Dictionary, my_cid: int = 0, my_pid: int = -1) -> void:
	if my_pid < 0:
		my_pid = my_cid                    # versus: the same number
	var at: Variant = e.get("at")
	match e.get("kind", ""):
		"fx":
			match e.get("what", ""):
				"clash": play("clash", at)
				"perfect": play("perfect", at)
				"early", "late": play("early")
				"block": play("block", at)
				"broken": play("broken", at)
				"hurt": play("hurt", at)
				"flask": play("heal", at)
				"shoot": pass                      # the view knows which gun
				"no_stamina", "no_mana", "no_room", "no_target", "no_draw": play("no")
				"ward": play("block" if e.has("n") else "ward", at)
				"dry", "reload", "reloaded", "ult_ready", "blink": play(e.what)
		"foe_hit":
			match e.get("how", "melee"):
				"tower", "fence", "bleed", "burn", "ult", "spark": pass   # they have sounds of their own
				_: play("blocked" if e.get("blocked", false) else ("crit" if e.get("crit", e.get("n", 0) >= 40) else "hit"), at)
		"foe_dead": play("die", at)
		"forge" when e.get("what", "") == "stun": play("stagger", at)
		"stagger": play("stagger", at)
		"cast":
			if not Sim.mine(e, my_pid, my_cid) or e.get("spell", "bolt") not in ["blink", "ward"]:      # your own were fx already
				var id := String(e.get("spell", "bolt"))
				for c: Array in SPELL_CUES.get(id, [[id, 0.0]]):
					play(c[0], at, c[1])
		"boom": play("boom", at)
		"zap": play("zap", at)
		"ult":
			match e.get("what", ""):
				"start": play("ult_start", at)
				"beat":
					if int(e.get("grade", 1)) == 0:
						play("early", at)
					else:                                 # climbs a minor scale with the combo
						var n := clampi(int(e.get("n", 1)) - 1, 0, 14)
						play("ult_beat", at, pow(2.0, ([0, 2, 3, 5, 7, 8, 10][n % 7] + 12 * (n / 7)) / 12.0))
				"finish": play("finisher", at)
		"hunt":
			if Sim.mine(e, my_pid, my_cid):
				play("coins" if e.get("what", "") == "clear" else "alarm")
		"level":
			if Sim.mine(e, my_pid, my_cid):
				play("level")
		"grave":
			if Sim.mine(e, my_pid, my_cid):
				play("coins" if e.get("what", "") == "taken" else "grave")
		"tower": play("tower", at)
		"built":
			play("fence" if e.get("what", "") == "fence" else "build", at)
		"wrecked", "hq_down": play("wreck", at)
		"cash":
			if Sim.mine(e, my_pid, my_cid) and e.get("n", 0) > 0:
				play("cash")
		"wave": play("alarm")
		"boss":
			match e.get("what", ""):
				"wake", "phase":
					play("roar")
				"dead":
					play("wreck")
					play("win")
		"takeover", "won": play("win")
		"rift":
			match e.get("what", ""):
				"open": play("gate", at)
				"wave": play("rift_wave", at)
		"raid":
			if e.get("what", "") == "warn" and my_cid in [e.get("on", 0), e.get("from", 0)]:
				play("raid")
		"truck":
			if e.get("what", "") == "lost":
				play("truck_lost", at)
			elif Sim.mine(e, my_pid, my_cid) and e.get("what", "") == "taken":
				play("crate", at)
		"nest":
			match e.get("what", ""):
				"send", "back": play("spawn", at)
				"hit": play("hit", at)
				"dead":
					play("wreck", at)
					play("elite_die", at)
		"base":                                    # 5.12: the ore depot
			match e.get("what", ""):
				"wake": play("raid")
				"send", "wave", "sortie": play("spawn", at)
				"hit": play("hit", at)
				"aim": play("harden_warn", at, 1.5)
				"shot": play("shell_fire", at, 1.3)
				"broken": play("wreck", at)
				"mend": play("spawn", at)
				"mended": play("build", at)
				"storm": play("raid")
				"held", "fixed": play("chapter")
				"shut": play("siege_lost")
				"won": play("siege_won")
		"cache":
			if e.get("what", "") == "open":
				play("chest", at)
		"box":                                     # its fall and the draw are played by the view, when they show
			if e.get("what", "") == "home":
				play("mail")
		"chapter":
			if Sim.mine(e, my_pid, my_cid):
				play("chapter")
		"mail":
			if Sim.mine(e, my_pid, my_cid):
				play("mail")
		"down": play("down", at)
		"siege":                                   # the hardening taking hold, an anchor breaking and a shell landing are played by the view, when they show
			match e.get("what", ""):
				"start": play("siege_start")
				"harden": play("harden_warn")
				"lost", "retreat": play("siege_lost")
				"won": play("siege_won")
				"breaker":
					if e.get("do", "") == "broke":
						play("wreck", at)
		"shell": play("shell_fire", e.get("from"))
		"cannon":                                  # the same gun, lower. The landing is played by the view
			if e.get("what", "") == "fire":
				play("shell_fire", e.get("from"), 0.7)
		"travel":
			if e.get("what", "") == "start":
				play("gate", at)
		"ride":
			if e.get("what", "") == "start":
				play("truck", at)
		"revive": play("revive", at)


## The layers for this moment. Where you are and which boss is awake come from the view (rift and boss above).
func set_mood(anger: float, is_boss: bool, fighting: bool) -> void:
	_calm = 0.0 if fighting else _calm + get_process_delta_time()
	var fight := _calm < 5.0
	var m := {}
	if rift > 0:                           # hollow and slow, with a heartbeat once somebody comes for you
		m = {"drone": 0.35, "riftpad": 1.0, "riftbell": 0.9 if not fight else 0.55, "riftbeat": 0.95 if fight else 0.0, "bossbass": clampf((rift - 2) * 0.12, 0.0, 0.5) if fight else 0.0, "tick": 0.4 if fight and rift > 3 else 0.0}
	elif town:                             # the music of home with the threat taken out
		m = {"drone": 0.55, "pulse": 0.35, "arp": 0.6}
	elif is_boss and boss == "board":
		m = {"drone": 0.4, "boardbass": 1.0, "boardchoir": 1.0, "boardlead": 0.9, "drums": 0.8}
	elif is_boss:
		m = {"drone": 0.5, "tick": 0.6, "drums": 1.0, "bossbass": 1.0, "bosslead": 1.0 if boss != "repo" else 0.35}
	else:
		m = {"drone": 1.0, "pulse": clampf(0.35 + anger / 70.0, 0, 0.9), "tick": clampf(anger / 60.0 + (0.6 if fight else 0.0), 0, 0.85), "arp": clampf((anger - 25.0) / 50.0, 0, 0.7),
			"drums": 0.8 if fight else clampf((anger - 70.0) / 30.0, 0, 0.5), "bossbass": 0.45 if fight and anger > 50.0 else 0.0}
	for i in LAYERS.size():
		_want[i] = m.get(LAYERS[i], 0.0)


func toggle() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)


func _process(delta: float) -> void:
	_volumes()
	if not _done.is_empty():
		_lock.lock()
		for id: String in _done:
			_wav[id] = _done[id]
		_done.clear()
		_lock.unlock()
		if _music == null and _wav.has("m:" + LAYERS[LAYERS.size() - 1]):
			_start_music()
	if _sync:
		for i in LAYERS.size():
			if absf(_gain[i] - _want[i]) > 0.001:
				_gain[i] = move_toward(_gain[i], _want[i], delta * 0.6)
				_sync.set_sync_stream_volume(i, linear_to_db(maxf(_gain[i], 0.0001)))


func _start_music() -> void:
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = LAYERS.size()
	for i in LAYERS.size():
		_sync.set_sync_stream(i, _wav["m:" + LAYERS[i]])
		_sync.set_sync_stream_volume(i, -80.0)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.stream = _sync
	add_child(_music)
	_music.play()


func _keep(id: String, buf: PackedFloat32Array, loop: bool, peak: float) -> void:
	var top := 0.001
	for v in buf:
		top = maxf(top, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	var k := peak / top * 32767.0
	for i in buf.size():
		bytes.encode_s16(i * 2, int(buf[i] * k))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = buf.size()
	_lock.lock()
	_done[id] = w
	_lock.unlock()


# ---------------------------------------------------------------- building blocks. They add into a buffer.

static func _new(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


## Noise through a moving low-pass (and optional high-pass), fading out. attack in seconds.
static func _hiss(b: PackedFloat32Array, at: float, sec: float, f0: float, f1: float, amp: float, decay: float, attack: float = 0.002, high: float = 0.0, seed_n: int = 1) -> void:
	var i0 := int(at * RATE)
	var n := mini(int(sec * RATE), b.size() - i0)
	var low := 0.0
	var low2 := 0.0
	var hp := 0.0
	var x := seed_n * 7919 + 13
	var kh := clampf(TAU * high / RATE, 0, 1)
	for i in n:
		x = (x * 1103515245 + 12345) & 0x7fffffff
		var t := float(i) / RATE
		var k := clampf(TAU * lerpf(f0, f1, float(i) / n) / RATE, 0, 1)
		low += ((x >> 8 & 0xffff) / 32768.0 - 1.0 - low) * k
		low2 += (low - low2) * k
		hp += (low2 - hp) * kh
		b[i0 + i] += (low2 - hp) * amp * exp(-t * decay) * minf(1.0, minf(t / attack, (n - i) / 150.0))


## A falling (or rising) tone. shape 0 sine, 1 saw, 2 square
static func _tone(b: PackedFloat32Array, at: float, sec: float, f0: float, f1: float, amp: float, decay: float, shape: int = 0, attack: float = 0.002) -> void:
	var i0 := int(at * RATE)
	var n := mini(int(sec * RATE), b.size() - i0)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += (f1 + (f0 - f1) * exp(-t * 9.0)) / RATE
		var u := ph - floorf(ph)
		var s := sin(u * TAU) if shape == 0 else (u * 2.0 - 1.0 if shape == 1 else (0.7 if u < 0.5 else -0.7))
		b[i0 + i] += s * amp * exp(-t * decay) * minf(1.0, minf(t / attack, (n - i) / 200.0))


## Struck metal: partials that don't line up, each fading at its own pace
static func _metal(b: PackedFloat32Array, at: float, sec: float, f: float, amp: float, decay: float) -> void:
	var part := [1.0, 1.51, 2.31, 2.89, 4.17, 5.43]
	for j in part.size():
		_tone(b, at, sec, f * part[j] * 1.004, f * part[j], amp / (1.0 + j * 0.5), decay * (1.0 + j * 0.55))


static func _crush(b: PackedFloat32Array, drive: float) -> void:
	for i in b.size():
		b[i] = tanh(b[i] * drive)


func _make_sounds() -> void:
	for id in NAMES:
		_keep(id, _sound(id), false, 0.8)


func _sound(id: String) -> PackedFloat32Array:
	var b := _new({"clash": 1.5, "roar": 2.4, "wreck": 1.5, "win": 2.2, "alarm": 1.4, "down": 1.6, "stagger": 0.9, "slam": 0.8, "frost": 0.8, "heal": 0.9, "die": 0.7, "broken": 0.8, "chain": 0.5, "build": 0.6, "perfect": 1.3, "gun_shotgun": 0.7, "gun_rail": 1.0, "gun_cannon": 1.0, "boom": 1.3, "ult_ready": 1.0, "ult_start": 1.4, "ult_beat": 0.6, "finisher": 2.2,
		"ward": 0.8, "spikes": 0.8, "void": 1.8, "meteor": 1.3, "level": 1.6, "coins": 0.8, "grave": 0.8, "reload": 0.5, "lance": 0.7, "cue_red": 0.45,
		"warp": 1.6, "gate": 1.5, "chest": 1.3, "item_1": 0.7, "item_2": 1.0, "item_3": 1.7, "truck": 0.7, "truck_lost": 1.2, "crate": 0.45, "raid": 1.3, "elite_die": 1.4, "chain_slam": 1.6, "phase": 1.8, "chapter": 2.4, "mail": 0.5, "rift_wave": 1.4,
		"siege_start": 2.6, "harden_warn": 1.5, "hardened": 1.1, "blocked": 0.3, "shell_fire": 1.0, "shell_land": 1.7, "anchor_break": 1.5, "siege_lost": 2.8, "siege_won": 3.0, "revive": 1.0,
		"gavel": 0.6, "glass": 0.7, "flame": 0.6, "wind": 0.5, "clock": 0.7, "thunder": 1.3, "bell": 1.4, "chainwhip": 0.5, "heartbeat": 0.6, "rip": 0.55, "card": 0.2, "card_2": 1.2, "card_3": 2.4}.get(id, 0.4))
	match id:
		"paper":                               # 6.3: what the attacks of single items need. A sheet pulled off the pile
			_hiss(b, 0, 0.06, 2500, 7000, 0.8, 24, 0.004, 1800)
			_hiss(b, 0.05, 0.2, 7500, 3500, 0.9, 15, 0.03, 2200, 4)
		"gavel":                               # wood on wood in a big room
			_hiss(b, 0, 0.03, 2600, 900, 1.3, 70)
			_tone(b, 0, 0.16, 330, 210, 1.0, 26)
			_tone(b, 0, 0.3, 150, 95, 1.0, 13)
			_hiss(b, 0.03, 0.5, 1200, 300, 0.25, 8)
		"glass":
			_hiss(b, 0, 0.05, 9000, 6000, 1.0, 50, 0.001, 3000)
			for i in 9:
				_tone(b, i * 0.022 + 0.01 * (i % 3), 0.4, 2300 + (i * 737) % 2900, 2280 + (i * 737) % 2900, 0.24, 13)
		"flame":
			_hiss(b, 0, 0.55, 300, 1500, 1.1, 5, 0.07)
			_hiss(b, 0.03, 0.4, 2200, 700, 0.5, 8, 0.05, 300, 3)
			_tone(b, 0, 0.4, 70, 48, 0.4, 6)
		"wind":
			_hiss(b, 0, 0.48, 400, 2600, 1.0, 5, 0.15, 150)
			_hiss(b, 0.12, 0.34, 2600, 700, 0.6, 8, 0.05, 200, 5)
		"spray":
			_hiss(b, 0, 0.34, 6500, 4200, 0.9, 8, 0.02, 2600)
		"clock":                               # tick, tock, and a small spring
			for i in 3:
				_hiss(b, i * 0.16, 0.02, 7000, 4000, 1.0, 90, 0.0005, 1500, i + 1)
				_tone(b, i * 0.16, 0.06, 2100 if i % 2 else 1650, 1600, 0.6, 50)
			_metal(b, 0.32, 0.35, 1400, 0.22, 11)
		"thunder":
			_hiss(b, 0, 0.07, 9500, 3000, 1.6, 36, 0.0005, 700)
			_hiss(b, 0.02, 1.2, 1300, 110, 1.3, 4)
			_tone(b, 0.02, 0.9, 82, 34, 1.0, 5)
			for i in 4:
				_hiss(b, 0.12 + i * 0.13, 0.16, 900, 200, 0.6, 14, 0.01, 0, i + 2)
		"splat":
			_hiss(b, 0, 0.2, 1500, 250, 1.2, 19)
			_tone(b, 0.01, 0.2, 260, 75, 0.7, 17)
			_hiss(b, 0.06, 0.14, 2600, 800, 0.5, 22, 0.01, 200, 3)
		"bell":
			_metal(b, 0, 1.35, 660, 0.5, 3.6)
			_tone(b, 0, 1.2, 660, 658, 0.4, 4)
			_tone(b, 0, 0.7, 1322, 1318, 0.2, 7)
		"nail":                                # one blow drives it in
			_hiss(b, 0, 0.03, 8000, 3000, 1.2, 60, 0.0005, 900)
			_metal(b, 0, 0.3, 980, 0.45, 15)
			_tone(b, 0, 0.12, 200, 85, 0.9, 24)
		"chainwhip":                           # links run out, and the end cracks
			for i in 6:
				_metal(b, i * 0.03, 0.1, 1900 + i * 170, 0.16, 38)
			_hiss(b, 0, 0.2, 700, 4200, 0.6, 5, 0.12, 300)
			_hiss(b, 0.2, 0.09, 9500, 2500, 1.5, 38, 0.0005, 900, 2)
		"heartbeat":
			_tone(b, 0, 0.18, 74, 44, 1.3, 15, 0, 0.006)
			_tone(b, 0.17, 0.24, 62, 38, 1.0, 13, 0, 0.006)
			_hiss(b, 0, 0.05, 420, 120, 0.4, 40)
		"rip":                                 # foil: many small tears on top of a long one
			_hiss(b, 0, 0.5, 2600, 7800, 0.9, 5, 0.03, 900)
			for i in 14:
				_hiss(b, i * 0.028, 0.03, 5200 + 260 * i, 3600, 0.7, 60, 0.001, 1400, i + 2)
		"card":
			_hiss(b, 0, 0.12, 1800, 5200, 0.8, 26, 0.02, 500)
			_tone(b, 0.05, 0.08, 240, 120, 0.4, 40)
		"card_2":
			_hiss(b, 0, 0.12, 1800, 5200, 0.6, 26, 0.02, 500)
			for i in 4:
				_tone(b, 0.04 + i * 0.07, 0.8, [587.0, 740.0, 880.0, 1175.0][i], [587.0, 740.0, 880.0, 1175.0][i], 0.4, 6)
		"card_3":
			_tone(b, 0, 1.6, 73, 73, 0.7, 2.2, 1, 0.01)
			for i in 7:
				_tone(b, i * 0.085, 1.7 - i * 0.08, [294.0, 440.0, 587.0, 740.0, 880.0, 1175.0, 1480.0][i], [294.0, 440.0, 587.0, 740.0, 880.0, 1175.0, 1480.0][i], 0.42, 2.6)
				_metal(b, 0.5 + i * 0.05, 1.2, 1480.0 + i * 220.0, 0.10, 4)
			_hiss(b, 0.0, 1.4, 6000, 9000, 0.25, 3, 0.4, 3000)
		"swing":
			_hiss(b, 0, 0.24, 900, 5200, 1.0, 9, 0.05, 500)
		"heavy":
			_hiss(b, 0, 0.36, 500, 3600, 1.0, 7, 0.07, 200)
			_tone(b, 0.05, 0.3, 160, 60, 0.35, 9)
		"charge":
			_tone(b, 0, 0.4, 180, 420, 0.5, 1.5, 1, 0.2)
			_hiss(b, 0, 0.4, 800, 3000, 0.5, 1, 0.3, 500)
		"clash":                               # the one to remember: a bright hit and a long ring
			_hiss(b, 0, 0.05, 9000, 5000, 1.6, 60, 0.0005, 1500)
			_metal(b, 0, 1.5, 1180, 0.55, 3.2)
			_metal(b, 0.004, 1.5, 1772, 0.35, 4.0)
			_tone(b, 0, 0.18, 320, 90, 0.8, 16)
		"block":
			_hiss(b, 0, 0.12, 3500, 900, 1.0, 26)
			_metal(b, 0, 0.35, 420, 0.4, 16)
			_tone(b, 0, 0.2, 150, 70, 0.7, 16)
		"broken":
			_hiss(b, 0, 0.6, 6000, 700, 1.0, 7)
			_metal(b, 0, 0.7, 610, 0.4, 7)
			_tone(b, 0, 0.7, 380, 60, 0.6, 5, 1)
		"hurt":
			_hiss(b, 0, 0.16, 1800, 400, 1.0, 20)
			_tone(b, 0, 0.35, 190, 48, 1.0, 9)
		"hit":
			_hiss(b, 0, 0.14, 3800, 600, 1.0, 24)
			_tone(b, 0, 0.18, 210, 70, 0.9, 17)
		"crit":
			_hiss(b, 0, 0.3, 5200, 400, 1.2, 13)
			_tone(b, 0, 0.4, 240, 42, 1.2, 8)
			_metal(b, 0, 0.3, 700, 0.15, 14)
		"roll":
			_hiss(b, 0, 0.3, 700, 1800, 1.0, 9, 0.05)
		"step":
			_hiss(b, 0, 0.07, 1400, 300, 1.0, 45)
		"flask":
			for i in 4:
				_tone(b, i * 0.085, 0.08, 300 + i * 70, 480 + i * 80, 0.8, 22)
		"no":
			_tone(b, 0, 0.12, 140, 110, 0.6, 14, 2)
		"bolt":
			_hiss(b, 0, 0.4, 5000, 600, 1.0, 8)
			_tone(b, 0, 0.35, 700, 120, 0.5, 9, 1)
		"frost":
			_hiss(b, 0, 0.7, 8000, 2500, 0.6, 5, 0.002, 2500)
			for i in 7:
				_tone(b, i * 0.035, 0.5, 1500 + i * 330, 1480 + i * 330, 0.22, 9)
		"chain":
			for i in 6:
				_hiss(b, i * 0.05, 0.07, 9000, 3000, 1.0, 30, 0.001, 900, i + 2)
			_tone(b, 0, 0.45, 95, 60, 0.6, 5, 2)
		"heal":
			for i in 4:
				_tone(b, i * 0.09, 0.6, [392.0, 494.0, 587.0, 784.0][i], [392.0, 494.0, 587.0, 784.0][i], 0.4, 5, 0, 0.02)
		"build":
			for i in 3:
				_hiss(b, i * 0.13, 0.1, 3000, 700, 0.9, 28, 0.002, 0, i + 1)
				_metal(b, i * 0.13, 0.25, 330 + i * 90, 0.3, 18)
			_tone(b, 0.26, 0.3, 120, 55, 0.9, 10)
		"cash":
			_metal(b, 0, 0.3, 1650, 0.3, 14)
			_metal(b, 0.07, 0.3, 2200, 0.3, 14)
		"wreck":
			_hiss(b, 0, 1.4, 3500, 180, 1.3, 3.2)
			_tone(b, 0, 0.9, 110, 28, 1.3, 4)
			for i in 6:
				_hiss(b, 0.12 + i * 0.13, 0.12, 2600, 800, 0.6, 22, 0.002, 200, i + 3)
		"alarm":
			for i in 3:
				_tone(b, i * 0.42, 0.34, 330, 247, 0.6, 1.5, 1, 0.02)
				_tone(b, i * 0.42, 0.34, 332, 249, 0.5, 1.5, 2, 0.02)
		"cue":                                 # two clean rising notes: get ready to parry
			_tone(b, 0, 0.16, 1318.5, 1318.5, 0.7, 16)
			_tone(b, 0, 0.12, 2637, 2637, 0.18, 24)
			_tone(b, 0.09, 0.3, 1975.5, 1975.5, 0.8, 11)
			_tone(b, 0.09, 0.2, 3951, 3951, 0.16, 20)
		"cue_red":                             # two low falling ones: get out
			_tone(b, 0, 0.13, 311, 311, 0.7, 6, 2, 0.004)
			_tone(b, 0.12, 0.33, 207.6, 196, 0.8, 5, 2, 0.004)
			_tone(b, 0, 0.45, 104, 98, 0.6, 5, 1, 0.004)
			_soften(b, 0.35)
		"perfect":                             # rings above the clash
			for i in 3:
				var f: float = [1568.0, 2349.3, 3136.0][i]
				_tone(b, i * 0.045, 1.1, f, f, 0.45, 4.0 + i)
				_tone(b, i * 0.045, 0.9, f * 1.003, f * 1.003, 0.25, 5.0 + i)
			_hiss(b, 0, 0.5, 9000, 6000, 0.25, 8, 0.01, 4000)
		"early":
			_tone(b, 0, 0.14, 196, 150, 0.6, 16)
			_hiss(b, 0, 0.1, 900, 400, 0.5, 30)
		"equip":
			_metal(b, 0, 0.35, 940, 0.3, 12)
			_hiss(b, 0, 0.22, 2500, 7000, 0.7, 12, 0.05, 1500)
			_hiss(b, 0.17, 0.06, 4000, 1500, 0.8, 50)
		"thrust":
			_hiss(b, 0, 0.2, 2500, 8000, 1.0, 14, 0.02, 900)
			_tone(b, 0, 0.12, 420, 160, 0.4, 20)
		"saw":
			_tone(b, 0, 0.2, 118, 132, 0.8, 1.5, 1, 0.01)
			_tone(b, 0, 0.2, 241, 262, 0.5, 1.5, 1, 0.01)
			_hiss(b, 0, 0.2, 6000, 5000, 0.8, 2, 0.01, 1500)
		"clang":
			_metal(b, 0, 0.3, 300, 0.6, 14)
			_hiss(b, 0, 0.05, 3000, 1000, 0.8, 50)
		"gun_pistol":
			_hiss(b, 0, 0.3, 9000, 500, 1.6, 22, 0.0005)
			_tone(b, 0, 0.16, 520, 70, 1.0, 22)
			_hiss(b, 0.05, 0.3, 1800, 300, 0.4, 12)
		"gun_shotgun":
			_hiss(b, 0, 0.6, 7500, 250, 2.0, 11, 0.0005)
			_tone(b, 0, 0.35, 260, 38, 1.6, 11)
			_hiss(b, 0.38, 0.05, 3500, 1500, 0.5, 40)
			_hiss(b, 0.50, 0.06, 2500, 1200, 0.6, 40)
		"gun_rail":
			_tone(b, 0, 0.7, 2600, 90, 0.9, 6, 1)
			_hiss(b, 0, 0.8, 10000, 700, 1.4, 7, 0.0005)
			_tone(b, 0, 0.5, 120, 36, 1.4, 7)
		"gun_cannon":
			_tone(b, 0, 0.8, 190, 30, 1.8, 6)
			_hiss(b, 0, 0.6, 2600, 200, 1.4, 9, 0.001)
			_tone(b, 0.02, 0.5, 880, 220, 0.3, 8)
		"dry":
			_hiss(b, 0, 0.04, 5000, 2500, 1.0, 80, 0.0005, 800)
			_metal(b, 0, 0.1, 1300, 0.2, 40)
		"reload":
			_hiss(b, 0, 0.05, 4000, 1800, 1.0, 60, 0.0005, 300)
			_metal(b, 0.02, 0.15, 620, 0.25, 26)
			_hiss(b, 0.2, 0.16, 1500, 3500, 0.4, 14, 0.06, 500)
		"reloaded":
			_hiss(b, 0, 0.05, 5000, 1500, 1.0, 60)
			_metal(b, 0, 0.2, 780, 0.35, 20)
			_hiss(b, 0.09, 0.05, 6000, 2500, 1.0, 60, 0.0005, 0, 4)
			_metal(b, 0.09, 0.25, 1170, 0.35, 18)
		"boom":
			_hiss(b, 0, 1.2, 3000, 120, 1.7, 4.5)
			_tone(b, 0, 0.9, 120, 26, 1.9, 5)
		"ult_ready":
			for i in 3:
				var f: float = [440.0, 659.3, 880.0][i]
				_tone(b, i * 0.08, 0.8, f, f, 0.45, 4, 0, 0.01)
				_tone(b, i * 0.08, 0.8, f * 2.0, f * 2.0, 0.15, 6, 0, 0.01)
		"ult_start":
			_tone(b, 0, 0.6, 60, 62, 1.0, 1.0, 1, 0.3)
			_hiss(b, 0, 0.55, 400, 7000, 1.0, 0.5, 0.4)
			_tone(b, 0.55, 0.8, 150, 33, 2.0, 5)
			_metal(b, 0.55, 0.8, 523, 0.3, 4)
		"ult_beat":
			_tone(b, 0, 0.5, 587.3, 587.3, 0.6, 8)
			_tone(b, 0, 0.4, 1174.7, 1174.7, 0.3, 11)
			_hiss(b, 0, 0.12, 6500, 1200, 1.0, 26, 0.001, 300)
			_tone(b, 0, 0.16, 260, 90, 0.8, 18)
		"finisher":
			_hiss(b, 0, 0.18, 1500, 9000, 0.7, 2, 0.15)
			_hiss(b, 0.18, 1.6, 6000, 150, 2.0, 3.6, 0.001)
			_tone(b, 0.18, 1.4, 170, 27, 2.2, 3.2)
			for i in 4:
				var f: float = [293.7, 440.0, 587.3, 880.0][i]
				_tone(b, 0.18, 1.9, f, f, 0.3, 2.2, 1)
			_metal(b, 0.18, 1.7, 1180, 0.4, 2.6)
		"zap":
			for i in 5:
				_hiss(b, i * 0.035, 0.04, 9500, 4000, 1.0, 40, 0.0005, 1200, i + 2)
			_tone(b, 0, 0.25, 110, 96, 0.8, 9, 2)
		"fence":
			_metal(b, 0, 0.2, 520, 0.4, 20)
			_tone(b, 0.06, 0.25, 100, 120, 0.4, 8, 2, 0.05)
		"lance":
			_hiss(b, 0, 0.3, 3000, 10000, 0.9, 9, 0.01, 1500)
			for i in 4:
				_tone(b, 0.03 + i * 0.03, 0.5, 2100 + i * 420, 1900 + i * 420, 0.25, 10)
		"blink":
			_hiss(b, 0, 0.16, 800, 8000, 0.9, 3, 0.12)
			_tone(b, 0, 0.16, 200, 1300, 0.5, 2, 0, 0.05)
			_tone(b, 0.17, 0.2, 1600, 300, 0.7, 16)
		"ward":
			for i in 3:
				_tone(b, i * 0.05, 0.7, [330.0, 415.3, 622.3][i], [330.0, 415.3, 622.3][i], 0.4, 4, 0, 0.06)
			_hiss(b, 0, 0.6, 2000, 6000, 0.25, 4, 0.2, 1500)
		"spikes":
			for i in 5:
				_hiss(b, i * 0.075, 0.16, 2400, 400, 1.0, 20, 0.002, 0, i + 1)
				_tone(b, i * 0.075, 0.18, 150 + i * 12, 55, 0.9, 16)
		"void":
			_tone(b, 0, 1.7, 48, 55, 1.2, 1.4, 1, 0.3)
			_tone(b, 0, 1.7, 72.5, 80, 0.7, 1.4, 1, 0.3)
			_hiss(b, 0, 1.6, 200, 1400, 1.0, 1.0, 0.7)
			_soften(b, 0.2)
		"meteor":                              # the fall. It lands with "boom"
			_hiss(b, 0, 1.2, 600, 5000, 1.0, 0.1, 1.0)
			_tone(b, 0, 1.2, 1500, 500, 0.35, 0.4, 0, 0.3)
		"level":
			for i in 5:
				var f: float = [293.7, 370.0, 440.0, 587.3, 740.0][i]
				_tone(b, i * 0.085, 1.1, f, f, 0.45, 3.2, 1, 0.008)
				_tone(b, i * 0.085, 1.1, f * 2.0, f * 2.0, 0.25, 4, 0, 0.008)
			_soften(b, 0.5)
		"coins":
			for i in 6:
				_metal(b, i * 0.06 + 0.012 * (i % 2), 0.3, 1900 + 230 * ((i * 5) % 4), 0.3, 15)
		"grave":
			_tone(b, 0, 0.7, 233, 117, 0.6, 4)
			_metal(b, 0.05, 0.4, 1500, 0.15, 12)
		"lock":
			_tone(b, 0, 0.05, 1760, 1760, 0.6, 30)
			_tone(b, 0.05, 0.07, 2349, 2349, 0.6, 30)
		"foe_draw":
			_tone(b, 0, 0.4, 240, 620, 0.5, 0.5, 1, 0.3)
			_soften(b, 0.4)
		"foe_shot":
			_hiss(b, 0, 0.22, 8000, 1500, 1.2, 18, 0.001, 600)
			_tone(b, 0, 0.18, 1400, 260, 0.6, 18)
		"foe_swing":
			_hiss(b, 0, 0.22, 700, 2600, 1.0, 10, 0.04, 100)
		"foe_heavy":
			_hiss(b, 0, 0.4, 300, 1700, 1.2, 7, 0.06)
			_tone(b, 0.03, 0.35, 110, 45, 0.9, 7)
		"slam":
			_hiss(b, 0, 0.7, 1800, 140, 1.3, 7)
			_tone(b, 0, 0.7, 130, 30, 1.6, 6)
		"stomp":
			_hiss(b, 0, 0.25, 600, 100, 1.0, 16)
			_tone(b, 0, 0.35, 85, 32, 1.4, 10)
		"spit":
			_hiss(b, 0, 0.2, 1500, 4500, 1.0, 13, 0.01, 300)
			_tone(b, 0, 0.2, 200, 620, 0.5, 12)
		"spawn":
			_hiss(b, 0, 0.4, 300, 1600, 1.0, 4, 0.2)
			_tone(b, 0, 0.4, 60, 170, 0.5, 4, 1, 0.1)
		"die":
			_tone(b, 0, 0.6, 330, 55, 0.7, 5, 1)
			_hiss(b, 0, 0.6, 2600, 300, 1.0, 6)
		"stagger":
			_tone(b, 0, 0.6, 90, 34, 1.4, 6)
			_metal(b, 0, 0.9, 880, 0.35, 5)
			_hiss(b, 0, 0.3, 6000, 1000, 0.8, 14)
		"roar":
			var ph := 0.0
			for i in b.size():
				var t := float(i) / RATE
				var f := 62.0 + 26.0 * sin(minf(t * 1.7, 1.6)) + 5.0 * sin(t * 34.0)
				ph += f / RATE
				var u := ph - floorf(ph)
				b[i] = ((u * 2.0 - 1.0) + 0.6 * sin(ph * TAU * 0.5)) * minf(1.0, t / 0.18) * exp(-maxf(0.0, t - 0.9) * 2.4)
			_hiss(b, 0, 2.3, 1500, 350, 1.8, 1.4, 0.15)
			_crush(b, 2.2)
			var low := 0.0
			for i in b.size():
				low += (b[i] - low) * 0.22
				b[i] = low
		"siege_start":                         # a horn over the hills, twice, and something heavy stirring under it
			for i in 2:
				for f: float in [98.0, 146.8, 196.0]:
					_tone(b, i * 1.05, 1.5, f * 0.94, f, 0.5, 1.5, 1, 0.22)
					_tone(b, i * 1.05, 1.5, f * 0.944, f * 1.006, 0.35, 1.5, 1, 0.22)
			_tone(b, 0, 1.4, 60, 30, 1.3, 2.5)
			_hiss(b, 0.1, 2.3, 300, 900, 0.5, 1.2, 0.8)
			_soften(b, 0.3)
		"harden_warn":                         # stone grinding shut, rising
			_hiss(b, 0, 1.4, 180, 1300, 1.3, 0.4, 0.9, 80, 3)
			_tone(b, 0, 1.4, 55, 150, 0.6, 0.5, 2, 0.6)
			for i in 5:
				_hiss(b, 0.25 + i * 0.22, 0.05, 2600, 900, 0.7, 50, 0.001, 0, 5 + i)
		"hardened":                            # it locks
			_tone(b, 0, 0.7, 150, 36, 1.7, 5)
			_hiss(b, 0, 0.3, 2200, 300, 1.2, 16)
			_metal(b, 0.03, 1.0, 196, 0.4, 3.5)
			_hiss(b, 0.12, 0.08, 3000, 1200, 0.5, 40, 0.001, 0, 4)
		"blocked":                             # dull: nothing rings
			_tone(b, 0, 0.2, 170, 80, 1.1, 24)
			_hiss(b, 0, 0.16, 1100, 250, 1.2, 26)
		"shell_fire":                          # the thump out of the tube and the shell going up
			_tone(b, 0, 0.35, 190, 42, 1.7, 11)
			_hiss(b, 0, 0.3, 2200, 260, 1.3, 13, 0.001)
			_metal(b, 0.01, 0.3, 410, 0.18, 14)
			_tone(b, 0.12, 0.85, 1250, 520, 0.11, 2.4, 0, 0.1)
		"shell_land":
			_hiss(b, 0, 1.5, 3600, 90, 1.9, 3.6)
			_tone(b, 0, 1.1, 105, 23, 2.1, 4.2)
			_tone(b, 0.02, 0.5, 300, 70, 0.6, 9, 1)
			for i in 6:                        # what it threw up comes down again
				_hiss(b, 0.42 + i * 0.13, 0.07, 1500 - i * 150, 500, 0.32, 36, 0.001, 0, 9 + i)
		"anchor_break":                        # stone splits, and what was in it goes out
			_hiss(b, 0, 0.5, 6500, 700, 1.5, 9, 0.0005)
			_tone(b, 0, 0.5, 120, 34, 1.6, 7)
			_metal(b, 0.02, 1.3, 523, 0.45, 3.2)
			_tone(b, 0.08, 1.3, 440, 62, 0.5, 2.6, 1, 0.03)
			for i in 4:
				_hiss(b, 0.2 + i * 0.1, 0.05, 5000, 2000, 0.5, 50, 0.0005, 500, 14 + i)
		"siege_lost":                          # the horn again, going down
			for i in 3:
				var f: float = [146.8, 130.8, 98.0][i]
				_tone(b, i * 0.62, 1.4, f, f * 0.97, 0.55, 1.7, 1, 0.12)
				_tone(b, i * 0.62, 1.4, f * 1.5, f * 1.455, 0.3, 1.9, 1, 0.12)
			_tone(b, 1.24, 1.5, 49, 30, 1.2, 1.8)
			_soften(b, 0.3)
		"siege_won":                           # and up, with the hills ringing
			for i in 5:
				var f: float = [146.8, 196.0, 220.0, 293.7, 392.0][i]
				_tone(b, i * 0.2, 2.0, f, f, 0.5, 1.5, 1, 0.03)
				_tone(b, i * 0.2, 2.0, f * 1.005, f * 1.005, 0.4, 1.5, 1, 0.03)
			_metal(b, 0.8, 2.1, 392, 0.3, 1.6)
			_tone(b, 0.8, 1.6, 73.4, 73.4, 0.9, 1.6)
			_soften(b, 0.25)
		"revive":                              # a breath in, and two notes up
			_hiss(b, 0, 0.4, 500, 4200, 0.5, 0.5, 0.3, 300)
			_tone(b, 0.25, 0.7, 330, 330, 0.6, 4.5, 0, 0.01)
			_tone(b, 0.25, 0.7, 660, 660, 0.25, 5, 0, 0.01)
			_tone(b, 0.42, 0.55, 494, 494, 0.7, 4.5, 0, 0.01)
			_tone(b, 0.42, 0.55, 988, 988, 0.3, 5, 0, 0.01)
		"down":
			_tone(b, 0, 1.5, 220, 55, 0.8, 2.2, 1, 0.01)
			_tone(b, 0, 1.5, 233, 52, 0.6, 2.2, 1, 0.01)
			_tone(b, 0, 1.0, 70, 30, 1.2, 4)
		"tower":
			_tone(b, 0, 0.18, 1800, 260, 0.8, 16, 1)
			_hiss(b, 0, 0.12, 7000, 2000, 0.6, 26)
		"win":
			for i in 4:
				var f: float = [220.0, 277.2, 329.6, 440.0][i]
				_tone(b, i * 0.16, 1.7, f, f, 0.5, 1.8, 1, 0.02)
				_tone(b, i * 0.16, 1.7, f * 1.004, f * 1.004, 0.4, 1.8, 1, 0.02)
		"warp":                                # sucked in, then out the other side
			_hiss(b, 0, 0.42, 300, 7000, 1.0, 0.3, 0.38)
			_tone(b, 0, 0.42, 90, 700, 0.6, 0.5, 1, 0.3)
			_tone(b, 0.42, 1.0, 220, 38, 1.7, 3.6)
			_hiss(b, 0.42, 1.1, 5000, 200, 1.0, 4)
			_metal(b, 0.42, 1.1, 392, 0.3, 3)
		"gate":
			for f: float in [98.0, 146.8, 220.0, 293.7]:
				_tone(b, 0, 1.4, f * 1.006, f, 0.4, 1.4, 1, 0.35)
			_hiss(b, 0, 1.2, 300, 3500, 0.7, 1.2, 0.6)
			_soften(b, 0.25)
		"chest":
			_hiss(b, 0, 0.1, 2600, 900, 0.8, 30)
			_metal(b, 0, 0.2, 380, 0.3, 18)
			for i in 6:
				var f: float = [587.3, 740.0, 880.0, 1174.7, 1480.0, 1760.0][i]
				_tone(b, 0.12 + i * 0.055, 0.9, f, f, 0.34, 4.5)
				_tone(b, 0.12 + i * 0.055, 0.9, f * 2.0, f * 2.0, 0.12, 6)
		"pickup":
			_tone(b, 0, 0.12, 880, 880, 0.6, 24)
			_tone(b, 0.04, 0.2, 1318.5, 1318.5, 0.6, 18)
		"item_0", "item_1", "item_2", "item_3":      # one more note for every tier
			var n := int(id.right(1))
			for i in n + 1:
				var f: float = [440.0, 587.3, 880.0, 1174.7][i]
				_tone(b, i * 0.09, 1.3, f, f, 0.5, 6.5 - n * 1.3, 0, 0.004)
				_tone(b, i * 0.09, 1.3, f * 1.5, f * 1.5, 0.12 * n, 6.0)
				_metal(b, i * 0.09, 0.5, f * 2.0, 0.10, 9)
			if n == 3:
				_tone(b, 0, 1.6, 146.8, 146.8, 0.6, 2, 1, 0.05)
				_soften(b, 0.7)
		"truck":
			_tone(b, 0, 0.7, 48, 74, 1.0, 2.2, 1, 0.08)
			_tone(b, 0, 0.7, 71, 112, 0.5, 2.4, 2, 0.08)
			_hiss(b, 0.45, 0.2, 2200, 900, 0.5, 12, 0.02, 300)
			_soften(b, 0.18)
		"truck_lost":
			_hiss(b, 0, 1.1, 4200, 200, 1.5, 4.5)
			_tone(b, 0, 0.7, 130, 32, 1.4, 6)
			for i in 4:
				_metal(b, 0.15 + i * 0.13, 0.35, 300 + 97 * ((i * 3) % 4), 0.3, 13)
		"crate":
			_hiss(b, 0, 0.09, 1400, 500, 1.0, 32)
			_tone(b, 0, 0.12, 190, 110, 0.8, 22)
			_metal(b, 0.08, 0.3, 1650, 0.2, 14)
		"raid":                                # a car horn and heavy boots, not the creatures' siren
			for t: float in [0.0, 0.26]:
				_tone(b, t, 0.2, 233, 233, 0.5, 1.0, 2, 0.01)
				_tone(b, t, 0.2, 294, 294, 0.45, 1.0, 2, 0.01)
			for i in 4:
				_tone(b, 0.6 + i * 0.17, 0.16, 100, 48, 1.3, 17)
				_hiss(b, 0.6 + i * 0.17, 0.07, 1200, 400, 0.6, 38, 0.002, 0, i + 1)
			_soften(b, 0.5)
		"wall_hit":
			_hiss(b, 0, 0.3, 2800, 400, 1.2, 17)
			_tone(b, 0, 0.25, 170, 60, 1.1, 14)
			_metal(b, 0, 0.35, 235, 0.35, 12)
		"elite_die":
			_tone(b, 0, 1.1, 260, 36, 1.2, 3.2, 1)
			_hiss(b, 0, 1.2, 4000, 220, 1.1, 4)
			for i in 3:
				_metal(b, 0.1 + i * 0.1, 0.9, [587.3, 440.0, 293.7][i], 0.3, 4)
		"chain_slam":
			_tone(b, 0, 1.1, 120, 26, 2.0, 4.2)
			_hiss(b, 0, 1.0, 2600, 160, 1.5, 5)
			for i in 12:
				_metal(b, 0.05 + i * 0.075, 0.2, 820 + 170 * ((i * 5) % 7), 0.28 - i * 0.012, 20)
		"phase":
			_hiss(b, 0, 0.3, 300, 8000, 1.0, 1, 0.27)
			_tone(b, 0.3, 1.4, 180, 30, 2.0, 3)
			for f: float in [146.8, 155.6, 220.0, 311.1]:
				_tone(b, 0.3, 1.4, f, f, 0.4, 1.8, 1)
			_hiss(b, 0.3, 1.2, 6000, 300, 1.2, 4)
		"chapter":
			var chord := [[146.8, 220.0, 293.7], [174.6, 261.6, 349.2], [196.0, 293.7, 392.0], [293.7, 370.0, 587.3]]
			for i in 4:
				for f: float in chord[i]:
					_tone(b, i * 0.22, 2.0 if i == 3 else 0.3, f, f, 0.4, 1.6 if i == 3 else 3.0, 1, 0.012)
			_soften(b, 0.45)
		"mail":
			_hiss(b, 0, 0.12, 5000, 2500, 0.5, 26, 0.01, 1500)
			_tone(b, 0.06, 0.4, 1174.7, 1174.7, 0.5, 11)
			_tone(b, 0.15, 0.35, 880, 880, 0.4, 12)
		"rift_wave":
			_tone(b, 0, 1.3, 58, 73, 1.2, 1.4, 1, 0.3)
			_hiss(b, 0, 1.3, 200, 2600, 1.0, 0.8, 0.8)
			for i in 3:
				_metal(b, 0.5 + i * 0.12, 0.8, 349.2 + i * 41.0, 0.18, 5)
			_soften(b, 0.35)
	if id in ["clash", "hit", "crit", "block", "slam", "wreck", "stagger", "hurt", "build", "broken", "boom", "finisher", "gun_shotgun", "gun_pistol", "gun_cannon", "gun_rail", "spikes", "wall_hit", "chain_slam", "phase", "truck_lost"]:
		_crush(b, 2.4 if id == "clash" else 1.7)       # squeezed, so the ring carries as loudly as the hit
	return b


# ---------------------------------------------------------------- music: loops of the same length, in D minor

func _make_music() -> void:
	for id in LAYERS:
		_keep("m:" + id, _loop(id), true, {"drone": 0.55, "pulse": 0.5, "tick": 0.3, "arp": 0.28, "drums": 0.8, "bossbass": 0.62, "bosslead": 0.42,
			"riftpad": 0.55, "riftbell": 0.32, "riftbeat": 0.7, "boardbass": 0.42, "boardchoir": 0.5, "boardlead": 0.4}[id])


func _loop(id: String) -> PackedFloat32Array:
	var total := BEAT * 4 * BARS
	var b := _new(total)
	var root := [36.71, 36.71, 43.65, 34.65]        # D, D, F, C#
	match id:
		"drone":
			# whole cycles per loop, so the ends meet
			var fs := [36.75, 73.5, 73.625, 110.0, 146.875]
			var am := [0.8, 0.4, 0.4, 0.22, 0.10]
			for j in fs.size():
				var w: float = TAU * fs[j] / RATE
				var lfo := TAU * (j % 3 + 1) / float(b.size())
				for i in b.size():
					b[i] += sin(w * i + 0.6 * sin(w * i)) * am[j] * (0.7 + 0.3 * sin(lfo * i + j))
		"pulse":
			for bar in BARS:
				for s in 8:
					if s in [2, 5]:
						continue
					_tone(b, (bar * 4 + s * 0.5) * BEAT, 0.24, root[bar] * 2.0 * 1.02, root[bar] * 2.0, 0.8 if s % 4 == 0 else 0.5, 9, 1, 0.004)
			_soften(b, 0.09)
		"tick":
			for s in BARS * 16:
				_hiss(b, s * BEAT * 0.25, 0.05, 9000, 7000, [0.9, 0.25, 0.45, 0.25][s % 4], 60, 0.001, 4000, s + 1)
				if s % 16 in [4, 12]:
					_metal(b, s * BEAT * 0.25, 0.3, 517, 0.22, 15)
		"arp":
			var notes := [293.7, 440.0, 349.2, 587.3, 440.0, 349.2, 293.7, 220.0]
			for s in BARS * 8:
				var f: float = notes[(s * 3 + s / 8) % 8] * (0.944 if s >= 24 else 1.0)
				_tone(b, s * BEAT * 0.5, 0.24, f, f, 0.6, 11, 2, 0.003)
				if s < BARS * 8 - 1:
					_tone(b, (s + 0.75) * BEAT * 0.5, 0.12, f, f, 0.2, 14, 2, 0.003)
			_soften(b, 0.3)
		"drums":
			for bar in BARS:
				var t := bar * 4 * BEAT
				for k: float in ([0.0, 0.75, 1.5, 2.5, 3.25] if bar % 2 == 0 else [0.0, 0.75, 1.5, 2.25, 2.75, 3.5]):
					_tone(b, t + k * BEAT, 0.3, 165, 42, 1.3, 10)
					_hiss(b, t + k * BEAT, 0.02, 4000, 2000, 0.4, 90)
				for k: float in [1.0, 3.0]:
					_hiss(b, t + k * BEAT, 0.22, 5200, 1500, 1.1, 17, 0.001, 250, bar + 2)
					_tone(b, t + k * BEAT, 0.14, 240, 150, 0.6, 20)
			for i in 4:
				_tone(b, (14.0 + i * 0.5) * BEAT, 0.2, 150 - i * 14, 80 - i * 8, 0.9, 13)
			_crush(b, 1.4)
		"bossbass":
			for bar in BARS:
				for s in 16:
					if s in [3, 7, 10, 15]:
						continue
					var f: float = root[bar] * 2.0 * (1.5 if s == 14 else (1.06 if s == 6 else 1.0))
					var t := (bar * 4 + s * 0.25) * BEAT
					_tone(b, t, 0.13, f, f, 0.8, 5, 1, 0.003)
					_tone(b, t, 0.13, f * 1.01, f * 1.01, 0.6, 5, 2, 0.003)
			_crush(b, 2.6)
			_soften(b, 0.2)
		"bosslead":
			var line := [[0.0, 293.7, 1.5], [1.5, 277.2, 0.5], [2.0, 293.7, 1.0], [3.0, 349.2, 1.0], [4.0, 440.0, 2.0], [6.0, 415.3, 2.0], [8.0, 349.2, 1.5], [9.5, 329.6, 0.5], [10.0, 293.7, 2.0], [12.0, 277.2, 2.0], [14.0, 220.0, 1.9]]
			for n: Array in line:
				for d: float in [0.5, 0.503, 1.0, 1.006]:
					_tone(b, n[0] * BEAT, n[2] * BEAT, n[1] * d, n[1] * d, 0.35, 0.7, 1, 0.03)
			_soften(b, 0.22)
		"riftpad":                             # glass rubbed slowly: a chord that breathes, ends meeting
			var fs := [73.5, 110.0, 164.75, 165.125, 233.0, 329.625]
			for j in fs.size():
				var w: float = TAU * fs[j] / RATE
				var lfo := TAU * (j % 4 + 1) / float(b.size())
				for i in b.size():
					b[i] += sin(w * i) * [0.6, 0.45, 0.35, 0.35, 0.22, 0.16][j] * (0.55 + 0.45 * sin(lfo * i + j * 1.7))
		"riftbell":
			for n: Array in [[0.0, 1174.7], [1.5, 932.3], [3.0, 1318.5], [6.0, 880.0], [7.5, 659.3], [9.0, 1174.7], [10.5, 698.5], [13.0, 932.3]]:
				for e in 3:                          # and its echoes
					var t: float = (n[0] + e * 0.75) * BEAT
					if t < total - 0.1:
						_tone(b, t, minf(1.6, total - t), n[1], n[1], 0.5 * pow(0.45, e), 3.2)
						_tone(b, t, minf(0.8, total - t), n[1] * 2.76, n[1] * 2.76, 0.12 * pow(0.45, e), 7)
		"riftbeat":
			for bar in BARS:
				var t := bar * 4 * BEAT
				for k: float in [0.0, 0.5, 2.0, 2.5, 3.5]:
					_tone(b, t + k * BEAT, 0.42, 92, 34, 1.4 if k in [0.0, 2.0] else 0.8, 8)
				_hiss(b, t + 1.0 * BEAT, 0.3, 900, 300, 0.9, 11, 0.002, 60, bar + 1)
				_metal(b, t + 3.0 * BEAT, 0.45, 208, 0.35, 9)
				for s in 8:
					_tone(b, t + s * 0.5 * BEAT, 0.16, root[bar] * 4.0, root[bar] * 4.0, 0.22, 12, 1)
			_crush(b, 1.3)
		"boardbass":                           # an office clock that wants you dead
			for bar in BARS:
				for s in 8:
					var f: float = [36.71, 34.65, 32.70, 34.65][bar] * 2.0 * [1.0, 1.0, 2.0, 1.0, 1.0, 1.5, 2.0, 1.06][s]
					var t := (bar * 4 + s * 0.5) * BEAT
					_tone(b, t, 0.23, f, f, 0.9, 4, 1, 0.003)
					_tone(b, t, 0.23, f * 0.5, f * 0.5, 0.6, 3, 0, 0.003)
					_metal(b, t, 0.05, 2100 if s % 2 == 0 else 1600, 0.14, 60)
			_crush(b, 2.0)
			_soften(b, 0.3)
		"boardchoir":
			for bar in BARS:
				for f: float in [[146.8, 220.0, 349.2], [138.6, 220.0, 329.6], [130.8, 220.0, 311.1], [138.6, 207.7, 329.6]][bar]:
					for d: float in [0.996, 1.0, 1.005]:
						_tone(b, bar * 4 * BEAT, 4 * BEAT, f * d, f * d, 0.3, 0.15, 1, 0.12)
			_soften(b, 0.16)
		"boardlead":
			for n: Array in [[0.0, 587.3, 0.75], [0.75, 554.4, 0.75], [1.5, 587.3, 0.5], [2.0, 698.5, 2.0], [4.0, 659.3, 0.75], [4.75, 554.4, 0.75], [5.5, 440.0, 2.5], [8.0, 622.3, 0.75], [8.75, 587.3, 0.75], [9.5, 523.3, 0.5], [10.0, 440.0, 2.0], [12.0, 554.4, 1.0], [13.0, 659.3, 1.0], [14.0, 830.6, 1.9]]:
				for d: float in [0.5, 1.0, 1.005]:
					_tone(b, n[0] * BEAT, n[2] * BEAT, n[1] * d, n[1] * d, 0.4, 1.1, 1, 0.012)
			_soften(b, 0.3)
	return b


static func _soften(b: PackedFloat32Array, k: float) -> void:
	var a := 0.0
	var c := 0.0
	for i in b.size():
		a += (b[i] - a) * k
		c += (a - c) * k
		b[i] = c
