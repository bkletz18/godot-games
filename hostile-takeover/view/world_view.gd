class_name WorldView
extends Node3D
## Draws the whole world: a real 3D scene seen from a tilted camera, with pixel sprites standing in it like cards.
## It only reads the state. Metres on the map (x, y) are Vector3(x, 0, y) here, and the camera never turns, so up on screen is always -y.
##
## setup(world, my_cid) / clear()      start and end of a game
## set_local_fighter(net)              your own fighter, straight from this machine
## show_state(state, delta)            every frame
## play_event(event)                   contract events and fighter fx
## mouse_ground(screen) / world_to_screen(at, height)
## set_mode("play" | "build"), set_ghost(kind, cell, ok, why), zoom_by(steps), allow_zoom
## set_help(kind)                      good spots for a building while placing it, "" = off
## inside                              you are in the Rift or in the town: the land is hidden and ViewRift (rift.gd) or ViewTown (town.gd) is shown
## in_town                             ... and it is the town
## rift_places()                       metres of the two gates and the chest in the Rift's "choose" moment
## lock = fid, cue = Fighter.incoming()   set both every frame
## Sounds go out through Audio.cue(), which does nothing when there is no Audio node.

const FOV := 26.0
const PLAY := {"pitch": 45.0, "dist": 36.0}
const VISTA := {"pitch": 37.0, "dist": 46.0}      # in the town: flatter and further off, so the clouds and the towers are in the picture
const BUILD := {"pitch": 58.0, "dist": 74.0}
const LAMPS := 16                     # the most real lights besides the one that follows you. Settings.LEVELS says how many are used
const ROW_FADE := 0.35                # how strongly one bomb of a row is drawn
const SCAN := 60                      # buildings looked at in one frame
const FAR := 60.0                     # creatures further away than this are not drawn or followed
const ORANGE := Color(1.0, 0.42, 0.06)
const DANGER := Color(1.0, 0.03, 0.08)
const TEAL := Color("2ff3d6")
const VIOLET := Color("9a4dff")
const ICE := Color(0.80, 0.92, 1.0)   # crystal and cold lamps: pale, never the player's teal
const WAKE_IN := 1.0                  # seconds until a woken boss has taken the light away
const WAKE_OUT := 1.4                 # and until it is back
const WAKE_LAMPS := 0.45              # what is left of every lamp then
const WAKE_AIR := 0.78                # and of the light in the air
const WAKE_LAMPS_HIRED := 0.22        # one who isn't the Land's (all but the Warden) also drowns the portal's violet
## The open air is black ink and silver, like the inked characters: no blue in the light, so silver reads as silver
const MOON := Color("c9ccd2")
const MOON_E := 6.4                   # how strong it is. The land is dyed darker by as much, so only what stands on it gets brighter
const AIR := Color("4a4b52")
const NIGHT := Color("08080a")        # far away, and behind everything
const HAZE := Color(0.15, 0.15, 0.17, 0.10)
const INK_GROUND := Vector3(0.48, 0.50, 0.52)
const INK_CLIFF := Vector3(0.42, 0.425, 0.435)
## What a boss turns the open air into while it fights: [air, far away, haze, moon]
const BOSS_AIR := {
	"warden": [Color("453d58"), Color("0b0713"), Color(0.17, 0.13, 0.26, 0.22), Color("c4c3dc")],       # faint violet
	"foreman": [Color("6e4236"), Color("180804"), Color(0.40, 0.15, 0.08, 0.32), Color("dcc0b0")],      # rust
	"repo": [Color("544a3a"), Color("100b05"), Color(0.28, 0.20, 0.10, 0.22), Color("d6ccba")],         # dirty amber
	"board": [Color("6a6455"), Color("0f0d08"), Color(0.36, 0.33, 0.25, 0.20), Color("efe4cc")]}        # bone gold
## Lamps are warm amber or cold white: teal is the player's colour and violet the Land's
const LAMP := {"hq": Color(1.0, 0.83, 0.58), "farm": Color(1.0, 0.80, 0.52), "drill": Color(0.85, 0.92, 1.0), "generator": Color(1.0, 0.62, 0.25), "kitchen": Color(0.85, 0.92, 1.0),
	"camp": Color(1.0, 0.72, 0.4), "mortar": Color(1.0, 0.6, 0.25), "warp_pad": Color(0.35, 0.65, 1.0),
	"refinery": Color(1.0, 0.5, 0.16), "factory": Color(1.0, 0.66, 0.3), "tower": ICE, "barracks": Color(0.8, 0.9, 1.0), "warehouse": Color(0.8, 0.9, 1.0),
	"armory": Color(1.0, 0.55, 0.22), "shield": Color(0.35, 0.65, 1.0), "reactor": ICE, "exchange": Color(1.0, 0.80, 0.50)}
## Where smoke or sparks leave a building, in metres from its middle and up
const STACK := {"generator": Vector2(0.3, 4.3), "refinery": Vector2(1.2, 6.6), "factory": Vector2(-1.6, 5.4), "kitchen": Vector2(0.9, 5.2), "drill": Vector2(0.9, 0.5), "farm": Vector2(0.4, 4.8), "armory": Vector2(1.2, 4.4), "reactor": Vector2(0.0, 6.0)}
const Held := preload("held.gd")
const Hero := preload("hero.gd")
const Beast := preload("beast.gd")
const Body := preload("body.gd")
const Relic := preload("relic.gd")
const Help := preload("help.gd")
const Tells := preload("tells.gd")
const Freight := preload("freight.gd")
const Siege := preload("siege.gd")
const RaidView := preload("raid.gd")
const BoxView := preload("box.gd")
const Moves := preload("moves.gd")
const Spells := preload("spells.gd")
const Forged := preload("forged.gd")
const Owns := preload("own.gd")
const Pings := preload("ping.gd")
const RIM_EDGE := 1.15                  # how bright the thin line in a player's colour round their fighter is
const RIM_GLOW := 0.9                   # and the pool of that colour on the ground under them
const HEAVY: Array[String] = ["heavy", "thrust", "flurry", "slam", "spin", "saw", "rise", "crush", "light"]
const BIG: Array[String] = ["warden", "foreman", "repo", "board"]
const BULKY: Array[String] = ["brute", "bulwark", "warden", "foreman", "repo", "board", "mech"]
const PEOPLE: Array[String] = ["thug", "enforcer"]      # hired by a rival: "from" sent them, "cid" is who they are after
const HOT := {"warden": Color("9a4dff"), "foreman": Color(1.0, 0.5, 0.12), "repo": Color(1.0, 0.45, 0.12), "board": Color(1.0, 0.90, 0.62)}
const TIER: Array[Color] = [Color("c3cedd"), Color("4aa8ff"), Color("b96bff"), Color("ffc24a")]
const GOLD := Color(1.0, 0.82, 0.30)
const SOLID := 1.15                    # how high above the ground a slash hangs
const SEEN_FLAT := 0.707               # how much of a ground direction's depth the play camera shows
const CUE_AT := 0.35                   # the parry signal always comes this long before the hit
const GUN_KICK := {"pistol": 0.35, "shotgun": 0.75, "rail": 0.6, "cannon": 0.9}
## How each weapon's cut looks: the shape of its trail (mark.gdshader style), its colour and how much of the company colour is in it
const TRAIL := {
	"pipe": {"style": 0, "c": Color("b9c8e0"), "mix": 0.25}, "sabre": {"style": 0, "c": Color("7ff4e6"), "mix": 0.45}, "daggers": {"style": 1, "c": Color("d6e6ff"), "mix": 0.2},
	"spear": {"style": 1, "c": Color("fff0c0"), "mix": 0.15}, "hammer": {"style": 2, "c": Color("ff9a3c"), "mix": 0.0}, "ripper": {"style": 3, "c": Color("ff5a2b"), "mix": 0.0},
	"edge": {"style": 4, "c": Color("c07bff"), "mix": 0.0}, "glaive": {"style": 3, "c": Color("ff4468"), "mix": 0.1},
	"wrench": {"style": 0, "c": Color("cfc4b4"), "mix": 0.25}, "breaker": {"style": 2, "c": Color("e8b070"), "mix": 0.0}, "drip": {"style": 1, "c": Color("f2e6d0"), "mix": 0.15},
	"bonesaw": {"style": 1, "c": Color("f2e6d0"), "mix": 0.15}, "cane": {"style": 0, "c": Color("dcebff"), "mix": 0.1}, "scythe": {"style": 3, "c": Color("cfe2ff"), "mix": 0.0},
	"bayonet": {"style": 1, "c": Color("ffc48a"), "mix": 0.0}, "knuckles": {"style": 2, "c": Color("e8a840"), "mix": 0.0}, "bar": {"style": 2, "c": Color("ffc24a"), "mix": 0.0}, "wrecker": {"style": 2, "c": Color("9a9aa4"), "mix": 0.0},
	"grinder": {"style": 3, "c": Color("ff9a3c"), "mix": 0.0}, "cable": {"style": 1, "c": Color("fff2cc"), "mix": 0.0}, "crutch": {"style": 0, "c": Color("e8d8b4"), "mix": 0.15}, "paddles": {"style": 4, "c": Color("fff2cc"), "mix": 0.0},
	"fan": {"style": 1, "c": Color("d2defa"), "mix": 0.0}, "mace": {"style": 2, "c": Color("b8d4f4"), "mix": 0.0}}
## The flash and the shots of guns that differ from the plain powder of a pistol. By gun, then by its twin
const POWDER := {"rail": Color(0.35, 1.0, 0.95), "cannon": Color(0.75, 0.4, 1.0), "arc": Color(1.0, 0.96, 0.84), "dart": Color(1.0, 0.9, 0.76), "needle": Color(1.0, 0.92, 0.8),
	"shard": Color(0.8, 0.9, 1.0), "icicle": Color(0.8, 0.9, 1.0), "returner": Color(1.0, 0.94, 0.82), "magnum": Color(1.0, 0.70, 0.24), "flamer": Color(0.95, 0.34, 0.05), "flushot": Color(0.85, 0.66, 0.10),
	"sprayer": Color(0.6, 0.55, 0.45), "wand": Color(0.70, 0.86, 1.0), "storm": Color(1.0, 0.95, 0.80), "cards": Color(0.94, 0.90, 0.80), "writ": Color(0.93, 0.85, 0.70), "gavel": Color(0.95, 0.62, 0.24)}
## 6.3: how each of the newer guns goes off: [size of the flash, does an empty case fly, how much it shakes, its sound, the pitch]
const REPORT := {"returner": [0.3, false, 0.05, "wind", 1.8], "cards": [0.0, false, 0.05, "paper", 1.5], "writ": [0.2, false, 0.12, "paper", 0.8], "gavel": [0.4, false, 0.1, "gavel", 1.4], "ticker": [0.45, true, 0.05, "gun_pistol", 1.45],
	"magnum": [1.3, true, 0.34, "gun_cannon", 1.5], "launcher": [0.7, false, 0.2, "shell_fire", 1.5], "flamer": [0.0, false, 0.03, "flame", 1.5], "cluster": [0.8, false, 0.25, "shell_fire", 1.8], "rivet": [0.4, false, 0.08, "nail", 1.5],
	"arc": [0.6, false, 0.12, "zap", 1.0], "spiker": [0.6, false, 0.28, "nail", 0.9], "tube": [1.0, false, 0.35, "shell_fire", 1.1], "dart": [0.1, false, 0.05, "thrust", 1.7], "flushot": [0.1, false, 0.06, "spray", 1.8],
	"sprayer": [0.0, false, 0.02, "spray", 1.3], "needle": [0.2, false, 0.15, "thrust", 1.3], "wand": [0.35, false, 0.05, "frost", 1.7], "shard": [0.4, false, 0.1, "glass", 1.7], "storm": [0.8, false, 0.2, "thunder", 1.8], "icicle": [0.6, false, 0.3, "frost", 1.2]}
## What a hit feels like by "how": number size and colour, seconds of hitstop, shake
const FEEL := {
	"spark": [15, Color("c9b6ff"), 0.0, 0.0],
	"melee": [20, Color(1, 0.97, 0.92), 0.05, 0.1], "heavy": [28, Color(1, 0.9, 0.7), 0.06, 0.3], "gun": [18, Color(1.0, 0.85, 0.45), 0.012, 0.0], "spell": [22, Color(0.72, 0.82, 1.0), 0.02, 0.1],
	"ult": [26, Color(1.0, 0.72, 0.95), 0.0, 0.0], "tower": [14, Color(0.45, 0.95, 0.85), 0.0, 0.0], "fence": [14, Color(0.5, 0.85, 1.0), 0.0, 0.0], "bleed": [13, Color(0.95, 0.25, 0.28), 0.0, 0.0], "burn": [13, Color(1.0, 0.55, 0.18), 0.0, 0.0]}

## 5.4: the power a fighter has built shows on them and on the weapon, a colour a level
const POWER_COL: Array[Color] = [Color(0.6, 0.65, 0.75), Color("7fd8ff"), Color("ffd24a"), Color("ff6a3c")]
const HIT_LVL: Array[float] = [1.0, 1.35, 1.7, 2.2]      # hit stop of a blow with that much power in it
const SHAKE_LVL: Array[float] = [0.0, 0.2, 0.35, 0.6]
const BEAM_COL := Color(1.0, 0.86, 0.55)
const LIGHT_COL := Color(1.0, 0.95, 0.78)


class Mover:
	## Smooths positions that arrive 15 to 30 times a second.
	var at := Vector2.INF
	var _a := Vector2.ZERO
	var _b := Vector2.INF
	var _t := 0.0
	var _gap := 0.04
	var _wait := 0.0

	func feed(p: Vector2, delta: float) -> void:
		_wait += delta
		_t += delta
		if p != _b:
			if at == Vector2.INF or at.distance_to(p) > 7.0:
				at = p
			_a = at
			_b = p
			_gap = clampf(lerpf(_gap, _wait, 0.3), 0.012, 0.1)
			_wait = 0.0
			_t = delta
		at = _a.lerp(_b, minf(_t / _gap, 1.0))


class FoeView:
	var node: MeshInstance3D
	var skin := ""                         # whose body it has: its own kind, but for the mech
	var move := Mover.new()
	var kind := ""
	var at := Vector2.ZERO
	var dir := 0.0
	var act := ""
	var t := 0.0                       # seconds into the act, kept running between updates
	var seen_t := -1.0
	var hp := 0.0
	var full := 1.0
	var ghost := 0.0                   # health bar's slow trail
	var posture := 0.0
	var cid := 0
	var top := 1.0
	var pose := ""
	var flash := 0.0
	var seq := -1
	var warned := false
	var struck := false
	var flip := 1.0
	var steps := 0.0
	var slow := 0.0
	var phase := 1
	var seen := 0.0                    # how long the lock marker has been on it
	var gone := 0.0                    # dissolving after it left the state
	var open := false                  # its shield hangs aside
	var friend := false                # fights for somebody: a guard or a tamed creature
	var from := 0                      # the rival who sent this thug
	var elite := false
	var lead := ""                     # 5.9: the move this leader carries, "" for everybody else
	var traits: Array = []
	var scale := 1.0
	var spin := 0.0
	var walked := 0.0                  # metres, for creatures with drawn moves
	var woke := 99.0                   # seconds since it slept
	var back := false                  # seen from behind
	var face := INF                    # where a true body has turned to, on the map


class FighterView:
	var node: MeshInstance3D
	var move := Mover.new()
	var pid := 0
	var at := Vector2.ZERO
	var dir := 0.0
	var act := ""
	var t := 0.0
	var seen_t := -1.0
	var hp := 1.0
	var full := 1.0
	var down := false
	var weapon := "pipe"
	var title := ""
	var color := Color.WHITE
	var look := 0
	var tint := 0.0
	var pose := ""
	var flash := 0.0
	var red := 0.0
	var flip := 1.0
	var steps := 0.0
	var trail := 0.0
	var slashed := false
	var cuts := 0
	var side := 1.0
	var hold: MeshInstance3D           # what the hand holds
	var gun := ""
	var grip := 0.0                    # its angle in the hand, radians, as if facing right
	var arm := INF                     # map direction it points along during a cut or a shot, INF = as the pose says
	var kick := 0.0
	var charge := 0.0                  # how far a heavy blow has been drawn, shows on the weapon
	var fire := INF                    # a shot to show as soon as the gun is up: its direction
	var beat := 9.0                    # seconds since the last beat of an ultimate
	var ending := 9.0
	var foe_side := 1.0
	var away := false                  # on the other side of the portal
	var clip := ""                     # the drawn move and the number of its picture
	var frame := 0.0
	var pace := 0.0                    # metres a second, smoothed
	var going := Vector2.RIGHT         # which way he moves
	var foot := Vector3.ZERO
	var cut_t := INF                   # how far into the blow the trail of the blade has been drawn
	var path: Array[Array] = []        # [born, hand, tip, metres travelled] along that trail
	var way := 0.0
	var face := INF                    # where his true body has turned to, on the map
	var last3 := Transform3D()         # the same a frame ago
	var frame3 := Transform3D()        # from his body's own metres to the world
	var point := Vector3(0, 0, 1)      # the way his weapon points, seen by his body
	var hand := "blade"                # what he fights with: "blade" or "gun"
	var shape := ""                    # what the mouse made of this blow
	var power := 0.0                   # 0..3 built
	var lvl := 0                       # power in the blow that is out
	var ride := 0                      # the creature he sits in
	var how := ""                      # 5.11: which of the moves made by hand he does: a key of Hero.SHOTS or Hero.FLASHES
	var said := ""                     # what the shot or the flash of just now was, from the event,
	var said_at := -9.0                # and when
	var tail := ""                     # the act he still comes back from while he stands still
	var tail_t := 0.0
	var own := ""                      # 6.3: act "own": whose attack,
	var own_what := ""                 # and which: "light" or "heavy"
	var high := 0.0                    # metres off the ground in the middle of it


class BuildView:
	var node: Node3D                   # a model, or a card when there is no model of it
	var solid := false                 # it is a model
	var id := 0
	var kind := ""
	var cid := 0
	var cell := Vector2i.ZERO
	var mid := Vector2.ZERO
	var front := 0.0
	var size := Vector2.ZERO
	var top := 2.0
	var hp := 1.0
	var full := 1.0
	var level := 0
	var busy := false
	var short := ""
	var mine := false
	var smoke := 0.0
	var flash := 0.0
	var glow := 1.0
	var born := 0.0
	var crop := ""
	var grown := 0.0
	var worked := 0.0
	var ripe := false
	var load: Dictionary = {}          # goods waiting for a truck
	var store: Dictionary = {}         # what a siege camp holds
	var marked := 0.0
	var prey := false                  # a rival's, and you are at war: hit it


signal signalled(fid: int, left: float, red: bool)      # the parry sound just went off (for tests)

static var now: WorldView                # the view while a game is shown, else null
static var models: Script              # BuildModels, or null when that file is missing

var live := false
var me := 0                            # me as a fighter: my pid
var firm := 0                          # my company
var me_at := Vector2.ZERO
var world: Object
var camera := Camera3D.new()
var env := Environment.new()
var fx: ViewFx
var overlay: ViewOverlay
var terrain: ViewTerrain
var rift: ViewRift
var town: ViewTown
var inside := false                    # you stand in the Rift, in the town or in the ore depot: the land is hidden
var in_town := false
var hall := false                      # and this says it is the ore depot (halls.gd)
var halls: ViewHalls
var tells: Tells                       # elites, traits, raids, loot beams
var freight: Freight                   # trucks and crates
var deck: RefCounted                   # what the cards on a player's moves look like (view/deck.gd)
var spells: Spells                     # 6.2: what every spell looks like
var moves: Moves                       # 5.6: drawn attacks, the class ultimates and caught shots, for every player
var owns: Owns                         # 6.3: the attacks that belong to one item
var forged: Forged                     # 6.3: the forge's abilities on the item in the hand, and its hammer
var siege: Siege                       # the lair, the Warden's hardening, anchors, shells, marks, a mate who is down
var raid: RaidView                     # 5.12: the ore depot: walls, guns, spawners, the core and the marks on them
var boxes: BoxView                    # the severance package a beaten boss leaves, and the light that climbs out of it
var pings: Pings                       # what players point at
var rim := 1.0                         # 0 = fighters without their colour on them (for a picture of before)
var foes: Dictionary = {}              # fid -> FoeView
var fighters: Dictionary = {}          # cid -> FighterView
var builds: Dictionary = {}            # bid -> BuildView
var near_builds: Array[BuildView] = []
var build_k := 0.0                     # 0 play .. 1 build camera
var zoom := 1.0
var ghost_kind := ""
var ghost_rect := Rect2()
var ghost_ok := true
var ghost_text := ""
var here := Vector2i(-1, -1)                      # the plot the guide wants you to buy
var allow_zoom := true
var lesson := false                    # a lesson or a page of What's new: nothing about it is written down
var lock := 0                          # fid of the locked target
var cue: Dictionary = {}               # what is about to hit me: Fighter.incoming()
var help: Help
var ring := {}                         # the parry ring this frame, for the overlay: {"left","red","sure","way","fade"}
var frame_ms := 0.0                    # script time of the last show_state

var _mode := "play"
var _root: Node3D
var _home: Node3D                      # everything that belongs to the land, hidden while you are in the Rift
var _trails: MeshInstance3D
var _mats: Dictionary = {}             # art name -> ShaderMaterial
var _sprite: Shader = preload("sprite.gdshader")
var _grade := ShaderMaterial.new()
var _motes := ShaderMaterial.new()
var _moon := DirectionalLight3D.new()
var _hand := OmniLight3D.new()         # follows you
var _lamps: Array[OmniLight3D] = []
var _lamp_of: Array[Dictionary] = []
var _wants: Array[Dictionary] = []     # places that would like a real light this moment
var _spots: Array[Dictionary] = []     # the ones that don't move
var _flashes: Array[Dictionary] = []   # short lights: shots, blows, explosions
var _local: Dictionary = {}
var _state: Dictionary = {}
var _focus := Vector2.ZERO
var _dist := 33.0
var _pitch := 45.0
var _push := 0.0                       # 1 = the low, close picture of a boss fight
var _stretch := 1.414
var _shake := 0.0
var _held_at := -9.0                   # and when it last stood still in it
var _ult_till := -9.0                  # until then my own ultimate is on, on the clock of fx
const WARM_FOR := 20                       # pictures it stands there
var _warm := WARM_FOR
var _warm_node: Node3D
var _stop := 0.0                       # hitstop left
var _hurt := 0.0
var _down := 0.0
var _boss := 0.0
var _wake := 0.0                       # 0..1: a boss is awake and takes the light away (edges black, lamps dim)
var _dim := 1.0                        # what the lamps were last told
var _anger := 0.0
var _tick := 0.0
var _look_t := 0.0
var _pads_key := 0
var _near_key := 0
var _near_due := false
var _scan_i := -1                      # the round through all buildings: how far it is, -1 = resting
var _scan_list: Array = []
var _scan_pads := 0
var _scan_near := 0
var _scan_found: Array[BuildView] = []
var _scan_around: Array[BuildView] = []
var _around: Array[BuildView] = []     # everything within reach of the camera, a little more than near_builds
var _still_key := 0
var _crop_mm: Dictionary = {}          # crop art -> MultiMesh
var _crop_t := 0.0
var _shots: Dictionary = {}            # id -> Mover
var _tractors: Dictionary = {}         # cid -> {"node","at","flip"}
var _ghost: MeshInstance3D
var _ghost_model: Node3D
var _seen := Rect2()
var _last_clash := -9.0
var _rng := RandomNumberGenerator.new()
var _checks: Script
var _rules: Script = Fighter
var _see_through: Array[ShaderMaterial] = []      # land, plants and rocks that open up in front of creatures
var _foot := 0.0                       # height of the ground the camera goes by
var _lines := 0                        # height of the window then
var _look := -1                        # Settings.changes when the graphics were last set up
var _lamp_n := 7                       # lamps used at this quality
var _laid_at := Vector2.INF            # where the camera was when the still things around it were laid out
var _laid := -1
var _laid_wide := 0.0
var _nests := {}
var _caches := {}
var _flat: ImageTexture                # a height map without heights, for the Rift
var _post_sets := {}                   # cid -> {"mm","list"}: fence posts, one draw a company
var _graves: Dictionary = {}
var _risen: Dictionary = {}            # spikes already shown
var _cued: Array[Array] = []            # hits that have had their signal: [fid, when they land]
var _cue_left := 9.0
var _clock := 0.0                      # real seconds: unlike fx.now it doesn't stop in a hitstop
var _cue_key := ""
var _rolled := ""
var _ult := 0.0
var _white := 0.0
var _duel := Vector2(0.5, 0.5)
var _lock_was := 0
var _portal_at := (Vector2(Defs.PORTAL_CLAIM) + Vector2(0.5, 0.5)) * Defs.CLAIM * Defs.CELL
var _gate_at := _portal_at + Vector2(0, -14)      # the portal stands at the back of the arena, out of the fight
var _card := QuadMesh.new()


func _ready() -> void:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == "Checks":
			_checks = load(c.path)
		elif c["class"] == "BuildModels":
			models = load(c.path)
	camera.fov = FOV
	camera.near = 4.0
	camera.far = 260.0
	add_child(camera)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("04050a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AIR
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("0a1020")
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.2
	env.tonemap_white = 1.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	camera.environment = env
	_moon.light_color = MOON
	_moon.light_energy = 4.6
	_moon.light_specular = 0.25
	_moon.look_at_from_position(Vector3(-0.74, 0.62, 0.26), Vector3.ZERO)      # low, from the left and a little in front: shadows lie to the right and every step in the land shows its shape
	_moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_moon.directional_shadow_fade_start = 0.95
	_moon.shadow_bias = 0.04
	_moon.shadow_normal_bias = 1.2
	_moon.shadow_opacity = 0.84                 # a shadow is dark, never a hole: whoever stands in it can be seen
	add_child(_moon)
	_hand.light_color = Color("ffd0a0")
	_hand.light_energy = 2.1
	_hand.omni_range = 13.0
	_hand.omni_attenuation = 1.1
	_hand.light_specular = 0.0
	_hand.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_hand.shadow_bias = 0.08
	add_child(_hand)
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.omni_attenuation = 1.2
		l.light_energy = 0.0
		l.light_specular = 0.4
		l.light_volumetric_fog_energy = 0.3
		l.light_size = 0.15
		l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		l.shadow_bias = 0.08
		l.shadow_opacity = 0.9
		l.visible = false
		add_child(l)
		_lamps.append(l)
		_lamp_of.append({})
	help = Help.new(self)
	tells = Tells.new(self)
	freight = Freight.new(self)
	siege = Siege.new(self)
	raid = RaidView.new(self)
	boxes = BoxView.new(self)
	moves = Moves.new(self)
	deck = preload("deck.gd").new(self)
	forged = Forged.new(self)
	owns = Owns.new(self)
	pings = Pings.new(self)
	_card.size = Vector2.ONE
	_card.center_offset = Vector3(0, 0.5, 0)
	_card.custom_aabb = AABB(Vector3(-0.6, -0.1, -0.6), Vector3(1.2, 2.6, 1.2))
	fx = ViewFx.new()
	add_child(fx)
	spells = Spells.new(self)
	add_child(spells)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = QuadMesh.new()
	mm.instance_count = 170
	for i in 170:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(randf(), randf(), randf())))
	var mn := MultiMeshInstance3D.new()
	mn.multimesh = mm
	_motes.shader = preload("motes.gdshader")
	mn.material_override = _motes
	ViewFx.wide(mn)
	mn.name = "Motes"
	add_child(mn)
	var under := CanvasLayer.new()
	under.layer = -10
	add_child(under)
	_sky.shader = preload("sky.gdshader")
	_sky.render_priority = -1                  # over the pools of light, under every warning
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	var sky := _haze
	sky.mesh = sheet
	sky.material_override = _sky
	ViewFx.wide(sky)
	add_child(sky)
	_make_stones()
	var grade := ColorRect.new()
	_grade.shader = preload("grade.gdshader")
	grade.material = _grade
	grade.set_anchors_preset(Control.PRESET_FULL_RECT)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.add_child(grade)
	overlay = ViewOverlay.new()
	overlay.view = self
	under.add_child(overlay)
	_flat = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RF))
	_show_all(false)


## Lights, shadows and air for the chosen quality. Runs again whenever a setting changes.
func _dress_up() -> void:
	_look = Settings.changes
	var vp := get_viewport()
	Settings.dress(vp)
	_lamp_n = Settings.look("lamps")
	var moon := Settings.moon()
	_moon.shadow_enabled = moon > 0
	if terrain:
		terrain.set_level(Settings.level())
	if moon > 0:
		RenderingServer.directional_shadow_atlas_set_size(moon, false)
	var soft: int = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][Settings.level()]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(mini(soft, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM))
	var cast := Settings.casters()
	_hand.shadow_enabled = cast > 1
	_hand.shadow_caster_mask = 0xffffffff & ~ViewTerrain.SHADE_LAYER
	for i in LAMPS:
		_lamps[i].shadow_caster_mask = 0xffffffff & ~ViewTerrain.SHADE_LAYER
		_lamps[i].shadow_enabled = i < cast - (1 if cast > 1 else 0)
		if i >= _lamp_n:
			_lamp_of[i] = {}
			_lamps[i].visible = false
	env.ambient_light_energy = 0.52 if Settings.plus() else 1.15      # the simple renderer mixes light darker
	env.adjustment_contrast = 1.1 if Settings.plus() else 1.0
	var ao: int = Settings.look("ao") if Settings.plus() else 0
	env.ssao_enabled = ao > 0
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.6
	env.ssao_power = 1.4
	env.ssao_light_affect = 0.25
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW if ao < 2 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	var fog: bool = Settings.look("fog") and Settings.plus()
	env.volumetric_fog_enabled = fog
	env.volumetric_fog_density = 0.0 if in_town else 0.006
	env.volumetric_fog_albedo = Color("8fa4d0")
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_amount = 0.85
	_moon.light_volumetric_fog_energy = 0.15
	env.volumetric_fog_length = 90.0
	(get_node("Motes") as MultiMeshInstance3D).multimesh.visible_instance_count = Settings.look("motes")


func _show_all(on: bool) -> void:
	live = on
	now = self if on else (null if now == self else now)
	visible = on
	(overlay.get_parent() as CanvasLayer).visible = on


## my_pid: me as a fighter. my_cid: my company, worked out from the state when left out (versus: the same number).
func setup(w: Object, my_pid: int, my_cid := 0) -> void:
	clear()
	world = w
	me = my_pid
	firm = my_cid if my_cid > 0 else my_pid
	_root = Node3D.new()
	add_child(_root)
	_home = Node3D.new()
	_root.add_child(_home)
	inside = false
	in_town = false
	terrain = ViewTerrain.new()
	_home.add_child(terrain)
	terrain.build(world, _mats)
	terrain.set_level(Settings.level())
	RenderingServer.global_shader_parameter_set("height_size", Vector2(Defs.LAND) * Defs.CELL)
	RenderingServer.global_shader_parameter_set("height_map", terrain.height_tex)
	rift = ViewRift.new()
	_root.add_child(rift)
	rift.build(self, terrain.noise)
	town = ViewTown.new()
	_root.add_child(town)
	town.build(self, terrain.noise)
	halls = ViewHalls.new()
	_root.add_child(halls)
	halls.build(self)
	_see_through = [terrain.ground, terrain.cliff]
	for id: String in _mats:
		if id.begins_with("rock_") or id.begins_with("tree_") or id.begins_with("deposit_") or id in ["grave", "iron"] or id.begins_with("r:rift"):
			_see_through.append(_mats[id])
	freight.build()
	siege.build(world)
	_ink()
	var p := _stand("portal", _home)
	p.position = Vector3(_gate_at.x, 0, _gate_at.y)
	_spots = [{"id": "portal", "at": _gate_at + Vector2(0, 2.2), "h": 3.5, "c": VIOLET, "e": 3.2, "r": 15.0, "w": 3.0},
		{"id": "arena", "at": _portal_at + Vector2(0, 3), "h": 7.0, "c": Color("9fb4e8"), "e": 2.6, "r": 19.0, "w": 2.5}]
	for kind: String in ["crawler", "spitter", "brute", "guard", "bulwark", "stalker", "needler", "warden", "foreman", "repo", "board", "thug", "enforcer"]:      # load every pose now, not in the middle of a fight
		for pose: String in ["idle", "walk", "windup", "strike", "stagger", "hurt", "slam"]:
			if pose not in ["hurt", "slam"] or (pose == "slam") == (kind in BIG):
				_mat("foe_%s_%s" % [kind, pose])
		if Body.has(kind):
			_mat("body_" + kind)
		elif Beast.has(kind):
			_mat("beast_" + kind)
	for look in Sim.MOST_PLAYERS:
		_mat(("body_hero_%d" if Body.has("hero") else "hero_%d") % look)
		for f: String in Gear.STARTERS:
			if Body.has("hero"):
				_mat("body_%s_%d" % [Body.hero(f), look])
	if models:                               # the first of each kind costs up to 0.2 s
		for kind: String in Defs.BUILDS:
			if models.has(kind):
				models.mesh(kind, 0)
		models.make("hq", 0, Color.WHITE).free()
	for id: String in Defs.WEAPONS.keys() + Defs.GUNS.keys():
		if Held.ready():
			_mat("held_" + id)
			if Body.has("hero"):
				Held.solid(id)
				for look in Sim.MOST_PLAYERS:
					_mat("solid_%s_%d" % [id, look])
	_ghost = _stand("build_farm", _home)
	_ghost.visible = false
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scan_i = -1
	_look = -1
	_laid_at = Vector2.INF
	_pads_key = 0
	_still_key = 0
	_focus = Vector2.INF
	_show_all(true)


## Back to nothing, ready for another setup
func clear() -> void:
	if _root:
		_root.queue_free()
		_root = null
	for d: Dictionary in [foes, fighters, builds, _mats, _crop_mm, _shots, _tractors, _graves, _risen, _nests, _caches]:
		d.clear()
	_local = {}
	_state = {}
	near_builds.clear()
	_around.clear()
	_flashes.clear()
	_warm = WARM_FOR
	_warm_node = null
	_ghost_model = null
	_cued.clear()
	_post_sets.clear()
	help.clear()
	tells.clear()
	freight.clear()
	siege.clear()
	raid.clear()
	boxes.clear()
	moves.clear()
	deck.clear()
	spells.clear()
	forged.clear()
	owns.clear(true)
	pings.clear()
	rift = null
	town = null
	halls = null
	hall = false
	_home = null
	inside = false
	in_town = false
	lock = 0
	cue = {}
	ring = {}
	_ult = 0.0
	_white = 0.0
	_spots.clear()
	_wants.clear()
	ghost_kind = ""
	_stop = 0.0
	_shake = 0.0
	_hurt = 0.0
	_down = 0.0
	_boss = 0.0
	_wake = 0.0
	build_k = 0.0
	for i in LAMPS:
		_lamp_of[i] = {}
		_lamps[i].visible = false
	fx.wipe()
	overlay.wipe()
	_show_all(false)


# ---------------------------------------------------------------- sprites

func _mat(id: String) -> ShaderMaterial:
	if not _mats.has(id) and (id.begins_with("body_") or id.begins_with("solid_")):
		var kind := id.get_slice("_", 1)
		var m := Held.solid_material(kind) if id.begins_with("solid_") else Body.material(kind)
		Body.set_stretch(m, _stretch)
		if id.begins_with("solid_"):
			m.set_shader_parameter("company", Color(Defs.COLORS[int(id.right(1))], 1.0))      # the ribbon on it
		elif kind.begins_with("hero"):
			m.set_shader_parameter("company", Color(Defs.COLORS[int(id.right(1))], 1.0))
			m.set_shader_parameter("bright", 1.25)
			m.set_shader_parameter("lift", 0.42)
			m.set_shader_parameter("shine", 0.7)       # the slits of the masks
		else:
			m.set_shader_parameter("shine", 1.6)
			m.set_shader_parameter("lift", 0.09 if kind in BIG else 0.13)
			m.set_shader_parameter("tall", kind in BULKY)
			(m.next_pass as ShaderMaterial).set_shader_parameter("tall", kind in BULKY)
		_mats[id] = m
	if not _mats.has(id) and id == "ghost_hero":
		_mats[id] = Body.ghost_material("hero")
		_mats[id].set_shader_parameter("stretch", _stretch)
	if not _mats.has(id) and id.begins_with("hero_"):
		_mats[id] = Hero.material(Defs.COLORS[int(id.right(1))])
		_mats[id].set_shader_parameter("stretch", _stretch)
	if not _mats.has(id) and Relic.HAS.has(id):
		_mats[id] = Relic.material(id, terrain.noise)
	if not _mats.has(id) and id.begins_with("beast_"):
		_mats[id] = Beast.material(id.trim_prefix("beast_"))
		_mats[id].set_shader_parameter("stretch", _stretch)
		_mats[id].set_shader_parameter("tall", id.trim_prefix("beast_") in BULKY)
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = _sprite
		m.set_shader_parameter("tex", Art.tex(id))
		m.set_shader_parameter("stretch", _stretch)
		if Freight.WHEELS.has(id):
			m.shader = preload("truck.gdshader")
			var size: Vector2 = Art.tex(id).get_size()
			for i in 2:
				var w: Vector4 = Freight.WHEELS[id][i]
				m.set_shader_parameter("wheel_" + "ab"[i], Vector4(w.x * size.x, w.y * size.y, w.z * size.x, w.w * size.y))
		if id.begins_with("ceo_"):
			m.set_shader_parameter("lift", 0.75)
		elif id.begins_with("foe_"):
			m.set_shader_parameter("lift", 0.5)
		elif id.begins_with("spirit_"):          # what a card calls up, cut out of its painting
			m.set_shader_parameter("lift", 0.38)
		elif id.begins_with("held_"):
			m.set_shader_parameter("lift", 0.35)
			m.set_shader_parameter("dip", true)
		elif id.begins_with("crop_"):
			m.set_shader_parameter("sway", 0.05)
		if id.begins_with("build_") and id != "build_fence" or id == "portal" or id.begins_with("gate_") or (id.begins_with("foe_") and id.get_slice("_", 1) in BULKY):
			m.set_shader_parameter("tall", true)
		_mats[id] = m
	return _mats[id]


func _stand(id: String, parent: Node3D = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = _card
	n.extra_cull_margin = 14.0             # the land's height is added on the graphics card
	(parent if parent else _root).add_child(n)
	_dress(n, id)
	return n


func _dress(n: MeshInstance3D, id: String) -> void:
	n.material_override = _mat(id)
	if Relic.HAS.has(id):                  # a true thing, in metres: nothing to stretch
		n.mesh = Relic.shape(id)
		n.scale = Vector3.ONE
		return
	var i := Art.info(id)
	n.scale = Vector3(i.w, i.h, 1)


# ---------------------------------------------------------------- camera

func set_mode(mode: String) -> void:
	_mode = mode


func zoom_by(steps: float) -> void:
	zoom = clampf(zoom * pow(1.1, steps), 0.7, 1.5)


func _unhandled_input(event: InputEvent) -> void:
	if live and allow_zoom and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1)


## Where the mouse meets the ground, which may lie up to a dozen metres above y = 0: walks along the ray until it is under the land, then halves the last step.
func mouse_ground(screen: Vector2) -> Vector2:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	if d.y > -0.01:
		return _focus if _focus != Vector2.INF else me_at
	var on := -o.y / d.y
	if inside or terrain == null:
		return Vector2(o.x + d.x * on, o.z + d.z * on)
	var near := maxf(0.0, (terrain.highest - o.y) / d.y)
	var was := near
	var k := near
	while k < on:
		var gap := o.y + d.y * k - terrain.height_at(Vector2(o.x + d.x * k, o.z + d.z * k))
		if gap <= 0.0:
			break
		was = k
		k = minf(k + maxf(0.1, gap * 0.55), on)      # big steps high up, small ones close to the land, so no brow is jumped over
	for i in 8:
		var m := (was + k) * 0.5
		if o.y + d.y * m <= terrain.height_at(Vector2(o.x + d.x * m, o.z + d.z * m)):
			k = m
		else:
			was = m
	return Vector2(o.x + d.x * k, o.z + d.z * k)


## Metres the ground lies above y = 0 at a place on the map. Only for drawing: the rules are flat.
func ground_y(at: Vector2) -> float:
	return 0.0 if terrain == null or World.off_land(at) else terrain.height_at(at)


## The place on the ground at (x, z) in the 3D scene
func on_ground(at: Vector2, height := 0.0) -> Vector3:
	return Vector3(at.x, ground_y(at) + height, at.y)


func world_to_screen(at: Vector2, height: float = 0.0) -> Vector2:
	return camera.unproject_position(Vector3(at.x, ground_y(at) + height * _stretch, at.y))


const WARM := Color(1.0, 0.62, 0.30)   # what the fire in a lamp adds to its colour
const LAMP_E := 4.2                   # and how much stronger lamps are than they were
const LAMP_R := 1.5
var _sky := ShaderMaterial.new()
var _haze := MeshInstance3D.new()
var _rubble := MultiMesh.new()         # round the feet of the big ones
var _loose := MultiMesh.new()
var _prints: Array[Dictionary] = []
var _loose_at := Vector2.INF
var _burn := 0.0                      # a clock for the flicker of lamps


## One stone: a crushed ball with flat faces
static func _stone() -> ArrayMesh:
	var b := SphereMesh.new()
	b.radius = 0.5
	b.height = 1.0
	b.radial_segments = 6
	b.rings = 3
	var a := b.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in ix:
		var p := v[i]
		var q := (p * 40.0).round()
		var k := 0.72 + 0.4 * fposmod(sin(q.x * 12.9 + q.y * 78.2 + q.z * 37.7) * 437.5, 1.0)
		st.add_vertex(Vector3(p.x * k, p.y * k * 0.75, p.z * k))
	st.generate_normals()
	return st.commit()


func _make_stones() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = Art.tex("ground_rock")
	m.albedo_color = Color(1.25, 1.12, 1.02)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 5.0
	m.roughness = 0.9
	m.metallic_specular = 0.15
	var mesh := _stone()
	for mm: MultiMesh in [_rubble, _loose]:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = 600 if mm == _rubble else 5000
		mm.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		ViewFx.wide(n)
		add_child(n)


func _put_stone(mm: MultiMesh, i: int, at: Vector2, size: float, seed_n: int, sink: float) -> void:
	var a := float(hash(seed_n) % 628) / 100.0
	var b := float(hash(seed_n * 3 + 1) % 100) / 100.0
	var t := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, (b - 0.5) * 0.9)
	t = t.scaled(Vector3(size * (0.8 + 0.6 * b), size * (1.1 - 0.4 * b), size))
	mm.set_instance_transform(i, Transform3D(t, on_ground(at, size * (0.18 - sink))))


## A foot has come down here: the ground stays broken for a while after it has gone
func _step_on(who: int, k: int, at: Vector2, wide: float) -> void:
	for p in _prints:
		if p.at.distance_to(at) < maxf(0.45, wide * 0.4):
			p.t = 0.0
			p.w = maxf(p.w, wide)
			return
	if _prints.size() < 24:
		_prints.append({"at": at, "w": wide, "t": 0.0, "age": 0.0, "id": hash([who, k, snappedf(at.x, 0.1)])})


func _show_prints(delta: float) -> void:
	var n := 0
	for i in range(_prints.size() - 1, -1, -1):
		var p := _prints[i]
		p.t += delta
		p.age += delta
		var gone := smoothstep(4.0, 6.0, p.t)
		if gone >= 1.0:
			_prints.remove_at(i)
			continue
		var up := smoothstep(0.0, 0.12, p.age)
		var left := smoothstep(1.1, 0.25, p.t)              # the stones crumble soon after the foot is lifted, only the cracks stay
		fx.decal(p.at, Vector2(p.w * 2.9, p.w * 2.3) * lerpf(0.6, 1.0, up), Color(0, 0, 0, 0.95 * (1.0 - gone)), 8, float(p.id % 97))
		for j in 16:
			if n >= 600 or left <= 0.0:
				break
			var h := hash(p.id + j * 71)
			var front := j < 11                              # most of them lie in front, over the sole
			var a := (0.12 + 0.76 * (j + 0.5) / 11.0) * PI if front else PI + float(h % 314) / 100.0
			var far: float = p.w * (0.44 + 0.36 * pow(float(h % 23) / 23.0, 2.0)) if front else p.w * (0.55 + 0.5 * float(h % 11) / 11.0)
			var size: float = p.w * (0.14 + 0.32 * pow(float((h / 7) % 10) / 10.0, 1.6)) * (1.0 if front else 0.7)
			_put_stone(_rubble, n, p.at + Vector2(cos(a), sin(a) * 0.62) * far, size * up * left, h, gone)
			n += 1
	_rubble.visible_instance_count = n


func _scatter() -> void:
	_loose_at = _focus
	var taken := {}
	for b: Dictionary in _state.get("builds", {}).values():
		for y in range(-1, 5):
			for x in range(-1, 5):
				taken[Vector2i(b.x + x, b.y + y)] = true
	raid.take_cells(_state, taken)
	var i := 0
	var mid := Vector2i((_focus / 0.7).floor())
	for y in range(-48, 40):
		for x in range(-58, 59):
			var c := mid + Vector2i(x, y)
			var h := hash(c) & 0xffff
			var many := 0.20 + 0.34 * sin(c.x * 0.13 + 2.0 * sin(c.y * 0.09)) * cos(c.y * 0.16 + 1.0)
			if float(h % 1000) / 1000.0 > many or i >= 5000:
				continue
			var at := (Vector2(c) + Vector2(float((h / 3) % 100), float((h / 11) % 100)) / 100.0) * 0.7
			var cell := Vector2i((at / Defs.CELL).floor())
			if taken.has(cell) or world.blocked(cell.x, cell.y) or world.steep(cell.x, cell.y):
				continue
			if float((h / 7) % 100) / 100.0 < terrain.calm_at(cell) * 1.1:
				continue
			var big := pow(float((h / 5) % 100) / 100.0, 4.0)
			_put_stone(_loose, i, at, 0.13 + 0.20 * float(h % 17) / 17.0 + 0.55 * big, h, 0.08)
			i += 1
	_loose.visible_instance_count = i


var _grass: Array[MultiMesh] = []      # one for each kind of tuft (flora.gd)
var _grass_at := Vector2.INF
var _grass_in := Rect2()


## The loose things on the ground go along with the camera
func _dress_land() -> void:
	_haze.visible = not inside
	if inside:
		_loose.visible_instance_count = 0
		_loose_at = Vector2.INF
		for g in _grass:
			g.visible_instance_count = 0
		_grass_at = Vector2.INF
		return
	if _loose_at.distance_to(_focus) > 6.0:
		_scatter()
	if _grass_at.distance_to(_focus) > 8.0 or not _grass_in.encloses(_seen):
		_grow()


func _grow() -> void:
	_grass_at = _focus
	_grass_in = _seen.grow(9.0)            # only where you can see it before it grows anew
	if _grass.is_empty():
		var m := ViewTerrain.flora(terrain.noise)
		m.set_shader_parameter("sway", 0.10)
		m.set_shader_parameter("tint", Vector3.ONE * 0.62)
		m.set_shader_parameter("cut", 0.0)
		for nr: int in ViewTerrain.Flora.SHAPES.grass:
			var g := MultiMesh.new()
			g.transform_format = MultiMesh.TRANSFORM_3D
			g.use_colors = true
			g.use_custom_data = true
			g.mesh = ViewTerrain.Flora.mesh("grass", nr)
			g.instance_count = 2000
			_grass.append(g)
			var n := MultiMeshInstance3D.new()
			n.multimesh = g
			n.material_override = m
			ViewFx.wide(n)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
	var taken := {}
	for b: Dictionary in _state.get("builds", {}).values():
		for y in range(-1, 6):
			for x in range(-1, 6):
				taken[Vector2i(b.x + x, b.y + y)] = true
	raid.take_cells(_state, taken)
	var many := [0, 0, 0]
	var from := Vector2i((_grass_in.position / 0.8).floor())
	var to := Vector2i((_grass_in.end / 0.8).ceil())
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			var c := Vector2i(x, y)
			var h := float(hash(c) % 1000) / 1000.0
			var patch := sin(c.x * 0.11 + 1.3) * cos(c.y * 0.17) + sin(c.x * 0.05 - c.y * 0.07)
			if h > patch * 0.34:
				continue
			var at := (Vector2(c) + Vector2(h, float(hash(c * 7) % 1000) / 1000.0)) * 0.8
			if siege.lair.distance_to(at) < 24.0:
				continue
			var cell := Vector2i((at / Defs.CELL).floor())
			if taken.has(cell) or world.blocked(cell.x, cell.y) or world.steep(cell.x, cell.y) or world.deposit(cell.x, cell.y) != "":
				continue
			var s := 0.75 + 0.75 * float(hash(c * 13) % 100) / 100.0
			var nr := [0, 1, 0, 1, 0, 1, 0, 1, 2][hash(c * 5) % 9] as int      # now and then a rose among it
			var i: int = many[nr]
			if i >= _grass[nr].instance_count:
				continue
			_grass[nr].set_instance_transform(i, Transform3D(Basis(Vector3.UP, h * 40.0).scaled(Vector3(s, s, s)), Vector3(at.x, 0, at.y)))
			_grass[nr].set_instance_color(i, Color.WHITE)
			_grass[nr].set_instance_custom_data(i, Color(0, 0, 0, 0))
			many[nr] += 1
	for nr in _grass.size():
		_grass[nr].visible_instance_count = many[nr]


func _move_camera(delta: float) -> void:
	build_k = move_toward(build_k, 1.0 if _mode == "build" else 0.0, delta * 3.2)
	var k := smoothstep(0.0, 1.0, build_k)
	var want := me_at
	var far: float = VISTA.dist if in_town else PLAY.dist
	var close := 0.0
	if _boss > 0.0 and foes.has(int(_state.get("boss", 0))):
		var b: FoeView = foes[int(_state.boss)]
		var d := b.at.distance_to(me_at)
		if d < 26.0:                      # low and as close as fits: from its head to your feet, clear of the bars above and below
			var tilt := sin(deg_to_rad(_pitch))
			var top := minf(b.at.y - b.top / tilt, me_at.y - 2.0 / tilt)
			var low := maxf(b.at.y, me_at.y)
			var both := 1.0 - smoothstep(12.0, 20.0, d)      # whoever walks off, to an anchor or the camp, takes the camera along
			want = me_at.lerp(Vector2(lerpf(me_at.x, b.at.x, 0.4), (top + low) * 0.5 + 0.8), both)
			far = lerpf(PLAY.dist, clampf(((low - top) * tilt + 2.0) / (2.0 * tan(deg_to_rad(FOV * 0.5)) * 0.66), PLAY.dist - 2.0, 54.0), both)
			close = 1.0 - smoothstep(16.0, 26.0, d)
	elif foes.has(lock):                  # lean towards the locked target
		var to: Vector2 = foes[lock].at - me_at
		want += to.limit_length(12.0) * 0.28
	var vp := get_viewport().get_visible_rect().size
	var m := get_viewport().get_mouse_position().clamp(Vector2.ZERO, vp)
	var lean := (m / vp - Vector2(0.5, 0.5)) * 2.0
	want += Vector2(lean.x * 2.4, lean.y * 2.0) * lerpf(1.0, 6.0, k)
	if in_town:
		want.y -= 2.5
	var cut := _focus == Vector2.INF
	_focus = want if cut else _focus.lerp(want, 1.0 - exp(-delta * lerpf(14.0, 5.0, k)))
	_dist = lerpf(_dist, lerpf(far, BUILD.dist, k) * zoom, 1.0 - exp(-delta * 6.0))
	_push = lerpf(_push, close, 1.0 - exp(-delta * 1.6))
	_pitch = lerpf(VISTA.pitch if in_town else PLAY.pitch - 4.0 * _push, BUILD.pitch, k)
	var s := 1.0 / cos(deg_to_rad(_pitch))
	if absf(s - _stretch) > 0.002:
		_stretch = s
		for id: String in _mats:
			Body.set_stretch(_mats[id], s)
		fx.set_stretch(s)
		spells.set_stretch(s)
	_shake = maxf(0.0, _shake - delta * 1.9)
	var q := _shake * _shake * 0.55 * float(Settings.v("shake"))
	var j := Vector3(_rng.randf_range(-q, q), _rng.randf_range(-q, q), 0)
	camera.rotation_degrees = Vector3(-_pitch, 0, _rng.randf_range(-q, q) * 0.6)
	var a := deg_to_rad(_pitch)
	var under := (ground_y(_focus) * 2.0 + ground_y(me_at) * 2.0 + ground_y(_focus + Vector2(0, -6)) + ground_y(_focus + Vector2(0, 5))) / 6.0
	_foot = under if cut else lerpf(_foot, under, 1.0 - exp(-delta * 3.5))
	camera.position = Vector3(_focus.x, _foot + 0.9, _focus.y) + Vector3(0, sin(a), cos(a)) * _dist + j
	_dress_land()
	env.fog_depth_begin = _dist * 1.12
	env.fog_depth_end = _dist * 2.1
	var tl := _on_plane(Vector2.ZERO, _foot - 3.0)
	var tr := _on_plane(Vector2(vp.x, 0), _foot - 3.0)
	var br := _on_plane(vp, _foot - 3.0)
	_seen = Rect2(tl.x, tl.y, tr.x - tl.x, br.y - tl.y).grow(3.0)
	ViewFx.gather_round(get_tree(), _focus)
	if not inside:
		terrain.focus(_seen, _focus, cut)
	_moon.directional_shadow_max_distance = _dist * 1.75
	var you := world_to_screen(me_at, 0.9) / vp
	RenderingServer.global_shader_parameter_set("see_player", Vector4(you.x, you.y, me_at.y, 0.0 if build_k > 0.3 else 0.115 * PLAY.dist / _dist))
	_look_through(vp)
	if models and models.has_method("set_who"):
		models.set_who(Vector4(you.x, you.y, me_at.y, 0.0 if build_k > 0.3 else 0.115 * PLAY.dist / _dist))
	terrain.ground.set_shader_parameter("build_k", k)
	terrain.ground.set_shader_parameter("anger", _anger)
	terrain.ground.set_shader_parameter("wake", smoothstep(0.0, 1.0, _wake))
	_motes.set_shader_parameter("mid", Vector3(_focus.x, 0, _focus.y))
	_motes.set_shader_parameter("anger", _anger)


func _on_plane(screen: Vector2, y: float) -> Vector2:
	var o := camera.project_ray_origin(screen)
	var d := camera.project_ray_normal(screen)
	var k := (y - o.y) / minf(d.y, -0.05)
	return Vector2(o.x + d.x * k, o.z + d.z * k)


## You and the creatures nearest to you are looked at through whatever stands or rises in front of them.
func _look_through(vp: Vector2) -> void:
	var list: Array[Vector4] = []
	if build_k < 0.5:
		list.append(_peek(me_at, 1.0, vp))
		var near: Array[FoeView] = []
		for v: FoeView in foes.values():
			if v.gone <= 0.0 and v.kind not in BIG and v.at.distance_squared_to(me_at) < 196.0:
				near.append(v)
		if near.size() > 7:
			near.sort_custom(func(p: FoeView, q: FoeView) -> bool: return p.at.distance_squared_to(me_at) < q.at.distance_squared_to(me_at))
			near.resize(7)
		for v in near:
			list.append(_peek(v.at, v.top * 0.45, vp))
	var n := list.size()
	var r := 0.075 * float(PLAY.dist) / _dist
	if n > 0:
		list.resize(8)
	for m in _see_through:
		m.set_shader_parameter("peek_n", n)
		if n > 0:
			m.set_shader_parameter("peeks", list)
			m.set_shader_parameter("peek_r", r)


func _peek(at: Vector2, h: float, vp: Vector2) -> Vector4:
	var p := world_to_screen(at, h) / vp
	return Vector4(p.x, p.y, at.y, ground_y(at))


func shake(n: float) -> void:
	_shake = minf(1.25, maxf(_shake, n))


# ---------------------------------------------------------------- the frame

func set_local_fighter(net: Dictionary) -> void:
	_local = net


func show_state(state: Dictionary, delta: float) -> void:
	if not live or state.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	_state = state
	if Sim.firm(state, me) > 0:
		firm = Sim.firm(state, me)
	if _look != Settings.changes or _lines != get_window().size.y:
		_lines = get_window().size.y
		_dress_up()
	var real := delta
	_clock += delta
	if _stop > 0.0:                       # hitstop: pictures freeze, the rules run on
		_stop -= delta
		delta = 0.0
	_anger = lerpf(_anger, clampf(float(state.get("anger", 0)) / 100.0, 0, 1), 1.0 - exp(-real * 2.0))
	_boss = move_toward(_boss, 1.0 if int(state.get("boss", 0)) != 0 else 0.0, real * 0.7)
	var phase: String = state.get("siege", {}).get("phase", "")
	var awake := phase == "fight" or (int(state.get("boss", 0)) != 0 and phase != "lost")
	_wake = move_toward(_wake, 1.0 if awake else 0.0, real / (WAKE_IN if awake else WAKE_OUT))
	if lock != _lock_was:
		_lock_was = lock
		if lock != 0:
			Audio.cue("lock")
	fx.begin()
	spells.begin()
	_wants.clear()
	world.follow(state)
	_tick -= real
	if _near_due and not inside:
		_near_due = false
		_lay_near()
	elif (_tick <= 0.0 or _scan_i >= 0) and not inside:
		_scan_builds(state)
	_draw_fighters(state, delta, real)
	if World.side(me_at) != _place():
		_change_place()
	elif inside and not hall and not in_town and world.rift_key != rift.key:
		_lay_rift()
	_move_camera(real)
	if _pads_key == 0 and not inside:          # just arrived: the camera has only now got here
		_scan_i = -1
		_scan_builds(state, true)
	if in_town:
		town.step(state, delta)
	elif hall:
		halls.step(Sim.Raid.base(state), delta)
	elif inside:
		rift.step(state, delta)
	else:
		_draw_builds(delta)
		_draw_crops(real)
		_draw_tractors(state, delta)
		freight.step(state, delta, real)
		terrain.step(real)
		_draw_graves(state, real)
		_draw_nests(state, delta)
		_draw_ghost()
		help.step(real)
	_warm_up()
	_draw_foes(state, delta)
	siege.step(state, delta, real)
	raid.step(state, delta)
	boxes.step(state, delta)
	moves.step(delta)
	forged.step(delta)
	pings.step(real)
	owns.step(state, delta)
	_draw_shots(state, real)
	_draw_zones(state, delta)
	deck.step(delta)
	owns.finish()
	_draw_cues(real)
	tells.step(state, delta, real)
	_light(real)
	_show_prints(delta)
	fx.finish(delta)
	spells.finish(delta)
	_mood(real)
	overlay.step(real)
	frame_ms = (Time.get_ticks_usec() - t0) / 1000.0


## Is this place on the side of the world you can see, and near enough to matter?
func here_too(p: Vector2) -> bool:
	return World.side(p) == _place() and (inside or p.distance_squared_to(me_at) < FAR * FAR or _seen.has_point(p))


## World.side of where you are, as it is drawn
func _place() -> int:
	return 3 if in_town else 2 if hall else 1 if inside else 0


static func rift_places() -> Dictionary:
	return ViewRift.places()


## Through the portal, or back. The flash covers the cut.
func _change_place() -> void:
	inside = World.off_land(me_at)
	hall = World.side(me_at) == 2
	in_town = World.side(me_at) == 3
	_home.visible = not inside
	rift.visible = inside and not hall and not in_town
	halls.visible = hall
	town.visible = in_town
	env.volumetric_fog_density = 0.0 if in_town else 0.006      # clear air up there
	RenderingServer.global_shader_parameter_set("height_map", _flat if inside else terrain.height_tex)
	near_builds.clear()
	_flashes.clear()
	fx.calm()
	spells.clear()
	overlay.wipe()
	fx.set_wires([])
	_shots.clear()
	owns.clear()
	tells.leave()
	_flash_cut()
	_scan_i = -1
	for i in LAMPS:
		_lamp_of[i] = {}
		_lamps[i].light_energy = 0.0
	if in_town:
		town.lay()
		fx.set_still(town.still)
	elif hall:
		fx.set_still([])
	elif inside:
		_lay_rift()
	else:
		_pads_key = 0
		_tick = 0.0
		_look_t = 0.0


func _lay_rift() -> void:
	if world.rift_key != rift.key:
		rift.lay(world, _state)
	fx.set_still(rift.still)


func _flash_cut() -> void:
	_white = 1.0
	_stop = 0.0
	_shake = maxf(_shake, 0.5)
	_focus = Vector2.INF
	_dist = PLAY.dist * zoom * 0.72             # and the camera settles back


## Dyes the land and the stones round the lair. Once both are there
func _ink() -> void:
	terrain.ground.set_shader_parameter("tint", INK_GROUND)
	terrain.cliff.set_shader_parameter("tint", INK_CLIFF)


func _mood(delta: float) -> void:
	_hurt = maxf(0.0, _hurt - delta * 2.2)
	var v: FighterView = fighters.get(me)
	var is_down := v != null and v.down
	_down = move_toward(_down, 1.0 if is_down else 0.0, delta * 1.6)
	_grade.set_shader_parameter("hurt", _hurt)
	_grade.set_shader_parameter("low", clampf(1.0 - v.hp / maxf(v.full, 1) / 0.3, 0, 1) if v and not v.down else 0.0)
	var wake := smoothstep(0.0, 1.0, _wake)
	_grade.set_shader_parameter("wake", wake)
	var dim := lerpf(1.0, WAKE_LAMPS if _boss_kind() == "warden" else WAKE_LAMPS_HIRED, wake)
	if dim != _dim:                         # the lamps on buildings, their light in the air and the pools on the ground
		_dim = dim
		if models:
			models.material().set_shader_parameter("dim", dim)
			models.glow_material().set_shader_parameter("dim", dim)
		fx.dim_still(dim)
	_grade.set_shader_parameter("down", _down)
	var duel := v != null and v.act == "ult"
	_ult = move_toward(_ult, 1.0 if duel else 0.0, delta * (4.0 if duel else 2.2))
	_white = maxf(0.0, _white - delta * 3.6)
	if duel:
		var h := _held_foe(v.at)
		var p: Vector2 = world_to_screen(h.at if h else v.at, h.top * 0.45 if h else 1.0) / get_viewport().get_visible_rect().size
		_duel = p if _ult < 0.05 else _duel.lerp(p, 1.0 - exp(-delta * 10.0))
	_grade.set_shader_parameter("ult", smoothstep(0.0, 1.0, _ult))
	_grade.set_shader_parameter("duel", _duel)
	_grade.set_shader_parameter("white", _white)
	if v:
		_grade.set_shader_parameter("tone", v.color)
	env.adjustment_saturation = lerpf(0.94 if in_town else 1.08 if inside else 1.12, 0.0, _down)
	env.adjustment_brightness = lerpf(1.0, 0.85, _down)
	var heat := _anger * 0.6                # only the old anger turns the air violet: a boss takes the light away instead
	if inside:
		var m := town.mood() if in_town else halls.mood() if hall else rift.mood()
		env.background_color = m.back
		env.fog_light_color = m.fog
		env.ambient_light_color = m.air
		_moon.light_color = m.light
		_moon.light_energy = 0.8 if hall else m.get("sun", 1.7)
		if in_town:
			_moon.light_energy *= 1.0 if Settings.plus() else 0.85
			env.fog_depth_begin = m.near
			env.fog_depth_end = m.far
	else:
		_burn += delta
		_moon.light_energy = MOON_E * lerpf(1.0, WAKE_AIR, wake)
		_sky.set_shader_parameter("calm", wake)
		var haze := HAZE
		env.background_color = NIGHT
		env.fog_light_color = NIGHT.lerp(Color("1d0a26"), heat).lerp(Color("020203"), wake)
		env.ambient_light_color = AIR.lerp(Color("7a559c"), heat * 0.7).lerp(Color("3c3e46"), wake * 0.6)
		_moon.light_color = MOON.lerp(Color("c08aff"), heat * 0.8)
		var his: Array = BOSS_AIR.get(_boss_kind(), [])
		if his and _boss > 0.0:
			env.ambient_light_color = env.ambient_light_color.lerp(his[0], _boss)
			env.fog_light_color = env.fog_light_color.lerp(his[1], _boss)
			env.background_color = env.background_color.lerp(his[1], _boss)
			haze = haze.lerp(his[2], _boss)
			_moon.light_color = _moon.light_color.lerp(his[3], _boss)
		_sky.set_shader_parameter("haze", haze)
	Audio.ear = me_at
	Audio.rift = rift.depth if inside and not hall and not in_town else 0
	Audio.town = in_town
	Audio.boss = _boss_kind() if _boss > 0.0 else ""


func _boss_kind() -> String:
	return String(_state.get("foes", {}).get(int(_state.get("boss", 0)), {}).get("kind", _state.get("boss_kind", "")))


# ---------------------------------------------------------------- fighters

func _draw_fighters(state: Dictionary, delta: float, real: float) -> void:
	var all: Dictionary = state.get("fighters", {})
	for cid: int in all:
		if cid != me or _local.is_empty():
			_fighter(state, cid, all[cid], delta, real, false)
	if not _local.is_empty():
		_fighter(state, me, _local, delta, real, true)
	_draw_trails()
	for cid: int in fighters.keys():
		if not all.has(cid) and (cid != me or _local.is_empty()):
			fighters[cid].node.queue_free()
			if fighters[cid].hold:
				fighters[cid].hold.queue_free()
			fighters.erase(cid)


func _fighter(state: Dictionary, cid: int, net: Dictionary, delta: float, real: float, own: bool) -> void:
	if not net.has("x"):
		return
	var v: FighterView = fighters.get(cid)
	if v == null:
		v = FighterView.new()
		v.pid = cid
		v.node = _stand("held_pipe")          # any card, _wear sets the rest
		var c: Dictionary = state.get("players", state.get("companies", {})).get(cid, {})      # the ring and the name tag are the player's own
		var n := int(c.get("color", cid - 1)) % Defs.COLORS.size()
		v.color = Defs.COLORS[n]
		v.look = n % Sim.MOST_PLAYERS
		v.tint = 0.0 if n < Sim.MOST_PLAYERS else 0.3
		v.title = c.get("name", "")
		v.hp = net.hp
		fighters[cid] = v
	var p := Vector2(net.x, net.y)
	var was := v.at
	v.away = not own and not here_too(p)
	v.node.visible = not v.away
	if v.away:                               # on the other side of the portal
		v.at = p
		v.move.at = Vector2.INF
		v.hp = net.hp
		if v.hold:
			v.hold.visible = false
		return
	if own:
		v.at = p if v.at.distance_to(p) > 5.0 else v.at.lerp(p, 1.0 - exp(-real * 55.0))
	elif delta > 0.0:
		v.move.feed(p, delta)
		v.at = v.move.at
	if cid == me:
		me_at = v.at
	var act: String = net.act
	v.shape = net.get("shape", "")
	v.lvl = int(net.get("lvl", 0))
	if act != v.act or float(net.act_t) + 0.05 < v.seen_t:
		_act_changed(v, act)
		_begin_keyed(v, act, net)
	v.act = act
	if act in ["shoot", "flash"] and v.said != "" and fx.now - v.said_at < 0.3:      # the event may come a moment after the act
		v.how = v.said
		v.said = ""
	if net.act_t != v.seen_t:
		v.seen_t = net.act_t
		v.t = net.act_t
	else:
		v.t = minf(v.t + delta, v.seen_t + 0.2)
	if net.hp < v.hp - 0.5:
		v.red = 1.0
		if cid == me:
			_hurt = clampf((v.hp - net.hp) / 28.0, 0.35, 1.0)
	v.hp = net.hp
	v.full = net.max
	v.down = net.down
	var hand: String = net.get("hand", "blade")
	if hand != v.hand:                         # swapped
		v.hand = hand
		if v.seen_t >= 0.0:
			fx.burst(v.at, 1.1, 6, 2.5, 0.3, 0.08, v.color.lightened(0.5), 2)
			Audio.cue("equip", v.at)
	var power := float(net.get("power", 0.0))
	if int(power) > int(v.power):             # a level more
		var pc: Color = POWER_COL[clampi(int(power), 0, 3)]
		fx.ring(v.at, 1.6 + int(power) * 0.5, 0.3, pc)
		fx.burst(v.at, 0.3, 6 + 4 * int(power), 3.0, 0.6, 0.09, pc, 0, -2.5)
		v.flash = maxf(v.flash, 0.35)
	v.power = power
	v.ride = int(net.get("ride", 0))
	if v.weapon != net.get("weapon", "pipe") or v.gun != net.get("gun", ""):
		if v.seen_t >= 0.0 and v.grip != 0.0:         # a new one in the hand: show it off
			fx.ring(v.at, 1.8, 0.35, v.color)
			fx.burst(v.at, 1.0, 10, 2.5, 0.6, 0.09, v.color.lightened(0.4), 0, -1.5)
			Audio.cue("equip", v.at)
		v.weapon = net.get("weapon", "pipe")
		v.gun = net.get("gun", "")
	v.kick = move_toward(v.kick, 0.0, delta * 4.5)
	v.beat += delta
	v.ending += delta
	v.arm = INF
	v.charge = 0.0
	v.dir = net.dir if own else lerp_angle(v.dir, net.dir, 1.0 - exp(-real * 25.0))
	if v.ride != 0:                            # inside a creature: only his colour shows, on it
		v.node.visible = false
		if v.hold:
			v.hold.visible = false
		v.cut_t = INF
		var body: FoeView = foes.get(v.ride)
		var top := body.top if body else 2.4
		fx.decal(v.at, Vector2(3.6, 3.6), Color(v.color, 0.9), 4, 0.0, 0.06)
		fx.decal(v.at, Vector2(5.0, 4.0), Color(v.color, 0.45), 1)
		fx.mark(v.at, 2.2, v.dir, 0.08, {"shape": 7, "r": 2.0, "half_a": 0.5, "p": 1.0, "col": v.color, "fade": 0.8})
		if _rng.randf() < delta * 18.0:
			fx.spark(Vector3(v.at.x + _rng.randf_range(-0.8, 0.8), _rng.randf_range(0.2, top), v.at.y + 0.3), Vector3(0, 1.5, 0), 0.5, 0.09, v.color.lightened(0.3), 0, -1.0)
		return
	deck.fighter(v, net)
	if moves.fighter(v, net, act, delta, cid == me):      # 5.6: in the middle of Thousand Cuts nobody sees him, only the light
		v.node.visible = false
		if v.hold:
			v.hold.visible = false
		v.cut_t = INF
		return
	v.flash = maxf(0.0, v.flash - delta * 7.0)
	v.red = maxf(0.0, v.red - delta * 3.5)
	var moved := v.at.distance_to(was)
	if delta > 0.0:
		v.pace = lerpf(v.pace, minf(moved / delta, 12.0), 1.0 - exp(-delta * 10.0))
	var look := Vector2.from_angle(v.dir)
	if absf(look.x) > 0.12:
		v.flip = signf(look.x)
	var on := 1.0                              # -1: his feet go backwards
	if act == "walk" and moved > 0.001:
		v.going = v.going.lerp((v.at - was) / moved, 1.0 - exp(-delta * 18.0))
		if v.pace > 7.0:                       # in a full run he looks where he goes, not at the mouse
			look = v.going.normalized() if v.going.length() > 0.2 else look
			if absf(look.x) > 0.12:
				v.flip = signf(look.x)
		elif v.going.dot(look) < -0.3:
			on = -1.0
	else:
		v.going = look
	var back := look.y < -0.5
	var pose := "idle"
	var lift := 0.0
	var tilt := 0.0
	var sq := Vector2.ONE
	var push := Vector2.ZERO
	match act:
		"walk":
			var before := v.steps
			v.steps += on * moved * 2.0 / (Hero.RUN_LONG if v.pace > 7.0 else Hero.WALK_LONG)
			pose = "walk"
			if floorf(v.steps) != floorf(before):
				fx.dust(v.at, 1 if v.pace < 7.0 else 3, 0.35 if v.pace < 7.0 else 0.6)
				Audio.cue("step", v.at)
			if v.pace > 7.0 and _rng.randf() < delta * 16.0:      # wind of a full run
				var h := _rng.randf_range(0.4, 1.7)
				var from := Vector3(v.at.x - look.x * 0.7, h, v.at.y - look.y * 0.7 + 0.05)
				fx.cut(12, from, from - Vector3(look.x, 0, look.y) * _rng.randf_range(0.8, 1.5), 0.05, 0.16, Color(0.75, 0.85, 1.0, 0.35))
		"swing1", "swing2", "swing3", "rush", "counter", "heavy", "thrust", "flurry", "slam", "spin", "saw", "rise", "crush", "light":
			pose = _swing_pose(v, act, delta)
			var s := _swing(act, v.weapon, v.shape)
			if v.t < s.w:
				push = -look * (0.3 if act == "thrust" else 0.12) * v.t / s.w
			elif act == "thrust":
				push = look * 0.75 * maxf(0.0, 1.0 - (v.t - s.w) * 3.0)
			elif act == "saw":
				push = look * 0.25 + Vector2(sin(v.t * 70.0), 0) * 0.03
			else:
				push = look * 0.28 * maxf(0.0, 1.0 - (v.t - s.w) * 5.0)
		"slash", "toss":                       # 5.9: the arm goes with the move, the body leans into it
			pose = "swing"
			if act == "slash":                 # 5.11: light gathers on him and the blade until it leaves
				var full := clampf(v.t / Fighter.SP_ACTS.slash.w, 0.0, 1.0)
				v.charge = full if full < 1.0 else 0.0
				v.flash = maxf(v.flash, 0.18 * full if v.t < Fighter.SP_ACTS.slash.w + 0.12 else 0.0)
			push = look * (-0.12 if v.t < Fighter.SP_ACTS[act].w else 0.22 * maxf(0.0, 1.0 - (v.t - Fighter.SP_ACTS[act].w) * 4.0))
		"storm", "volley", "dash":             # 5.6: the arm points where the move goes
			pose = "swing"
			v.arm = v.dir
		"flash":                               # 5.11: the blade goes with the hand; a Gunner keeps aiming
			pose = "swing"
			if v.how == "gun":
				v.arm = v.dir
			if v.t < Fighter.FLASH_TIME + 0.08:
				v.flash = maxf(v.flash, 0.08)      # light on his edges, so he stands out from what he leaves behind
		"own":                                 # 6.3
			pose = "swing"
			v.high = 0.0
			push = owns.fighter(v, delta)
			lift = v.high
		"shoot":
			pose = "swing"
			v.arm = v.dir
			push = -look * (0.1 if v.how in ["", "land"] else 0.22) * v.kick
			tilt = -0.10 * v.flip * v.kick
		"beam":                                # the gun's level 3: one line of light for as long as it lasts
			pose = "swing"
			v.arm = v.dir + sin(v.t * 61.0) * 0.015
			push = -look * (0.3 + 0.05 * sin(v.t * 80.0))
			tilt = -0.12 * v.flip
			var from := Vector3(v.at.x + look.x * 1.3, 1.15, v.at.y + look.y * 1.3 + 0.1)
			var to := from + Vector3(look.x, 0, look.y) * Fighter.BEAM_LEN
			fx.cut(13, from, to, Fighter.BEAM_WIDE * (1.1 + 0.25 * sin(v.t * 50.0)), 0.06, BEAM_COL)
			fx.cut(12, from, to, Fighter.BEAM_WIDE * 0.35, 0.05, Color.WHITE)
			fx.spark(from, Vector3.ZERO, 0.06, 2.6, BEAM_COL, 3)
			v.trail -= delta
			if v.trail <= 0.0:
				v.trail = 0.03
				var along := _rng.randf_range(1.0, Fighter.BEAM_LEN)
				fx.burst(v.at + look * along, 1.1, 2, 4.0, 0.3, 0.09, BEAM_COL, 2, 4.0, look.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0))
			_wants.append({"id": "beam%d" % cid, "at": v.at + look * 4.0, "h": 1.4, "c": BEAM_COL, "e": 5.0, "r": 12.0, "w": 2.0})
			if cid == me:
				shake(0.22)
		"ult":
			var h := _held_foe(v.at, int(net.get("ult_on", 0)))
			back = false
			if h:
				var beside := h.at + Vector2(v.foe_side * (h.top * 0.22 + 1.0), 0.3)
				push = beside - v.at
				v.flip = -v.foe_side
			pose = "windup"
			if v.ending < 0.75:                  # the last blow comes from above
				var k := clampf(v.ending / 0.16, 0, 1)
				pose = "heavy" if k < 1.0 else "swing"
				lift = (1.0 - k) * 1.6
			elif v.beat < 0.2:
				pose = "swing"
				push -= Vector2(v.foe_side, 0) * 0.35 * maxf(0.0, 1.0 - v.beat * 8.0)
			else:
				sq = Vector2(1.0 + 0.015 * sin(v.t * 9.0), 1.0 - 0.015 * sin(v.t * 9.0))
			v.trail -= delta
			if v.trail <= 0.0:
				v.trail = 0.05
				fx.spark(Vector3(v.at.x + push.x + _rng.randf_range(-0.4, 0.4), 0.1, v.at.y + push.y), Vector3(0, 2.6, 0), 0.6, 0.1, _trail_color(v), 0, -1.0)
		"guard", "parry":
			pose = "guard"
			if act == "guard":
				var fresh := clampf(1.0 - v.t / 0.16, 0, 1)      # bright while it still parries
				fx.mark(v.at, 1.6, v.dir, 1.1, {"shape": 7, "r": 0.95, "half_a": 1.15, "p": fresh, "col": v.color.lerp(TEAL, 0.5), "fade": 0.55 + 0.45 * fresh})
			else:
				push = -look * 0.15 * maxf(0.0, 1.0 - v.t * 6.0)
		"roll":
			pose = "roll"
			var k := clampf(v.t / Fighter.ROLL, 0, 1)
			lift = sin(k * PI) * 0.12
			v.trail -= delta
			if v.trail <= 0.0 and v.t < Fighter.ROLL_SAFE:
				v.trail = 0.04
				fx.spark(Vector3(v.at.x, 0.7, v.at.y), Vector3.ZERO, 0.22, 1.5, Color(v.color, 0.22), 1)
			elif v.trail <= 0.0:
				v.trail = 0.07
				fx.dust(v.at, 1, 0.6)
		"flask":
			tilt = -0.12 * v.flip
			if _rng.randf() < delta * 22.0:
				fx.spark(Vector3(v.at.x + _rng.randf_range(-0.4, 0.4), 0.3, v.at.y + 0.1), Vector3(0, 1.8, 0), 0.7, 0.09, Color(0.4, 1.0, 0.6), 0)
			fx.decal(v.at, Vector2.ONE * 3.0, Color(0.2, 1.0, 0.45, 0.4), 1)
		"cast":
			pose = "swing" if v.t > Fighter.CAST_AT else "guard"
			fx.decal(v.at + look * 0.6, Vector2.ONE * 4.0, Color(v.color, 0.6), 1)
		"hurt":
			pose = "windup"
			tilt = -0.12 * v.flip * maxf(0.0, 1.0 - v.t * 3.0)
			push = -look * 0.25 * maxf(0.0, 1.0 - v.t * 4.0)
		"broken":
			pose = "roll"
			push = Vector2(sin(v.t * 40.0) * 0.04, 0)
			if fmod(v.t, 0.3) < delta:
				fx.burst(v.at, 1.9, 3, 1.5, 0.4, 0.12, Color(1, 0.8, 0.3), 3, 0.0)
		"down":
			pose = "down"
	if v.down:
		pose = "down"
	v.pose = pose
	var past: Array = []                       # 5.11: a move made by hand, or the end of one while he stands still
	if v.down or act != "idle" or v.pace > 0.8:
		v.tail = ""
	elif v.tail != "":
		v.tail_t += delta
		past = Hero.keyed(v.tail, v.tail_t, v.how)
		if past[1] >= Body.count("hero", past[0]) - 1 if Body.has("hero") else true:
			past = []
			v.tail = ""
	if not v.down and past.is_empty():
		past = Hero.keyed(act, v.t, v.how)
	var got := past if not past.is_empty() else Hero.move("down", maxf(v.t, 9.0 if act != "down" else 0.0), 0, 0, 0) if v.down else (_ult_move(v) if act == "ult" else owns.clip(v) if act == "own" else (Hero.blow(act, v.t, _swing(act, v.weapon, v.shape)) if Fighter.SWINGS.has(act) else Hero.move(act, v.t, v.steps, v.pace, fx.now + v.pid * 0.37)))
	var side := "b_" if back else "f_"
	v.clip = side + String(got[0])
	v.frame = got[1]
	var q := v.at + push
	if Body.has("hero"):
		var worn := Body.hero(String(net.get("klass", "")))      # each class has its own outfit
		v.node.material_override = _mat("body_%s_%d" % [worn, v.look])
		Body.show(v.node, worn, got[0], v.frame, delta)
		var to := v.dir
		if act == "ult":
			to = PI if v.foe_side > 0.0 else 0.0
		elif act == "roll" and moved > 0.01:
			to = (v.at - was).angle()
		elif act == "walk" and v.pace > 7.0:
			to = look.angle()
		elif act == "walk":                        # his legs go where he goes, as far as his hips allow while he looks at the mouse
			to += clampf(angle_difference(v.dir, v.going.angle() if on > 0.0 else v.going.angle() + PI), -0.7, 0.7)
		v.face = to if v.face == INF or v.down else lerp_angle(v.face, to, 1.0 - exp(-real * (50.0 if act == "flash" or v.how == "land" and act == "shoot" else 24.0)))
		if act == "own" and owns.turn(v) != INF:
			v.face = owns.turn(v)
		v.foot = Vector3(q.x, lift, q.y)
		v.last3 = v.frame3
		v.frame3 = Body.frame(v.foot, Body.yaw(v.face), Body.size(worn))
		v.node.transform = v.frame3 * Transform3D(Basis.from_scale(Vector3(sq.x, sq.y, sq.x)), Vector3.ZERO)
	else:
		v.node.material_override = _mat("hero_%d" % v.look)
		Hero.show(v.node, v.clip, v.frame)
		v.node.scale = Vector3(Hero.WIDE * Hero.PER * sq.x, Hero.TALL * Hero.PER * sq.y, 1)
		lift -= (Hero.TALL - Hero.FEET) * Hero.PER
		v.node.transform.basis = Basis(Vector3.BACK, -tilt) * Basis.from_scale(v.node.scale)
		v.node.position = Vector3(q.x, lift, q.y + 0.02)
		v.node.set_instance_shader_parameter("i_flip", v.flip)
		v.foot = Vector3(q.x, lift + (Hero.TALL - Hero.FEET) * Hero.PER, q.y + 0.02)
	v.node.set_instance_shader_parameter("i_fx", Vector4(v.flash, 1.1, 0.0, 0.75))
	if act == "flash" and v.t < Fighter.FLASH_TIME and not v.down:
		moves.ghosts(v)
	_draw_held(v, net, pose, v.foot, tilt, sq, delta)
	_trace(v, act, side, tilt)
	spells.fighter(v, net, delta)
	if float(net.get("shield", 0.0)) > 0.0:                    # the ward
		var left := clampf(float(net.shield) / 40.0, 0, 1)
		spells.shell(cid, q, left, delta)
	if float(net.get("ult", 0.0)) >= 100.0 and not v.down and act != "ult":
		var full: Color = Moves.COL.get(String(net.get("klass", "")), Moves.COL[""])
		fx.mark(v.at, 1.5, 0.0, 0.07, {"shape": 11, "r": 1.05, "col": full, "fade": 0.7 + 0.3 * sin(fx.now * 5.0)})
		if _rng.randf() < delta * 14.0:
			fx.spark(Vector3(v.at.x + _rng.randf_range(-0.5, 0.5), 0.1, v.at.y + _rng.randf_range(-0.3, 0.3)), Vector3(0, 1.7, 0), 0.8, 0.09, full, 0, -0.5)
	v.node.set_instance_shader_parameter("i_tint", Vector4(1, 0.12, 0.1, v.red * 0.7) if v.red > 0.02 else Vector4(v.color.r, v.color.g, v.color.b, v.tint))
	fx.decal(q, Vector2(1.7, 1.0) if not v.down else Vector2(2.4, 1.1), Color(0, 0, 0, 0.75), 0)
	if not v.down:
		fx.decal(v.at if act != "ult" else q, Vector2(1.25, 1.25), Color(v.color, 0.55 if cid == me else 0.8), 4, 0.0, 0.06)
	fx.decal(v.at + Vector2(0.0, 1.5), Vector2(1.0, 2.8), Color(v.color, 0.16), 6)
	if v.power >= 1.0 and not v.down:          # built power: a ring a level, brighter the more there is
		var lv := clampi(int(v.power), 1, 3)
		fx.mark(v.at, 1.2 + 0.2 * lv, fx.now * (1.0 + lv), 0.07, {"shape": 11, "r": 0.9 + 0.15 * lv, "col": POWER_COL[lv], "fade": 0.5 + 0.15 * lv + 0.15 * sin(fx.now * (4.0 + 2.0 * lv))})
		if _rng.randf() < delta * 5.0 * lv:
			fx.spark(Vector3(v.at.x + _rng.randf_range(-0.5, 0.5), 0.1, v.at.y + _rng.randf_range(-0.3, 0.3)), Vector3(0, 1.6 + 0.4 * lv, 0), 0.6, 0.08, POWER_COL[lv], 0, -0.6)
	var lit := rim * (0.45 if v.down else 1.0)      # their colour on them: a thin line round the figure and a soft pool under it
	v.node.set_instance_shader_parameter("i_edge", Color(v.color.lightened(0.15), RIM_EDGE * lit))
	if lit > 0.0:
		fx.decal(q, Vector2(5.4, 4.2), Color(v.color.lerp(Color(0.80, 0.84, 0.92), 0.55), RIM_GLOW * 0.36 * lit), 1)      # pale, so a dark figure has something light behind it wherever it goes
	fx.foot(q + Vector2(0.05, 0.02), Vector2(1.25, 0.55) if not v.down else Vector2(2.2, 0.9), 0.85 * clampf(1.0 - lift - (Hero.TALL - Hero.FEET) * Hero.PER, 0.0, 1.0))
	if cid != me:
		_wants.append({"id": "f%d" % cid, "at": v.at, "h": 1.8, "c": v.color.lerp(Color.WHITE, 0.5), "e": 0.9, "r": 6.0, "w": 0.7})


## Real seconds and size of a blow. Fighter knows best; the old table is only there for older rules.
func _swing(act: String, weapon: String, shape := "") -> Dictionary:
	if _has(_rules, "swing_of"):
		return _rules.call("swing_of", act, weapon, shape) if shape != "" else _rules.call("swing_of", act, weapon)
	var d: Dictionary = Defs.WEAPONS.get(weapon, Defs.WEAPONS.pipe)
	var s: Dictionary = Fighter.SWINGS.get(act, Fighter.SWINGS.heavy)
	return {"w": s.w / d.speed, "a": s.a / d.speed, "end": s.end / d.speed, "half": s.half * d.get("half", 1.0), "reach": d.reach}


var _asked := {}
func _has(script: Script, method: String) -> bool:
	if script == null:
		return false
	var key := script.resource_path + method
	if not _asked.has(key):
		_asked[key] = script.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == method)
	return _asked[key]


func _trail_color(v: FighterView) -> Color:
	if v.act == "own" and Owns.LOOK.has(v.own):
		return Owns.col(v.own)
	var t: Dictionary = TRAIL.get(v.weapon, TRAIL.pipe)
	return (t.c as Color).lerp(v.color, t.mix)


## The pose for this moment of a blow. Also sets where the weapon points and plays the cut once it lands.
func _swing_pose(v: FighterView, act: String, delta: float) -> String:
	var s := _swing(act, v.weapon, v.shape)
	var w: float = s.w
	var a: float = s.a
	var heavy := act in HEAVY
	if v.t < w:
		if heavy:                             # it gathers light until it falls
			var k := clampf(v.t / w, 0, 1)
			v.flash = maxf(v.flash, k * 0.05)
			v.charge = k
			fx.decal(v.at, Vector2.ONE * (1.5 + v.t * 3.0), Color(_trail_color(v), 0.5 * k), 1)
		if act in ["thrust", "saw"]:
			v.arm = v.dir
			return "guard"
		return "heavy" if act in ["heavy", "slam", "crush", "light"] else "windup"
	var past := v.t - w
	var look := Vector2.from_angle(v.dir)
	var hits := int(s.get("hits", 3 if act == "flurry" else 1))
	if hits > 1 and act != "saw":             # several cuts, one after another
		var gap := maxf(s.get("gap", a / hits), 0.04)
		var n := mini(hits - 1, int(past / gap))
		if v.cuts <= n:
			v.cuts = n + 1
			v.side = 1.0 if n % 2 == 0 else -1.0
			_slash(v, s, act, minf(gap, 0.1))
		return "swing" if past < a + 0.16 else "walk"
	match act:
		"thrust":
			v.arm = v.dir
			if not v.slashed:
				v.slashed = true
				fx.play(v.at + look * 0.3, s.reach + 0.6, v.dir, SOLID, 0.2, {"shape": 10, "r": s.reach + 0.3, "width": 0.95, "col": _trail_color(v)}, 0.04)
				fx.dust(v.at - look * 0.4, 4)
				_swung(v, act)
			return "swing" if past < a + 0.22 else "walk"
		"light":                               # level 3: the blade comes down and a line of light runs out along the ground
			if not v.slashed:
				v.slashed = true
				var far: float = s.reach
				fx.play(v.at + look * 0.3, far + 0.6, v.dir, SOLID, 0.45, {"shape": 10, "r": far + 0.3, "width": float(s.get("wide", 1.1)) * 2.0, "col": LIGHT_COL}, 0.12)
				var a3 := Vector3(v.at.x + look.x, 0.9, v.at.y + look.y + 0.1)
				fx.cut(13, a3, a3 + Vector3(look.x, 0, look.y) * (far - 1.0), 1.6, 0.4, LIGHT_COL)
				fx.cut(12, a3, a3 + Vector3(look.x, 0, look.y) * (far - 1.0), 0.5, 0.3, Color.WHITE)
				for i in 6:
					fx.burst(v.at + look * (1.5 + i * (far - 1.5) / 6.0), 0.3, 5, 5.0, 0.7, 0.12, LIGHT_COL, 0, -3.0)
				fx.ring(v.at + look, 2.6, 0.35, LIGHT_COL)
				fx.dust(v.at + look, 12, 1.6)
				flash(v.at + look * 3.0, 1.6, LIGHT_COL, 9.0, 16.0, 0.4)
				Audio.cue("slam", v.at)
				if v.pid == me:
					shake(0.8)
			return "swing" if past < a + 0.3 else "walk"
		"slam", "crush":
			var k := clampf(past / 0.07, 0, 1)
			if not v.slashed:
				v.slashed = true
				var spot: Vector2 = v.at + look * float(s.get("ahead", 1.6))
				var c := _trail_color(v)
				var r: float = s.get("r", 2.0)
				fx.ring(spot, r + 0.6, 0.35, c)
				fx.play(spot, r + 0.3, _rng.randf() * TAU, 0.06, 1.1, {"shape": 16, "r": r, "col": c})
				fx.dust(spot, 12, 1.6)
				fx.burst(spot, 0.2, 16, 7.0, 0.7, 0.15, Color(0.4, 0.4, 0.48), 0, 16.0)
				Audio.cue("slam", v.at)
				if v.pid == me:
					shake(0.5)
			return "swing" if past < a + 0.3 else "walk"
		"spin":
			var k := clampf(past / maxf(a, 0.05), 0, 1)
			if not v.slashed:
				v.slashed = true
				v.side = 1.0
				fx.play(v.at, s.reach + 0.4, v.dir, SOLID, maxf(a, 0.05), {"shape": 6, "r": s.reach + 0.1, "half_a": PI, "col": _trail_color(v), "style": 3, "soft": 0.3}, 0.16)
				fx.dust(v.at, 10, 1.3)
				_swung(v, act)
			if k < 1.0:
				v.arm = v.dir - PI + TAU * k
			return "swing" if past < a + 0.12 else "walk"
		"saw":
			v.arm = v.dir + sin(v.t * 47.0) * 0.07
			var cut := int(past / maxf(s.get("gap", 0.17), 0.05))
			v.trail -= delta
			if v.trail <= 0.0:
				v.trail = 0.05
				var tip: Vector2 = v.at + look * (s.reach * 0.8)
				fx.burst(tip, 1.0, 3, 7.0, 0.3, 0.1, Color(1.0, 0.7, 0.3), 2, 12.0, look.orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0))
			if v.cuts <= cut:
				v.cuts = cut + 1
				Audio.cue("saw", v.at)
				fx.play(v.at + look * 0.2, s.reach + 0.3, v.dir, SOLID, 0.1, {"shape": 6, "r": s.reach + 0.1, "half_a": s.half * 0.8, "col": _trail_color(v), "style": 3, "travel": cut % 2 == 1}, 0.05)
			return "swing"
	if not v.slashed:
		v.slashed = true
		v.side = -1.0 if act in ["swing2", "rise"] else 1.0
		if v.shape == "yank":                 # drawn back towards him
			v.side = -v.side
		elif v.shape == "stab":
			v.arm = v.dir
			fx.play(v.at + look * 0.3, s.reach + 0.5, v.dir, SOLID, 0.16, {"shape": 10, "r": s.reach + 0.2, "width": 0.7, "col": _trail_color(v)}, 0.03)
		if act == "rise":
			fx.burst(v.at + look * 1.3, 0.3, 18, 8.0, 0.9, 0.13, _trail_color(v), 0, 9.0)
		elif act == "counter":
			fx.ring(v.at + look * 1.2, 1.8, 0.22, GOLD)
		_slash(v, s, act, a + 0.05)
		if act not in ["swing1", "swing2", "rush"]:
			fx.dust(v.at + look, 4)
			if v.pid == me:
				shake(0.3 if heavy else 0.16)
	return "swing" if past < a + 0.16 else "walk"


func _slash(v: FighterView, s: Dictionary, act: String, life: float) -> void:
	var t: Dictionary = TRAIL.get(v.weapon, TRAIL.pipe)
	fx.play(v.at + Vector2.from_angle(v.dir) * 0.15, s.reach + 0.3, v.dir, SOLID, life, {"shape": 6, "r": s.reach + 0.1, "half_a": s.half, "col": _trail_color(v), "style": t.style, "travel": v.side < 0.0, "soft": 0.16},      # only a hint of the ground it covers: the blade draws its own trail
		0.22 if act == "heavy" else 0.1)
	_swung(v, act)


func _swung(v: FighterView, act: String) -> void:
	Audio.cue("thrust" if act in ["thrust", "flurry"] or Gear.twin(v.weapon) in ["daggers", "spear"] else ("heavy" if act in HEAVY or Gear.twin(v.weapon) == "hammer" else "swing"), v.at)


## The weapon is its own card. It hangs on the hand's place in the current picture and gets the same flip, tilt, squash and lift,
## so the two can't drift apart. In a cut it points along the ground arc the cut really covers.
func _draw_held(v: FighterView, net: Dictionary, pose: String, foot: Vector3, tilt: float, sq: Vector2, delta: float) -> void:
	if not Held.ready():
		return
	if v.hold == null:
		v.hold = _stand("held_pipe")
	var id := v.weapon
	var reload := float(net.get("reload", 0.0))
	var own: bool = v.act == "own"
	var shooting: bool = (v.act in ["shoot", "beam"] or own and v.own == v.gun and owns.points(v)) and v.gun != ""
	var drawn: bool = (v.hand == "gun" or v.act == "storm" or v.act == "volley" or (v.act == "flash" and v.how == "gun")) and v.gun != "" and not Fighter.SWINGS.has(v.act) and v.act != "ult" and not (own and v.own != v.gun)      # 5.4: the gun is what he fights with
	var gun := shooting or drawn or (reload > 0.0 and v.gun != "" and v.act in ["idle", "walk"])
	if drawn and reload <= 0.0 and v.act in ["idle", "walk"] and not v.down:
		v.arm = v.dir                          # it points where he aims
	if gun:
		id = v.gun
	v.hold.visible = v.act != "flask" and not owns.thrown(v, id)
	var solid := Body.has("hero")
	var h := Hero.hand(v.clip, floorf(v.frame))
	var item := Held.item(id)
	var art := Art.info("held_" + id)
	var size: Vector2 = Vector2(item.m, item.m * art.h / art.w)
	var at: Vector2 = h.at
	var want: float = h.a
	var long := lerpf(0.3, 1.0, h.long)        # pointing at you or away from you it looks shorter
	var behind: bool = h.behind
	if v.arm != INF:
		if v.clip == "f_s2":                # the arm he holds out in this picture is a little above the weapon's
			at.y += 0.3
		var g := Vector2.from_angle(v.arm)
		var on := Vector2(g.x * v.flip, g.y * SEEN_FLAT)
		want = on.angle()
		long = lerpf(1.0, on.length(), 0.7)
		behind = g.y < -0.25
	elif gun:                              # reloading: muzzle up, rocking with each round
		want = -1.0 + 0.12 * sin(reload * 28.0)
	elif v.act in ["idle", "walk"] and not v.down:
		if id in Held.POLES:
			want = deg_to_rad(-78.0)
		elif v.act == "idle" and v.clip.begins_with("f_"):      # low and behind him
			want = PI - asin(clampf((at.y - 0.06) / maxf(0.1, size.x * long * (1.0 - item.x)), 0.0, 0.6))
		else:                              # never through the ground
			var room := (at.y - 0.04) / maxf(0.1, size.x * (1.0 - item.x))
			if sin(want) > room:
				want = asin(clampf(room, -1, 1)) if cos(want) >= 0.0 else PI - asin(clampf(room, -1, 1))
	want -= v.kick * float(GUN_KICK.get(Gear.twin(v.gun), 0.5)) if shooting else 0.0
	v.grip = want if v.arm != INF or Fighter.SWINGS.has(v.act) or v.act in ["roll", "down", "ult"] else lerp_angle(v.grip, want, 1.0 - exp(-delta * 24.0))
	if solid:
		_hold_solid(v, id, gun, shooting, reload, size, item, sq, delta)
	var side_up := 1.0 if cos(v.grip) >= 0.0 else -1.0      # guards and heads stay the right way up when it points backwards
	var lean := Basis(Vector3.BACK, -tilt)
	var basis := lean * Basis.from_scale(Vector3(v.flip * sq.x, sq.y, 1)) * Basis(Vector3.BACK, -v.grip) * Basis.from_scale(Vector3(size.x * long, size.y * side_up, 1))
	var hand := foot + lean * Vector3(at.x * v.flip * sq.x, at.y * sq.y, 0)
	if not solid:
		v.hold.material_override = _mat("held_" + id)
		v.hold.transform = Transform3D(basis, hand - basis * Vector3(float(item.x) - 0.5, 1.0 - float(item.y), 0) + Vector3(0, 0, -0.03 if behind else 0.03))
	v.hold.set_instance_shader_parameter("i_foot", Vector2(foot.x - v.hold.position.x, foot.z - v.hold.position.z))
	if v.fire != INF and (shooting or v.t > 0.1):
		if v.gun != "":
			_fired(v, v.fire, v.hold.transform * Vector3(0.5, 1.0 - float(item.y), 0) if shooting else foot + Vector3(cos(v.fire), 1.1, sin(v.fire)))
		v.fire = INF
	var shine := clampf((Gear.Forge.sharp(Sim.look(_state, v.pid), id) - 1.1) / 0.2, 0, 1)
	var c := _trail_color(v) if not gun else v.color
	var lv := clampi(int(v.power), 0, 3)       # built power glows on what he holds
	if lv > 0:
		c = c.lerp(POWER_COL[lv], 0.7)
	var traited := tells.item_of(v.pid, gun)
	if not traited.is_empty():
		c = tells.weapon(v, traited, delta, c)
		shine = maxf(shine, 0.75)
	v.hold.set_instance_shader_parameter("i_fx", Vector4(v.flash * 0.6 + v.charge * v.charge * (0.12 if solid else 0.35), 0.8 + 0.4 * shine + v.charge, 0.0, 0.3))
	v.hold.set_instance_shader_parameter("i_edge", Color(c, maxf(maxf(shine * (0.45 + 0.15 * sin(fx.now * 3.0)), v.charge), lv * (0.22 + 0.06 * sin(fx.now * 6.0)))))
	var made := Gear.Forge.on(Sim.look(_state, v.pid), id)
	if not made.is_empty() and v.hold.visible and not v.down:
		var line := 1.0 - float(item.y)
		forged.draw(made, v.hold.transform * Vector3(float(item.x) - 0.5, line, 0), v.hold.transform * Vector3(0.5, line, 0), foot + Vector3(0, 1.2, 0.1), reload, delta)
	if shine > 0.0 and _rng.randf() < delta * 5.0 * shine:
		var p := v.hold.transform * Vector3(_rng.randf_range(-0.2, 0.5), 0.5, 0)
		fx.spark(p, Vector3(0, 0.6, 0), 0.6, 0.07, c, 0, -0.5)


## The weapon in a true hand. In a blow it goes where the hand takes it; a gun, a thrust and a saw point where he aims; at rest it stays off the ground.
func _hold_solid(v: FighterView, id: String, gun: bool, shooting: bool, reload: float, size: Vector2, item: Dictionary, sq: Vector2, delta: float) -> void:
	var h := Body.hand_of(v.node, "hero")
	var at: Vector3 = h[0]
	var d: Vector3 = h[1]
	var over: Vector3 = h[2]
	var aimed := v.arm != INF and v.act != "spin"
	if (aimed or gun) and not (v.act == "own" and not owns.points(v)):
		var turn := angle_difference(v.face, v.arm if aimed else v.face)
		d = Vector3(-sin(turn), 0, cos(turn))
		if gun and not shooting and reload > 0.0:      # reloading: muzzle up, rocking with each round
			d = Vector3(0, 0.75 + 0.12 * sin(reload * 28.0), 0.65).normalized()
		elif shooting:
			var rise: float = (h[1] as Vector3).y if v.act == "shoot" else 0.0      # 5.11: the hand throws the barrel up, as far as the move says
			d = (d * sqrt(1.0 - rise * rise) + Vector3.UP * rise).normalized() if v.act == "shoot" else (d + Vector3.UP * v.kick * float(GUN_KICK.get(Gear.twin(v.gun), 0.5))).normalized()
		over = Vector3.UP
	elif v.act in ["idle", "walk"] and not v.down:
		var long := size.x * (1.0 - float(item.x))
		if id in Held.POLES:
			d = Vector3(-0.12, 0.96, 0.25).normalized()
		elif at.y + d.y * long < 0.08:
			d.y = clampf((0.08 - at.y) / long, -1.0, 1.0)
			var flat := Vector2(d.x, d.z).normalized() * sqrt(1.0 - d.y * d.y)
			d = Vector3(flat.x, d.y, flat.y)
	if Fighter.SWINGS.has(v.act) or v.act in ["roll", "down", "ult", "slash", "flash", "shoot", "own"] or absf(v.point.dot(d) - 0.05) > 0.9499:
		v.point = d
	else:
		v.point = v.point.slerp(d, 1.0 - exp(-delta * 24.0)).normalized()
	d = v.point
	var up := (over - d * over.dot(d)).normalized()
	if up.length() < 0.5:
		up = d.cross(Vector3.RIGHT).normalized()
	var basis := Basis(d * size.x, up * size.y, d.cross(up) * size.x)
	v.hold.mesh = Held.solid(id)
	v.hold.material_override = _mat("solid_%s_%d" % [id, v.look])
	v.hold.transform = v.frame3 * Transform3D(basis, at * Vector3(sq.x, sq.y, sq.x) - basis * Vector3(float(item.x) - 0.5, 1.0 - float(item.y), 0))


## An ultimate goes by its beats: a cut left and right on each, and one from above at the end
func _ult_move(v: FighterView) -> Array:
	if v.ending < 0.75:
		return ["wh", 23.0, false] if v.ending < 0.06 else ["sh", minf((v.ending - 0.06) / 0.1 * 7.0, 10.0), v.ending < 0.2]
	if v.beat < 0.2:
		return ["s2" if v.side < 0.0 else "s1", minf(v.beat / 0.14, 1.0) * 13.0, v.beat < 0.16]
	return ["w1", 6.0 + sin(v.t * 5.0), false]


## Follows the blade through a cut in steps finer than the screen's, so its trail is round at any frame rate
func _trace(v: FighterView, act: String, side: String, tilt: float) -> void:
	var now := fx.now
	while not v.path.is_empty() and now - float(v.path[0][0]) > Hero.TRAIL:
		v.path.pop_front()
	var ult := act == "ult"
	var made := act == "slash" or (act == "flash" and v.how != "gun")      # 5.11
	var own := act == "own" and not owns.points(v)
	if v.down or not (ult or made or own or Fighter.SWINGS.has(act)) or not v.hold:
		v.cut_t = INF
		return
	var t := v.t
	if ult:
		t = v.ending if v.ending < 0.75 else v.beat
	if t < v.cut_t:                        # a new blow: a gap in the trail
		v.cut_t = maxf(0.0, t - 0.02)
		v.path.append([now, Vector3.INF, Vector3.INF, 0.0])
	var s := {} if ult or made or own else _swing(act, v.weapon, v.shape)
	var item := Held.item(v.own if own else v.weapon)
	var tip: float = float(item.m) * (1.0 - float(item.x)) * (1.12 if act in HEAVY or ult or made else 1.0)
	var lean := Basis(Vector3.BACK, -tilt)
	var n := clampi(ceili((t - v.cut_t) * (900.0 if made or own else 360.0)), 1, 24)
	if t <= v.cut_t:
		return
	for i in range(1, n + 1):
		var at := lerpf(v.cut_t, t, float(i) / n)
		var got: Array = _ult_move(v) if ult else owns.clip(v, at) if own else (Hero.keyed(act, at, v.how) if made else Hero.blow(act, at, s))
		if not got[2]:
			if not v.path.is_empty() and v.path[-1][1] != Vector3.INF:
				v.path.append([now, Vector3.INF, Vector3.INF, 0.0])
			continue
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		if Body.has("hero"):
			var h := Body.hand(got[0], got[1])
			var on := v.last3.interpolate_with(v.frame3, float(i) / n) if made or own else v.frame3      # he spins round in the middle of these
			a = on * (h[0] as Vector3)
			b = on * (h[0] + h[1] * tip)
		else:
			var h := Hero.hand(side + String(got[0]), got[1])
			var way := Vector2.from_angle(h.a) * lerpf(0.3, 1.0, h.long)
			var z := -0.06 if h.behind else 0.08
			a = v.foot + lean * Vector3(h.at.x * v.flip, h.at.y, 0)
			b = a + lean * Vector3(way.x * v.flip, -way.y, 0) * tip
			a.z += z
			b.z += z
		var last: Array = v.path[-1] if not v.path.is_empty() else []
		if not last.is_empty() and last[1] != Vector3.INF:
			v.way += b.distance_to(last[2])
		v.path.append([now - (t - at), a, b, v.way])
		if v.way > 0.0 and _rng.randf() < 0.16 and not last.is_empty() and last[1] != Vector3.INF:
			fx.spark(b, (b - last[2]).normalized() * 3.0, 0.2, 0.045, _trail_color(v).lightened(0.25), 2, 3.0)
	v.cut_t = t


## All trails of blades in one mesh, rebuilt each frame
func _draw_trails() -> void:
	if _trails == null:
		_trails = MeshInstance3D.new()
		_trails.mesh = ImmediateMesh.new()
		_trails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = preload("slash.gdshader")
		m.render_priority = 3
		_trails.material_override = m
		_trails.extra_cull_margin = 14.0
		add_child(_trails)
	(_trails.material_override as ShaderMaterial).set_shader_parameter("stretch", _stretch)
	var mesh: ImmediateMesh = _trails.mesh
	mesh.clear_surfaces()
	var open := false
	for v: FighterView in fighters.values():
		if v.away or v.path.size() < 2:
			continue
		var c := _trail_color(v)
		for i in range(1, v.path.size()):
			var p: Array = v.path[i - 1]
			var q: Array = v.path[i]
			if p[1] == Vector3.INF or q[1] == Vector3.INF:
				continue
			if not open:
				open = true
				mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for k: Array in [[p, 0.3], [p, 1.25], [q, 1.25], [p, 0.3], [q, 1.25], [q, 0.3]]:
				var e: Array = k[0]
				mesh.surface_set_color(c)
				mesh.surface_set_uv(Vector2(clampf((fx.now - float(e[0])) / Hero.TRAIL, 0, 1), k[1]))
				mesh.surface_set_uv2(Vector2(e[3], 0))
				mesh.surface_add_vertex((e[1] as Vector3).lerp(e[2], k[1]))
	if open:
		mesh.surface_end()


## The flash, the case and the recoil. from = the end of the barrel
func _fired(v: FighterView, dir: float, from: Vector3) -> void:
	v.kick = 1.0
	var like := Gear.twin(v.gun)
	var d := Vector2.from_angle(dir)
	var g := Vector3(d.x, 0, d.y)
	from.z += 0.1
	var big: float = {"pistol": 0.8, "shotgun": 1.5, "rail": 1.3, "cannon": 1.8}.get(like, 1.0)
	var c: Color = POWDER.get(v.gun, Color(1.0, 0.72, 0.28))
	if REPORT.has(v.gun):
		var p: Array = REPORT[v.gun]
		big = p[0]
		if big > 0.0:
			fx.cut(12, from - g * 0.1, from + g * big, 0.4 * big, 0.09, c)
			fx.spark(from, Vector3.ZERO, 0.08, 1.8 * big, c, 3)
			fx.burst(Vector2(from.x, from.z), from.y, int(5 * big), 8.0, 0.2, 0.09, c, 2, 5.0, d)
			flash(Vector2(from.x, from.z), 1.4, c, 4.0 * big, 8.0, 0.12)
		if p[1]:
			fx.spark(Vector3(v.at.x, 1.15, v.at.y + 0.1), Vector3(-d.x * 1.6 + _rng.randf_range(-0.5, 0.5), 3.2, 0.6), 0.8, 0.11, Color(1.0, 0.78, 0.3), 0, 11.0)
		if v.pid == me:
			shake(p[2])
		Audio.cue(p[3], v.at, float(p[4]) * _rng.randf_range(0.95, 1.05))
		return
	fx.cut(12, from - g * 0.1, from + g * big * 1.1, 0.5 * big, 0.1, c)
	fx.spark(from, Vector3.ZERO, 0.09, 2.0 * big, c, 3)
	fx.burst(Vector2(from.x, from.z), from.y, int(6 * big), 9.0, 0.22, 0.09, c, 2, 5.0, d)
	fx.spark(from, g * 1.4 + Vector3(0, 0.5, 0), 0.7, 0.55 * big, Color(0.35, 0.36, 0.42, 0.35), 1, -0.3, 2.0)
	if like == "rail":
		fx.cut(13, from, from + g * float(Defs.GUNS[v.gun].range), 0.5, 0.32, c)
	else:                                  # the empty case
		fx.spark(Vector3(v.at.x, 1.15, v.at.y + 0.1), Vector3(-d.x * 1.6 + _rng.randf_range(-0.5, 0.5), 3.2, 0.6), 0.8, 0.11, Color(1.0, 0.78, 0.3), 0, 11.0)
	flash(Vector2(from.x, from.z), 1.4, c, 5.0 * big, 9.0, 0.14)
	if v.pid == me:
		shake({"pistol": 0.14, "shotgun": 0.42, "rail": 0.5, "cannon": 0.55}.get(like, 0.2))
	Audio.cue("gun_" + like, v.at)


## The creature an ultimate holds in place, closest to a point
func _held_foe(at: Vector2, fid: int = 0) -> FoeView:
	if foes.has(fid):
		return foes[fid]
	var best: FoeView = null
	for f: FoeView in foes.values():
		if f.act == "held" and (best == null or f.at.distance_to(at) < best.at.distance_to(at)):
			best = f
	return best


## 5.11: which of the moves made by hand begins, and what he comes back from when he stands still after one
func _begin_keyed(v: FighterView, act: String, net: Dictionary) -> void:
	match act:
		"flash":
			v.how = {"gun": "gun" if v.hand == "gun" else "", "blast": "blast"}.get(net.get("klass", ""), "")
		"shoot":
			v.how = "land" if v.act == "flash" else ("" if Gear.twin(v.gun) == "pistol" else "heavy")
		"idle":
			v.tail = v.act if v.act in ["slash", "flash", "shoot"] else ""
			v.tail_t = v.t


## 5.11: what a shot or a flash is, from its event. what: "heavy", "ricochet", "gun", or "" for a plain one
func _say(v: FighterView, what: String) -> void:
	if what != "":
		v.said = what
		v.said_at = fx.now


func told_flash(who: int) -> void:
	if fighters.has(who):
		_say(fighters[who], "gun")


func _act_changed(v: FighterView, act: String) -> void:
	v.slashed = false
	v.cuts = 0
	if act in Fighter.MOVES:
		if v.pid == me:
			overlay.number(v.at, 2.5, Fighter.MOVES[act].to_upper(), GOLD if act in ["counter", "crush"] else Color(0.6, 0.95, 1.0), 20 if act != "crush" else 26, 0.7)
		if act == "rush":
			fx.dust(v.at, 7, 1.2)
	if act in HEAVY:
		Audio.cue("charge", v.at)
		if v.lvl > 0:                         # the power in it shows as it starts
			var pc: Color = POWER_COL[clampi(v.lvl, 0, 3)]
			fx.ring(v.at, 2.0 + v.lvl, 0.3, pc)
			fx.burst(v.at, 0.4, 8 * v.lvl, 5.0, 0.5, 0.11, pc, 2, 0.0)
			flash(v.at, 1.4, pc, 3.0 + 2.0 * v.lvl, 8.0, 0.3)
			if v.pid == me:
				overlay.number(v.at, 2.5, "POWER %d" % v.lvl, pc, 18 + 3 * v.lvl, 0.7)
	match act:
		"beam":
			Audio.cue("charge", v.at)
			v.flash = 0.6
			if v.pid == me:
				overlay.number(v.at, 2.5, "POWER 3", POWER_COL[3], 27, 0.7)
		"ult":
			v.beat = 9.0
			v.ending = 9.0
			var h := _held_foe(v.at)
			if h:
				v.foe_side = -1.0 if v.at.x < h.at.x else 1.0
		"roll":
			fx.dust(v.at, 6)
			Audio.cue("roll", v.at)
		"parry":
			v.flash = 0.7
		"own":
			owns.begin(v, _state.get("fighters", {}).get(v.pid, {}) if v.pid != me else _local)
		"flask":
			Audio.cue("flask", v.at)
		"broken":
			fx.burst(v.at, 1.2, 16, 5.0, 0.6, 0.12, Color(0.6, 0.9, 1.0), 2)
		"down":
			fx.burst(v.at, 0.8, 24, 4.0, 1.2, 0.1, v.color, 0, 2.0)
			fx.ring(v.at, 5.0, 0.7, Color(1, 0.1, 0.15))


# ---------------------------------------------------------------- foes

func _draw_foes(state: Dictionary, delta: float) -> void:
	var all: Dictionary = state.get("foes", {})
	var boss := int(state.get("boss", 0))
	for fid: int in all:
		var f: Dictionary = all[fid]
		var v: FoeView = foes.get(fid)
		if not here_too(Vector2(f.x, f.y)) and (World.side(Vector2(f.x, f.y)) != _place() or fid != boss) or raid.hides(Vector2(f.x, f.y)):
			if v:
				v.node.queue_free()
				foes.erase(fid)
			continue
		if v == null:
			v = FoeView.new()
			v.kind = f.kind
			v.skin = "foreman" if f.kind == "mech" else String(f.kind)      # 6.1: the Engineer's mech has the Foreman's body, smaller
			v.node = _stand("foe_%s_idle" % v.skin)
			v.elite = bool(f.get("elite", false))
			v.lead = String(f.get("lead", ""))
			v.scale = (1.45 if int(f.elite) >= 2 or v.lead != "" else 1.2) if v.elite and f.kind not in BIG else (Moves.Six.MECH_SIZE if f.kind == "mech" else 1.0)
			v.top = Art.info("foe_%s_idle" % v.skin).top * v.scale
			v.hp = f.hp
			v.ghost = f.hp
			v.phase = f.phase
			foes[fid] = v
			if f.act == "spawn" and f.kind != "guard" and f.kind not in PEOPLE and f.kind not in BIG:
				var p := Vector2(f.x, f.y)
				fx.ring(p, 2.5, 0.5, VIOLET)
				fx.burst(p, 0.2, 14, 3.5, 0.9, 0.1, Color(0.7, 0.3, 1.0), 0, 3.0)
				Audio.cue("spawn", p)
		if v.gone <= 0.0:
			_foe(fid, v, f, delta)
	for fid: int in foes.keys():
		if not all.has(fid) or foes[fid].gone > 0.0:
			var v: FoeView = foes[fid]
			var melted := 0.0                       # a creature that lay dead in the rules has dissolved once already: go on from there, not from the start
			if v.gone <= 0.0 and v.act == "dead" and v.kind not in BIG and not Beast.has(v.skin):      # drawn beasts lie there and have not melted yet
				melted = clampf((v.t - 0.45) / 0.5 if v.from else v.t, 0.0, 1.0)
			v.act = "dead"
			v.gone += delta
			var last := tells.dying(v, delta)      # seconds it takes to go
			if melted > 0.0:
				v.gone = maxf(v.gone, melted * last)
			v.node.set_instance_shader_parameter("i_edge", tells.ash(v))
			v.node.set_instance_shader_parameter("i_fx", Vector4(0, 1.4, clampf(v.gone / last, 0.02, 1), 0.5))
			if _rng.randf() < delta * (60.0 if v.kind in BIG else 18.0):
				fx.spark(Vector3(v.at.x + _rng.randf_range(-0.4, 0.4) * v.top * 0.6, _rng.randf() * v.top, v.at.y + 0.1), Vector3(_rng.randf_range(-0.6, 0.6), 1.6, 0), 1.0, 0.11, tells.ash(v), 0, -0.6)
			if v.gone > last:
				v.node.queue_free()
				foes.erase(fid)


func _foe(fid: int, v: FoeView, f: Dictionary, delta: float) -> void:
	var was := v.at
	if delta > 0.0:
		v.move.feed(Vector2(f.x, f.y), delta)
		v.at = v.move.at
	v.dir = lerp_angle(v.dir, f.dir, 1.0 - exp(-delta * 20.0))
	v.slow = f.get("slow", 0.0)
	if float(f.get("halt", 0.0)) > 0.0 and f.act != "dead":
		spells.held(fid, v, float(f.halt))
	v.cid = f.cid
	v.from = int(f.get("from", 0))
	v.friend = v.cid != 0 and v.from == 0 and v.kind not in PEOPLE
	v.traits = f.get("traits", [])
	v.open = float(f.get("open", 0.0)) > 0.0
	v.hp = f.hp
	v.full = f.max
	v.ghost = maxf(v.hp, v.ghost - delta * v.full * 0.35) if v.ghost > v.hp else v.hp
	v.posture = f.posture
	v.phase = f.phase
	v.flash = maxf(0.0, v.flash - delta * 8.0)
	if f.act != v.act:
		if f.act == "held":
			fx.ring(v.at, v.top + 2.0, 0.5, Moves.COL.blade)
		elif f.act == "roar":
			Audio.cue("roar", v.at)
			fx.ring(v.at, 14.0, 1.1, VIOLET)
			shake(0.9)
		elif f.act == "stagger":
			fx.ring(v.at, 3.5, 0.4, Color(1, 0.85, 0.3))
		v.act = f.act
		v.seen_t = -1.0
	if f.act_t != v.seen_t:
		v.seen_t = f.act_t
		v.t = f.act_t
	else:
		v.t = minf(v.t + delta * (0.6 if v.slow > 0.0 else 1.0), v.seen_t + 0.2)
	var look := Vector2.from_angle(v.dir)
	if absf(look.x) > 0.15:
		v.flip = signf(look.x)
	var pose := "idle"
	var big := v.kind in BIG
	var push := Vector2.ZERO
	var lift := 0.0
	var hot: Color = HOT.get(v.kind, VIOLET)
	var hired: bool = v.kind in ["guard", "thug", "enforcer"]
	var edge := Color(_color(v.cid), 0.8) if v.friend else (Color(1.0, 0.86, 0.68, 0.75) if hired else Color(0.74, 0.46, 1.0, 0.95))     # an outline keeps dark creatures off the dark ground: violet the Land's, bone white hired people. Red and orange only ever mean "it strikes now"
	if v.kind in BIG:                        # a boss is large enough: its own colour, thinly
		edge = Color(hot, 0.35)
	if v.from:
		edge = Color(_color(v.from), 0.85)
	elif v.elite:
		edge = Color(tells.tone(v), 0.8)
	var tilt := 0.0
	var sq := Vector2.ONE
	var flash := v.flash
	var glow := 1.0
	var melt := 0.0
	var tint := Vector4(1, 1, 1, 0)
	var act := v.act
	if act not in ["walk", "attack", "stagger", "flinch", "roar", "spawn", "dead", "held"] and delta > 0.0 and v.at.distance_to(was) / delta > 0.7:
		act = "walk"                              # circling, dashing, backing off: whatever it's called, it has legs
	match act:
		"walk":
			var stride := 0.45 if big else (0.8 if v.kind in BULKY else 1.5)
			var before := v.steps
			v.steps += v.at.distance_to(was) * stride
			pose = "walk" if fmod(v.steps, 2.0) < 1.0 else "idle"
			lift = absf(sin(v.steps * PI)) * (0.16 if big else 0.08)
			tilt = sin(v.steps * PI) * 0.03
			if big and floorf(before) != floorf(v.steps):
				shake(0.22)
				fx.dust(v.at, 6, 1.6)
				Audio.cue("stomp", v.at)
		"attack":
			if not f.atk.is_empty():
				var a: Dictionary = f.atk
				if a.seq != v.seq:
					v.seq = a.seq
					v.warned = false
					v.struck = false
				var wind: float = a.windup
				var k := clampf(v.t / wind, 0, 1)
				var over: bool = v.t >= wind
				var slam: bool = a.name in ["overhead", "quake", "rocks", "summon"] or a.shape in ["circle", "ring"] or a.get("slam", false)
				if not over:
					pose = "slam" if big and slam else "windup"
					var late := clampf(1.0 - (wind - v.t) / 0.14, 0, 1)
					push = -look * 0.22 * k * (2.0 if big else 1.0) + look * 0.3 * late
					push.x += sin(v.t * 70.0) * 0.045 * k * (2.0 if big else 1.0)
					sq = Vector2(1.0 - 0.04 * k, 1.0 + 0.05 * k)
					flash = maxf(flash, (0.2 if big else 0.3) * smoothstep(0.35, 1.0, late))
					glow = 1.0 + 1.6 * k
					if a.red:
						tint = Vector4(1, 0.12, 0.12, 0.15 + 0.55 * k)
					edge = Color(1.0, 0.1, 0.12, 0.6 + 0.6 * k) if a.red else Color(1.0, 0.75, 0.3, 0.4 + 0.5 * k)
				elif v.t < wind + a.active + a.recover * 0.35:
					pose = "strike"
					push = look * 0.35 * maxf(0.0, 1.0 - (v.t - wind) * 4.0)
					if not v.struck:
						v.struck = true
						_foe_lands(v, a)
				else:
					sq.y = 0.97                             # spent: your turn
				if not v.warned and _lands_in(v, fid, a) <= CUE_AT:
					v.warned = true
					_glint(v, f, a, look, fid)
				if v.t < wind + a.active + 0.1:
					_warn(a, v.t, v.cid if v.friend else 0)
		"held":                                     # an ultimate has it by the throat
			pose = "stagger"
			lift = 0.18 + 0.05 * sin(v.t * 7.0)
			push.x = sin(v.t * 53.0) * 0.03
			sq = Vector2(0.98, 1.02)
			edge = Color(Moves.COL.blade, 0.9)
			fx.mark(v.at, v.top * 0.5 + 1.2, 0.0, 0.08, {"shape": 15, "r": v.top * 0.42 + 0.9, "col": Spells.WAX})
			for i in 2:
				var a := v.t * 2.2 + i * PI
				var rr := v.top * 0.32 + 0.4
				fx.line(12, Vector3(v.at.x + cos(a) * rr, 0.05, v.at.y + 0.2), Vector3(v.at.x - cos(a) * rr, v.top * 0.95, v.at.y + 0.2), 0.16, Color(Moves.COL.blade, 0.8), 0.3)
		"stagger":
			pose = "stagger"
			tilt = sin(v.t * 5.0) * 0.035
			glow = 0.35
			edge = Color(GOLD, 0.75)
		"flinch":
			pose = "hurt"
			push = -look * 0.25 * maxf(0.0, 1.0 - v.t * 4.0)
		"roar":
			pose = "slam" if big else "windup"
			push.x = sin(v.t * 60.0) * 0.07
			glow = 2.2
			if _rng.randf() < delta * 40.0:
				fx.burst(v.at, 0.2, 1, 9.0, 0.8, 0.16, hot, 0, 6.0)
			if v.t < 1.2:
				shake(0.4)
		"spawn":
			if v.from == 0:
				melt = clampf(1.0 - v.t / 0.6, 0, 1)
				lift = -0.25 * melt
				edge = tells.ash(v)
		"dead":
			pose = "stagger"
			melt = clampf(v.t / 1.0, 0, 1)
			glow = 1.5
			edge = tells.ash(v)
			if v.from:                                # people fall over
				tilt = -1.45 * smoothstep(0.0, 0.3, v.t)
				melt = clampf((v.t - 0.45) / 0.5, 0, 1)
	if big:
		var had := tells.boss_pose(v, f, delta, {"pose": pose, "lift": lift, "tilt": tilt, "melt": melt, "glow": glow, "edge": edge, "push": push, "sq": sq})
		pose = had.pose
		lift = had.lift
		tilt = had.tilt
		melt = had.melt
		glow = had.glow
		edge = had.edge
		push = had.push
		sq = had.sq
		had = siege.foe(fid, v, f, delta, {"pose": pose, "lift": lift, "tilt": tilt, "glow": glow, "edge": edge, "push": push, "sq": sq, "tint": tint})
		pose = had.pose
		lift = had.lift
		tilt = had.tilt
		glow = had.glow
		edge = had.edge
		push = had.push
		sq = had.sq
		tint = had.tint
	if Art.info("foe_%s_idle" % v.skin).real and pose in ["hurt", "slam"] and not Art.is_real("foe_%s_%s" % [v.skin, pose]):
		pose = "stagger" if pose == "hurt" else "windup"
	elif pose == "hurt" and not Art.is_real("foe_%s_hurt" % v.skin):
		pose = "stagger"
	elif pose == "slam" and not Art.is_real("foe_%s_slam" % v.skin):
		pose = "windup"
	var drawn := Beast.has(v.skin)
	var solid := Body.has(v.skin)
	var touch: Array = []
	if drawn:                                    # the body moves by itself, so the card only leans, shakes and steps a little
		v.walked += v.at.distance_to(was) / v.scale if act in ["walk", "attack"] else 0.0
		v.woke = 0.0 if act == "sleep" else v.woke + delta
		if absf(look.y) > 0.2:
			v.back = look.y < 0.0
		var got := Beast.pick(v.skin, act, v.t, f.atk, float(f.get("stag", 0.0)), v.walked, fx.now + fid * 0.37, v.woke)
		if v.open and got[0] == "idle" and Body.clip(v.skin, "open"):      # the Repo Man's door after a parry
			got[0] = "open"
		if solid:
			v.node.material_override = _mat("body_" + v.skin)
			Body.show(v.node, v.skin, got[0], got[1], delta)
		else:
			v.node.material_override = _mat("beast_" + v.skin)
			touch = Beast.touches(v.skin, Beast.show(v.node, v.skin, ("b_" if v.back else "f_") + String(got[0]), got[1]))
		tilt = 0.0
		sq = sq if act == "sleep" else Vector2.ONE      # its breath
		lift = (lift if act in ["held", "spawn"] or act == "roar" and v.kind == "repo" else 0.0) - (0.0 if solid else Beast.sole(v.skin) * v.scale)
		if act == "dead":
			melt = 0.0                               # it falls and lies there; it dissolves once the rules have let go of it
	else:
		_dress(v.node, "foe_%s_%s" % [v.skin, pose])
	var q := v.at + push
	if solid:                                    # a heavy body takes its time to turn, but always looks where it strikes
		v.face = lerp_angle(v.dir if v.face == INF else v.face, v.dir, 1.0 - exp(-delta * (5.0 if big and act != "attack" else 14.0)))
		v.node.transform = Body.frame(Vector3(q.x, lift, q.y), Body.yaw(v.face), v.scale) * Transform3D(Basis.from_scale(Vector3(sq.x, sq.y, sq.x)), Vector3.ZERO)
		for t: Array in Body.touches(v.skin, v.node):
			var on := v.node.transform * Vector3(t[0], 0, t[1])
			touch.append([Vector2(on.x, on.z), float(t[2]) * Body.WIDE * v.scale])
	else:
		v.node.scale *= Vector3(sq.x * v.scale, sq.y * v.scale, 1)
		v.node.transform.basis = Basis(Vector3.BACK, -tilt * v.flip) * Basis.from_scale(v.node.scale)
		v.node.position = Vector3(q.x, lift, q.y)
	if float(f.get("ice", 0.0)) > 0.0 and act != "dead":      # 6.1: frozen by a Mage
		tint = moves.six.frozen(v, delta)
	elif v.slow > 0.0 and tint.w == 0.0:
		tint = Vector4(0.4, 0.8, 1.0, 0.6)
	elif v.from and tint.w == 0.0:
		var cc := _color(v.from)
		tint = Vector4(cc.r, cc.g, cc.b, 0.22)
	if f.has("mech"):
		moves.six.mech(v, f, delta)
		if tint.w == 0.0:
			tint = Vector4(0.86, 1.0, 0.5, 0.42)      # painted, so it is not taken for the Foreman
	if melt < 0.5 and act != "dead":
		tint = tells.foe(v, f, delta, tint)
	if fid == lock:
		edge = Color(0.55, 1.0, 1.0, 1.0)
		v.seen += delta
		fx.mark(v.at, w_of(v) * 1.1 + 0.8, 0.0, 0.08, {"shape": 11, "r": w_of(v) * 1.1 * (1.0 + 1.2 * maxf(0.0, 1.0 - v.seen * 6.0)), "col": Color(0.6, 1.0, 1.0)})
	else:
		v.seen = 0.0
	if _bleeding(f) and _rng.randf() < delta * 16.0:
		fx.spark(Vector3(v.at.x + _rng.randf_range(-0.25, 0.25) * v.top, v.top * _rng.randf_range(0.3, 0.7), v.at.y + 0.15), Vector3(0, 0.3, 0), 0.7, 0.13, Color(0.9, 0.05, 0.1), 0, 8.0)
	v.node.set_instance_shader_parameter("i_flip", v.flip)
	v.node.set_instance_shader_parameter("i_fx", Vector4(flash, glow, melt, 0.35 if v.kind in BIG else 0.48))
	v.node.set_instance_shader_parameter("i_tint", tint)
	v.node.set_instance_shader_parameter("i_edge", edge)
	var w := v.top * (0.62 if v.kind != "crawler" else 1.6)
	fx.decal(v.at, Vector2(w * 1.5, w * 0.85), Color(0, 0, 0, (0.45 if solid else 0.8) * (1.0 - melt)), 0)
	fx.foot(v.at + Vector2(0, -0.25 * w), Vector2(w * 1.6, w * 0.7), 0.6 * (1.0 - melt))
	var heavy := v.top > 2.4 and not touch.is_empty() and act != "dead"
	for k in touch.size():                      # a dark patch under each foot and fist that is down
		var t: Array = touch[k]
		var sole: Vector2 = t[0] if solid else v.at + Vector2(t[0] * v.flip * v.scale, -t[1] * v.scale * _stretch - 0.42)
		var wide: float = t[1] if solid else t[2] * v.scale
		fx.foot(sole, Vector2(wide * 1.3 + 0.25, wide * 0.7 + 0.25), 0.95 * (1.0 - melt))
		if heavy:
			_step_on(fid, k, sole, wide)
	if big:
		var lit := 0.12 if act == "sleep" else 0.35
		fx.decal(v.at + Vector2(0, -1.0), Vector2(14, 11), Color(hot, 0.16 * lit), 5)
		_wants.append({"id": "boss", "at": v.at + Vector2(0, 1.6), "h": 4.0, "c": hot.lerp(Color(1, 0.2, 0.4), 0.25 * (v.phase - 1)), "e": 3.6 * minf(glow, 2.0), "r": 15.0, "w": 9.0})
	elif v.friend or v.from:
		fx.decal(v.at, Vector2(1.2, 1.2) * (1.0 if v.kind != "enforcer" else 1.5), Color(_color(v.from if v.from else v.cid), 0.6 if v.friend else 0.9), 4, 0.0, 0.06)
	else:
		if v.kind not in ["guard", "thug", "enforcer"]:      # violet is the Land's: hired people have no part in it
			fx.decal(v.at + Vector2(0, 0.3), Vector2(2.6 + w, 2.0 + w * 0.8), Color(0.55, 0.3, 1.0, 0.13 * glow), 1)
		else:
			fx.decal(v.at, Vector2(3.6, 2.8), Color(1.0, 0.86, 0.70, 0.12), 1)


func w_of(v: FoeView) -> float:            # half its width on the ground, roughly
	return clampf(v.top * (0.30 if v.kind != "crawler" else 0.75), 0.6, 2.2)


static func _bleeding(f: Dictionary) -> bool:
	var b: Variant = f.get("bleed", 0)
	return (b is float or b is int) and b > 0 or (b is Array or b is Dictionary) and not b.is_empty()


## Seconds until this attack reaches you (or its aim). Your own fighter's clock wins when it speaks about the same creature.
func _lands_in(v: FoeView, fid: int, a: Dictionary) -> float:
	if a.dmg > 0 and int(cue.get("fid", 0)) == fid and int(cue.get("shot", 0)) == 0:
		return cue.get("left", 9.0)
	var left: float = a.windup - v.t
	if a.get("travel", false) or a.shape == "ring":
		left += clampf(a.at.distance_to(me_at) / maxf(a.r, 0.1), 0, 1) * a.active
	return left / (Attacks.SLOW if v.slow > 0.0 else 1.0)


## The signal: a star on the raised weapon for hits you can parry, a red cross for ones you must roll. The sound only plays when it's meant for you.
func _glint(v: FoeView, f: Dictionary, a: Dictionary, look: Vector2, fid: int) -> void:
	if v.friend and int(_state.get("boss", -1)) != fid and int(cue.get("fid", 0)) != fid:
		return                                     # your own guards need no warning
	var size := minf(v.top, 3.4) * 0.9 + 0.7
	var at := Vector3(v.at.x - look.x * v.top * 0.10, v.top * 0.80, v.at.y + 0.35)
	if Beast.has(v.kind):
		at += Vector3(0, 0.64, 0.9)             # raised arms reach further forward: the same place on the screen, but in front of them
	if a.dmg <= 0:                             # a shot being drawn: the hit itself signals when the bullet comes
		Audio.cue("foe_draw", v.at)
		fx.spark(at, Vector3.ZERO, 0.25, size * 0.7, Color(0.7, 1.0, 0.7), 3)
		return
	if a.red:
		var s := size * 0.42
		for k: float in [-1.0, 1.0]:
			fx.cut(12, at + Vector3(-s, -s * k, 0), at + Vector3(s, s * k, 0), 0.26, 0.34, Color(1, 0.12, 0.14))
	else:
		fx.spark(at, Vector3.ZERO, 0.30, size * 1.2, Color(1, 0.88, 0.5), 3)
		fx.spark(at, Vector3.ZERO, 0.16, size * 0.6, Color(1, 1, 1), 3)
	var mine: bool = cue.get("sure", true)
	if int(cue.get("fid", 0)) != fid or int(cue.get("shot", 0)) != 0:      # the ring speaks about somebody else: work it out here
		var plan := Attacks.forecast(a, f, me_at if a.get("who", me) == me else null, Fighter.RADIUS)
		var then := a.duplicate()
		then.at = plan.at
		then.dir = plan.dir
		mine = Attacks.hits(then, f, me_at, Fighter.RADIUS, a.windup + a.active * (clampf(plan.at.distance_to(me_at) / maxf(a.r, 0.1), 0, 1) if a.get("travel", false) or a.shape == "ring" else 0.0))
	if mine:
		_signal(fid, _lands_in(v, fid, a), a.red)


## One sound per hit, always CUE_AT before it lands. A hit is known by who deals it and when it lands, so a shot that was
## announced while it was drawn doesn't sound again in flight.
func _signal(fid: int, left: float, red: bool) -> void:
	var lands := _clock + left
	for i in range(_cued.size() - 1, -1, -1):
		if _cued[i][0] == fid and absf(_cued[i][1] - lands) < 0.15:
			return
		if _cued[i][1] < lands - 3.0:
			_cued.remove_at(i)
	_cued.append([fid, lands])
	signalled.emit(fid, left, red)
	Audio.cue("cue_red" if red else "cue")


## What is about to hit you, handed to the overlay as a ring that closes in at a steady speed and touches you when it lands
func _draw_cues(real: float) -> void:
	ring = {}
	if cue.is_empty():
		_cue_left = 9.0
		_cue_key = ""
		return
	var shot := int(cue.get("shot", 0))
	var key := "s%d" % shot if shot != 0 else "f%d" % int(cue.get("fid", 0))
	var left: float = cue.get("left", 9.0)
	if key == _cue_key and is_equal_approx(left, _cue_left):      # the rules tick slower than the screen
		left -= real
	_cue_left = left
	_cue_key = key
	var red: bool = cue.get("red", false)
	var sure: bool = cue.get("sure", true)
	var from: Dictionary = _state.get("foes", {}).get(int(cue.get("fid", 0)), {})
	if sure and left <= CUE_AT and (shot != 0 or not from.is_empty() and not from.atk.is_empty() and from.atk.dmg <= 0):
		_signal(int(cue.get("fid", 0)), left, red)
	var way := Vector2.ZERO
	if cue.get("at") is Vector2:
		way = (cue.at - me_at)
	if red and sure and left < 0.75 and _rolled != key:
		_rolled = key
		if Settings.v("parry_words"):
			overlay.word("ROLL", DANGER.lightened(0.25), 0.7)
	elif not red or left > 0.9:
		_rolled = ""
	ring = {"left": left, "red": red, "sure": sure, "way": way, "window": cue.get("window", Fighter.PARRY), "front": cue.get("front", true)}


func _warn(a: Dictionary, t: float, cid: int) -> void:
	if a.dmg <= 0 and a.shape != "line":
		return
	var wind: float = a.windup
	var set := {"p": clampf(t / wind, 0, 1), "col": DANGER if a.red else ORANGE, "red": a.red, "travel": a.get("travel", false), "r": a.r}
	if cid != 0:
		set.col = Color(0.3, 0.8, 1.0)
		set.fade = 0.35
	if t >= wind:
		set.q = clampf((t - wind) / maxf(a.active, 0.001), 0, 1)
		set.fade = 1.0 - clampf((t - wind - a.active) / 0.1, 0, 1)
		if a.dmg <= 0:
			return
	elif t < 0.08:
		set.fade = t / 0.08
	if a.dmg <= 0:
		set.fade = 0.45
	var at: Vector2 = a.at
	match a.shape:
		"circle":
			set.shape = 0
			if a.has("spots"):
				for s: Vector2 in a.spots:
					fx.mark(s, a.r + 0.4, 0.0, 0.09, set)
				return
		"arc":
			set.shape = 1
			set.half_a = a.half
		"line":
			set.shape = 2
			set.width = a.width
		"ring":
			set.shape = 3
	fx.mark(at, a.r + 0.6, a.dir, 0.09, set)


func _foe_lands(v: FoeView, a: Dictionary) -> void:
	var big := v.kind in BIG
	var c := Color(1, 0.3, 0.35) if a.red else Color(0.8, 0.55, 1.0)
	if Body.has(v.kind) and v.kind in BULKY and a.shape != "line":      # whatever of it is on the ground now has just come down there
		for t: Array in Body.touches(v.kind, v.node):
			var on := v.node.transform * Vector3(t[0], 0, t[1])
			var wide := float(t[2]) * Body.WIDE * v.scale
			_step_on(_prints.size() + v.seq * 7, 0, Vector2(on.x, on.z), wide * 1.2)
			fx.dust(Vector2(on.x, on.z), 7 if big else 4, wide * 0.8)
			fx.burst(Vector2(on.x, on.z), 0.3, 9 if big else 4, 6.0, 0.8, 0.13, Color(0.30, 0.29, 0.31))
	var close := clampf(1.0 - v.at.distance_to(me_at) / 22.0, 0, 1)
	match a.shape:
		"arc":
			fx.play(a.at, a.r + 0.3, a.dir, 0.9, 0.12, {"shape": 6, "r": a.r, "half_a": minf(a.half, 2.4), "col": c}, 0.14)
			shake((0.45 if big else 0.14) * close)
			Audio.cue("foe_heavy" if v.kind in BULKY else "foe_swing", v.at)
		"circle":
			if a.dmg > 0:
				for s: Vector2 in a.get("spots", [a.at]):
					fx.ring(s, a.r + 1.2, 0.4, c)
					fx.dust(s, 8, 1.5)
					fx.burst(s, 0.2, 10, 6.0, 0.7, 0.16, Color(0.35, 0.36, 0.45), 0, 16.0)
				flash(a.at, 0.8, c, 4.0 if big else 2.5, a.r + 5.0, 0.22)
				shake((0.85 if big else 0.55) * close)
				Audio.cue("slam", v.at)
		"ring":
			fx.dust(a.at, 14, 1.8)
			shake(0.9 * close)
			Audio.cue("slam", v.at)
		"line":
			if a.get("travel", false):
				fx.dust(a.at, 8, 1.3)
				Audio.cue("foe_heavy", v.at)
			else:
				Audio.cue("foe_shot" if v.kind == "needler" else "spit", v.at)


# ---------------------------------------------------------------- shots and zones

func _draw_shots(state: Dictionary, delta: float) -> void:
	var here := {}
	for s: Dictionary in state.get("shots", []):
		if not here_too(Vector2(s.x, s.y)):
			continue
		here[s.id] = true
		var mine: bool = s.get("cid", 0) != 0
		var m: Mover = _shots.get(s.id)
		if m == null:
			m = Mover.new()
			_shots[s.id] = m
			if mine and int(s.get("fid", 0)) == 0 and fighters.has(int(s.cid)):
				m.set_meta("gun", fighters[int(s.cid)].gun)
				m.set_meta("pid", int(s.cid))
			if s.kind == "slug":                    # the shotgun going off, once a volley
				Audio.cue("gun_shotgun", m.at if m.at != Vector2.INF else Vector2(s.x, s.y))
			if s.kind in ["needle", "scrap", "memo", "slug", "ball"]:
				fx.burst(Vector2(s.x, s.y), 1.1, 8, 6.0, 0.25, 0.1, Color(1.0, 0.45, 0.75), 2, 4.0, Vector2.from_angle(s.dir))
		m.feed(Vector2(s.x, s.y), delta)
		var d := Vector2.from_angle(s.dir)
		if not mine:                           # a second shot behind the one the ring shows still gets its sound
			var rel := (me_at - m.at).rotated(-float(s.dir))
			var k: Dictionary = Attacks.SHOTS.get(s.kind, Attacks.SHOTS.spit)
			var left := (rel.x - Fighter.RADIUS - float(k.rad)) / float(s.get("spd", k.spd))
			if left > 0.0 and left <= CUE_AT and absf(rel.y) < Fighter.RADIUS + float(k.rad):
				_signal(int(s.get("fid", 0)), left, false)
		var here3 := Vector3(m.at.x, 1.0, m.at.y)
		var g := Vector3(d.x, 0, d.y)
		var c := Color(1.0, 0.75, 0.3)
		var from: String = m.get_meta("gun", "")
		if s.kind in ["bullet", "pellet", "rail", "shell"]:
			c = POWDER.get(from, POWDER.get(Attacks.GUN_SHOT.find_key(s.kind), c))
		m.set_meta("kind", s.kind)
		if mine and spells.shot(s, m.at, delta):
			continue
		if s.has("heavy"):                     # 5.17: a heavy shot is thick and leaves a trail
			var hc := c.lerp(Color.WHITE, 0.3)
			fx.line(11, here3 - g * 3.2, here3 + g * 0.3, 0.55 + 0.12 * int(s.heavy), hc)
			fx.glow(2, here3, 1.1, 1.1, hc)
			fx.spark(here3 - g * 0.6, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.2), _rng.randf_range(-1, 1)), 0.4, 0.13, c, 0, 3.0)
		if s.has("id_of") and owns.shot(s, m.at, delta):
			continue
		match s.kind:
			"bullet", "pellet":
				var long := 1.6 if s.kind == "bullet" else 0.8
				fx.line(11, here3 - g * long, here3 + g * 0.15, 0.24 if s.kind == "bullet" else 0.17, c)
				continue
			"rail":
				fx.line(11, here3 - g * 4.0, here3 + g * 0.3, 0.5, c)
				continue
			"needle":
				c = Color(0.35, 1.0, 0.85) if mine else Color(1.0, 0.35, 0.65)
				fx.line(11, here3 - g * 2.6, here3 + g * 0.5, 0.42, c)
				fx.glow(2, here3, 0.9, 0.9, c)
				fx.decal(m.at, Vector2(2.6, 2.0), Color(c, 0.5), 1)
			"memo":                                 # a letter with teeth
				c = Color(0.35, 1.0, 0.85) if mine else Color(1.0, 0.86, 0.5)
				fx.spark(here3, g * 0.1, 0.09, 0.95, Tells.PAPER, 4)
				fx.glow(2, here3, 1.3, 1.3, c)
				fx.line(11, here3 - g * 2.0, here3 + g * 0.2, 0.45, c)
				fx.decal(m.at, Vector2(3.0, 2.4), Color(c, 0.6), 1)
			"ball":                                 # 5.12: a gun of an enemy base
				c = Color(0.35, 1.0, 0.85) if mine else Color(1.0, 0.42, 0.2)
				fx.line(11, here3 - g * 2.4, here3 + g * 0.3, 0.7, c)
				fx.glow(2, here3, 1.5, 1.5, c)
				fx.decal(m.at, Vector2(3.4, 2.6), Color(c, 0.6), 1)
			"slug":
				c = Color(0.35, 1.0, 0.85) if mine else Color(1.0, 0.6, 0.2)
				fx.line(11, here3 - g * 1.7, here3 + g * 0.2, 0.34, c)
				fx.glow(2, here3, 0.7, 0.7, c)
				fx.decal(m.at, Vector2(2.4, 1.9), Color(c, 0.5), 1)
			"wave":                                 # 5.9: a leader's flying slash
				c = Color(0.35, 1.0, 0.85) if mine else Fighter.Specials.COL.blade
				moves.crescent(m.at, float(s.dir), float(k_of(s).rad), c, 1.0)
			"skip":                                 # a leader's ricochet: it turns round for you
				c = Color(0.35, 1.0, 0.85) if mine else Fighter.Specials.COL.gun
				fx.line(11, here3 - g * 3.0, here3 + g * 0.3, 0.5, c)
				fx.glow(2, here3, 1.2, 1.2, c)
				fx.glow(2, here3, 0.5, 0.5, Color.WHITE)
				fx.decal(m.at, Vector2(3.0, 2.4), Color(c, 0.6), 1)
			"stick":                                # a leader's charge in the air
				c = Color(0.35, 1.0, 0.85) if mine else Fighter.Specials.COL.blast
				moves.bomb(Vector3(m.at.x, 1.3, m.at.y), c, 1.0)
				fx.decal(m.at, Vector2(1.4, 0.9), Color(0, 0, 0, 0.55), 0)
			"scrap":
				c = Color(0.35, 1.0, 0.85) if mine else Color(1.0, 0.5, 0.15)
				fx.glow(3, here3, 1.1, 1.1, c)
				fx.line(11, here3 - g * 1.8, here3 + g * 0.2, 0.55, c)
				fx.spark(here3, Vector3(-d.x * 2.0, _rng.randf_range(0, 2.0), -d.y * 2.0), 0.4, 0.13, c, 0, 6.0)
				fx.decal(m.at, Vector2(3.0, 2.4), Color(c, 0.6), 1)
			"shell" when from == "icicle":           # a spear of ice
				fx.line(11, here3 - g * 2.2, here3 + g * 0.9, 0.8, c)
				fx.line(12, here3 - g * 0.6, here3 + g * 1.0, 0.3, Color.WHITE)
				fx.spark(here3 - g * 0.5, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1.5), _rng.randf_range(-1, 1)), 0.5, 0.13, c, 0, 5.0)
				fx.decal(m.at, Vector2(3.4, 2.4), Color(c, 0.35), 1)
			"shell":
				fx.glow(2, here3, 1.7, 1.7, c)
				fx.glow(2, here3, 0.8, 0.8, Color.WHITE)
				fx.spark(here3, -g * 1.5 + Vector3(0, _rng.randf_range(-0.3, 0.8), 0), 0.5, 0.5, Color(c * 0.4, 0.5), 1)
				fx.decal(m.at, Vector2(4.0, 3.2), Color(c, 0.7), 1)
			_:
				var fire: bool = s.kind == "bolt"
				c = Color(1.0, 0.5, 0.12) if fire else (Color(0.3, 1.0, 0.8) if mine else Color(0.45, 1.0, 0.1))
				fx.glow(2, here3 + g * 0.1, 1.1, 1.1, c)
				fx.line(11, here3 - g * 1.3, here3 + g * 0.3, 0.5, c)
				fx.spark(here3, Vector3(-d.x * 3.0, _rng.randf_range(-0.6, 0.8), -d.y * 3.0 + _rng.randf_range(-0.8, 0.8)), 0.32, 0.17, c, 0, 2.0)
				fx.decal(m.at, Vector2(3.4, 2.8), Color(c, 0.65), 1)
		_wants.append({"id": "s%d" % s.id, "at": m.at, "h": 1.2, "c": c, "e": 2.2, "r": 6.0, "w": 2.2})
	for id: int in _shots.keys():
		if not here.has(id):
			if not spells.shot_ends(_shots[id].get_meta("kind", ""), _shots[id].at):
				fx.burst(_shots[id].at, 1.0, 6, 5.0, 0.3, 0.1, Color(1, 0.8, 0.5), 2)
			_shots.erase(id)


static func k_of(s: Dictionary) -> Dictionary:
	return Attacks.SHOTS.get(s.kind, Attacks.SHOTS.spit)


func _draw_zones(state: Dictionary, delta: float) -> void:
	var i := 0
	for z: Dictionary in state.get("zones", []):
		var at := Vector2(z.x, z.y)
		if not here_too(at):
			continue
		if z.kind == "card":
			deck.zone(z, delta)
			continue
		if spells.zone(z, delta):
			continue
		var c: Color = {"heal": Color(0.15, 1.0, 0.5), "frost": Color(0.3, 0.75, 1.0), "fire": Color(1.0, 0.33, 0.05), "void": Color(0.62, 0.25, 1.0), "meteor": Color(1.0, 0.5, 0.15), "spikes": Color(0.85, 0.75, 0.6)}.get(z.kind, Color.WHITE)
		if z.kind == "stuck" or z.kind == "charge" and z.get("special", false):      # 5.9: a leader's charge (red: get out) and a player's Sticky charge
			c = moves.stuck(at, z)
			_wants.append({"id": "z%d" % i, "at": at, "h": 1.5, "c": c, "e": 2.6, "r": z.r + 4.0, "w": 2.0})
			i += 1
			continue
		if z.kind == "charge":                 # 6.5: every other bomb of a Liquidator
			moves.ults.bomb(z)
			_wants.append({"id": "z%d" % i, "at": at, "h": 1.5, "c": Moves.COL.blast, "e": 1.4, "r": z.r + 3.0, "w": 1.6})
			i += 1
			continue
		if z.kind == "own":                    # 6.3: laid by one item
			owns.zone(z, i)
			i += 1
			continue
		if z.kind == "turret":                 # 6.1: an Engineer's
			moves.six.turret(z, _color_of(int(z.get("cid", 0))))
			continue
		if z.kind == "spikes":                 # the ground cracks, then they burst out
			var key := "%d,%.1f,%.1f" % [int(z.get("n", 0)), z.x, z.y]
			if z.left > 0.7:
				fx.decal(at, Vector2.ONE * 2.6, Color(1.0, 0.65, 0.25, 0.7) if not z.get("ice", false) else Color(Moves.Six.ICE, 0.7), 1)
				_risen.erase(key)
			elif not _risen.has(key):
				_risen[key] = true
				if z.get("ice", false):        # 6.1: the Mage's Ice wall
					moves.six.ice(at, Vector2.from_angle(z.get("dir", 0.0)))
				else:
					_spike(at, Vector2.from_angle(z.get("dir", 0.0)))
			continue
		if z.kind in ["tar", "smoke"]:         # laid by the company's shells, sim/spoils.gd
			raid.cloud(at, z)
			continue
		var row: bool = z.get("row", false)          # one of many bombs in a row: drawn light, or they hide the fight
		if row:
			c = Color(1.0, 0.6, 0.2)
		fx.mark(at, z.r + 0.3, 0.0, 0.07, {"shape": 4, "r": z.r, "col": c, "p": 1.0, "fade": clampf(z.left * 2.0, 0, 1) * (ROW_FADE if row else 1.0)})
		if _rng.randf() < 0.35:
			var p: Vector2 = at + Vector2.from_angle(_rng.randf() * TAU) * z.r * sqrt(_rng.randf())
			fx.spark(Vector3(p.x, 0.1, p.y), Vector3(0, 2.4 if z.kind == "fire" else 1.2, 0), 0.8, 0.13, c, 0)
		_wants.append({"id": "z%d" % i, "at": at, "h": 1.5, "c": c, "e": 1.8, "r": z.r + 4.0, "w": 1.6})
		i += 1


## Money dropped where somebody fell. The beam is for its owner, others see a faint one.
func _draw_graves(state: Dictionary, delta: float) -> void:
	var all: Dictionary = state.get("graves", {})
	for cid: int in all:
		var g: Dictionary = all[cid]
		var n: MeshInstance3D = _graves.get(cid)
		if n == null:
			n = _stand("grave", _home)
			_graves[cid] = n
		var at := Vector2(g.x, g.y)
		var mine := cid == me
		var c := _pcolor(cid) if not mine else Color(1.0, 0.82, 0.35)
		n.position = Vector3(at.x, 0.12 + 0.09 * sin(fx.now * 2.4), at.y)
		n.set_instance_shader_parameter("i_edge", Color(c, 1.0 if mine else 0.45))
		n.set_instance_shader_parameter("i_fx", Vector4(0, 1.3, 0, 0.4))
		fx.decal(at, Vector2(1.3, 0.8), Color(0, 0, 0, 0.7), 0)
		fx.decal(at, Vector2(4.5, 3.6), Color(c, 0.6 if mine else 0.2), 1)
		fx.glow(0, Vector3(at.x, 3.4 if mine else 1.4, at.y - 0.05), 1.1 if mine else 0.7, 6.8 if mine else 2.8, Color(c, 0.85 if mine else 0.3), 0.0, float(cid))
		if mine:
			_wants.append({"id": "g%d" % cid, "at": at, "h": 1.5, "c": c, "e": 1.8, "r": 7.0, "w": 2.0})
			if _rng.randf() < delta * 7.0:
				fx.spark(Vector3(at.x + _rng.randf_range(-0.6, 0.6), 0.1, at.y), Vector3(0, 1.1, 0), 1.3, 0.08, c, 0, -0.3)
	for cid: int in _graves.keys():
		if not all.has(cid):
			_graves[cid].queue_free()
			_graves.erase(cid)


# ---------------------------------------------------------------- buildings and fields

## Is this event about me? (Sim.mine: one that names a player is theirs, the rest are the company's)
func _mine(e: Dictionary) -> bool:
	return Sim.mine(e, me, firm)


## The fighter an event is about.
static func _who(e: Dictionary) -> int:
	return int(e.get("pid", e.get("cid", 0)))


## A player's own colour.
func _pcolor(pid: int) -> Color:
	var p: Dictionary = _state.get("players", _state.get("companies", {})).get(pid, {})
	return Defs.COLORS[int(p.get("color", pid - 1)) % Defs.COLORS.size()]


## A fighter's own colour, by pid
func _color_of(pid: int) -> Color:
	return fighters[pid].color if fighters.has(pid) else TEAL


func _color(cid: int) -> Color:
	var c: Dictionary = _state.get("companies", {}).get(cid, {})
	return Defs.COLORS[int(c.get("color", cid - 1)) % Defs.COLORS.size()]


## What appeared, vanished or changed, and what the camera can see. Goes round all buildings about five times a second, a few of them a frame.
func _scan_builds(state: Dictionary, at_once := false) -> void:
	var all: Dictionary = state.get("builds", {})
	if _scan_i < 0:
		_scan_list = all.keys()
		_scan_i = 0
		_scan_pads = 0
		_scan_near = 0
		_scan_found = []
		_scan_around = []
	var around := _seen.grow(16.0)
	var close := _seen.grow(4.0)
	var stop := mini(_scan_i + SCAN, _scan_list.size()) if not at_once else _scan_list.size()
	var stood := 0
	while _scan_i < stop and (stood < 3 or at_once):
		var bid: int = _scan_list[_scan_i]
		_scan_i += 1
		if not all.has(bid):
			continue
		var b: Dictionary = all[bid]
		var v: BuildView = builds.get(bid)
		if v == null:
			v = BuildView.new()
			v.id = bid
			v.kind = b.kind
			v.cell = Vector2i(b.x, b.y)
			v.size = Vector2(_def(b.kind).size) * Defs.CELL
			v.mid = Vector2(v.cell) * Defs.CELL + v.size * 0.5
			v.front = v.cell.y * Defs.CELL + v.size.y
			v.smoke = _rng.randf()
			if b.kind == "fence":
				v.top = _fence_top()
				v.front = v.mid.y + 0.1
			elif models and models.has(b.kind):
				v.solid = true
				v.top = (models.top(b.kind, b.level) + v.size.y * 0.5) / _stretch      # labels measure from its front edge
			else:
				v.top = Art.info("build_" + b.kind).top
			v.level = b.level
			v.cid = b.cid
			builds[bid] = v
		var near := around.has_point(v.mid)
		if b.kind != "field" and b.kind != "fence" and (near != (v.node != null) or v.level != b.level or v.cid != b.cid):
			v.level = b.level
			v.cid = b.cid
			_stand_build(v, near)
			stood += 1
		if b.hp < v.hp - 0.5 and v.hp > 1.0:
			if v.prey:
				tells.struck(v, v.hp - b.hp)
			v.flash = 0.5 if v.flash < 0.5 else v.flash
			if v.kind == "fence":
				fx.burst(v.mid, 1.0, 6, 5.0, 0.3, 0.1, Color(0.6, 0.9, 1.0), 2)
			fx.dust(Vector2(v.mid.x, v.front), 5, 1.2)
		v.cid = b.cid
		v.hp = b.hp
		v.full = _def(b.kind).hp * (1.0 + 0.35 * b.level)
		v.short = b.short
		v.busy = b.on and b.short == ""
		v.mine = v.cid == firm
		v.load = b.get("load", {})
		v.store = b.get("store", {}) if b.get("store") is Dictionary else {}
		if b.get("feed") is Dictionary and not b.feed.is_empty():      # and what it still has to work with
			v.load = v.load.duplicate()
			for good: String in b.feed:
				v.load[good] = int(v.load.get(good, 0)) + int(b.feed[good])
		v.prey = not v.mine and v.kind != "hq" and tells.at_war(v.cid)
		v.crop = b.make
		v.grown = b.t
		v.worked = b.n
		v.ripe = b.kind == "field" and b.t >= 1.0
		_scan_pads = (_scan_pads * 31 + bid * 7 + v.cid * 3) & 0xffffffffff
		if near:
			_scan_around.append(v)
			_scan_near = (_scan_near * 31 + bid * 7 + v.level * 3 + (1000003 if v.busy else 0) + (7919 if v.kind == "fence" and v.busy and _power(v.cid) else 0)) & 0xffffffffff
			if close.has_point(v.mid) or close.has_point(Vector2(v.mid.x, v.front - 4.0)):
				_scan_found.append(v)
	if _scan_i < _scan_list.size():
		return
	_scan_i = -1
	_tick = 0.15
	near_builds = _scan_found
	_around = _scan_around
	var key := _scan_pads + 1 + raid.pads_key(state)
	for bid: int in builds.keys():
		if not all.has(bid):
			if builds[bid].node:
				tells.collapse(builds[bid])
				flash(builds[bid].mid, 3.0, Color(1.0, 0.5, 0.15), 9.0, 18.0, 0.8)
			builds.erase(bid)
			key += 1
			_laid_at = Vector2.INF
	if key != _pads_key:
		_pads_key = key
		_lay_pads()
		_laid_at = Vector2.INF
	if _laid_at == Vector2.INF or _scan_near != _near_key or _laid_at.distance_to(_focus) > 9.0 or _laid != terrain.glows or absf(_laid_wide - _seen.size.x) > 12.0:
		_near_key = _scan_near
		if at_once:
			_lay_near()
		else:
			_near_due = true               # in the next frame, so the two never add up
	terrain.set_claims(state.get("claims", {}), state.get("companies", {}))
	_look_t -= 0.2
	if _look_t <= 0.0:
		_look_t = 0.6
		terrain.set_left(state.get("left", {}))


## What the rules say about a kind of building. One they don't know yet stands on four cells
static func _def(kind: String) -> Dictionary:
	return Defs.BUILDS.get(kind, {"size": Vector2i(2, 2), "hp": 400})


## The plates and fields of the whole map: a small picture, made again only when a building comes, goes or changes
func _lay_pads() -> void:
	var cells := {}
	for v: BuildView in builds.values():
		var c := Color(_color(v.cid), 0.5 if v.kind == "field" else 1.0) if v.kind != "fence" else Color(0, 0, 0, 0)
		for y in int(v.size.y / 2):
			for x in int(v.size.x / 2):
				cells[v.cell + Vector2i(x, y)] = c
	raid.pads(_state, cells)
	terrain.set_pads(cells)


## A building's model, or its card when there is none, for as long as it is near the camera
func _stand_build(v: BuildView, on: bool) -> void:
	if v.node:
		v.node.queue_free()
		v.node = null
	if not on:
		return
	v.marked = 0.0
	if v.solid:
		v.node = models.make(v.kind, v.level, _color(v.cid))
		_home.add_child(v.node)
		v.node.position = Vector3(v.mid.x, 0, v.mid.y)
		v.top = (models.top(v.kind, v.level) + v.size.y * 0.5) / _stretch
	else:
		v.node = _stand("build_" + v.kind, _home)
		v.node.position = Vector3(v.mid.x, 0, v.front - 0.12)
		v.node.scale *= 1.0 + 0.045 * v.level


func _fence_top() -> float:
	return models.top("fence") / _stretch if models and models.has("fence") else Art.info("build_fence").top


## Everything that lies still around the camera: shadows, pools of light, places for lamps, fences
func _lay_near() -> void:
	_laid_at = _focus
	_laid = terrain.glows
	_laid_wide = _seen.size.x
	var around := _seen.grow(16.0)
	var still := []
	_lay_fences()
	_spots.resize(2)
	for p: Vector2 in terrain.crystals():
		still.append([p + Vector2(0, 0.8), Vector2(6.5, 5.5), Color(ICE * 0.62, 0.26), 5.0, p.x])
		still.append([p + Vector2(0, 3.0), Vector2(1.8, 4.0), Color(ICE * 0.7, 0.2), 6.0, 0.0])
		_spots.append({"id": "c%d,%d" % [p.x, p.y], "at": p + Vector2(0, 1.0), "h": 1.6, "c": ICE, "e": 1.5, "r": 8.5, "w": 0.8, "lamp": true})
	if around.has_point(_gate_at):
		still.append([_gate_at + Vector2(0, 1.5), Vector2(20, 16), Color(VIOLET, 0.55), 5.0, 0.0])
		still.append([_gate_at + Vector2(0, 4.6), Vector2(5, 9), Color(VIOLET, 0.6), 6.0, 0.0])
	for v in _around:
		if v.kind == "field":
			continue
		if v.kind == "fence":
			still.append([v.mid + Vector2(0, 0.1), Vector2(1.2, 0.8), Color(0, 0, 0, 0.8), 0.0, 0.0])
			if v.busy and _power(v.cid):
				still.append([v.mid + Vector2(0, 0.3), Vector2(3.4, 2.6), Color(0.3, 0.75, 1.0, 0.2), 5.0, v.mid.x + v.mid.y])
			continue
		var c := _color(v.cid)
		var base := Vector2(v.mid.x, v.front)
		var lamp: Color = LAMP.get(v.kind, Color.WHITE)
		var on := 1.0 if v.busy or v.kind in ["hq", "warehouse", "barracks", "armory", "exchange"] else 0.25
		if v.solid:                            # sits in its own darkness
			still.append([v.mid, v.size * 1.42, Color(0, 0, 0, 0.8), 0.0, 0.0])
		else:
			still.append([base + Vector2(0, -v.size.y * 0.3), Vector2(v.size.x * 1.5, v.size.y * 1.5), Color(0, 0, 0, 0.85), 0.0, 0.0])
		still.append([base + Vector2(0, 0.6), Vector2(v.size.x * 1.7, 5.0), Color(lamp, 0.30 * on), 5.0 if v.kind in ["refinery", "factory"] else 1.0, v.mid.x])
		still.append([base + Vector2(-v.size.x * 0.22, 2.4), Vector2(1.0, 4.6), Color(lamp, 0.34 * on), 6.0, 0.0])
		still.append([base + Vector2(v.size.x * 0.27, 2.0), Vector2(0.8, 3.8), Color(lamp.lerp(c, 0.5), 0.30 * on), 6.0, 0.0])
		if on < 1.0:
			continue
		var weight := 1.6 if v.kind != "hq" else 2.4
		var own: Array = models.lamps(v.kind, v.level) if v.solid else []
		if own.is_empty():
			_spots.append({"id": "b%d" % v.id, "at": base + Vector2(0, 1.4), "h": 3.2, "c": lamp, "e": 2.4, "r": 11.0, "w": weight, "lamp": true})
		for i in mini(own.size(), 3):          # best first; the others only shine when there are lamps to spare
			var l: Dictionary = own[i]
			_spots.append({"id": "b%d_%d" % [v.id, i], "at": v.mid + Vector2(l.at.x, l.at.z), "h": l.at.y, "g": v.mid, "c": l.color, "e": l.energy, "r": l.range, "w": weight / (1.0 + i * 1.5), "lamp": true})
	fx.set_still(still)


## Is there enough power for this company's fences?
func _power(cid: int) -> bool:
	var c: Dictionary = _state.get("companies", {}).get(cid, {})
	return int(c.get("pow_made", 1)) >= int(c.get("pow_used", 0)) and int(c.get("pow_made", 1)) > 0


## Every post of a company in one draw and every wire in another. A post joins the next one to its right and the next one below.
func _lay_fences() -> void:
	var at := {}
	for v in _around:
		if v.kind == "fence":
			at[v.cell] = v
	for set: Dictionary in _post_sets.values():
		set.list = []
	if at.is_empty() and _post_sets.is_empty():
		fx.set_wires([])
		return
	var solid: bool = models != null and models.has("fence")
	var info := Art.info("build_fence")
	var high: Array = [1.55 / _stretch, 2.35 / _stretch] if solid else [info.top * 0.52, info.top * 0.78]
	if solid and "WIRES" in models:
		high = [models.WIRES[0] / _stretch, models.WIRES[1] / _stretch]
	var wires := []
	for c: Vector2i in at:
		var v: BuildView = at[c]
		if not _post_sets.has(v.cid):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = models.mesh("fence", 0) if solid else _card
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			ViewFx.wide(n)
			if solid:
				n.set_instance_shader_parameter("i_color", _color(v.cid))
			else:
				n.material_override = _mat("build_fence")
			_home.add_child(n)
			_post_sets[v.cid] = {"mm": mm, "list": []}
		_post_sets[v.cid].list.append(Transform3D(Basis(), Vector3(v.mid.x, 0, v.mid.y)) if solid else Transform3D(Basis.from_scale(Vector3(info.w, info.h, 1)), Vector3(v.mid.x, -info.drop, v.front)))
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var n: BuildView = at.get(c + step)
			if n and n.cid == v.cid:
				var on := 1.0 if v.busy and n.busy and _power(v.cid) else 0.0
				for h: float in high:
					wires.append([Vector3(v.mid.x, h, v.front + 0.03), Vector3(n.mid.x, h, n.front + 0.03), Color(0.35, 0.8, 1.0).lerp(_color(v.cid), 0.35), on, ViewTerrain.h(c.x, c.y, step.x) * 0.9 + h * 0.04])
	for set: Dictionary in _post_sets.values():
		var mm: MultiMesh = set.mm
		mm.instance_count = set.list.size()
		for i in set.list.size():
			mm.set_instance_transform(i, set.list[i])
	fx.set_wires(wires)


func _draw_builds(delta: float) -> void:
	for v: BuildView in near_builds:
		if v.kind == "shield" and v.busy:           # its reach, very faint
			fx.mark(v.mid, 14.4, 0.0, 0.06, {"shape": 12, "r": 14.0, "col": Color(0.35, 0.65, 1.0), "fade": 0.4 + 0.1 * sin(fx.now * 2.0)})
		if v.node == null or not is_instance_valid(v.node):
			continue
		v.flash = maxf(0.0, v.flash - delta * 4.0)
		var hurt := 1.0 - v.hp / maxf(v.full, 1)
		var want := 0.12
		if v.busy:
			want = 1.0 + 0.3 * sin(fx.now * 4.0 + v.mid.x)
		elif v.short == "":
			want = 0.8
		v.glow = lerpf(v.glow, want, 1.0 - exp(-delta * 5.0))
		if hurt > 0.5 and _rng.randf() < 0.1:
			v.glow *= 0.3                     # lights stutter when it's badly hit
		var marks: bool = v.prey != (v.marked > 0.0)
		v.marked = 1.0 if v.prey else 0.0
		if v.solid:
			models.set_state(v.node, v.busy, hurt, v.flash * (0.6 if v.prey else 1.0))
			models.step(v.node, fx.now)
			if marks:
				models.set_edge(v.node, Color(1.0, 0.2, 0.16), 0.9 * v.marked)
		else:
			(v.node as MeshInstance3D).set_instance_shader_parameter("i_fx", Vector4(v.flash * (0.6 if v.prey else 1.0), v.glow, 0.0, 0.18))
			if marks:
				(v.node as MeshInstance3D).set_instance_shader_parameter("i_edge", Color(1.0, 0.2, 0.16, 0.9 * v.marked))
		v.smoke -= delta
		if v.smoke <= 0.0:
			v.smoke = _rng.randf_range(0.25, 0.4)
			if v.solid and v.busy:
				var from: Array = models.smoke(v.kind, v.level)
				if not from.is_empty():
					_puff(v, from[_rng.randi() % from.size()])
			elif v.busy and STACK.has(v.kind):
				var s: Vector2 = STACK[v.kind]
				var p := Vector3(v.mid.x + s.x, s.y, v.front)
				if v.kind == "drill":
					fx.burst(Vector2(p.x, p.z), 0.4, 4, 3.5, 0.5, 0.1, ICE, 0, 9.0)
				else:
					fx.spark(p, Vector3(0.5, 1.3, 0), 2.6, 1.0, Color(0.10, 0.11, 0.15, 0.5), 1, -0.15)
					if v.kind == "refinery" or v.kind == "factory":
						fx.spark(p, Vector3(_rng.randf_range(-0.3, 0.8), 1.9, 0), 1.1, 0.09, Color(1, 0.5, 0.15), 0, -0.4)
			if hurt > 0.3:
				var x := v.mid.x + _rng.randf_range(-0.3, 0.3) * v.size.x
				fx.spark(Vector3(x, v.top * 0.5, v.front + 0.05), Vector3(0.4, 1.7, 0), 2.2, 1.5, Color(0.03, 0.03, 0.04, 0.75), 1, -0.2)
				if hurt > 0.55:
					fx.spark(Vector3(x, v.top * 0.35, v.front + 0.1), Vector3(0, 1.8, 0), 0.7, 0.2, Color(1, 0.4, 0.08, 0.9), 0, -1.0)


## One breath of smoke, steam, fire, sparks or grit out of a model
func _puff(v: BuildView, s: Dictionary) -> void:
	var p := Vector3(v.mid.x + s.at.x, s.at.y / _stretch, v.mid.y + s.at.z)
	match String(s.kind):
		"steam": fx.spark(p, Vector3(0.3, 1.1, 0), 1.9, 0.75, Color(0.34, 0.38, 0.45, 0.30), 1, -0.1)
		"fire": fx.spark(p, Vector3(_rng.randf_range(-0.2, 0.2), 1.6, 0), 0.7, 0.2, Color(1, 0.45, 0.1, 0.9), 0, -1.0)
		"sparks": fx.burst(Vector2(p.x, p.z), p.y, 3, 3.0, 0.5, 0.08, Color(1, 0.7, 0.3), 0, 9.0)
		"dig": fx.burst(Vector2(p.x, p.z), p.y, 4, 3.5, 0.5, 0.1, ICE, 0, 9.0)
		_:
			fx.spark(p, Vector3(0.5, 1.3, 0), 2.6, 1.0, Color(0.10, 0.11, 0.15, 0.5), 1, -0.15)
			if v.kind in ["refinery", "factory"]:
				fx.spark(p, Vector3(_rng.randf_range(-0.3, 0.8), 1.9, 0), 1.1, 0.09, Color(1, 0.5, 0.15), 0, -0.4)


## Creature nests and lost crates of the hills
func _draw_nests(state: Dictionary, delta: float) -> void:
	var here := {}
	var all: Dictionary = state.get("nests", {})
	for id: Variant in all:
		var n: Dictionary = all[id]
		var at := Vector2(n.x, n.y)
		if not _seen.grow(14.0).has_point(at):
			continue
		here[id] = true
		var v: Dictionary = _nests.get(id, {})
		if v.is_empty():
			v = {"node": _stand("nest", _home), "hp": float(n.hp), "ghost": float(n.hp), "flash": 0.0, "alive": float(n.hp) > 0.0, "at": at, "top": Art.info("nest").top}
			_nests[id] = v
		var alive: bool = float(n.hp) > 0.0
		if float(n.hp) < v.hp - 0.5:
			v.flash = 0.6
			fx.burst(at, 1.2, 7, 5.0, 0.5, 0.13, Color(0.75, 0.3, 1.0), 0, 10.0)
		if v.alive and not alive:
			fx.ring(at, 8.0, 0.7, VIOLET)
			fx.burst(at, 1.2, 60, 9.0, 1.2, 0.2, Color(0.7, 0.3, 1.0), 0, 9.0)
			fx.dust(at, 18, 2.8)
			flash(at, 2.0, VIOLET, 9.0, 16.0, 0.8)
			shake(0.7)
		v.alive = alive
		v.hp = float(n.hp)
		v.full = maxf(float(n.get("max", 1.0)), 1.0)
		v.ghost = maxf(v.hp, v.ghost - delta * v.full * 0.35)
		v.flash = maxf(0.0, v.flash - delta * 6.0)
		var tier := clampi(int(n.get("tier", 1)), 1, 3)
		var beat := 0.5 + 0.5 * sin(fx.now * 2.4 + at.x)
		var node: MeshInstance3D = v.node
		_dress(node, "nest" if alive else "nest_dead")
		var s := 0.85 + 0.15 * tier
		node.scale *= Vector3(s * (1.0 + 0.012 * beat), s * (1.0 + 0.03 * beat if alive else 1.0), s)
		node.position = Vector3(at.x, 0, at.y + 0.6)
		v.top = Art.info("nest").top * s
		node.set_instance_shader_parameter("i_fx", Vector4(v.flash, 0.45 + 0.5 * beat if alive else 0.0, 0.0, 0.12))
		node.set_instance_shader_parameter("i_edge", Color(VIOLET.lightened(0.3), 0.3 if alive else 0.0))      # violet, not red: red is only for a blow on its way
		fx.decal(at + Vector2(0, 0.4), Vector2(6.5, 4.4) * s, Color(0, 0, 0, 0.85), 0)
		if alive:
			fx.decal(at + Vector2(0, 0.8), Vector2(8, 6) * s, Color(0.6, 0.15, 1.0, 0.12 + 0.06 * beat), 5, at.x)
			_wants.append({"id": "n%s" % id, "at": at + Vector2(0, 1.6), "h": 1.8, "c": Color(0.72, 0.28, 1.0), "e": 0.9 + 0.8 * beat, "r": 9.0, "w": 2.0})
			if _rng.randf() < delta * 5.0:
				fx.spark(Vector3(at.x + _rng.randf_range(-1.4, 1.4), 0.6, at.y + 0.8), Vector3(0, 1.0, 0), 1.6, 0.1, Color(0.75, 0.35, 1.0), 0, -0.3)
	for id: Variant in _nests.keys():
		if not here.has(id):
			_nests[id].node.queue_free()
			_nests.erase(id)
	here.clear()
	all = state.get("caches", {})
	for id: Variant in all:
		var c: Dictionary = all[id]
		var at := Vector2(c.x, c.y)
		if not _seen.grow(6.0).has_point(at):
			continue
		here[id] = true
		var open := bool(c.get("open", false))
		var v: Dictionary = _caches.get(id, {})
		if v.is_empty():
			v = {"node": _stand("cache", _home), "open": open}
			_caches[id] = v
		if open and not v.open:
			fx.burst(at, 0.8, 34, 6.0, 1.1, 0.14, GOLD, 0, 9.0)
			fx.ring(at, 3.4, 0.5, GOLD)
			flash(at, 1.4, GOLD, 7.0, 9.0, 0.7)
		v.open = open
		var node: MeshInstance3D = v.node
		_dress(node, "cache_open" if open else "cache")
		node.position = Vector3(at.x, 0, at.y)
		node.set_instance_shader_parameter("i_edge", Color(GOLD, 0.0 if open else 0.45 + 0.3 * sin(fx.now * 3.0)))
		node.set_instance_shader_parameter("i_fx", Vector4(0, 0.2 if open else 1.2, 0, 0.3))
		fx.decal(at, Vector2(2.6, 1.6), Color(0, 0, 0, 0.8), 0)
		if not open:
			fx.decal(at + Vector2(0, 0.4), Vector2(4.4, 3.4), Color(GOLD, 0.35), 5, at.x)
	for id: Variant in _caches.keys():
		if not here.has(id):
			_caches[id].node.queue_free()
			_caches.erase(id)


func _draw_crops(delta: float) -> void:
	_crop_t -= delta
	if _crop_t > 0.0:
		return
	_crop_t = 0.15 if build_k < 0.1 else 0.4
	var put := {}
	for v: BuildView in near_builds:
		if v.kind != "field" or v.crop == "":
			continue
		var stage := 0 if v.grown < 0.34 else (1 if v.grown < 0.85 else 2)
		var id := "crop_%s_%d" % [v.crop, stage]
		var k: float = [remap(v.grown, 0, 0.34, 0.35, 1.0), remap(v.grown, 0.34, 0.85, 0.72, 1.0), remap(minf(v.grown, 1.0), 0.85, 1.0, 0.85, 1.0)][stage]
		var left := 16 - int(clampf(v.worked, 0, 100) / 100.0 * 16.0) if v.ripe else 16
		if not put.has(id):
			put[id] = PackedFloat32Array()
		var info := Art.info(id)
		var buf: PackedFloat32Array = put[id]
		for i in range(16 - left, 16):       # cut in the order the tractor drives
			var row := i / 4
			var col := i % 4 if row % 2 == 0 else 3 - i % 4
			var j := ViewTerrain.h(v.cell.x * 4 + col, v.cell.y * 4 + row, 4)
			var s := k * (0.88 + 0.28 * j) * 0.92
			buf.append_array(PackedFloat32Array([info.w * s, 0, 0, v.cell.x * 2.0 + 0.5 + col + (j - 0.5) * 0.25, 0, info.h * s, 0, -info.drop * s, 0, 0, 1, v.cell.y * 2.0 + 0.72 + row]))
		put[id] = buf
	for id: String in _crop_mm:
		if not put.has(id):
			_crop_mm[id].visible_instance_count = 0
	for id: String in put:
		var mm: MultiMesh = _crop_mm.get(id)
		if mm == null:
			mm = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _card
			_crop_mm[id] = mm
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = _mat(id)
			ViewFx.wide(n)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Settings.level() > 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_home.add_child(n)
		var count: int = put[id].size() / 12
		if mm.instance_count < count:
			mm.instance_count = count + 64
		var buf: PackedFloat32Array = put[id]
		buf.resize(mm.instance_count * 12)
		mm.buffer = buf
		mm.visible_instance_count = count


## One machine per company works its ripe fields, one after another
func _draw_tractors(state: Dictionary, delta: float) -> void:
	var busy := {}
	for v: BuildView in near_builds:
		if v.kind == "field" and v.ripe and v.short == "" and (not busy.has(v.cid) or v.worked > busy[v.cid].worked):
			busy[v.cid] = v
	for cid: int in state.get("companies", {}):
		var c: Dictionary = state.companies[cid]
		var t: Dictionary = _tractors.get(cid, {})
		if int(c.get("machine", 0)) == 0 or not busy.has(cid):
			if not t.is_empty():
				t.idle += delta
				if t.idle > 6.0:
					t.node.queue_free()
					_tractors.erase(cid)
			if t.is_empty() or t.idle > 6.0:
				continue
		else:
			var v: BuildView = busy[cid]
			var i := clampf(v.worked, 0, 99.9) / 100.0 * 4.0
			var row := floorf(i)
			var x := (i - row) * 4.0
			if int(row) % 2 == 1:
				x = 4.0 - x
			var goal := Vector2(v.cell) * 2.0 + Vector2(x, 0.8 + row)
			if t.is_empty():
				t = {"node": _stand("tractor", _home), "at": goal, "flip": 1.0, "idle": 0.0, "dust": 0.0}
				_tractors[cid] = t
			t.idle = 0.0
			t.goal = goal
		var goal: Vector2 = t.goal
		var was: Vector2 = t.at
		t.at = was.lerp(goal, 1.0 - exp(-delta * 4.0)) if was.distance_to(goal) < 30.0 else goal
		var step: float = t.at.x - was.x
		if absf(step) > 0.002:
			t.flip = -signf(step)               # the picture faces left
		var n: MeshInstance3D = t.node
		n.scale = Vector3.ONE
		_dress(n, "tractor")
		if int(c.machine) == 2:
			n.scale *= 1.2
		n.position = Vector3(t.at.x, absf(sin(fx.now * 21.0)) * 0.03, t.at.y + 0.3)
		n.set_instance_shader_parameter("i_flip", t.flip)
		var cc := _color(cid)
		n.set_instance_shader_parameter("i_tint", Vector4(cc.r, cc.g, cc.b, 0.35 if c.get("robots", false) else 0.1))
		fx.decal(t.at + Vector2(0, 0.2), Vector2(4.2, 2.2), Color(0, 0, 0, 0.8), 0)
		fx.decal(t.at + Vector2(-t.flip * 2.6, 0.5), Vector2(4.5, 2.6), Color(1.0, 0.9, 0.7, 0.5), 1)
		t.dust -= delta
		if t.dust <= 0.0 and was.distance_to(t.at) > 0.003:
			t.dust = 0.12
			fx.dust(t.at + Vector2(t.flip * 1.2, 0.3), 1, 0.9, Color(0.16, 0.10, 0.08, 0.5))


## kind "" hides it. "claim": cell is a claim coordinate.
func set_ghost(kind: String, cell: Vector2i, ok: bool, why: String) -> void:
	if not live:
		return
	if kind != ghost_kind:
		if _ghost_model:
			_ghost_model.queue_free()
			_ghost_model = null
		if kind != "" and kind != "claim" and kind != "field":
			if models and models.has(kind):
				_ghost_model = models.make(kind, 0, _color(firm))
				(_ghost_model as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_home.add_child(_ghost_model)
			else:
				_dress(_ghost, "build_" + kind)
	ghost_kind = kind
	if kind == "":
		_ghost.visible = false
		return
	var size := Vector2.ONE * Defs.CLAIM * Defs.CELL
	if kind == "claim":
		ghost_rect = Rect2(Vector2(cell) * size, size)
		if _checks and _state.has("companies") and Rect2i(Vector2i.ZERO, Defs.CLAIMS).has_point(cell):
			var cost: int = _checks.claim_cost(_state, world, firm, cell.x, cell.y)
			var free: String = _checks.claim_free(_state, firm, cell.x, cell.y) if _checks.has_method("claim_free") else ""
			ok = cost >= 0
			why = Defs.fmt(cost) if ok else (free if free != "" else "Not for sale")
	else:
		size = Vector2(Defs.BUILDS[kind].size) * Defs.CELL
		ghost_rect = Rect2(Vector2(cell) * Defs.CELL, size)
		why = ""                             # the menus show the reason and the price
	ghost_ok = ok
	ghost_text = why
	if _ghost_model:
		_ghost_model.position = Vector3(ghost_rect.get_center().x, 0, ghost_rect.get_center().y)
	_ghost.visible = kind != "claim" and kind != "field" and _ghost_model == null
	if _ghost.visible:
		var mid := ghost_rect.get_center()
		_ghost.position = Vector3(mid.x, 0, ghost_rect.end.y - 0.1)


## Shows where a building does well while you place it: tinted ground, breathing ore, plots worth buying, reach and farm links. "" = off
func set_help(kind: String) -> void:
	help.want = kind


func _draw_ghost() -> void:
	help.rings(ghost_kind, ghost_rect.get_center())
	if ghost_kind == "":
		return
	var c := Color(0.2, 1.0, 0.75) if ghost_ok else Color(1.0, 0.15, 0.15)
	fx.mark(ghost_rect.get_center(), maxf(ghost_rect.size.x, ghost_rect.size.y) * 0.5 + 0.5, 0.0, 0.1, {"shape": 9, "r": ghost_rect.size.x, "width": ghost_rect.size.y, "col": c, "red": not ghost_ok, "p": 1.0})
	if ghost_kind in ["tower", "shield"]:   # how far it reaches
		fx.mark(ghost_rect.get_center(), 14.5, 0.0, 0.08, {"shape": 12, "r": 14.0, "col": c})
	elif ghost_kind == "camp":              # the ground that becomes the company's around it
		fx.mark(ghost_rect.get_center(), 16.5, 0.0, 0.08, {"shape": 12, "r": 16.0, "col": c})
	if _ghost_model:
		models.set_ghost(_ghost_model, c, 0.75 if not ghost_ok else 0.35)
		return
	_ghost.set_instance_shader_parameter("i_tint", Vector4(c.r, c.g, c.b, 0.75 if not ghost_ok else 0.35))
	_ghost.set_instance_shader_parameter("i_edge", Color(c, 0.9))
	_ghost.set_instance_shader_parameter("i_fx", Vector4(0, 0.8, 0.0, 0.8))


# ---------------------------------------------------------------- lights

func _light(delta: float) -> void:
	_hand.position = on_ground(me_at + Vector2(0, 1.6), 3.4)
	var brief := 1 if _lamp_n < 8 else (2 if _lamp_n < 12 else 4)      # the last few lamps are kept for flashes
	_flash_lamps(_lamp_n - brief, brief)
	_look_lamps(delta, _lamp_n - brief)


## A light that is gone in a moment: a shot, a parry, an explosion
func flash(at: Vector2, h: float, c: Color, e: float, r: float, life: float) -> void:
	if _flashes.size() < 24:
		_flashes.append({"at": at, "h": h, "c": c, "e": e, "r": r, "t": 0.0, "life": life})


func _flash_lamps(from: int, n: int) -> void:
	var dt := get_process_delta_time()
	for i in range(_flashes.size() - 1, -1, -1):
		_flashes[i].t += dt
		if _flashes[i].t >= _flashes[i].life:
			_flashes.remove_at(i)
	if _flashes.size() > n:
		_flashes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.e * (1.0 - a.t / a.life) > b.e * (1.0 - b.t / b.life))
	for i in n:
		var l := _lamps[from + i]
		l.visible = i < _flashes.size()
		if l.visible:
			var f := _flashes[i]
			var k: float = 1.0 - f.t / f.life
			l.position = on_ground(f.at, f.h)
			l.light_color = f.c
			l.omni_range = f.r
			l.light_energy = f.e * k * k


func _look_lamps(delta: float, most: int) -> void:
	# the best few candidates near the camera get the real lights
	var best: Array[Dictionary] = []
	for list: Array[Dictionary] in [_wants, town.spots if in_town else _spots]:
		for s: Dictionary in list:
			var at: Vector2 = s.at
			if not _seen.grow(6.0).has_point(at):
				continue
			s.score = s.w / (4.0 + at.distance_to(_focus))
			best.append(s)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	if best.size() > most:
		best.resize(most)
	var by := {}
	for s in best:
		by[s.id] = s
	var free: Array[int] = []
	for i in most:
		var id: String = _lamp_of[i].get("id", "")
		if id != "" and by.has(id):
			_lamp_of[i] = by[id]
			by.erase(id)
		else:
			_lamps[i].light_energy = move_toward(_lamps[i].light_energy, 0.0, delta * 12.0)
			if _lamps[i].light_energy <= 0.05:
				free.append(i)
				_lamp_of[i] = {}
			_lamps[i].visible = _lamps[i].light_energy > 0.05
	free.reverse()                         # the first lamps can throw shadows: the most important place gets the first free one
	for id: String in by:
		if free.is_empty():
			break
		_lamp_of[free.pop_back()] = by[id]
	for i in most:
		var s := _lamp_of[i]
		if s.is_empty() or not s.has("score"):
			continue
		var l := _lamps[i]
		var at: Vector2 = s.at
		l.visible = true
		l.position = Vector3(at.x, ground_y(s.get("g", at)) + float(s.h), at.y)
		var cold: bool = s.c.b > s.c.r
		l.light_color = s.c if cold or not s.has("lamp") else (s.c as Color).lerp(WARM, 0.75)
		l.omni_range = s.r * (LAMP_R if s.has("lamp") else 1.0)
		var fire: bool = s.has("lamp") and s.c.g < 0.75
		var breath := 1.0 + (0.16 * sin(_burn * 5.1 + at.x) + 0.10 * sin(_burn * 8.3 + at.y * 2.0) if fire else 0.0)
		l.light_specular = 0.12
		l.light_energy = s.e * (LAMP_E * breath * _dim if s.has("lamp") else 1.0)


# ---------------------------------------------------------------- events

## 5.17: what only a move of yours needs (the light a flash leaves, the mech) stands for a moment under your feet, too small to see,
## when a game begins. Otherwise the graphics card gets it ready in the middle of the first ultimate, and the picture hangs
func _warm_up() -> void:
	if _warm == 0 or _root == null:
		return
	_warm -= 1
	if _warm == WARM_FOR - 1:
		_warm_node = Node3D.new()
		for id: String in (["ghost_hero", "body_foreman"] if Body.has("hero") and Body.has("foreman") else []):
			var n := _stand(id, _warm_node)
			n.mesh = Body._all[id.trim_prefix("ghost_").trim_prefix("body_")].mesh
		_warm_node.scale = Vector3.ONE * 0.001
		_root.add_child(_warm_node)
	if is_instance_valid(_warm_node):
		_warm_node.position = Vector3(me_at.x, 0.05, me_at.y)
		if _warm == 0:
			_warm_node.queue_free()


func hitstop(seconds: float) -> void:
	if not Settings.v("hitstop"):
		return
	if fx.now < _ult_till:                # 5.17: an ultimate hits so much that the picture would stand still again and again
		if fx.now - _held_at < 0.2:
			return
		_held_at = fx.now
		seconds = minf(seconds, 0.03)
	_stop = maxf(_stop, seconds)


## A heavy shot leaves the gun: a cone of fire, smoke, and a ring behind it
func _heavy_muzzle(at: Vector2, dir: float, lvl: int) -> void:
	var d := Vector2.from_angle(dir)
	var tip := at + d * 0.9
	var c := POWER_COL[clampi(lvl, 1, 3)] if lvl > 0 else LIGHT_COL
	fx.spark(Vector3(tip.x, 1.1, tip.y + 0.1), Vector3.ZERO, 0.1, 2.0 + lvl * 0.5, c, 3)
	fx.burst(tip, 1.1, 14 + lvl * 6, 9.0, 0.3, 0.13, c, 2, 4.0, d)
	fx.ring(at - d * 0.5, 1.8 + 0.4 * lvl, 0.22, Color(c, 0.7))
	fx.dust(at - d * 0.6, 6, 1.2)
	flash(tip, 1.2, c, 5.0, 7.0, 0.16)
	Audio.cue("shell_fire", at)


func _at(e: Dictionary) -> Vector2:
	if e.get("at") is Vector2:
		return e.at
	if foes.has(e.get("fid", -1)):
		return foes[e.fid].at
	return me_at


func play_event(e: Dictionary) -> void:
	if not live:
		return
	var at := _at(e)
	raid.event(e)
	siege.event(e)                             # it looks for itself where things are
	pings.event(e)
	forged.event(e)
	if not here_too(at) and e.get("kind", "") not in ["boss", "warp", "takeover", "won", "raid", "chapter", "item"]:
		return                                 # it happened on the other side of the portal, or far away
	var near := clampf(1.0 - at.distance_to(me_at) / 24.0, 0, 1)
	tells.event(e, at, near)
	match e.get("kind", ""):
		"fx":
			_play_fx(e.get("what", ""), at, e)
		"own":
			owns.event(e, at, near)
		"parry":
			_clash(at.lerp(me_at, 0.6))
		"strike":
			pass                               # foe_hit brings the feel, once the hit is real
		"cash":
			if _mine(e) and absf(e.get("n", 0)) >= 1:
				overlay.number(at, 3.0, ("+" if e.n > 0 else "") + Defs.fmt(e.n), Color(0.45, 1.0, 0.75) if e.n > 0 else Color(1, 0.45, 0.4), 18, 1.4)
		"shot":
			if _who(e) != me and fighters.has(_who(e)):
				if e.has("heavy"):
					_heavy_muzzle(at, float(e.get("dir", 0.0)), int(e.heavy))
				fighters[_who(e)].fire = e.get("dir", 0.0)
				_say(fighters[_who(e)], String(e.get("special", "heavy" if int(e.get("heavy", 0)) > 0 else "")))
		"launch":                              # 5.4: a creature sent flying, and what it met
			var lc := _color_of(_who(e))
			match e.get("what", ""):
				"go":
					var to: Vector2 = e.get("to", at)
					fx.cut(12, Vector3(at.x, 1.0, at.y + 0.1), Vector3(to.x, 1.0, to.y + 0.1), 0.9, 0.22, Color(lc.lightened(0.5), 0.7))
					fx.dust(at, 8, 1.3)
					fx.ring(at, 2.2, 0.22, lc.lightened(0.4))
					if _who(e) == me:
						shake(0.3)
				"wall", "crash":
					fx.ring(at, 2.6, 0.3, Color(1.0, 0.9, 0.7))
					fx.burst(at, 1.0, 16, 8.0, 0.5, 0.13, Color(1.0, 0.9, 0.7), 2)
					fx.dust(at, 10, 1.5)
					Audio.cue("slam", at)
					if _who(e) == me:
						hitstop(0.07)
						shake(0.45)
						overlay.number(at, 2.6, "CRASH" if e.what == "crash" else "WALL", Color(1.0, 0.9, 0.7), 20, 0.8)
		"travel":                              # the warp pad: the light gathers while it charges, and stays behind
			var tc := _color_of(_who(e))
			match e.get("what", ""):
				"start":
					fx.ring(at, 2.2, float(e.get("t", 3.0)), tc)
					fx.cut(13, Vector3(at.x, 0.0, at.y + 0.1), Vector3(at.x, 5.0, at.y + 0.1), 0.7, float(e.get("t", 3.0)), tc)
				"done":
					var left: Variant = e.get("from")
					for p: Vector2 in ([left, at] if left is Vector2 else [at]):
						fx.ring(p, 3.5, 0.5, tc)
						fx.burst(p, 0.6, 20, 6.0, 0.6, 0.12, tc.lightened(0.3), 2)
						fx.cut(13, Vector3(p.x, 0.0, p.y + 0.1), Vector3(p.x, 8.0, p.y + 0.1), 1.4, 0.4, tc)
		"ride" when e.has("fid"):              # 5.4: a player takes a brute over, or leaves it
			var rc := _color_of(_who(e))
			fx.ring(at, 4.5, 0.5, rc)
			fx.burst(at, 1.4, 26, 7.0, 0.7, 0.13, rc.lightened(0.3), 2)
			fx.cut(13, Vector3(at.x, 0.0, at.y + 0.1), Vector3(at.x, 7.0, at.y + 0.1), 1.4, 0.45, rc)
			flash(at, 1.8, rc, 7.0, 12.0, 0.5)
			shake(0.4 * near)
			if _who(e) == me and e.get("what", "") == "start":
				overlay.word("TAKEOVER", rc.lightened(0.3), 0.9)
		"kit":                                 # 6.1: chilled, frozen, shattered
			moves.six.kit(e, at, near)
		"card":
			deck.event(e, _who(e) == me, near)
		"move":
			moves.event(e, at, _color_of(_who(e)), _who(e) == me, near)
			if e.get("what", "") == "counter":   # the town's Counter-offer: a parry everybody around feels
				var cr: float = e.get("r", 4.0)
				fx.ring(at, cr, 0.3, Color(1.0, 0.86, 0.5))
				fx.burst(at, 0.9, 18, 8.0, 0.4, 0.12, Color(1.0, 0.9, 0.6), 2)
				flash(at, 1.4, Color(1.0, 0.85, 0.5), 5.0, 9.0, 0.25)
		"town":
			if e.get("what", "") == "dose":
				fx.ring(at, 2.4, 0.4, Color(0.5, 1.0, 0.7))
				fx.burst(at, 1.0, 18, 3.0, 0.9, 0.11, Color(0.6, 1.0, 0.75), 0, -2.0)
				Audio.cue("item_1", at)
			elif e.get("what", "") == "buy":
				Audio.cue("item_0", at)
		"quest":
			if e.get("what", "") == "done":
				fx.ring(at, 5.0, 0.6, GOLD)
				fx.burst(at, 1.2, 40, 6.0, 1.2, 0.13, GOLD, 0, 6.0)
				flash(at, 2.0, GOLD, 6.0, 12.0, 0.5)
				Audio.cue("item_3", at)
		"mastery":                         # 6.3: a weapon taught somebody its signature ability, or the next rank of it
			fx.ring(at, 4.6, 0.6, GOLD)
			fx.burst(at, 1.2, 34, 5.5, 1.1, 0.13, GOLD, 3, 4.0)
			flash(at, 1.8, GOLD, 6.0, 11.0, 0.5)
			Audio.cue("item_3" if int(e.get("rank", 1)) >= 3 else "item_2", at)
		"beam":
			if e.get("what", "") == "start":
				flash(at, 1.4, BEAM_COL, 8.0, 14.0, 0.5)
				Audio.cue("gun_rail", at)
		"boom":
			var r: float = e.get("r", 2.5)
			if e.get("how", "") == "gun" and _state.fighters.get(int(e.get("by", 0)), {}).get("klass", "") == "mage":
				owns.shatter(at, r, near)
				return
			if spells.boom(at, r, near) or moves.ults.boom(at, r, near):
				return
			fx.ring(at, r + 1.0, 0.4, Color(1.0, 0.6, 0.25))
			fx.play(at, r + 0.6, _rng.randf() * TAU, 0.06, 1.6, {"shape": 16, "r": r, "col": Color(1.0, 0.4, 0.1)})
			fx.spark(Vector3(at.x, 0.9, at.y + 0.3), Vector3.ZERO, 0.22, r * 2.6, Color(1.0, 0.8, 0.5), 3)
			fx.burst(at, 0.6, int(14 + r * 7), 4.0 + r * 1.6, 0.8, 0.2, Color(1.0, 0.45, 0.12), 0, 9.0)
			fx.burst(at, 0.6, int(6 + r * 3), 6.0 + r * 1.6, 0.4, 0.14, Color(1.0, 0.9, 0.6), 2)
			fx.dust(at, int(6 + r * 3), 1.0 + r * 0.5)
			shake(minf(1.1, 0.25 + r * 0.17) * near)
			hitstop(0.04 * near)
			flash(at, 1.6, Color(1.0, 0.55, 0.2), 7.0 + r, r * 2.4 + 5.0, 0.45)
		"zap":
			fx.burst(at, 0.9, 12, 5.0, 0.35, 0.11, Color(0.6, 0.92, 1.0), 2)
			fx.spark(Vector3(at.x, 1.0, at.y + 0.3), Vector3.ZERO, 0.18, 2.4, Color(0.6, 0.9, 1.0), 3)
			fx.decal(at, Vector2(5, 4), Color(0.4, 0.8, 1.0, 0.9), 1)
			flash(at, 1.2, Color(0.5, 0.85, 1.0), 4.0, 8.0, 0.16)
			var b: BuildView = builds.get(e.get("bid", 0))
			var to := _at({"fid": e.get("fid", -1), "at": null}) if foes.has(e.get("fid", -1)) else at
			if b and b.mid.distance_to(to) < 6.0:
				fx.bolt(b.mid, to, Color(0.55, 0.9, 1.0))
		"grave":
			if e.get("what", "") == "taken":
				fx.burst(at, 0.5, 26, 5.0, 0.9, 0.13, GOLD, 0, 9.0)
				fx.ring(at, 3.0, 0.5, GOLD)
				if _mine(e):
					overlay.number(at, 1.6, "+" + Defs.fmt(e.get("n", 0)), GOLD, 26, 1.6)
			elif e.get("what", "") == "dropped":
				fx.burst(at, 0.6, 14, 4.0, 0.9, 0.12, GOLD, 0, 10.0)
		"hunt":
			if _mine(e) and e.get("what", "") == "clear":
				fx.burst(at, 0.5, 34, 6.0, 1.0, 0.14, GOLD, 0, 9.0)
				fx.ring(at, 4.0, 0.5, GOLD)
				overlay.number(at, 1.8, "PACK BEATEN  +" + Defs.fmt(e.get("n", 0)), GOLD, 26, 1.8)
			elif _mine(e):
				fx.dust(at, 16, 2.6)
				fx.ring(at, 5.0, 0.6, Color(1, 0.45, 0.3))
		"nest":
			match e.get("what", ""):
				"send":                            # something crawls out
					fx.ring(at, 3.0, 0.5, VIOLET)
					fx.burst(at, 0.8, 16, 4.0, 0.8, 0.13, Color(0.7, 0.3, 1.0), 0, 6.0)
					fx.dust(at, 6, 1.4)
					flash(at, 1.4, VIOLET, 4.0, 9.0, 0.5)
				"hit":
					if Settings.v("numbers"):
						overlay.number(at, 2.6, str(maxi(1, roundi(e.get("n", 0)))), FEEL.get(e.get("how", "melee"), FEEL.melee)[1], int(FEEL.get(e.get("how", "melee"), FEEL.melee)[0]), 0.7)
					if _mine(e):
						hitstop(FEEL.get(e.get("how", "melee"), FEEL.melee)[2])
				"dead":                            # the burst itself comes from _draw_nests, which sees the health go
					if int(e.get("dealt", {}).get(firm, 0)) > 0 or e.get("cid", 0) == firm:
						fx.burst(at, 0.8, 40, 7.0, 1.2, 0.2, GOLD, 5, 11.0)
						overlay.number(at, 3.0, "NEST DESTROYED", GOLD, 28, 2.0)
				"back":
					fx.dust(at, 16, 2.4)
					fx.ring(at, 5.0, 0.7, VIOLET)
		"cache":
			if e.get("what", "") == "open" and _mine(e):
				tells.throw_loot(at, e.get("goods", {}), [e.item] if e.get("item") is Dictionary and not e.item.is_empty() else [], 0.2)
		"level":
			_level_up(e)
		"ult":
			_ult_event(e, at)
		"built":
			if e.get("what", "") == "fence":
				fx.dust(at, 3, 0.8)
				fx.burst(at, 0.8, 5, 3.0, 0.4, 0.1, Color(0.6, 0.9, 1.0), 2)
			else:
				fx.dust(at + Vector2(0, 1), 12, 1.8)
				fx.ring(at, 4.0, 0.5, _color(e.get("cid", firm)))
				fx.burst(at + Vector2(0, 1), 0.4, 16, 5.0, 0.6, 0.1, Color(1, 0.75, 0.35), 2)
		"warp":
			if _mine(e):
				_flash_cut()
				Audio.cue("warp")
		"trait":
			tells.trait_shown(String(e.get("id", "")), at, _mine(e))
		"wrecked", "hq_down":
			fx.ring(at, 7.0, 0.6, Color(1, 0.45, 0.1))
			fx.burst(at, 1.0, 40, 9.0, 1.1, 0.2, Color(1, 0.5, 0.15), 0)
			fx.burst(at, 1.0, 14, 7.0, 0.7, 0.18, Color(1, 0.85, 0.5), 2)
			fx.dust(at, 18, 3.2, Color(0.05, 0.05, 0.07, 0.8))
			flash(at, 2.4, Color(1.0, 0.55, 0.2), 10.0, 18.0, 0.7)
			shake(0.8 * near)
		"foe_hit":
			_foe_hit(e, at)
		"foe_dead":
			if lock == int(e.get("fid", -1)):
				hitstop(0.05)
			var gone: FoeView = foes.get(e.get("fid", -1))
			var ash: Color = tells.ash(gone) if gone else Color(0.65, 0.3, 1.0)
			fx.ring(at, 3.5 if not gone or not gone.elite else 6.0, 0.4, ash)
			fx.burst(at, 0.9, 26 if not gone or not gone.elite else 50, 6.0, 0.9, 0.13, ash, 0, 8.0)
			shake(0.25 * near)
			flash(at, 1.2, ash, 3.0, 7.0, 0.35)
		"forge":                          # an ability took hold (combat/forged.gd)
			if foes.has(e.get("fid", -1)):
				var v: FoeView = foes[e.fid]
				if e.get("what", "") == "echo":
					v.flash = 0.5
					fx.ring(v.at, 0.9, 0.3, Gear.Forge.ABILITIES.echo.color)
					return
				v.flash = 0.8             # the stars are in view/forged.gd
				overlay.number(v.at, v.top + 0.4, "STUNNED" if float(e.get("t", 0.0)) > 0.0 else "SHAKEN", Color("ffe08a"), 20, 0.9)
		"stagger":
			if foes.has(e.get("fid", -1)):
				var v: FoeView = foes[e.fid]
				v.flash = 1.0
				at = v.at
				fx.burst(at, v.top * 0.6, 22, 7.0, 0.6, 0.13, Color(1, 0.85, 0.35), 2)
				overlay.number(at, v.top + 0.4, "BROKEN", Color(1, 0.86, 0.35), 24, 1.1)
				hitstop(0.09)
				shake(0.5)
		"cast":
			var id := String(e.get("spell", ""))
			if not id in ["blink", "ward"]:
				spells.cast(id, _who(e), at, e.get("dir", 0.0), e.get("to", at), _who(e) == me, near)
			elif not _mine(e):                 # your own have shown themselves already
				if id == "ward":
					spells.ward(_who(e), at)
				elif e.get("to", at) != at:
					spells.blink(at, e.to)
		"chain":
			if e.get("small", false):         # a Chain spark from the forge: several a second
				var pts: Array = e.pts
				for i in pts.size() - 1:
					fx.bolt(pts[i], pts[i + 1], Color(0.75, 0.55, 1.0))
				return
			spells.chain(e.pts)
			shake(0.3 * near)
		"tower":
			for v: BuildView in near_builds:
				if v.kind == "tower" and v.node and v.solid and v.mid.distance_to(e.from) < 2.0:
					models.aim(v.node, (at - v.mid).angle())
			flash(e.from, 4.0, ICE, 4.0, 9.0, 0.16)
			fx.bolt(e.from, at, ICE)
			fx.burst(e.from, 4.2, 5, 2.0, 0.2, 0.3, ICE, 3, 0.0)
		"boss":
			_boss_event(e, at)
		"takeover", "won":
			fx.ring(me_at, 12.0, 1.2, _color(int(e.get("by", e.get("cid", firm)))))


func _play_fx(what: String, at: Vector2, e: Dictionary = {}) -> void:
	var words: bool = Settings.v("parry_words")
	match what:
		"clash":
			_clash(at)
			if words:
				overlay.word("PARRY", GOLD, 0.6)
		"perfect":
			fx.ring(at, 5.0, 0.4, Color(1.0, 0.95, 0.7))
			fx.burst(at, 1.2, 22, 12.0, 0.5, 0.13, Color(1.0, 0.97, 0.8), 2)
			fx.spark(Vector3(at.x, 1.2, at.y + 0.45), Vector3.ZERO, 0.42, 8.0, Color(1.0, 0.95, 0.75), 3)
			_white = 0.16
			hitstop(0.12)
			shake(0.6)
			if words:
				overlay.word("PERFECT", Color(1.0, 0.97, 0.75), 0.85)
		"early", "late":
			if words:
				var by := absf(float(e.get("by", 0.0)))
				overlay.word(what.to_upper(), Color(0.72, 0.8, 0.95), 0.7, "%d ms" % roundi(by * 1000.0) if by > 0.0 else "")
		"shoot":
			if fighters.has(me):
				fighters[me].fire = float(e.get("dir", fighters[me].dir))
				if e.has("heavy"):         # 5.17: every heavy shot is big, power or not
					_heavy_muzzle(at, float(e.get("dir", 0.0)), int(e.heavy))
					shake(0.35 + 0.15 * int(e.heavy))
				if int(e.get("heavy", 0)) > 0:
					_say(fighters[me], "ricochet" if int(e.heavy) >= Fighter.Specials.FROM_POWER and _local.get("special", "") == "ricochet" else "heavy")
		"dry":
			overlay.number(at, 2.0, "Empty", Color(1.0, 0.75, 0.4), 15, 0.7)
		"no_gun":
			overlay.number(at, 2.0, "No gun", Color(1.0, 0.75, 0.4), 15, 0.7)
		"takeover":
			hitstop(0.1)
			shake(0.6)
		"leap":
			fx.dust(at, 10, 1.4)
			fx.ring(at, 2.4, 0.3, Color(1.0, 0.9, 0.7))
		"reloaded":
			fx.burst(at, 1.2, 5, 2.0, 0.3, 0.1, GOLD, 2)
		"ult_go":
			_ult_till = fx.now + 6.0
		"ult_ready":
			var full: Color = Moves.COL.get(String(_state.get("fighters", {}).get(me, {}).get("klass", "")), Moves.COL[""])
			fx.ring(at, 4.5, 0.6, full)
			fx.burst(at, 0.4, 24, 4.0, 1.1, 0.12, full, 0, -2.0)
		"blink":
			var from: Vector2 = e.get("from", at)
			spells.blink(from, at)
		"trait":
			tells.trait_shown(String(e.get("id", "")), at, true)
		"no_room":
			overlay.number(at, 2.0, "No room", Color(0.7, 0.65, 1.0), 14, 0.7)
		"no_target":
			overlay.number(at, 2.0, "Nobody in reach", Color(1.0, 0.7, 0.95), 14, 0.7)
		"flash_open", "flash", "flash_cut":    # 5.8: the flash
			moves.fx_own(what, at, e, fighters[me].color if fighters.has(me) else Moves.FLASH_COL)
		"no_draw":                             # 5.6
			overlay.number(at, 2.0, "Needs one bar of the meter" if e.get("why", "") == "bar" else "Needs a class", Color(1.0, 0.7, 0.95), 14, 0.9)
		"marked":
			fx.ring(at, 1.4, 0.2, Moves.COL.gun)
			Audio.cue("lock", at, 0.1 * int(e.get("n", 1)))
		"draw":
			Audio.cue("foe_draw", at)
		"ward":
			if e.has("n"):                     # it took a hit
				spells.ward_hit(me, at)
				return
			spells.ward(me, at)
		"block":
			fx.burst(at, 1.2, 9, 5.0, 0.35, 0.1, Color(1, 0.7, 0.35), 2)
			shake(0.24)
		"broken":
			shake(0.6)
			hitstop(0.06)
			overlay.number(at, 2.2, "GUARD BROKEN", Color(1, 0.4, 0.35), 20, 1.1)
		"hurt":
			fx.burst(at, 1.1, 14, 5.0, 0.6, 0.11, Color(1, 0.12, 0.15), 0)
			shake(0.55)
			hitstop(0.05)
		"flask":
			fx.burst(at, 0.6, 16, 2.0, 0.9, 0.1, Color(0.4, 1.0, 0.6), 0, -2.0)
			fx.ring(at, 2.0, 0.4, Color(0.3, 1.0, 0.5))
		"no_stamina":
			overlay.number(at, 2.0, "Out of breath", Color(0.75, 0.8, 0.9), 14, 0.7)
		"no_mana":
			overlay.number(at, 2.0, "Not enough mana", Color(0.6, 0.7, 1.0), 14, 0.7)


## A parry: the best moment in the game, so it gets everything.
func _clash(at: Vector2) -> void:
	if fx.now - _last_clash < 0.12:
		return
	_last_clash = fx.now
	flash(at, 1.4, Color(0.85, 1.0, 0.95), 7.0, 11.0, 0.28)
	hitstop(0.085)
	shake(0.5)
	fx.spark(Vector3(at.x, 1.2, at.y + 0.4), Vector3.ZERO, 0.32, 5.5, Color(0.75, 1.0, 0.97), 3)
	fx.burst(at, 1.2, 26, 10.0, 0.45, 0.13, Color(1, 0.86, 0.5), 2)
	fx.burst(at, 1.2, 12, 6.0, 0.6, 0.1, Color(0.4, 1, 0.9), 0)
	fx.ring(at, 3.2, 0.28, Color(0.6, 1.0, 0.95))
	fx.play(at, 5.0, 0.0, 0.07, 0.16, {"shape": 5, "r": 5.0, "col": Color(1, 0.9, 0.7)})


func _foe_hit(e: Dictionary, at: Vector2) -> void:
	var v: FoeView = foes.get(e.get("fid", -1))
	var n: float = e.get("n", 0)
	var how: String = e.get("how", "melee")
	var by := _who(e)
	var crit: bool = e.get("crit", v != null and v.act == "stagger")
	var big := crit or how == "heavy" or (how == "melee" and n >= 40.0)
	var blocked: bool = e.get("blocked", false)       # he is hardened against this
	var feel: Array = FEEL.get("heavy" if big and how == "melee" else how, FEEL.melee)
	if v:
		at = v.at
		if how not in ["bleed", "burn"]:
			v.flash = 0.22 if v.kind in BIG else 0.55
	var lvl := clampi(int(e.get("lvl", 0)), 0, 3)      # the power that was in the blow
	if by == me or (by == 0 and at.distance_to(me_at) < 6.0):
		hitstop(feel[2] * (0.4 if blocked else (1.5 if crit else 1.0)) * HIT_LVL[lvl] * (0.0 if e.has("beam") else 1.0))
		if (feel[3] > 0.0 or crit or lvl > 0) and not blocked and not e.has("beam"):
			shake(maxf(maxf(feel[3], 0.32 if crit else 0.0), SHAKE_LVL[lvl]))
	var shielded: bool = blocked or v != null and (v.kind == "bulwark" and n < 6.0 or v.kind == "repo" and not v.open and n < 9.0) and not crit and how in ["melee", "gun"]
	if n > 0.0 and Settings.v("numbers"):
		var c: Color = Color(1, 0.85, 0.35) if crit else feel[1]
		overlay.number(at, (v.top if v else 1.5) * (0.85 if how not in ["bleed", "burn"] else 0.55), str(maxi(1, roundi(n))), c if not shielded else Color(0.6, 0.65, 0.75), int(feel[0] * (1.35 if crit else 1.0)), 0.8 if how not in ["bleed", "burn"] else 0.55)
	var from: Vector2 = fighters[by].at if fighters.has(by) else me_at
	var out := (at - from).normalized()
	match how:
		"burn":
			fx.burst(at, 0.9, 4, 1.6, 0.6, 0.13, Color(1.0, 0.5, 0.12), 0, -3.0)
			return
		"bleed":
			fx.burst(at, 0.9, 3, 2.0, 0.5, 0.1, Color(0.9, 0.05, 0.1), 0, 12.0)
			return
		"fence", "tower":
			fx.burst(at, 1.0, 4, 4.0, 0.3, 0.1, feel[1], 2)
			return
		"ult":
			return                                 # the ultimate draws its own
	if blocked:
		siege.blocked(v, at, out)
		return
	if shielded:
		fx.burst(at - out * 0.8, 1.2, 8, 6.0, 0.3, 0.1, Color(0.85, 0.9, 1.0), 2, 8.0, -out)
		Audio.cue("clang", at)
		return
	fx.burst(at - out * 0.3, 1.1, 14 if big else (5 if how == "gun" else 8), 7.0, 0.45, 0.12, Color(0.75, 0.4, 1.0), 0, 14.0, out)
	fx.burst(at - out * 0.3, 1.1, 4, 6.0, 0.25, 0.12, Color(1, 0.95, 0.85), 2)
	if big:                                    # a heavy one leaves a bright cut
		var a := _rng.randf_range(-0.6, 0.6)
		var c3 := Vector3(at.x, (v.top if v else 1.6) * 0.5, at.y + 0.4)
		var d := Vector3(cos(a), sin(a), 0) * 1.7
		fx.cut(12, c3 - d, c3 + d, 0.4, 0.18, Color(1.0, 0.9, 0.7) if not crit else GOLD)


func _level_up(e: Dictionary) -> void:
	var v: FighterView = fighters.get(me) if _mine(e) else null      # a company levels: it shows on its people, on me when it is mine
	for f: FighterView in fighters.values():
		if v == null and Sim.firm(_state, f.pid) == int(e.get("cid", 0)):
			v = f
	if v == null:
		return
	fx.ring(v.at, 5.0, 0.7, GOLD)
	fx.ring(v.at, 3.0, 0.45, Color.WHITE)
	fx.burst(v.at, 0.2, 34, 3.5, 1.4, 0.12, GOLD, 0, -3.0)
	fx.cut(13, Vector3(v.at.x, 0.0, v.at.y + 0.1), Vector3(v.at.x, 9.0, v.at.y + 0.1), 1.6, 0.8, GOLD)
	flash(v.at, 2.0, GOLD, 6.0, 12.0, 0.9)
	if v.pid == me:
		overlay.number(v.at, 2.6, "LEVEL %d" % int(e.get("level", 1)), GOLD, 30, 1.8)


## Beats and the last blow of an ultimate, cut to the weapon that deals them
func _ult_event(e: Dictionary, at: Vector2) -> void:
	var v: FighterView = fighters.get(_who(e) if _who(e) != 0 else me)
	var f: FoeView = foes.get(e.get("fid", -1))
	if v == null:
		return
	var weapon: String = e.get("weapon", v.weapon)
	var t: Dictionary = TRAIL.get(weapon, TRAIL.pipe)
	var c := (t.c as Color).lerp(v.color, t.mix)
	var top := f.top if f else 1.8
	if f:
		at = f.at
	var mid := Vector3(at.x, top * 0.5, at.y + 0.5)
	var mine := v.pid == me
	match e.get("what", ""):
		"start":
			v.beat = 9.0
			v.ending = 9.0
			fx.ring(at, 9.0, 0.7, c)
			fx.dust(at, 12, 2.0)
			if mine:
				_white = 0.22
				shake(0.5)
				hitstop(0.1)
		"beat":
			var grade := int(e.get("grade", 1))
			if grade == 0:
				return
			var was := v.foe_side
			v.foe_side = -v.foe_side
			v.side = -v.side
			v.beat = 0.0
			var side := top * 0.22 + 1.0
			fx.line(11, Vector3(at.x + was * side, 0.9, at.y + 0.3), Vector3(at.x + v.foe_side * side, 0.9, at.y + 0.3), 1.3, Color(c, 0.6))
			_ult_cut(weapon, mid, top, c, 1.0 if grade == 1 else 1.4, int(e.get("n", 0)))
			flash(at, top * 0.6, c, 5.0, 9.0, 0.15)
			if mine:
				hitstop(0.02 if grade == 1 else 0.035)
				shake(0.2 if grade == 1 else 0.34)
		"finish":
			v.ending = 0.0
			var all := int(e.get("grade", 1)) >= 2
			var wait := 0.12
			for i in 5 if all else 3:
				_ult_cut(weapon, mid, top * (1.5 + i * 0.25), c if i % 2 == 0 else Color.WHITE, 1.8, i, wait + i * 0.035)
			for i in 3:
				fx.play(at, 7.0 + i * 5.0, 0.0, 0.08, 0.5 + i * 0.22, {"shape": 5, "r": 6.0 + i * 5.0, "col": c if i != 1 else Color.WHITE})
			fx.play(at, top * 0.9 + 1.5, _rng.randf() * TAU, 0.06, 2.4, {"shape": 16, "r": top * 0.8 + 1.4, "col": c})
			fx.burst(at, top * 0.5, 60 if all else 36, 13.0, 1.0, 0.17, c, 0, 7.0)
			fx.burst(at, top * 0.5, 26, 15.0, 0.5, 0.17, Color(1, 0.95, 0.85), 2)
			fx.spark(mid, Vector3.ZERO, 0.45, 9.0 + top, Color(1, 0.97, 0.9), 3)
			fx.dust(at, 16, 2.6)
			flash(at, 2.0, c, 12.0, 18.0, 0.6)
			if mine:
				_white = 0.75 if all else 0.45
				hitstop(0.22 if all else 0.15)
				shake(1.25 if all else 0.95)
				if all:
					overlay.number(at, top + 0.8, "FLAWLESS", GOLD, 36, 1.6)


func _ult_cut(weapon: String, mid: Vector3, top: float, c: Color, k: float, n: int, wait: float = 0.0) -> void:
	var long := (top * 0.55 + 1.3) * k
	var a := _rng.randf_range(0.25, 0.95) * (1.0 if n % 2 == 0 else -1.0)
	var d := Vector3(cos(a), sin(a), 0) * long
	match Gear.twin(weapon):
		"daggers":                                # a flick of small cuts
			for i in 3:
				var o := Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.4, 0.4), 0)
				var b := a + i * 0.5
				var q := Vector3(cos(b), sin(b), 0) * long * 0.6
				fx.cut(12, mid + o - q, mid + o + q, 0.26 * k, 0.15, c, wait + i * 0.03)
		"spear":                                  # straight through
			var y := _rng.randf_range(-0.3, 0.3) * top
			fx.cut(12, mid + Vector3(-long * 1.5, y, 0), mid + Vector3(long * 1.5, y * 0.6, 0), 0.5 * k, 0.2, c, wait)
			fx.spark(mid, Vector3.ZERO, 0.2, 2.6 * k, c, 3)
		"hammer":
			fx.play(Vector2(mid.x, mid.z), 3.2 * k, 0.0, 0.08, 0.3, {"shape": 5, "r": 2.6 * k, "col": c}, wait)
			fx.cut(12, mid + Vector3(0.4, long * 1.3, 0), mid + Vector3(0, -top * 0.45, 0), 0.62 * k, 0.18, c, wait)
			fx.burst(Vector2(mid.x, mid.z), 0.3, 10, 7.0, 0.6, 0.15, Color(0.45, 0.42, 0.45), 0, 15.0)
		"ripper", "glaive":                       # torn, with sparks
			fx.cut(12, mid - d, mid + d, 0.62 * k, 0.24, c, wait)
			fx.cut(12, mid - d + Vector3(0.2, -0.25, 0), mid + d + Vector3(0.2, -0.25, 0), 0.3 * k, 0.28, Color(1.0, 0.8, 0.5), wait + 0.03)
			fx.burst(Vector2(mid.x, mid.z), mid.y, 12, 9.0, 0.4, 0.11, Color(1.0, 0.65, 0.25), 2, 12.0, Vector2(d.x, 0).normalized())
		_:
			fx.cut(12, mid - d, mid + d, (0.5 if weapon != "edge" else 0.8) * k, 0.2, c, wait)
	fx.burst(Vector2(mid.x, mid.z), mid.y, int(8 * k), 8.0, 0.4, 0.12, c, 2)


func _spike(p: Vector2, d: Vector2) -> void:
	for k: float in [-0.5, 0.05, 0.55]:
		var b := p + d.orthogonal() * k + d * _rng.randf_range(-0.3, 0.3)
		fx.cut(14, Vector3(b.x, 0.0, b.y), Vector3(b.x + k * 0.7 + d.x * 0.4, 1.9 - absf(k) * 1.1, b.y), 0.62, 0.65, Color(0.52, 0.50, 0.58))
	fx.play(p, 1.6, _rng.randf() * TAU, 0.06, 1.2, {"shape": 16, "r": 1.3, "col": Color(1.0, 0.7, 0.35)})
	fx.burst(p, 0.2, 5, 5.0, 0.6, 0.14, Color(0.4, 0.38, 0.42), 0, 15.0)


func _boss_event(e: Dictionary, at: Vector2) -> void:
	if e.get("at") == null:
		var b: FoeView = foes.get(int(_state.get("boss", 0)))
		at = b.at if b else _portal_at
	var kind := String(e.get("boss", _boss_kind()))
	var hot: Color = HOT.get(kind, VIOLET)
	match e.get("what", ""):
		"wake":
			for i in 3:
				fx.ring(at, 10.0 + i * 8.0, 0.9 + i * 0.5, hot)
			fx.burst(at, 1.0, 70, 12.0, 1.8, 0.2, hot, 0, 5.0)
			fx.dust(at, 20, 3.5)
			shake(1.2)
		"phase":
			_white = 0.3
			var now: Color = Color(1, 0.15, 0.4)
			if Tells.PHASE.has(kind):
				now = Tells.PHASE[kind][clampi(int(e.get("phase", 2)) - 1, 0, 2)]
				for i in 14:                     # light bursts out of it all round
					var a := i * TAU / 14.0
					fx.cut(12, Vector3(at.x, 3.0, at.y + 0.3), Vector3(at.x + cos(a) * 11.0, 3.0 + sin(a) * 7.0, at.y + 0.3), 0.9, 0.55, now, 0.02 * i)
				if kind == "board":
					fx.burst(at, 4.0, 80, 11.0, 3.0, 0.46, Tells.PAPER, 4, 1.3)
					_white = 0.6
				else:
					fx.burst(at, 2.5, 50, 10.0, 1.5, 0.24, GOLD, 5, 12.0)
				Audio.cue("phase", at)
			fx.ring(at, 16.0, 0.9, now)
			fx.burst(at, 3.0, 50, 11.0, 1.4, 0.2, now, 0, 6.0)
			shake(1.1)
			hitstop(0.12)
		"dead":
			for i in 4:
				fx.ring(at, 8.0 + i * 7.0, 0.7 + i * 0.5, Color(0.7, 1.0, 0.95) if i % 2 else hot)
			fx.burst(at, 3.0, 110, 14.0, 2.4, 0.2, hot.lightened(0.2), 0, 4.0)
			fx.burst(at, 3.0, 40, 12.0, 1.4, 0.2, Color(1, 0.95, 0.85), 2)
			if kind == "repo":
				fx.burst(at, 2.5, 90, 13.0, 2.2, 0.28, GOLD, 5, 12.0)
				for i in 9:
					var a := i * TAU / 9.0
					fx.cut(15, Vector3(at.x, 1.8, at.y + 0.2), Vector3(at.x + cos(a) * 8.0, 1.8 + sin(a) * 5.0, at.y + 0.2), 0.5, 0.5, hot)
			shake(1.25)
			hitstop(0.2)
