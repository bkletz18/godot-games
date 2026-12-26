class_name Fighter
extends RefCounted
## One player's body: runs on that player's own machine, judges its own hits, parries and rolls.

const RADIUS := 0.35
const SPEED := 5.6
const HP := 100.0
const STAMINA := 100.0
const MANA := 100.0
const FLASKS := 3
## Mana (5.7): a swing pays once, however many it touches. First guesses
const MANA_HIT := 2.0                 # a normal blow that lands (3 before 5.8: the bar came back too fast)
const MANA_HEAVY := 4.0               # a heavy one (was 6). A move with several hits pays a third of this for each
const MANA_GUN := 3.0                 # for each second of shots that land, when a gun is your main weapon (6.3)
const MANA_PARRY := 8.0               # a clean parry
const MANA_TIME := 1.0                # a second, by itself
const MANA_TIME_MAGE := 1.5           # the Battle Mage
const HOLD := true                    # holding the attack button keeps swinging. Each machine may switch it off (input "hold")
const HOLD_AFTER := 0.18              # the button must have been down this long, so a plain click stays one swing
const AIM_TURN := 14.0                # radians a second the blade follows the mouse while it winds up
const AIM_TURN_CUT := 2.5             # and while it cuts
const SWING_MOVE := 0.4               # share of your walking speed that is left while you attack
## Power: basic hits build it, the heavy attack lets it out. 0..POWER_MAX, whole numbers are the levels
const POWER_MAX := 3
const POWER_GAIN := 0.34              # levels for a basic blow that lands
const POWER_LAST := 0.5               # for the last blow of a combo
const POWER_GUN := 0.2                # for a bullet that lands
const POWER_PARRY := 1.0              # a perfect parry
const POWER_HURT := 1.0               # lost when you are hurt
const POWER_HOLD := 3.5               # seconds after the last hit before it fades
const POWER_FADE := 1.0               # levels a second after that
const POWER_DMG := [1.0, 1.1, 1.25, 1.5]       # what a heavy blow is worth at each level. Kept low: the heavy key is instant now, and more than this makes the bosses easier
const POWER_PUSH := [0.0, 3.0, 4.5, 7.0]       # metres it throws what it hits
## Where a weapon builds or keeps power differently: gain and hold multiply the numbers above, wide the heavy blow's size from level 1
const POWER_FEEL := {"hammer": {"gain": 0.75, "wide": 1.3}, "daggers": {"gain": 1.4, "hold": 0.6}, "spear": {"hold": 1.2}, "glaive": {"gain": 0.85, "wide": 1.15}}
const LAUNCH := 5.0                   # metres the last blow of a combo sends a creature, the way you aim
const LAUNCHERS := ["swing3", "rise", "crush"]
## What a moving mouse makes of a basic blow (input "shape"). half, dmg, step multiply; extra adds reach; pull drags what is hit towards you
const SHAPES := {"wide": {"half": 1.6, "dmg": 0.9}, "stab": {"half": 0.55, "extra": 0.9, "dmg": 1.15, "step": 1.5}, "yank": {"dmg": 0.8, "pull": 2.5}, "spin": {"half": 9.0, "dmg": 0.85, "step": 0.3}}
## The gun's heavy shot by level: bullets it takes, damage, more creatures it goes through. Level 3 is the beam
## 5.17: a light shot is quick and small. A heavy one goes through, throws what it hits (push, metres), shakes its balance and kicks you back
const GUN_HEAVY := [{"cost": 2, "dmg": 2.0, "pierce": 1, "push": 3.0}, {"cost": 2, "dmg": 2.5, "pierce": 3, "push": 4.5}, {"cost": 3, "dmg": 3.2, "pierce": 6, "push": 6.0}]
const GUN_HEAVY_POSTURE := 3.0        # times the posture damage of a light shot, not on a boss
const GUN_HEAVY_BLAST := 1.3          # a gun that bursts: times the size of the burst
const GUN_KICK := 7.0                 # metres a second it kicks you back, for a moment
const GUN_KICK_TIME := 0.12
const GUN_HEAVY_WAIT := 1.5           # times the gun's own wait before the next shot
const BEAM_TIME := 0.9
const BEAM_TICK := 0.1                # seconds between its bites
const BEAM_LEN := 14.0
const BEAM_WIDE := 0.9                # half its width
const BEAM_DPS := 2.5                 # times what the gun does in a second of plain fire
const BEAM_TURN := 1.6                # radians a second it can be swept
const BEAM_RECOIL := 5.0              # metres a second it slides you back
## The Takeover: jump into a creature that has lost its balance
const TAKE_KINDS := ["brute"]
const TAKE_REACH := 2.6
const TAKE_TIME := 8.0
const TAKE_WAIT := 0.8                # the host has this long to say yes
const TAKE_SAFE := 0.8                # seconds nothing hurts you after you leap out
const TAKE_MOVES := {"light": "swipe", "heavy": "slam"}
const TAKE_AGAIN := 0.25              # seconds between two orders to the body
## Solo only: the world slows for a blink. what -> [speed, seconds]. See slow_time()
const SLOW := {"light": [0.3, 0.3], "takeover": [0.3, 0.45], "beam": [0.5, 0.3], "draw": [0.3, 2.6]}

## 5.6: the meter has three bars. One buys a drawn attack, all three the ultimate of your class
const BARS := 3
const DRAW_COST := 100.0 / BARS
const DRAW_TIME := 2.5                # seconds you may draw for (real seconds: alone the world is slow meanwhile)
const DRAW_MIN := 0.15                # let go sooner than this and nothing happens, so a tap on the key costs nothing
const DRAW_LEN := 16.0                # metres of line
const DRAW_STEP := 0.5                # the mouse must move this far for a new point
const DRAW_PTS := 40
const DRAW_FAR := 14.0                # the line stays this close to you
const DRAW_GUARD := 0.4               # with friends: share of a hit that gets through while you draw
const DRAW_MOVE := 0.3                # share of your walking speed while you draw
const BUSY := ["draw", "dash", "volley", "lob", "cuts", "sheathe", "storm", "call", "merge"]      # acts that take no other orders
## Swordsman: you dash along the line and cut everything it touches
const DASH_SPEED := 32.0
const DASH_WIDE := 1.3                # half the width of the cut
const DASH_LEAST := 4.0               # a line shorter than this becomes a straight dash of this length towards the mouse
const DASH_DMG := 2.6                 # times the weapon's damage, to everything on the line
const DASH_POSTURE := 3.0             # times the weapon's posture damage
const DASH_SAFE := 0.25               # seconds nothing hurts you after it
## Gunner: every mark is shot, in the order you made them
# The flash (5.8): good timing carries you across the fight. See _flash_open, _flash_plan and combat/moves.gd for the host's part
const FLASH_WINDOW := 1.2             # seconds a perfect parry, a roll through a blow or a kill leaves it open. One flash each, never stored
const FLASH_REACH := 10.0             # metres to the enemy's edge
const FLASH_AIM := 2.5                # the mouse this close to an enemy means that one
const FLASH_CONE := 0.35              # or the enemy within this many radians of the way you aim
const FLASH_TIME := 0.15              # seconds on the way. Nothing can hurt you then, and only then
const FLASH_END := 0.34               # the whole move with a blade: the way, the strike and a short breath
const FLASH_GAP := 0.35               # you land this far from its edge
const FLASH_DMG := 1.25               # the strike, times a basic blow (or one pull of the trigger)
const FLASH_KILL := 0.65               # 5.17: opened by a kill it finishes what is already hurt, and fells nothing that is whole
const FLASH_POSTURE := 1.6
const FLASH_COUNTER := 1.45           # opened by a parry it is worth the Counter it takes the place of
const FLASH_COUNTER_POSTURE := 2.2
const FLASH_BACK := 5.0               # Gunner: metres away from the enemy
const FLASH_BACK_FAR := 8.0           # never further from it than this, so the shot still bites
const FLASH_BACK_LEAST := 1.5         # with less room than this it is a plain shot
const FLASH_BOSS := ["parry", "roll"] # what opens it on a boss: a kill beside him does not
const FLASH_MODE := "together"        # the shared game only: versus fights as before

# The special moves (5.9): from power 2 on the heavy key gives the move that is on the weapon in the hand. See combat/specials.gd; the host's part is in combat/moves.gd
const Six := preload("res://combat/six.gd")
const Mergers := preload("res://combat/mergers.gd")
const Specials := preload("res://combat/specials.gd")
const SP_ACTS := {"slash": {"w": 0.36, "end": 0.78}, "toss": {"w": 0.28, "end": 0.6}}      # seconds until it leaves the hand, and the whole move
const SWAP_STA := 30.0                # 5.10: stamina for swapping blade and gun right after a hit (together only)
const SWAP_HIT := 0.6                 # seconds after the hit in which it counts
const SWAP_WAIT := 6.0                # and at most once in so many seconds
const GLOW := 0.6                     # seconds the stamina bar and the magazine show what they just got
const SP_STA := 26.0                  # stamina with a blade in the hand
const SLASH_LEN := [8.0, 12.0]        # metres the wave flies, at power 2 and 3
const SLASH_WIDE := [1.1, 1.7]        # half its width
const SLASH_SPEED := 24.0
const SLASH_DMG := [2.0, 2.9]         # times the weapon's damage. Less than a heavy blow up close: its job is reach
const SLASH_POSTURE := [2.0, 3.0]
const RICO_HITS := 4                  # enemies one Ricochet can meet
const RICO_JUMP := [7.0, 10.0]        # metres from one to the next
const RICO_DMG := [2.4, 3.6]          # each, times one pull of the trigger
const RICO_COST := [2, 3]             # bullets
const STICK_LEN := 9.0                # metres it can be thrown
const STICK_SPEED := 22.0
const STICK_NEAR := 1.2               # it sticks to a creature this close to where it lands
const STICK_FUSE := 1.0               # seconds until it bursts
const STICK_DMG := [60.0, 90.0]
const STICK_R := [2.6, 3.6]
const STICK_POSTURE := [45.0, 80.0]

const MARK_MOST := 6
const MARK_SAME := 3                  # on one creature: the mouse must leave it and come back
const MARK_R := 0.9                   # metres from its edge that still counts as over it
const MARK_GAP := 0.14                # seconds between the shots
const MARK_DMG := 4.0                 # each, times one pull of the trigger
const MARK_FAR := 18.0                # the host shoots no further than this
## Explosives expert: bombs along the trail, going off one after another
const BOMB_GAP := 2.0                 # metres between them
const BOMB_MOST := 8
const BOMB_FUSE := 0.6                # seconds until the first goes off
const BOMB_EVERY := 0.16              # and between each and the next
const BOMB_DMG := 55.0
const BOMB_R := 2.6
const BOMB_POSTURE := 30.0
const LOB_TIME := 0.3
## Thousand Cuts, the Swordsman's ultimate
const CUTS_TIME := 3.0                # seconds of cutting
const CUTS_GAP := 0.22                # between two cuts
const CUTS_FIRST := 0.12
const CUTS_REACH := 9.0               # how far the next one may be
const CUTS_FLICK := 0.6               # metres the mouse must have moved to say where to
const CUTS_CONE := 1.1                # radians either side of the flick
const CUTS_PAST := 0.8                # you land this far behind what you cut
const CUTS_BACK := 60.0               # meter kept when there was nothing to cut
const CUTS_NOW := 0.4                 # share of a cut's worth it does at once. The rest waits for the sword to be sheathed
const CUTS_MATES := 0.5               # friends' hits on what you hold can add this much to the burst at most
const SHEATHE_WINDOW := 0.9           # seconds you have for the last click
const SHEATHE_AT := 0.45              # the best moment in it
const SHEATHE_PERFECT := 0.07
const SHEATHE_GOOD := 0.18
const SHEATHE := [0.6, 0.85, 1.05, 1.3]      # the burst: no click, a click, a good one, a perfect one
const SHEATHE_END := 0.5
## Bullet Storm, the Gunner's
const STORM_TIME := 4.0
const STORM_TICK := 0.1
const STORM_LEN := 12.0
const STORM_HALF := 0.32              # radians either side of where you aim
const STORM_TURN := 5.0               # radians a second it can be swept
const STORM_MOVE := 0.5
const STORM_WORTH := 10.5             # seconds of the gun's plain fire, for something that stays in it all the time
## Carpet Bomb, the Explosives expert's
const CARPET_DRAW := 1.2              # seconds to draw the bomber's path (real seconds, as DRAW_TIME)
const CARPET_LEN := 24.0
const CARPET_FAR := 24.0              # the path may run this far from you
const CARPET_LEAST := 4.0             # a shorter path becomes a straight one ahead of you
const CARPET_STRAIGHT := 16.0
const CARPET_GAP := 2.5               # metres between bombs
const CARPET_MOST := 10
const CARPET_IN := 0.4                # seconds until the bomber is over the start
const CARPET_SPEED := 24.0
const CARPET_AUTO := 2.2              # the bombs go off by themselves this long after the last one fell
const CARPET_NONE := 0.75             # and then they do this share
const CARPET_DMG := 110.0
const CARPET_R := 3.0
const CARPET_POSTURE := 60.0
const CARPET_ARM := 0.3               # the click counts from this long after the path is drawn
const CARPET_CLICK := 4.2             # and for this long: the flight, and the wait after it
## Throw it back
const CATCH_MOST := 3
const CATCH_HOLD := 6.0               # seconds a caught shot hangs beside you before it flies back by itself
const CATCH_DMG := [2.0, 2.5, 3.0]    # times the shot's own damage, by how many are thrown together
const CATCH_FAN := 0.05               # radians between them
const CATCH_POSTURE := 40.0
## 6.1. The Engineer's Live wire (drawn) and Mech Drop
const WIRE_TIME := 6.0
const WIRE_TICK := 0.5
const WIRE_WIDE := 0.9                # half its width
const WIRE_DMG := 13.0                # each bite
const WIRE_POSTURE := 6.0
const MECH_FAR := 12.0                # metres from you it can land
const MECH_IN := 0.9                  # seconds until it is down
const MECH_R := 4.0
const MECH_DMG := 110.0
const MECH_POSTURE := 60.0
const MECH_TIME := 12.0
const MECH_PART := 0.8                # share of the blows it borrows from the Foreman
## The Medic's Emergency rounds (drawn) and Nobody Dies
const ROUNDS_DMG := 2.2               # times the weapon's damage
const ROUNDS_WIDE := 2.2              # team mates this close to the line are helped
const ROUNDS_HEAL := 20.0
const NOBODY_TIME := 6.0
const NOBODY_MORE := 0.35             # everybody of the company hits this much harder meanwhile
const NOBODY_EVERY := 1.0
const NOBODY_HEAL := 4.0
const NOBODY_R := 6.0
const NOBODY_DMG := 80.0
const NOBODY_POSTURE := 50.0
## The Mage's Ice wall (drawn) and Storm Dragon, which flies the path a bomber would
const SPINE_GAP := 1.7
const SPINE_MOST := 10
const SPINE_R := 1.4
const SPINE_WORTH := 2.0              # times a stone spike
const DRAGON_IN := 0.5
const DRAGON_SPEED := 9.0
const DRAGON_TICK := 0.25
const DRAGON_R := 3.6
const DRAGON_DMG := 70.0
const DRAGON_POSTURE := 16.0
const DRAWS_AWAY := ["blast", "engineer", "mage"]      # their line starts under the mouse, the others' at their own feet
const BUFFER := 0.6                   # a press is remembered this long, until the body is free to do it
const BUFFER_SWING := 1.5             # pressed in the middle of a swing, it is kept until that swing lets go: at most this long
const CANCEL := ["roll", "guard"]     # what may leave a swing while it still winds up, and once its blow has landed
const REVIVE_HP := 0.4                # share of health a team mate gets you up with
## How hard fights are, chosen on each player's own machine. "boss" is the health of bosses and counts on the host's
const EASE := {"easy": {"hurt": 0.5, "parry": 1.75, "flasks": 5, "boss": 0.55}, "normal": {"hurt": 0.8, "parry": 1.3, "flasks": 4, "boss": 0.85}, "hard": {"hurt": 1.0, "parry": 1.0, "flasks": 3, "boss": 1.0}}
const RUN := 1.65                     # with nothing hostile near, walking turns into a run by itself
const RUN_CLEAR := 13.0
const PARRY := 0.16                   # a guard raised this long before the hit still parries
const PARRY_MIN := 0.03
const SPAM := 0.4                     # guard presses closer together than this halve the window
const FRONT := 1.2217                 # 70 degrees each side
const ROLL := 0.55
const ROLL_SAFE := 0.26
const ROLL_COST := 22.0
const REGEN := 34.0
const REGEN_WAIT := 0.7
const REST_HEAL := 12.0
const REST_FLASKS := 1.0
const FLASK_TIME := 1.0
const FLASK_AT := 0.62
const FLASK_HEAL := 45.0
const CAST_TIME := 0.42
const CAST_AT := 0.2
const HURT_TIME := 0.42
const BROKEN_TIME := 1.3
const CHIP := 0.12                    # share of the damage that gets through a block
const HEAL_RATE := 6.0                # a second, inside a healing circle
const FIRE_RATE := 10.0
const PERFECT_PART := 1.0 / 3.0         # the last third of the window is a perfect parry
const NEAR_MISS := 0.25               # a guard press off by up to this much gets told so
const CUE := 1.2                      # incoming() looks this far ahead
const SHOOT_TIME := 0.18
const WARD := 40.0
const WARD_TIME := 8.0
const BLINK := 5.0
const RIPOSTE_TIME := 2.0
## What fills the ultimate, out of 100
const FILL := {"parry": 5.0, "perfect": 7.5, "hit": 0.55, "kill": 3.0, "gun": 1.5}
const EDGE_FILL := 1.6                # the Warden's edge: perfect parries count for more
## Seconds at weapon speed 1. dmg and posture multiply the weapon's own, half multiplies its arc.
## hits + gap: more than one cut. extra: metres added to the reach. ahead + r: a circle in front instead of an arc
const SWINGS := {
	"swing1": {"w": 0.17, "a": 0.08, "end": 0.42, "dmg": 1.0, "posture": 1.0, "sta": 13.0, "half": 1.0, "step": 0.5},
	"swing2": {"w": 0.17, "a": 0.08, "end": 0.44, "dmg": 1.0, "posture": 1.0, "sta": 13.0, "half": 1.0, "step": 0.5},
	"swing3": {"w": 0.27, "a": 0.09, "end": 0.72, "dmg": 1.5, "posture": 1.6, "sta": 18.0, "half": 1.2, "step": 0.8},
	"heavy": {"w": 0.62, "a": 0.1, "end": 1.05, "dmg": 2.3, "posture": 3.2, "sta": 30.0, "half": 0.8, "step": 1.0},
	"thrust": {"w": 0.58, "a": 0.12, "end": 1.0, "dmg": 2.5, "posture": 3.0, "sta": 28.0, "half": 0.75, "step": 1.8, "extra": 0.9},
	"flurry": {"w": 0.5, "a": 0.34, "end": 1.1, "dmg": 0.95, "posture": 1.2, "sta": 30.0, "half": 0.9, "step": 1.2, "hits": 3, "gap": 0.13},
	"slam": {"w": 0.64, "a": 0.1, "end": 1.1, "dmg": 2.3, "posture": 3.4, "sta": 30.0, "half": 0.8, "step": 0.8, "ahead": 1.6, "r": 2.0},
	"spin": {"w": 0.6, "a": 0.22, "end": 1.12, "dmg": 2.1, "posture": 2.8, "sta": 30.0, "half": 9.0, "step": 0.3},
	"rush": {"w": 0.12, "a": 0.12, "end": 0.48, "dmg": 1.25, "posture": 1.3, "sta": 15.0, "half": 0.75, "step": 2.2, "extra": 0.4},
	"counter": {"w": 0.1, "a": 0.1, "end": 0.46, "dmg": 1.45, "posture": 2.2, "sta": 6.0, "half": 0.9, "step": 1.2, "extra": 0.3},
	"rise": {"w": 0.42, "a": 0.12, "end": 0.84, "dmg": 2.0, "posture": 3.2, "sta": 26.0, "half": 1.3, "step": 1.0},
	"crush": {"w": 0.52, "a": 0.12, "end": 1.05, "dmg": 2.7, "posture": 3.8, "sta": 34.0, "half": 1.0, "step": 1.2, "ahead": 1.4, "r": 2.4},
	"saw": {"w": 0.5, "a": 6.0, "end": 6.4, "dmg": 0.45, "posture": 0.5, "sta": 18.0, "half": 0.8, "step": 0.8, "hits": 36, "gap": 0.17},
	# power level 3: a blade of light along the ground. line: its length, wide: half its width, whatever the weapon
	"light": {"w": 0.5, "a": 0.12, "end": 1.1, "dmg": 2.3, "posture": 4.0, "sta": 30.0, "half": 0.3, "step": 0.4, "line": 9.0, "wide": 1.1}}
## Combos: rush = attack out of a roll or a run. counter = attack right after a parry.
## The heavy key gives the weapon's own heavy; after the first blow of a combo it is rise, after the second crush. At full power it is the blade of light.
const CHAIN_TIME := 3.0               # seconds until a chain of hits is forgotten
const COUNTER_TIME := 0.9
const RUSH_TIME := 0.3
const MOVES := {"rush": "Rush", "counter": "Counter", "rise": "Uppercut", "crush": "Finisher"}
const HEAVY_ACT := {"swing": "heavy", "thrust": "thrust", "flurry": "flurry", "slam": "slam", "spin": "spin", "saw": "saw"}
const SAW_STA := 5.0                  # each cut after the first three
## Where a weapon's own combo differs from the plain one
const FEEL := {
	"daggers": {"swing2": {"end": 0.38}, "swing3": {"a": 0.2, "end": 0.7, "dmg": 0.85, "posture": 0.9, "hits": 2, "gap": 0.12, "step": 1.0}},
	"spear": {"swing2": {"w": 0.14, "end": 0.38, "dmg": 0.85, "posture": 0.85}, "swing3": {"w": 0.3, "end": 0.76, "dmg": 1.55, "step": 1.5}},
	"ripper": {"swing3": {"w": 0.24, "a": 0.24, "end": 0.78, "dmg": 0.8, "posture": 0.9, "hits": 2, "gap": 0.15}},
	"glaive": {"swing2": {"w": 0.19, "end": 0.46, "dmg": 1.05}, "swing3": {"w": 0.32, "end": 0.84, "half": 1.35, "dmg": 1.6}}}

## 6.3: the moves of combat/own.gd
const Own := preload("res://combat/own.gd")
const WATCH_BACK := 3.0               # seconds the Clockwork watch winds you back
const WATCH_STEP := 0.25
const SPIN_UP := 1.2                  # seconds until a gun with "fast" fires as fast as it can
const FISTS := 0.07                   # the Brass bonus is this much faster for every hit in a row
const FISTS_MOST := 0.42

static var _blows := {}

var cid := 0                          # the company I fight for
var pid := 0                          # who I am: state.fighters, "dealt" tables and attacks aimed at me go by this
var pos := Vector2.ZERO
var dir := 0.0
var hp := HP
var max_hp := HP
var stamina := STAMINA
var mana := MANA
var flasks := FLASKS
var easing: Dictionary = EASE.hard
var act := "idle"
var act_t := 0.0
var combo := 0                        # last swing of the running combo, 0..3
var down := false
var helping := false                  # the use key is held for a friend who is down (SimSiege._downs reads it)
var iframes := 0.0
var guard_t := 99.0                   # seconds since the guard went up
var weapon := "pipe"
var armor := "suit"
var ceo := ""
var gun := ""
var mag := 0
var mag_max := 0
var reload_left := 0.0                # 0 = not reloading
var reload_time := 1.0
var ult := 0.0                        # 0..100
var join_pid := 0                     # 6.4: this friend's ultimate has just begun, and our key would join it
var join_left := 0.0
var stage := {}                       # the running ultimate, see Ult.make
var max_stamina := STAMINA
var max_mana := MANA
var spells: Array = ["bolt", "frost", "chain", "heal"]
var shield := 0.0                     # damage the ward still soaks up
var lock := 0
var skills := {}
var kit: Array = []                   # Gear.KIT ids carried
var perks := {}                       # Gear.kit_stats(kit): what the kit gives

var traits := {}                      # trait id -> true, from the items in hand
var insured := true                   # the golden parachute hasn't been used since the last rest
var stacks := 0                       # blows in a row, for the compounding trait
var hot := 0                          # shots left that a timed reload made better

var _fast := 0.0                      # seconds of quicker swings left
var _parried := 99.0                  # seconds since the last parry
var _dodged := 0.0                    # seconds left in which a blow profits from a dodge
var _fed := false                     # the first blow after a flask
var _claw := 0.0                      # health that can still be won back
var _claw_left := 0.0
var _dealt := {}                      # fid -> damage the host says is mine
var _reeling := {}
var _jammed := false
var _chill := 0.0
var plates := 0                       # a card's Living armour: this many hits do nothing
var _plates_left := 0.0
var _less := 0.0                      # a card's: this share of the damage stays out
var _less_left := 0.0
var _tow := Vector2.INF               # a card's Grapple hook pulls us here
var _tow_left := 0.0
var _yank := Vector2.INF              # where a chain is dragging us
var _state := {}                      # what the lead passes as input.state: buildings, feuds and the siege
var _last_input := {}
var _stats := {}
var abilities: Array = []              # what I learned in the town (Town.ABILITIES)
var _dose := ""                        # what I drank at the apothecary's (Town.DOSES)
var _meal := {}                       # what the caterer served the party (Town.MEALS)
var boons: Array = []                  # what I keep for the rest of the game (data/boons.gd)
var _mags := {}                       # gun -> shots left in it
var bull := 0.0                       # 6.2: seconds left of the Bull market, in which shots follow each other faster
var _gun_wait := 0.0
var _shield_left := 0.0
var _hit_i := -1                      # which cut of a flurry we're on
var _riposte := 0.0
var _since_press := 99.0              # seconds since a guard press that hasn't parried anything yet
var _lim := PARRY                     # the window that press had
var _since_hit := 99.0                # seconds since a hit that a guard would have parried
var _loose := 0.0
var _dead := {}
var _foes := {}                       # what the last step saw, for incoming()
var _blocked := Callable()
var _shove := Vector2.ZERO            # how fast bodies are pushing us aside right now
var _combo_left := 0.0
var _wait := 0.0
var _buf := ""
var _buf_left := 0.0
var chain := 0                        # hits landed in a row without being hurt
var _chain_left := 0.0
var _rolled := 99.0                   # seconds since the last roll ended
var _run := 0.0                       # 0 walking .. 1 running
var _next_blow := 0.0                 # seconds until the next swing may start, when the last one was cut short
var _press := 99.0                    # seconds since the last guard press
var _spam := 0
var _held := false                    # the heavy key is down (the saw runs while it is)
var hand := "blade"                   # what a click uses: "blade" or "gun"
var built := 0.0                      # power in the weapon, 0..POWER_MAX
var ride := 0                         # the creature we sit in, see TAKE_KINDS
var ride_move := Vector2.ZERO         # where its rider wants it to walk
var _built_left := 0.0                # seconds until power starts to fade
var _lvl := 0                         # power level of the heavy blow under way
var _shape := ""                      # SHAPES id of the basic blow under way, "p1" or "p2" for a heavy with power
var _cur := {}                        # the blow under way, from swing_of
var forged := {}                      # 6.3: {weapon id: {ability: level}} of what this player holds (Gear.Forge.hand)
var _uses := {}                       # magic item: how often it was used since the last free one (Free cast)
var _reach := 0.0
var _quick := 0.0
var _cur_act := ""
var _ride_ok := false                 # the host has said yes
var _ride_wait := 0.0
var _beam_t := 0.0
var _own_free := false                # Free cast: this use costs nothing
var own_id := ""                      # act "own": whose attack, and which
var own_what := ""
var _own := {}                        # its line in Own.HEAVY or Own.LIGHT
var _own_end := -1.0                  # when the key was let go (or the blow came), in act_t
var _own_tick := 0.0
var _own_held := 0.0
var _own_go := 0.0                    # metres a second it carries you, until
var _own_go_end := 0.0
var _own_due := false                 # the first creature it hurts still counts for mana and the chain
var _own_rest := {}                   # id/what -> seconds until it works again
var _spin := 0.0                      # 0..1: how fast a Money counter runs
var _past := []                       # where we were: [[seconds ago, pos, hp], ...], for the watch
var _near_zones := []
var _kicks := false                   # the shot on its way out is a heavy one
var _att_t := 0.0                     # seconds the attack button has been down
var _stun := 0.0
var _roll := Vector2.RIGHT
var _struck := {}
var _spell := 0
var _done := false                    # this act's one effect has happened
var _seen := {}                       # fid -> [seq, own clock, resolved, last act_t from the host]
var _shots := {}                      # shot id -> [where we think it is, where the host last said, resolved]
var _burn := 0.0
var _rest := 0.0
var _resting := false
var klass := ""                       # your class as the rules store it (Gear.klass_of): a Gear.FAMILIES key, or ""
var _seat := {}                       # "klass" as the player's record has it, once the gear has said
var _roll_ago := 99.0                 # seconds since we were last rolling, for skills
var _cast_n := 0                      # spells since the last free one
var _wind := 0.0                      # 6.3, the skill Walk it off: seconds until it can save us again
var saved := 0.0                      # 6.1: seconds left in which nothing can bring us down (Nobody Dies)
var caught := 0                       # parried shots hanging beside us
var path := PackedVector2Array()      # the line being drawn, or the one a dash runs along
var marks := PackedInt32Array()       # the Gunner's marks, in order
var _path_len := 0.0
var _mark_on := 0                     # the creature the mouse is over
var _dash_d := 0.0
var _caught_left := 0.0
var _cut_t := 0.0
var _cut_n := 0
var _cut_last := 0
var _cut_mouse := Vector2.ZERO
var _tick := 0.0
var _carpet_left := 0.0               # seconds the click still sets the bombs off
var _volley_i := -1
var _sheathed := 0.0
var flash_left := 0.0                 # seconds the flash is still open
var flash_by := ""                    # what opened it: "parry", "roll" or "kill"
var flash_fid := 0                    # the enemy a click would flash to right now, for the view
var _flash_from := Vector2.ZERO
var _flash_to := Vector2.ZERO
var _flash_on := 0                    # the enemy the running flash goes for
var _flash_gun := false               # the Gunner's: away from it, and fire
var _buf_hold := false                # the remembered press came from a button held down, not from a click: no flash for that
var _moves := {}                      # "moves" and "move_on" as the player's record has them, see Specials
var _sp_due := false                  # a special move is out and has not landed on anybody yet
var _stuck := {}                      # a leader's charges on the ground: number -> [seconds left by our own clock, resolved, where, how wide, damage, whose]
var _hit_ago := 99.0                  # 5.10: seconds since something of ours last hit a creature
var _swap_rest := 0.0                 # seconds until a swap gives stamina again
var _swap_glow := 0.0
var _load_glow := 0.0
var _blow_n := 0                      # number of the blow under way, so the host counts one bullet for a swing and not one for each creature
var _slipped := {}                    # blows already rolled through: fid or "s" + shot id -> its number


## id: the player. gear: Sim.look(state, pid)
func _init(id: int, gear: Dictionary = {}) -> void:
	pid = id
	cid = id
	set_gear(gear)
	hp = max_hp
	var held := String(gear.get("hand", ""))      # a saved game remembers the hand; a new Gunner starts with the gun up
	if gun != "" and (held == "gun" or (held == "" and Gear.main_hand(klass) == "gun")):
		hand = "gun"


## gear: Sim.look(state, pid): what the player holds ("weapon","armor","gun","spells","ceo","cid") and what their company lends ("forged","skills","items")
func set_gear(gear: Dictionary) -> void:
	cid = int(gear.get("cid", cid))
	var h := Gear.held(gear)
	if (gear.has("weapon") or gear.has("item")) and Defs.WEAPONS.has(h.weapon):
		weapon = h.weapon
	if gear.has("weapon") or gear.has("items"):
		traits = h.traits
	if Defs.ARMOR.has(gear.get("armor", "")):
		armor = gear.armor
	ceo = gear.get("ceo", ceo)
	skills = gear.get("skills", skills).duplicate()
	if gear.get("spells") is Array:
		spells = gear.spells.duplicate()
	if gear.get("kit") is Array:
		kit = gear.kit.duplicate()
	if gear.has("forged") or gear.has("items"):
		forged = Gear.Forge.hand(gear).duplicate(true)
	if gear.has(Gear.KLASS):
		_seat[Gear.KLASS] = String(gear[Gear.KLASS])
	for what: String in ["moves", "move_on"]:
		if gear.has(what):
			_moves[what] = gear[what]
	if gear.get("boons") is Array:
		boons = gear.boons
	if gear.get("town") is Dictionary:
		abilities = gear.town.get("has", [])
		_dose = String(gear.town.get("dose", ""))
	if gear.has("stock"):                 # a whole look, not a piece of gear: without a meal in it there is none
		_meal = gear.get("meal", {})
	var lasting := {"boons": boons, "town": {"dose": _dose}, "meal": _meal}
	var who := _seat.duplicate()
	who["kit"] = kit
	who["skills"] = skills
	perks = Gear.perks(who)               # only your own class's items wake powers
	klass = Gear.klass_of(who)
	for what: String in ["stamina", "regen", "hp", "melee", "roll_cost", "speed", "riposte", "leech", "mag", "reload", "mana", "mana_regen", "spell_cost", "heal", "ult", "wind", "free_cast", "parry_mana", "flask_shield", "slip", "grit", "roll_hit", "parry_heal", "hurt"]:
		_stats[what] = Gear.stat(skills, what) + float(perks.get(what, 0.0)) + Boons.stat(lasting, what)
	_stats.heal += 0.15 if ceo == "intern" else 0.0
	_stats.melee += Gear.own_part(klass, weapon)
	max_hp = HP + Defs.ARMOR[armor].hp + _stats.hp
	max_stamina = STAMINA + _stats.stamina
	max_mana = MANA + _stats.mana
	hp = minf(hp, max_hp)
	stamina = minf(stamina, max_stamina)
	mana = minf(mana, max_mana)
	var g: String = h.gun if gear.has("gun") or gear.has("gun_item") else gun
	if g != "" and not Gear.GUNS.has(g):
		g = ""
	if gun != "":
		_mags[gun] = mag
	if g != gun:
		reload_left = 0.0
	gun = g
	if gun == "":
		hand = "blade"
	_reach = Gear.Forge.num({"forged": forged}, weapon, "reach")      # 6.3: what the forge put on them
	_quick = Gear.Forge.num({"forged": forged}, weapon, "quick")
	mag_max = mag_of(gun, skills, kit, forged)
	mag = mini(_mags.get(gun, mag_max), mag_max)
	reload_time = Gear.GUNS[gun].reload / (1.0 + _stats.reload + Gear.Forge.num({"forged": forged}, gun, "reload")) if gun != "" else 1.0


## Shots before a reload: +25% a rank of the skill or a drum magazine, and at least one more for each
## on: Gear.Forge.hand of the player, for a Big magazine
static func mag_of(id: String, with: Dictionary, carried: Array = [], on: Dictionary = {}) -> int:
	if not Gear.GUNS.has(id):
		return 0
	var base: int = Gear.GUNS[id].mag
	var more := Gear.Forge.num({"forged": on}, id, "mag")
	return base + maxi(roundi(base * (Gear.stat(with, "mag") + Gear.kit_stat(carried, "mag") + more)), roundi(Gear.stat(with, "mag") / 0.29) + int(Gear.kit_stat(carried, "mag_n")) + (1 if more > 0.0 else 0))


## Mana a swing that lands gives back, once, however many enemies it touched
static func mana_for(heavy: bool, hits: int) -> float:
	return (MANA_HEAVY if heavy else MANA_HIT) / (1.0 if hits <= 1 else 3.0)


static func is_heavy(a: String) -> bool:
	return a in ["heavy", "thrust", "flurry", "slam", "spin", "saw", "rise", "crush", "light"]


## A swing's real seconds and size with this weapon: {"w","a","end","half","reach"} plus dmg, posture, sta, step, hits, gap, and ahead + r for a circle.
## Shared between calls: read it, don't change it
## shape: "" or a SHAPES id for a basic blow, "p1" or "p2" for a heavy blow with that much power
static func swing_of(a: String, with: String, shape := "") -> Dictionary:
	var key := a + "/" + with + "/" + shape if shape != "" else a + "/" + with
	if not _blows.has(key):
		var w: Dictionary = Defs.WEAPONS.get(with, Defs.WEAPONS.pipe)
		var s: Dictionary = SWINGS.get(a, SWINGS.swing1).duplicate()
		s.merge(FEEL.get(Gear.twin(with), {}).get(a, {}), true)
		if SHAPES.has(shape):
			var g: Dictionary = SHAPES[shape]
			s.half *= g.get("half", 1.0)
			s.dmg *= g.get("dmg", 1.0)
			s.step *= g.get("step", 1.0)
			s.extra = s.get("extra", 0.0) + g.get("extra", 0.0)
			if g.has("pull"):
				s.pull = g.pull
		elif shape.begins_with("p"):
			var wide: float = POWER_FEEL.get(Gear.twin(with), {}).get("wide", 1.0) * (1.15 if shape == "p2" else 1.0)
			s.half *= wide
			if s.has("r"):
				s.r *= wide
			if shape == "p2":
				s.extra = s.get("extra", 0.0) + 0.5
		for what: String in ["w", "a", "end"]:
			s[what] /= w.speed
		s.gap = s.get("gap", 0.0) / w.speed
		s.hits = s.get("hits", 1)
		s.half = minf(PI, s.half * w.half)
		s.reach = w.reach + s.get("extra", 0.0) if not s.has("ahead") else s.ahead + s.r
		if s.has("line"):
			s.reach = s.line
		_blows[key] = s
	return _blows[key]


## The same swing with a Long reach from the forge: so many metres more. A circle grows by half of it on every side
static func longer(s: Dictionary, by: float) -> Dictionary:
	if by <= 0.0:
		return s
	var out := s.duplicate()
	out.reach += by
	if out.has("line"):
		out.line += by
	if out.has("ahead"):
		out.ahead += by * 0.5
		out.r += by * 0.5
	return out


## Solo only: how much the world slows for a moment, and for how long. [1.0, 0.0] with friends, always
static func slow_time(what: String, solo: bool) -> Array:
	return SLOW.get(what, [1.0, 0.0]) if solo else [1.0, 0.0]


## The whole power level, 0..POWER_MAX
func level() -> int:
	return clampi(int(built + 0.001), 0, POWER_MAX)


func _gain(n: float) -> void:
	var feel: Dictionary = POWER_FEEL.get(Gear.twin(weapon), {}) if hand == "blade" else {}
	built = minf(POWER_MAX, built + n * feel.get("gain", 1.0))
	_built_left = POWER_HOLD * feel.get("hold", 1.0)


## The host says one of our bullets landed (main passes the foe_hit on)
func shot_landed() -> void:
	hit_landed()
	var g: Dictionary = Gear.GUNS.get(gun, {})
	var part := 1.0 / maxf(1.0, float(g.get("shots", 1)))
	_gain(POWER_GUN * part)
	if Gear.main_hand(klass) == "gun" and not down:      # 6.3: who shoots for a living gets mana and the big move from it, about as fast as from blows
		mana = minf(max_mana, mana + MANA_GUN * float(g.get("wait", 0.0)) * part)
		_fill(FILL.gun * float(g.get("wait", 0.0)) * part)


## 6.1: the host's word on what a Medic of our company did ("move" events with "for": one pid, or a list of them)
func helped(e: Dictionary) -> void:
	var whom: Variant = e.get("for")
	if not (pid in whom if whom is Array else whom == pid):
		return
	match String(e.get("what", "")):
		"give":                           # a card's: any of these
			_card(e)
		"cover":
			cover(float(e.get("n", 0.0)), float(e.get("t", 0.0)))
		"mend", "drain":
			heal(float(e.get("n", 0.0)))
		"mana":                       # a crystal of the Crystal mace
			mana = minf(max_mana, mana + float(e.get("n", 0.0)))
		"take":                       # the Beating heart takes from the healthier one
			if not down:
				hp = maxf(1.0, hp - float(e.get("n", 0.0)))
		"tips":
			heal(float(e.get("hp", 0.0)))
			mana = minf(max_mana, mana + float(e.get("mana", 0.0)))
		"offer":
			join_pid = int(e.get("pid", 0))
			join_left = float(e.get("t", 0.0))
		"merger":
			if int(e.get("with", 0)) == pid:
				_merged()
		"refuse":                     # we were not in time: nothing is lost
			if e.get("of", "") == "merge":
				ult = 100.0
				if act == "merge":
					_go("idle")
		"nobody":
			save_me(float(e.get("t", 0.0)))


## What a card on somebody's move does for us (combat/deck_fx.gd)
func _card(e: Dictionary) -> void:
	if down:
		return
	var hp_now := float(e.get("hp", 0.0))
	if hp_now >= 0.0:
		heal(hp_now)
	else:
		hp = maxf(1.0, hp + hp_now)       # a price never kills
	mana = minf(max_mana, mana + float(e.get("mana", 0.0)))
	_fill(float(e.get("ult", 0.0)))
	if e.has("shield"):
		cover(float(e.shield), float(e.get("t", 0.0)))
	if e.has("safe"):
		iframes = maxf(iframes, float(e.safe))
	if e.has("less"):
		_less = float(e.less)
		_less_left = float(e.get("t", 0.0))
	if e.has("guard"):
		plates = int(e.guard)
		_plates_left = float(e.get("t", 0.0))
	if e.get("tow") is Vector2:
		_tow = e.tow
		_tow_left = 0.35


## 6.4: the friend whose ultimate we can join with a press right now, 0 when there is none
func can_join() -> int:
	if join_left <= 0.0 or klass == "" or ult < 100.0 or down:
		return 0
	var p: Dictionary = _state.get("fighters", {}).get(join_pid, {})
	return join_pid if not p.is_empty() and pos.distance_to(Vector2(p.x, p.y)) <= Mergers.FAR else 0


## The host says our ultimate went into a friend's. If we had started our own at the same moment, it ends here
func _merged() -> void:
	join_left = 0.0
	ult = 0.0
	_carpet_left = 0.0
	path.clear()
	if down:
		return
	if act != "merge":
		_go("merge")
	iframes = maxf(iframes, Mergers.SAFE)


## A Medic's shield: it soaks up n, for so many seconds. It never makes a bigger one smaller
func cover(n: float, time: float) -> void:
	if not down and shield <= n:
		shield = n
		_shield_left = time


## Nobody Dies: for so many seconds nothing can take the last of our health
func save_me(time: float) -> void:
	saved = maxf(saved, time)


## Something of ours hit a creature: a swap right now gives stamina. Blows tell it themselves, for the rest main passes the host's word on
func hit_landed() -> void:
	_hit_ago = 0.0


## The host put a bullet in this gun for a blade hit (move/load). It keeps the count, ours only follows
func loaded(id: String) -> void:
	if id != gun:
		if _mags.has(id):
			_mags[id] += 1                # cut down to the magazine when that gun is taken out again
		return
	if mag >= mag_max:
		return
	mag += 1
	_load_glow = GLOW
	if mag >= mag_max:
		reload_left = 0.0                 # full: nothing left to reload


func to_net() -> Dictionary:
	return {"x": pos.x, "y": pos.y, "dir": dir, "hp": hp, "max": max_hp, "sta": stamina, "mana": mana, "flasks": flasks, "act": act, "act_t": act_t, "combo": combo, "chain": chain,
		"hand": hand, "power": built, "lvl": _lvl, "shape": _shape, "ride": ride, "rmx": ride_move.x, "rmy": ride_move.y,
		"down": down, "help": helping, "weapon": weapon, "armor": armor, "gun": gun, "mag": mag, "mag_max": mag_max, "ult": ult, "reload": clampf(1.0 - reload_left / reload_time, 0.01, 1.0) if reload_left > 0.0 else 0.0,
		"max_sta": max_stamina, "max_mana": max_mana, "shield": shield, "spells": spells, "lock": lock, "ult_on": stage.get("fid", 0),
		"klass": klass, "caught": caught, "pts": path, "marks": marks, "cuts": _cut_n, "armed": _carpet_left > 0.0,
		"saved": saved, "join": can_join(), "join_left": join_left, "flash": flash_left, "flash_fid": flash_fid, "special": special(), "own": own_id, "own_what": own_what, "swap_glow": _swap_glow / GLOW, "load_glow": _load_glow / GLOW, "bull": bull, "plates": plates}


## Resting at headquarters: call it every tick while there. Flasks come back after a second of it
func refill(delta: float) -> void:
	if down:
		return
	_resting = true
	_rest += delta
	heal(REST_HEAL * delta)
	mana = minf(max_mana, mana + REST_HEAL * delta)
	if _rest >= REST_FLASKS:
		flasks = easing.flasks
		insured = true


## In a siege, and while a friend may still come, nobody gets up by themselves: this does nothing while stays_down() (see revive and warp)
func respawn(at: Vector2) -> void:
	if stays_down():
		return
	_rise(at)


## Down in a siege: only a team mate (revive) or the host's warp gets us up
func stays_down() -> bool:
	return down and (_state.get("siege", {}).get("phase", "") == "fight" or _state.get("fallen", {}).has(pid))


## The host's {"kind": "revive", "pid": me}: up where we lie, with part of our health
func revive(part := REVIVE_HP) -> void:
	if not down:
		return
	_rise(pos)
	hp = maxf(1.0, max_hp * part)


func _rise(at: Vector2) -> void:
	pos = at
	down = false
	hp = max_hp
	stamina = max_stamina
	mana = maxf(mana, max_mana * 0.5)
	reload_left = 0.0
	shield = 0.0
	stage = {}
	iframes = 1.5
	insured = true
	_settle()


## Moved somewhere else by the rules: nothing from the old place follows, and nothing hits for a moment
func warp(at: Vector2) -> void:
	if stays_down():
		_rise(at)                     # woken at the camp or at headquarters
		return
	pos = at
	if down:
		return
	stage = {}
	iframes = maxf(iframes, 1.2)
	_settle()


func _settle() -> void:
	combo = 0
	lock = 0
	stacks = 0
	_take()
	_held = false
	built = 0.0
	ride = 0
	path.clear()
	marks.clear()
	_carpet_left = 0.0
	_shove = Vector2.ZERO
	_yank = Vector2.INF
	_claw = 0.0
	_chill = 0.0
	_dodged = 0.0
	_seen.clear()
	_shots.clear()
	_struck = {}
	_go("idle")


func set_ease(id: String) -> void:
	var to: Dictionary = EASE.get(id, EASE.normal)
	if is_same(to, easing):
		return
	flasks = clampi(flasks + int(to.flasks) - int(easing.flasks), 0, to.flasks)
	easing = to


func heal(n: float) -> void:
	if not down:
		hp = minf(max_hp, hp + n)


## How long before a hit a guard press parries, if it came right now. Pressing again too soon halves it
func parry_window() -> float:
	return _window(_spam + 1 if _press < SPAM else 0)


func _window(spam: int) -> float:
	return maxf(PARRY_MIN, PARRY * easing.parry * pow(0.5, spam))


func step(dt: float, input: Dictionary, foes: Dictionary, blocked: Callable, zones: Array = [], shots: Array = []) -> Array:
	var ev := []
	dt = clampf(dt, 0.0, 0.1)
	_fast -= dt
	act_t += dt * (Gear.TUNE.fast if _fast > 0.0 and SWINGS.has(act) else 1.0) * (1.0 + (_quick if SWINGS.has(act) else 0.0)) * (1.0 + minf(FISTS_MOST, FISTS * chain) if weapon == "knuckles" and SWINGS.has(act) else 1.0)
	_near_zones = zones
	for k: String in _own_rest.keys():
		_own_rest[k] -= dt
		if _own_rest[k] <= 0.0:
			_own_rest.erase(k)
	_remember(dt)
	if not _resting:
		_rest = 0.0
	_resting = false
	_state = input.get("state", _state)
	var me: Variant = _state.get("players", {}).get(pid)
	if me is Dictionary and me.get("kit") is Array and (me.kit != kit or (me.has(Gear.KLASS) and String(me[Gear.KLASS]) != String(_seat.get(Gear.KLASS, "?")))):
		set_gear({"kit": me.kit, Gear.KLASS: me[Gear.KLASS]} if me.has(Gear.KLASS) else {"kit": me.kit})     # picked up or dropped a kit item, or changed class
	if me is Dictionary and me.has("moves"):
		_moves = {"moves": me.moves, "move_on": me.get("move_on", {})}
	helping = false
	if down:
		return ev
	helping = input.get("help", false) and act in ["idle", "walk"]
	guard_t += dt
	_press += dt
	_since_press += dt
	_since_hit += dt
	_gun_wait -= dt
	_spin = move_toward(_spin, 1.0 if hand == "gun" and mag > 0 and input.get("attack", false) and act in ["shoot", "idle", "walk"] else 0.0, dt / (SPIN_UP if input.get("attack", false) else 0.4))
	bull = maxf(0.0, bull - dt)
	_next_blow -= dt
	_riposte -= dt
	_hit_ago += dt
	_swap_rest -= dt
	_swap_glow = maxf(0.0, _swap_glow - dt)
	_load_glow = maxf(0.0, _load_glow - dt)
	_parried += dt
	_dodged -= dt
	_rolled += dt
	_chain_left -= dt
	if _chain_left <= 0.0:
		chain = 0
	_chill -= dt
	_ride_wait -= dt
	_carpet_left -= dt
	saved = maxf(0.0, saved - dt)
	_wind = maxf(0.0, _wind - dt)
	_roll_ago = 0.0 if act == "roll" else _roll_ago + dt
	join_left = maxf(0.0, join_left - dt)
	flash_left = maxf(0.0, flash_left - dt)
	if caught > 0:
		_caught_left -= dt
	_built_left -= dt
	if _built_left <= 0.0 and built > 0.0:
		built = maxf(0.0, built - POWER_FADE * dt)
	_claw_left -= dt
	if _claw_left <= 0.0:
		_claw = 0.0
	lock = int(input.get("lock", 0))
	_foes = foes
	_blocked = blocked
	_shield_left -= dt
	if _shield_left <= 0.0:
		shield = 0.0
	_less_left -= dt
	_plates_left -= dt
	if _plates_left <= 0.0:
		plates = 0
	_tow_left -= dt
	if _tow_left <= 0.0:
		_tow = Vector2.INF
	iframes = maxf(0.0, iframes - dt)
	_buf_left -= dt
	_combo_left -= dt
	if _press > SPAM:
		_spam = 0
	mana = minf(max_mana, mana + ((MANA_TIME_MAGE if ceo in Gear.CASTERS else MANA_TIME) + _stats.mana_regen) * dt)
	_wait -= dt
	if _wait <= 0.0:
		stamina = minf(max_stamina, stamina + REGEN * (1.0 + _stats.regen + (1.0 if _grit() else 0.0)) * (Gear.TUNE.low_regen if _low() else 1.0) * (0.3 if act == "guard" else 1.0) * dt)
	var move: Vector2 = input.get("move", Vector2.ZERO)
	move = move.limit_length(1.0)
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	_last_input = input
	if act == "ride":
		_riding(input, foes, ev)
		return ev
	_att_t = _att_t + dt if input.get("attack", false) else 0.0
	_read(input, ev)
	_advance(dt, input, ev)
	_reload(dt, input, ev)
	if _free() or (act == "shoot" and act_t > 0.06 and _buf != "shoot" and _buf_left > 0.0):
		_choose(input, move, ev)
	flash_fid = int(_flash_plan(aim, _hops(hand == "gun" and gun != ""))[0]) if flash_left > 0.0 and act != "flash" else 0
	_turn(aim, dt)
	_walk(dt, move, foes, blocked)
	_strike(foes, ev)
	_news(foes)
	_foes_hit(dt, foes, ev)
	if not down:
		_shots_hit(dt, shots, ev)
	if not down:
		_zones(dt, zones, ev)
	if not down:
		_stuck_hit(dt, zones, ev)
	return ev


## The skill Close to deadline
func _grit() -> bool:
	return _stats.grit > 0.0 and hp < max_hp * SkillTree.GRIT


func _low() -> bool:
	return traits.has("desperate") and hp < max_hp * Gear.TUNE.low


func _show(id: String, ev: Array) -> void:
	ev.append({"kind": "fx", "what": "trait", "id": id, "at": pos})


## What a blow is worth right now, thanks to traits that look at us. Those that look at the enemy are the host's business (Foes)
func _power(first: bool, ev: Array) -> float:
	var n := 1.0
	var tune: Dictionary = Gear.TUNE
	if traits.has("leveraged"):
		n *= 1.0 + tune.debt
	if _low():
		n *= 1.0 + tune.low_dmg
	if traits.has("overworked") and stamina < max_stamina * tune.tired:
		n *= 1.0 + tune.over
	if traits.has("compounding"):
		n *= 1.0 + minf(tune.compound_most, stacks * tune.compound)
	if _dodged > 0.0 and traits.has("reciprocal"):
		n *= 1.0 + tune.dodge
		if first:
			_show("reciprocal", ev)
	if _fed and traits.has("catered"):
		n *= 1.0 + tune.drink
	return n


## The most _power can say, so the host knows what to believe
static func power_most(t: Dictionary) -> float:
	var n := 1.0
	for c: Array in [["leveraged", "debt"], ["desperate", "low_dmg"], ["overworked", "over"], ["compounding", "compound_most"], ["reciprocal", "dodge"], ["catered", "drink"]]:
		n *= 1.0 + (Gear.TUNE[c[1]] if t.has(c[0]) else 0.0)
	return n


## Watches what the host says about creatures we have hurt
func _news(foes: Dictionary) -> void:
	if not traits.has("clawback") and not traits.has("renewable"):
		return
	for fid: int in _dealt.keys():
		if not foes.has(fid):
			_dealt.erase(fid)
			_reeling.erase(fid)
	for fid: int in foes:
		var f: Dictionary = foes[fid]
		var n: float = f.get("dealt", {}).get(pid, 0.0)
		if n <= 0.0:
			continue
		var more: float = n - _dealt.get(fid, 0.0) if _dealt.has(fid) else 0.0
		_dealt[fid] = n
		if more > 0.0 and _claw > 0.0 and traits.has("clawback"):
			var back := minf(_claw, more * Gear.TUNE.claw_part)
			_claw -= back
			heal(back)
		var now: int = 2 if f.act == "dead" else (1 if f.act == "stagger" else 0)
		if now > _reeling.get(fid, 0) and traits.has("renewable"):
			mana = minf(max_mana, mana + Gear.TUNE.mana)
		_reeling[fid] = now


func _go(a: String) -> void:
	act = a
	act_t = 0.0
	_done = false
	_hit_i = -1


func _free() -> bool:
	return act == "idle" or act == "walk" or act == "guard" or act == "parry"


func _read(input: Dictionary, ev: Array) -> void:
	if act in BUSY:
		if act == "draw":                 # a roll or a guard still gets you out of it
			if input.get("guard_hit", false):
				_queue("guard")
			if input.get("roll_hit", false):
				_queue("roll")
		return
	if caught > 0 and (_caught_left <= 0.0 or input.get("attack_hit", false) or input.get("heavy_hit", false)):
		_throw(input, ev)
	if _carpet_left > 0.0 and _carpet_left < CARPET_CLICK - CARPET_ARM and input.get("attack_hit", false):
		_carpet_left = 0.0
		ev.append({"kind": "move", "what": "blow"})
		ev.append({"kind": "fx", "what": "blow", "at": pos})
	if input.get("draw_hit", false):
		if klass == "" or ult < DRAW_COST - 0.01:
			ev.append({"kind": "fx", "what": "no_draw", "at": pos, "why": "class" if klass == "" else "bar"})
		else:
			_queue("draw")
	if input.get("swap_hit", false):
		_swap(ev)
	# a click uses what is in the hand. The shoot key fires from either
	var gun_up := hand == "gun" and gun != ""
	var fire: bool = input.get("shoot", false) or (gun_up and input.get("attack", false))
	if gun != "" and (input.get("shoot_hit", false) or (gun_up and input.get("attack_hit", false)) or (fire and _gun_wait <= 0.0 and (mag > 0 or (reload_left <= 0.0 and not traits.has("overdrawn") and int(input.get("ammo", 0)) > 0)) and _free() and _buf_left <= 0.0)):
		_queue("shoot")
		_buf_hold = not (input.get("shoot_hit", false) or (gun_up and input.get("attack_hit", false)))
	_held = input.get("heavy", false)
	if not gun_up:
		if input.get("attack_hit", false):
			_queue("attack")
		elif _att_t >= HOLD_AFTER and input.get("hold", HOLD) and _buf_left <= 0.0 and stamina >= 10.0 and (_free() or (SWINGS.has(act) and not is_heavy(act) and act_t >= _swing().w + _swing().a)):
			_queue("attack")              # still down when the blow has landed: the combo goes on by itself
			_buf_hold = true
	if input.get("heavy_hit", false):
		_queue("heavy")
	if input.get("use_hit", false):
		_use(ev)
	if input.get("flask_hit", false):
		_queue("flask")
	if int(input.get("spell", 0)) > 0:
		_spell = int(input.spell)
		_queue("spell")
	if input.get("guard_hit", false):
		_spam = _spam + 1 if _press < SPAM else 0
		_press = 0.0
		_since_press = 0.0
		_lim = _window(_spam)
		if _since_hit <= NEAR_MISS:
			ev.append({"kind": "fx", "what": "late", "at": pos, "by": _since_hit})
			_since_hit = 99.0
			_since_press = 99.0
		_queue("guard")
	if input.get("roll_hit", false):
		_queue("roll")
	if input.get("ult_hit", false) and ult >= 100.0:
		_queue("ult")
		_buf_left = 0.4


## Every press ends up here. One thing is remembered at a time: the last one pressed
func _queue(what: String) -> void:
	_buf_hold = false
	_buf = what
	_buf_left = BUFFER
	if SWINGS.has(act) and act != "saw":
		_buf_left = clampf(_swing().end - act_t + 0.05, BUFFER, BUFFER_SWING)


## The remembered press has been used
func _take() -> void:
	_buf = ""
	_buf_left = 0.0


## A remembered roll or guard is waiting
func _wants_out() -> bool:
	return _buf_left > 0.0 and _buf in CANCEL and stamina > (10.0 if _buf == "roll" else 0.0)


## Leaves a swing before its blow: the stamina is spent, the combo stays where it was
func _abort() -> void:
	combo = maxi(0, combo - 1)
	_combo_left = 0.4
	_next_blow = 0.0
	_go("idle")


func _advance(dt: float, input: Dictionary, ev: Array) -> void:
	match act:
		"swing1", "swing2", "swing3", "rush", "counter":
			var s := _swing()
			if act_t < s.w and _wants_out():
				_abort()
				return
			if act_t >= s.end or (act_t >= s.w + s.a + 0.06 and (_breaks_off(input) or _flash_waits(input))):
				_next_blow = s.end - act_t      # moving off early is for feet, not for faster swings
				_combo_left = 0.4 + maxf(0.0, _next_blow)
				_go("idle")
		"heavy", "thrust", "flurry", "slam", "spin", "saw", "rise", "crush", "light":
			var s := _swing()
			if act_t < s.w and _wants_out():
				_abort()
				return
			if act == "saw" and _hit_i >= 2 and act_t < s.w + s.a and (not _held or stamina <= 0.0):
				act_t = s.w + s.a     # let go, or out of breath: wind down
			if act_t >= s.end or (act_t >= s.w + s.a + 0.14 and (_wants_out() or _flash_waits(input))):
				_next_blow = s.end - act_t
				combo = 0
				_go("idle")
		"slash", "toss":
			_special_out(input, ev)
		"own":
			_owning(dt, input, ev)
		"shoot":
			if act_t >= minf(SHOOT_TIME, Gear.GUNS.get(gun, {}).get("fast", SHOOT_TIME)):
				_go("idle")
		"beam":
			_beam_t -= dt
			if _beam_t <= 0.0 and act_t < BEAM_TIME:
				_beam_t += BEAM_TICK
				ev.append({"kind": "beam", "gun": gun, "at": pos, "dir": dir})
			if act_t >= BEAM_TIME + 0.15:
				_go("idle")
		"ult":
			_perform(dt, input, ev)
		"draw":
			_drawing(input, ev)
		"dash":
			_dashing(dt)
		"flash":
			_flashing(input, ev)
		"volley":
			_volley(ev)
		"lob":
			if act_t >= LOB_TIME:
				_go("idle")
		"cuts":
			_cutting(dt, input, ev)
		"sheathe":
			_sheathing(input, ev)
		"storm":
			_storming(dt, ev)
		"merge":
			iframes = maxf(iframes, 0.25)
			if act_t >= Mergers.STANCE:
				_go("idle")
		"call":
			_calling(input, ev)
		"roll":
			if act_t >= ROLL or (act_t >= ROLL_SAFE and _flash_waits(input)):
				_rolled = 0.0
				_go("idle")
		"flask":
			if act_t >= FLASK_AT and not _done:
				_done = true
				flasks -= 1
				heal(FLASK_HEAL * (1.0 + _stats.heal))
				if "account" in abilities:
					cover(Town.ACCOUNT, Town.ACCOUNT_TIME)
				if _stats.flask_shield > 0.0:
					cover(_stats.flask_shield, SkillTree.SHIELD_TIME)
				_fed = true
				ev.append({"kind": "fx", "what": "flask", "at": pos})
			if act_t >= FLASK_TIME:
				_go("idle")
		"cast":
			var id: String = spells[_spell - 1]
			if act_t >= (0.04 if id == "blink" else CAST_AT) and not _done:
				_done = true
				_cast(id, input, ev)
			if act_t >= (0.2 if id == "blink" else CAST_TIME):
				_go("idle")
		"parry":
			if act_t >= 0.25:
				_go("idle")
		"hurt", "broken":
			if act_t >= _stun:
				_go("idle")


## After a swing has landed you can already roll, guard or walk away.
func _breaks_off(input: Dictionary) -> bool:
	if _buf_left > 0.0:
		return _buf in CANCEL
	return input.get("move", Vector2.ZERO).length() > 0.3


func _choose(input: Dictionary, move: Vector2, ev: Array) -> void:
	var want := _buf if _buf_left > 0.0 else ""
	if (want == "attack" or want == "shoot") and flash_left > 0.0 and not _buf_hold and _begin_flash(input, want == "shoot", ev):
		return                            # the flash is open and somebody is in reach: this click goes there
	if (want == "attack" or want == "heavy" and not (hand == "gun" and gun != "")) and _next_blow > 0.0:
		_buf_left = maxf(_buf_left, _next_blow + 0.05)      # it comes as soon as the last one would have ended
		want = ""
	match want:
		"roll":
			_take()
			if _pay(ROLL_COST * maxf(0.2, 1.0 + _stats.roll_cost), ev):
				_roll = move.normalized() if move.length() > 0.2 else -Vector2.from_angle(dir)
				iframes = maxf(iframes, ROLL_SAFE)
				combo = 0
				_go("roll")
				ev.append({"kind": "fx", "what": "roll", "at": pos})
				if perks.quick:
					_top_up(input, ev)
				return
		"attack" when Own.LIGHT.has(weapon):      # 6.3: a magic item, or a saw that runs
			_take()
			if _begin_own(weapon, "light", input, ev):
				return
		"attack":
			_take()
			var next := combo % 3 + 1 if _combo_left > 0.0 else 1
			var blow := "swing%d" % next
			if _parried < COUNTER_TIME:
				blow = "counter"
			elif _rolled < RUSH_TIME or _run > 0.8:
				blow = "rush"
			if blow in MOVES:
				next = 1              # it opens a new combo
			var shape := ""
			if blow.begins_with("swing") and SHAPES.has(input.get("shape", "")):
				shape = input.shape
			if _pay(swing_of(blow, weapon, shape).sta / Defs.WEAPONS[weapon].speed, ev):
				reload_left = 0.0
				combo = next
				_lvl = 0
				_begin(blow, shape, input)
				_rolled = 99.0
				if blow == "counter":
					_parried = COUNTER_TIME      # one for each parry
				ev.append({"kind": "fx", "what": "swing", "at": pos})
				return
		"heavy":
			if hand == "gun" and gun != "":
				if _gun_wait <= 0.0:
					_take()
					if _heavy_shot(input, ev):
						return
			else:
				_take()
				var lvl := level()
				if lvl >= Specials.FROM_POWER and not Specials.is_first(special()):
					if _pay(SP_STA / Defs.WEAPONS[weapon].speed, ev):
						_begin_special(special(), lvl, input, ev)
						return
					want = ""
				elif Own.HEAVY.has(weapon):      # 6.3: every weapon has its own
					if _begin_own(weapon, "heavy", input, ev):
						return
					want = ""
				var big: String = HEAVY_ACT[Defs.WEAPONS[weapon].heavy]
				if lvl >= POWER_MAX:
					big = "light"
				elif _combo_left > 0.0 and combo == 1:
					big = "rise"
				elif _combo_left > 0.0 and combo == 2:
					big = "crush"
				if want != "" and _pay(swing_of(big, weapon).sta / Defs.WEAPONS[weapon].speed, ev):
					reload_left = 0.0
					_lvl = lvl
					_begin(big, "p%d" % lvl if lvl in [1, 2] else "", input)
					_rolled = 99.0
					ev.append({"kind": "fx", "what": "swing", "at": pos})
					if lvl > 0:
						ev.append({"kind": "fx", "what": "power", "at": pos, "lvl": lvl})
					return
		"flask":
			_take()
			if flasks > 0:
				_go("flask")
				return
		"spell":
			_take()
			if _spell <= spells.size() and Gear.SPELLS.has(spells[_spell - 1]):
				var cost: float = Gear.mana_cost(skills, spells[_spell - 1])
				if traits.has("spellbound") and _parried <= Gear.TUNE.spell_time:
					cost *= Gear.TUNE.spell_part
				var free: bool = _stats.free_cast > 0.0 and _cast_n >= SkillTree.FREE_EVERY - 1
				if free:
					cost = 0.0
				if mana >= cost:
					mana -= cost
					_cast_n = 0 if free else _cast_n + 1
					_go("cast")
					return
				ev.append({"kind": "fx", "what": "no_mana", "at": pos})
		"shoot":
			if _gun_wait <= 0.0:
				_take()
				if _shoot(input, ev):
					return
		"ult":
			_take()
			if _begin_ult(input, ev):
				return
		"draw":
			_take()
			if input.get("draw", false) and klass != "" and ult >= DRAW_COST - 0.01:
				_begin_draw(input, ev)
				return
		"guard":
			_take()
			if stamina > 0.0:
				guard_t = 0.0
				_go("guard")
				return
	if act == "shoot":
		return
	# a short tap still holds the guard up for a moment, so it can parry
	if act == "guard" and guard_t < 0.2:
		return
	if act == "parry" and act_t < 0.25:
		return
	if input.get("guard", false) and stamina > 0.0:
		if act != "guard":
			_go("guard")
			guard_t = maxf(guard_t, PARRY * easing.parry + 0.01)
		return
	var a := "walk" if move.length() > 0.1 else "idle"
	if act != a:
		_go(a)


func _pay(cost: float, ev: Array) -> bool:
	if stamina < minf(cost, 10.0):
		ev.append({"kind": "fx", "what": "no_stamina", "at": pos})
		return false
	stamina = maxf(0.0, stamina - cost)
	_wait = REGEN_WAIT
	return true


## The current swing's timings at this weapon's speed
func _swing() -> Dictionary:
	return _cur if _cur_act == act and not _cur.is_empty() else longer(swing_of(act, weapon), _reach)


## A blow starts: it faces the mouse at once
func _begin(blow: String, shape: String, input: Dictionary) -> void:
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	if aim.distance_to(pos) > 0.05:
		dir = (aim - pos).angle()
	_struck = {}
	_blow_n += 1
	_shape = shape
	_cur = longer(swing_of(blow, weapon, shape), _reach)
	_cur_act = blow
	_go(blow)


## Blade to gun and back. A click uses what is in the hand
func _swap(ev: Array) -> void:
	if act == "ult" or act == "beam" or act == "own" or act in BUSY or SP_ACTS.has(act):
		return
	if gun == "":
		ev.append({"kind": "fx", "what": "no_gun", "at": pos})
		return
	hand = "gun" if hand == "blade" else "blade"
	var e := {"kind": "fx", "what": "swap", "at": pos, "hand": hand}
	if flash_can() and _hit_ago <= SWAP_HIT and _swap_rest <= 0.0 and stamina < max_stamina:      # with a full bar there is nothing to give, so it is not used up
		e.sta = minf(SWAP_STA, max_stamina - stamina)
		stamina += float(e.sta)
		_swap_rest = SWAP_WAIT
		_swap_glow = GLOW
	ev.append(e)


func _turn(aim: Vector2, dt: float) -> void:
	if act == "ult":
		var f: Dictionary = _foes.get(stage.get("fid", 0), {})
		if not f.is_empty():
			dir = (Vector2(f.x, f.y) - pos).angle()
		return
	var to := aim - pos
	if to.length() < 0.05:
		return
	if act == "dash" or act == "cuts" or act == "sheathe" or act == "volley" or act == "flash":
		return                            # these face what they are doing
	if act == "storm":
		dir = rotate_toward(dir, to.angle(), STORM_TURN * dt)
	elif _free() or act == "flask" or act == "cast" or act == "shoot" or act == "draw" or act == "lob" or act == "call":
		dir = to.angle()
	elif act == "saw":
		dir = rotate_toward(dir, to.angle(), (AIM_TURN if act_t < _swing().w else AIM_TURN_CUT) * dt)
	elif act == "own":
		if act_t >= _own_go_end and (act_t < _own.w or _own.has("hold") and _own_end < 0.0):
			dir = rotate_toward(dir, to.angle(), AIM_TURN * dt)
	elif SP_ACTS.has(act):
		if act_t < SP_ACTS[act].w:
			dir = rotate_toward(dir, to.angle(), AIM_TURN * dt)
	elif SWINGS.has(act):                 # the blade follows the mouse: fast while it is raised, a little while it cuts
		var s := _swing()
		if act_t < s.w + s.a:
			dir = rotate_toward(dir, to.angle(), (AIM_TURN if act_t < s.w else AIM_TURN_CUT) * dt)
	elif act == "beam":
		dir = rotate_toward(dir, to.angle(), BEAM_TURN * dt)


func _walk(dt: float, move: Vector2, foes: Dictionary, blocked: Callable) -> void:
	var v := Vector2.ZERO
	var speed: float = SPEED * (1.0 + _stats.speed + (_stats.grit if _grit() else 0.0)) * (0.65 if _chill > 0.0 else 1.0)
	match act:
		"idle", "walk": v = move * speed * lerpf(1.0, RUN, _run)
		"guard", "parry": v = move * speed * 0.45
		"flask", "cast": v = move * speed * (1.0 if act == "flask" and traits.has("catered") else 0.35)
		"hurt":
			if _yank != Vector2.INF:
				if pos.distance_to(_yank) > 0.3 and act_t < 0.5:
					v = (_yank - pos).limit_length(1.0) * 14.0
				else:
					_yank = Vector2.INF
		"roll": v = _roll * 10.0 * (1.0 - 0.6 * act_t / ROLL)
		"shoot":
			v = move * speed * 0.5
			if _kicks and act_t < GUN_KICK_TIME:
				v = -Vector2.from_angle(dir) * GUN_KICK
		"draw", "volley", "lob", "call": v = move * speed * DRAW_MOVE
		"storm": v = move * speed * STORM_MOVE
		"slash", "toss": v = move * speed * SWING_MOVE
		"own":
			v = move * speed * (0.0 if _own.get("still", false) else (0.6 if _own.has("hold") else SWING_MOVE))
			if act_t < _own_go_end:
				v = Vector2.from_angle(dir) * _own_go
		"beam": v = -Vector2.from_angle(dir) * BEAM_RECOIL * clampf(act_t / 0.15, 0.0, 1.0) if act_t < BEAM_TIME else Vector2.ZERO
		"swing1", "swing2", "swing3", "rush", "counter", "heavy", "thrust", "flurry", "slam", "spin", "saw", "rise", "crush", "light":
			var s := _swing()
			v = move * speed * SWING_MOVE      # feet keep going, slowly
			if act_t < s.w:
				v += Vector2.from_angle(dir) * s.step / s.w
		"ult":
			# close in on it first
			var f: Dictionary = foes.get(stage.get("fid", 0), {})
			if not f.is_empty() and stage.t < 0.7:
				var to := Vector2(f.x, f.y) - pos
				if to.length() > Attacks.radius_of(f) + 1.4:
					v = to.normalized() * 20.0
	if _tow != Vector2.INF:
		if pos.distance_to(_tow) > 0.4:
			v = (_tow - pos).limit_length(1.0) * 28.0
		else:
			_tow = Vector2.INF
	_run = move_toward(_run, 1.0 if act == "walk" and move.length() > 0.5 and _calm(foes) else 0.0, dt * (3.0 if act == "walk" else 8.0))
	_shove = Vector2.ZERO
	if act != "roll" and act != "dash" and not (act == "own" and act_t < _own_go_end) and act != "cuts" and act != "sheathe" and not (act == "flash" and act_t < FLASH_TIME):
		# bodies are solid, unless you roll past them
		for f: Dictionary in foes.values():
			if Attacks.on_side(f, cid) or f.act == "dead":
				continue
			var away := pos - Vector2(f.x, f.y)
			var gap := away.length() - RADIUS - Attacks.radius_of(f)
			if gap < 0.0:
				var out := away.normalized() if away.length() > 0.01 else Vector2.RIGHT
				if v.dot(out) < 0.0:
					v -= out * v.dot(out)
				_shove += out * minf(-gap / maxf(dt, 0.001), 6.0)
		v += _shove
	if v == Vector2.ZERO:
		return
	var d := v * dt
	if not blocked.is_valid() or blocked.call(pos):
		pos += d
	else:
		var x := Vector2(pos.x + d.x, pos.y)
		if d.x != 0.0 and not blocked.call(x + Vector2(signf(d.x) * RADIUS, 0)) and not blocked.call(x):
			pos = x
		var y := Vector2(pos.x, pos.y + d.y)
		if d.y != 0.0 and not blocked.call(y + Vector2(0, signf(d.y) * RADIUS)) and not blocked.call(y):
			pos = y
	pos = pos.clamp(Vector2.ONE * 0.5, Vector2(Defs.MAP) * Defs.CELL - Vector2.ONE * 0.5)


func _calm(foes: Dictionary) -> bool:
	for f: Dictionary in foes.values():
		if f.act != "dead" and f.act != "sleep" and not Attacks.on_side(f, cid) and pos.distance_squared_to(Vector2(f.x, f.y)) < RUN_CLEAR * RUN_CLEAR:
			return false
	return true


func _strike(foes: Dictionary, ev: Array) -> void:
	if not SWINGS.has(act):
		return
	var s := _swing()
	var over: bool = act_t > s.w + s.a
	if act_t < s.w or (_hit_i >= 0 and over and _hit_i >= s.hits - 1) or (act == "saw" and act_t >= s.w + s.a):
		return
	if not _done and is_heavy(act):
		built = 0.0                   # the heavy blow lets it all out
	elif not _done and weapon in Own.SWUNG:
		ev.append({"kind": "own", "id": weapon, "what": "swing", "at": pos, "dir": dir, "n": combo})
	_done = true                      # at least one check, however long the frame was
	var i := mini(s.hits - 1, int((act_t - s.w) / s.gap)) if s.hits > 1 else 0
	if _hit_i < i:
		for n in range(_hit_i + 1, i + 1):
			_hit_i = n
			_struck = {}
			if act == "saw" and n > 2:
				stamina = maxf(0.0, stamina - SAW_STA / Defs.WEAPONS[weapon].speed)
				_wait = REGEN_WAIT
			_cut(s, foes, ev)
	else:
		_cut(s, foes, ev)


## Is this body inside the swing?
static func reaches(s: Dictionary, from: Vector2, way: float, to: Vector2, rad: float) -> bool:
	if s.has("line"):
		var rel := (to - from).rotated(-way)
		return rel.x >= -rad and rel.x <= s.line + rad and absf(rel.y) <= s.wide + rad
	if s.has("ahead"):
		return (from + Vector2.from_angle(way) * s.ahead).distance_to(to) <= s.r + rad or from.distance_to(to) <= rad + 0.8
	var d := from.distance_to(to)
	return d <= s.reach + rad and (d <= rad or absf(angle_difference(way, (to - from).angle())) <= s.half + atan2(rad, d))


func _cut(s: Dictionary, foes: Dictionary, ev: Array) -> void:
	var w: Dictionary = Defs.WEAPONS[weapon]
	var heavy := is_heavy(act)
	var power := 0.0
	var lvl := _lvl if heavy else 0
	var push: float = POWER_PUSH[lvl] if lvl > 0 else (LAUNCH if act in LAUNCHERS else -float(s.get("pull", 0.0)))
	for fid: int in foes:
		var f: Dictionary = foes[fid]
		if _struck.has(fid) or Attacks.on_side(f, cid) or f.hp <= 0 or f.act == "dead":
			continue
		if not reaches(s, pos, dir, Vector2(f.x, f.y), Attacks.radius_of(f)):
			continue
		_struck[fid] = true
		var n: float = w.dmg * s.dmg * (1.0 + _stats.melee) * _sharp()
		if _riposte > 0.0 and _stats.riposte > 0.0:
			n *= 1.0 + _stats.riposte
			_riposte = 0.0
		if _roll_ago < SkillTree.ROLL_HIT:
			n *= 1.0 + _stats.roll_hit
		if power == 0.0:
			power = _power(_struck.size() == 1, ev)
		n *= power * POWER_DMG[lvl]
		if heavy and traits.has("terminating") and f.hp - n < f.get("max", 1e9) * Gear.TUNE.finish and not Attacks.FOES.get(f.kind, {}).get("boss", false) and not f.get("elite", 0):
			stamina = minf(max_stamina, stamina + s.sta)
		if _stats.leech > 0.0:
			heal(n * _stats.leech)
		_fill(FILL.hit * s.dmg * (1.0 + 0.08 * mini(chain, 12)))      # a long chain fills the ultimate faster
		var e := {"kind": "strike", "fid": fid, "dmg": n, "posture": w.posture * s.posture, "heavy": heavy, "act": act, "blow": _blow_n}
		if lvl > 0:
			e.lvl = lvl
		if push != 0.0:
			e.push = Vector2.from_angle(dir) * push
		if _shape != "" and not heavy:
			e.shape = _shape
		ev.append(e)
	if power > 0.0 and not heavy:
		_gain((POWER_LAST if act == "swing3" else POWER_GAIN) / s.hits)
	if power > 0.0:
		hit_landed()
		mana = minf(max_mana, mana + mana_for(heavy, int(s.hits)))      # once a swing, not once for each enemy in it
		stacks += 1
		chain += 1
		_chain_left = CHAIN_TIME
		if s.hits == 1 or _hit_i >= s.hits - 1 or act == "saw":
			_dodged = 0.0             # spent, once the whole blow has landed
			_fed = false
	_wreck(s, w, heavy, ev)


## Buildings of a company we have a feud with. The host decides whether that's so and what they really lose
func _wreck(s: Dictionary, w: Dictionary, heavy: bool, ev: Array) -> void:
	if _state.is_empty() or not _state.has("companies"):
		return
	var feud: Dictionary = _state.companies.get(cid, {}).get("feud", {})
	if feud.is_empty():
		return
	for bid: int in _state.get("builds", {}):
		var b: Dictionary = _state.builds[bid]
		if _struck.has(-bid) or b.kind == "hq" or feud.get(int(b.cid), 0.0) <= _state.get("t", 0.0):
			continue
		var at := Vector2(b.x, b.y) * Defs.CELL
		var near := pos.clamp(at, at + Vector2(Defs.BUILDS[b.kind].size) * Defs.CELL)
		if near.distance_to(pos) < 5.0 and reaches(s, pos, dir, near, 0.2):
			_struck[-bid] = true
			ev.append({"kind": "hit_build", "bid": bid, "dmg": Gear.vs_build(weapon) * s.dmg * _sharp(), "heavy": heavy, "at": near})


func _fill(n: float) -> void:
	if act != "ult" and act != "cuts" and act != "sheathe" and act != "storm" and act != "call":
		ult = minf(100.0, ult + n * (1.0 + _stats.ult))


## What the forge adds to the damage of the weapon in hand
func _sharp() -> float:
	return Gear.Forge.sharp({"forged": forged}, weapon)


## Free cast: is the next use of this magic item the one that costs nothing?
func _use_free(id: String) -> bool:
	var every := int(Gear.Forge.num({"forged": forged}, id, "free")) if Own.magic(id) else 0
	return every > 0 and int(_uses.get(id, 0)) + 1 >= every


## Counts a use, and says whether it was free
func _count_use(id: String) -> bool:
	var free := _use_free(id)
	_uses[id] = 0 if free else int(_uses.get(id, 0)) + 1
	return free


# ---- guns ----

func _shoot(input: Dictionary, ev: Array) -> bool:
	var blood := false
	if mag <= 0 and traits.has("overdrawn") and hp > blood_price(gun) + 1.0:
		blood = true
		mag = 1
		hp -= blood_price(gun)
		_show("overdrawn", ev)
	if mag <= 0:
		if reload_left <= 0.0:
			ev.append({"kind": "fx", "what": "dry", "at": pos})
			_start_reload(input, ev)
		return false
	var aim_at: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	var free := not blood and traits.has("predatory") and at_reeling((aim_at - pos).angle())
	if Own.magic(gun):
		free = _count_use(gun)
	reload_left = 0.0
	if not free:
		mag -= 1
	hot = maxi(0, hot - 1)
	_kicks = gun == "shotgun"             # a Golden handshake shoves you too
	_gun_wait = lerpf(Gear.GUNS[gun].wait, Gear.GUNS[gun].get("fast", Gear.GUNS[gun].wait), _spin) * (Arsenal.Spells.T.bull_wait if bull > 0.0 else 1.0)
	if aim_at.distance_to(pos) > 0.05:
		dir = (aim_at - pos).angle()
	_go("shoot")
	var shot := {"kind": "shoot", "gun": gun, "at": pos, "dir": dir, "lock": lock}
	if Own.magic(gun):
		shot.to = aim_at
	if blood:
		shot.blood = true
	if free:
		shot.free = true
	ev.append(shot)
	ev.append({"kind": "fx", "what": "shoot", "at": pos + Vector2.from_angle(dir) * 0.8, "gun": gun, "dir": dir})
	return true


## The gun's heavy shot: harder and through more of them with each level of power. At full power it is the beam
func _heavy_shot(input: Dictionary, ev: Array) -> bool:
	var sp := special() if level() >= Specials.FROM_POWER else ""
	if sp == "sticky":                    # thrown by hand: it needs no bullet
		_begin_special(sp, level(), input, ev)
		return true
	if Own.HEAVY.has(gun) and gun != "rail" and sp != "ricochet":      # 6.3: every gun has its own. The Rail rifle's is the beam
		return _begin_own(gun, "heavy", input, ev)
	if mag <= 0:
		if reload_left <= 0.0:
			ev.append({"kind": "fx", "what": "dry", "at": pos})
			_start_reload(input, ev)
		return false
	var lvl := level()
	var aim_at: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	if aim_at.distance_to(pos) > 0.05:
		dir = (aim_at - pos).angle()
	reload_left = 0.0
	built = 0.0
	_lvl = lvl
	if sp == "ricochet":
		mag = maxi(0, mag - int(RICO_COST[lvl - Specials.FROM_POWER]))
		hot = maxi(0, hot - 1)
		_gun_wait = Gear.GUNS[gun].wait * GUN_HEAVY_WAIT
		_go("shoot")
		ev.append({"kind": "shoot", "gun": gun, "at": pos, "dir": dir, "lock": lock, "heavy": lvl, "special": sp})
		ev.append({"kind": "fx", "what": "shoot", "at": pos + Vector2.from_angle(dir) * 0.8, "gun": gun, "dir": dir, "heavy": lvl})
		return true
	if lvl >= POWER_MAX or gun == "rail":
		mag = 0                       # the beam drinks what is left in the gun
		_beam_t = 0.12
		_gun_wait = BEAM_TIME + 0.3
		_go("beam")
		ev.append({"kind": "shoot", "gun": gun, "at": pos, "dir": dir, "lock": lock, "heavy": lvl})
		ev.append({"kind": "fx", "what": "beam", "at": pos, "gun": gun, "dir": dir})
		return true
	mag = maxi(0, mag - int(GUN_HEAVY[lvl].cost))
	hot = maxi(0, hot - 1)
	_gun_wait = Gear.GUNS[gun].wait * GUN_HEAVY_WAIT
	_go("shoot")
	_kicks = true
	ev.append({"kind": "shoot", "gun": gun, "at": pos, "dir": dir, "lock": lock, "heavy": lvl})
	ev.append({"kind": "fx", "what": "shoot", "at": pos + Vector2.from_angle(dir) * 0.8, "gun": gun, "dir": dir, "heavy": lvl})
	return true


# ---- an item's own attack (6.3) ----

## what: "light" or "heavy". False: no breath, no bullets, or it still rests
func _begin_own(id: String, what: String, input: Dictionary, ev: Array) -> bool:
	var d := Own.timing(id, what)
	if _own_rest.has(id + what):
		ev.append({"kind": "fx", "what": "not_ready", "at": pos, "left": _own_rest[id + what]})
		return false
	if d.has("sta"):
		if not _use_free(id) and not _pay(d.sta, ev):
			return false
		reload_left = 0.0
	else:
		if mag <= 0:
			if reload_left <= 0.0:
				ev.append({"kind": "fx", "what": "dry", "at": pos})
				_start_reload(input, ev)
			return false
		reload_left = 0.0
		_gun_wait = d.end
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	if aim.distance_to(pos) > 0.05:
		dir = (aim - pos).angle()
	own_id = id
	own_what = what
	_own = d
	_own_end = -1.0
	_own_held = 0.0
	_own_tick = 0.0
	_own_go_end = 0.0
	_lvl = level() if what == "heavy" else 0
	_shape = ""
	_rolled = 99.0
	combo = 0
	_go("own")
	ev.append({"kind": "fx", "what": "own", "id": id, "own": what, "at": pos})
	if _lvl > 0:
		ev.append({"kind": "fx", "what": "power", "at": pos, "lvl": _lvl})
	return true


func _own_say(step: String, input: Dictionary, ev: Array) -> void:
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir) * 5.0)
	var e := {"kind": "own", "id": own_id, "what": own_what, "at": pos, "dir": dir, "to": aim, "lvl": _lvl, "held": _own_held}
	if step != "":
		e.step = step
	elif _own_free:
		e.free = true
	ev.append(e)
	if not Own.is_gun(own_id) and step in ["", "tick"]:      # buildings of a company we have a feud with, as any blow does
		_struck = {}
		_wreck({"dmg": 1.0 if own_what == "light" else 2.0, "reach": Gear.WEAPONS[own_id].reach, "half": Gear.WEAPONS[own_id].half}, Gear.WEAPONS[own_id], own_what == "heavy", ev)


func _owning(dt: float, input: Dictionary, ev: Array) -> void:
	var d := _own
	if act_t < d.w:
		if _wants_out():                  # before it comes a roll or a guard still gets you out, and you keep your power
			_go("idle")
		return
	if not _done:
		_done = true
		if own_what == "heavy":
			built = 0.0
		_own_free = Own.magic(own_id) and _count_use(own_id)
		if d.has("cost"):
			mag = maxi(0, mag - (0 if _own_free else int(d.cost)))
			_gun_wait = float(d.wait) + d.end - d.w
		if d.has("cd"):
			_own_rest[own_id + own_what] = float(d.cd)
		if d.has("safe"):
			iframes = maxf(iframes, d.safe)
		_own_due = true
		var from := pos
		if d.has("dash"):
			var far: float = d.dash
			if d.get("leap", false):
				far = clampf(Vector2(input.get("aim", pos)).distance_to(pos), 0.5, far)
			_own_go = far / float(d.dash_t)
			_own_go_end = act_t + float(d.dash_t)
		if own_id == "stormorb" and own_what == "heavy":
			for z: Dictionary in _near_zones:
				if z.kind == "own" and z.id == "stormorb" and z.what == "orb" and int(z.cid) == pid and _open(Vector2(z.x, z.y)):
					pos = Vector2(z.x, z.y)
		elif own_id == "watch" and not _past.is_empty():
			var then: Array = _past[0]
			if _open(then[1]):
				pos = then[1]
			hp = maxf(hp, float(then[2]))
			_past.clear()
		elif d.has("warp"):
			var to: Vector2 = pos + (Vector2(input.get("aim", pos)) - pos).limit_length(d.warp)
			for i in 20:
				var q := pos.lerp(to, 1.0 - i * 0.05)
				if _open(q):
					pos = q
					break
		if from != pos:
			ev.append({"kind": "fx", "what": "blink", "from": from, "at": pos})
			var e := {"kind": "own", "id": own_id, "what": own_what, "at": from, "dir": dir, "to": pos, "lvl": _lvl, "held": 0.0}
			ev.append(e)
		else:
			_own_say("", input, ev)
	if d.has("hold") and _own_end < 0.0:
		_own_held += dt
		_own_tick -= dt
		var spent := false
		while d.has("tick") and _own_tick <= 0.0 and not spent:
			_own_tick += float(d.tick)
			if d.has("tick_sta"):
				stamina = maxf(0.0, stamina - float(d.tick_sta))
				_wait = REGEN_WAIT
				spent = stamina <= 0.0
			if d.has("tick_cost"):
				spent = mag <= 0
				mag = maxi(0, mag - int(d.tick_cost))
			if not spent:
				_own_due = _own_due or own_what == "light"
				_own_say("tick", input, ev)
		if spent or _own_held >= float(d.hold) or not input.get("heavy" if own_what == "heavy" else "attack", false) or _wants_out():
			_own_end = act_t
			if d.has("let"):
				_own_say("let", input, ev)
			if d.has("cost"):
				_gun_wait = float(d.wait)
		return
	if d.has("land") and _own_end < 0.0:
		if act_t < _own_go_end:
			return
		_own_end = act_t
		_own_say("land", input, ev)
	var since := act_t - (_own_end if _own_end >= 0.0 else float(d.w))
	if act_t < _own_go_end:
		return
	if since >= d.end - d.w or (since >= 0.14 and (_wants_out() or _flash_waits(input) or own_what == "light" and _breaks_off(input))):
		_next_blow = maxf(0.0, d.end - d.w - since)
		_go("idle")


## The host says something of ours hurt somebody (main passes it on): worth what one blow gives, once for each attack
func own_landed(n := 0.0) -> void:
	hit_landed()
	if _stats.leech > 0.0 and not down:
		heal(n * _stats.leech)
	if not _own_due or down:
		return
	_own_due = false
	var heavy := own_what == "heavy"
	mana = minf(max_mana, mana + mana_for(heavy, 1))
	_fill(FILL.hit * (2.0 if heavy else 1.0))
	if not heavy:
		_gain(POWER_GAIN)
	stacks += 1
	chain += 1
	_chain_left = CHAIN_TIME


## Where we were during the last seconds
func _remember(dt: float) -> void:
	if gun != "watch":
		return
	for p: Array in _past:
		p[0] += dt
	if _past.is_empty() or _past[-1][0] >= WATCH_STEP:
		_past.append([0.0, pos, hp])
	while _past.size() > 1 and _past[1][0] >= WATCH_BACK:
		_past.pop_front()


# ---- special moves (5.9) ----

## The move on what is in the hand right now (a Specials.MOVES id). The first moves when nothing was put on
func special() -> String:
	return Specials.on(_moves, gun if hand == "gun" and gun != "" else weapon)


## Flying slash and Sticky charge start here. Power is only spent when the move leaves the hand
func _begin_special(id: String, lvl: int, input: Dictionary, ev: Array) -> void:
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	if aim.distance_to(pos) > 0.05:
		dir = (aim - pos).angle()
	_lvl = lvl
	_shape = ""
	_rolled = 99.0
	reload_left = 0.0
	_go("slash" if id == "slash" else "toss")
	ev.append({"kind": "fx", "what": "swing", "at": pos})
	ev.append({"kind": "fx", "what": "power", "at": pos, "lvl": lvl})


func _special_out(input: Dictionary, ev: Array) -> void:
	var s: Dictionary = SP_ACTS[act]
	if act_t < s.w:
		if _wants_out():                  # a roll or a guard still gets you out, and you keep your power
			_go("idle")
		return
	if not _done:
		_done = true
		built = 0.0
		combo = 0
		_sp_due = true
		var e := {"kind": "move", "what": act, "lvl": _lvl, "dir": dir, "at": pos}
		if act == "toss":
			var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir) * STICK_LEN)
			e.to = pos + Vector2.from_angle(dir) * clampf(aim.distance_to(pos), 1.0, STICK_LEN)
		ev.append(e)
	if act_t >= s.end or (act_t >= s.w + 0.14 and (_wants_out() or _flash_waits(input))):
		_go("idle")


## The host says our Flying slash or Sticky charge hit somebody: worth what one heavy blow gives, once a move (main passes it on)
func special_landed() -> void:
	if not _sp_due or down:
		return
	_sp_due = false
	hit_landed()
	mana = minf(max_mana, mana + mana_for(true, 1))
	_fill(FILL.hit * float(SLASH_DMG[0]))
	stacks += 1
	chain += 1
	_chain_left = CHAIN_TIME


## A charge a leader threw lies there and bursts. Our own clock counts it down. A roll carries you through it; a guard does not hold it
func _stuck_hit(dt: float, zones: Array, ev: Array) -> void:
	var live := {}
	for z: Dictionary in zones:
		if z.kind != "stuck":
			continue
		var n := int(z.get("n", 0))
		live[n] = true
		if _stuck.has(n):
			_stuck[n][0] = minf(_stuck[n][0] - dt, z.left)
		else:
			_stuck[n] = [float(z.left), false, Vector2(z.x, z.y), float(z.r), float(z.dmg), int(z.get("fid", 0))]
	for n: int in _stuck.keys():
		var m: Array = _stuck[n]
		if not live.has(n):
			m[0] -= dt
		if not m[1] and m[0] <= 0.0:
			m[1] = true
			if iframes <= 0.0 and pos.distance_to(m[2]) <= m[3] + RADIUS:
				_incoming(m[2], {"dmg": m[4], "posture": 0.0, "red": true}, m[5], {}, ev)
				if down:
					return
		if m[1] and not live.has(n):
			_stuck.erase(n)


# ---- the Takeover ----

## The creature E would take over right now, or 0: one of TAKE_KINDS that has lost its balance, close by
func take_target() -> int:
	if down or act == "ride" or act == "ult" or act == "hurt" or act == "broken" or act in BUSY:
		return 0
	var best := 0
	var near := TAKE_REACH
	for fid: int in _foes:
		var f: Dictionary = _foes[fid]
		if f.act != "stagger" or not f.kind in TAKE_KINDS or Attacks.on_side(f, cid) or f.hp <= 0 or int(f.get("elite", 0)) >= 2:
			continue
		var d := pos.distance_to(Vector2(f.x, f.y)) - Attacks.radius_of(f)
		if d < near:
			near = d
			best = fid
	return best


func _use(ev: Array) -> void:
	var fid := take_target()
	if fid == 0:
		return
	ride = fid
	ride_move = Vector2.ZERO
	_ride_ok = false
	_ride_wait = 0.0
	_take()
	combo = 0
	reload_left = 0.0
	iframes = maxf(iframes, TAKE_WAIT)
	_go("ride")
	ev.append({"kind": "ride", "what": "start", "fid": fid})
	ev.append({"kind": "fx", "what": "takeover", "at": pos, "fid": fid})


## Inside the body: it walks where we walk and swings when we click. Nothing reaches us in there
func _riding(input: Dictionary, foes: Dictionary, ev: Array) -> void:
	iframes = maxf(iframes, 0.3)
	var f: Dictionary = foes.get(ride, {})
	var mine: bool = not f.is_empty() and int(f.get("rider", 0)) == pid and f.act != "dead" and f.hp > 0.0
	if mine:
		_ride_ok = true
		pos = Vector2(f.x, f.y)
	elif _ride_ok or act_t > TAKE_WAIT:
		_leap(ev, false)              # the body is gone, or the host said no
		return
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	if aim.distance_to(pos) > 0.05:
		dir = (aim - pos).angle()
	ride_move = (input.get("move", Vector2.ZERO) as Vector2).limit_length(1.0)
	if (input.get("use_hit", false) and act_t > 0.4) or act_t >= TAKE_TIME:
		_leap(ev, true)
		return
	if not mine or _ride_wait > 0.0 or f.act == "attack":
		return
	var what := ""
	if input.get("heavy_hit", false) or input.get("heavy", false):
		what = "heavy"
	elif input.get("attack_hit", false) or input.get("attack", false):
		what = "light"
	if what != "":
		_ride_wait = TAKE_AGAIN
		ev.append({"kind": "ride", "what": "attack", "fid": ride, "move": TAKE_MOVES[what], "dir": dir})


## Out of the body. blow: tell the host to burst it
func _leap(ev: Array, blow: bool) -> void:
	if blow:
		ev.append({"kind": "ride", "what": "end", "fid": ride})
	ev.append({"kind": "fx", "what": "leap", "at": pos})
	ride = 0
	ride_move = Vector2.ZERO
	iframes = maxf(iframes, TAKE_SAFE)
	_go("idle")


static func blood_price(id: String) -> float:
	return Gear.TUNE.blood + Gear.TUNE.blood_wait * Gear.GUNS[id].wait if Gear.GUNS.has(id) else 0.0


## Is an enemy that lost its balance in the line of fire?
func at_reeling(way: float) -> bool:
	for f: Dictionary in _foes.values():
		var to := Vector2(f.x, f.y) - pos
		if Attacks.FOES.get(f.kind, {}).get("boss", false) and _parried > Gear.TUNE.earned:
			continue
		if f.act == "stagger" and not Attacks.on_side(f, cid) and to.length() < Gear.GUNS[gun].range and absf(angle_difference(way, to.angle())) < 0.1 + atan2(Attacks.radius_of(f), to.length()):
			return true
	return false


## Four gun items: a parry or a roll fills the magazine at once, from the same stock a reload uses
func _top_up(input: Dictionary, ev: Array) -> void:
	var n := mini(mag_max - mag, int(input.get("ammo", 0)))
	if gun == "" or n <= 0:
		return
	mag += n
	reload_left = 0.0
	ev.append({"kind": "reload", "n": n, "gun": gun, "hot": false})
	ev.append({"kind": "fx", "what": "reloaded", "at": pos, "gun": gun})


func _start_reload(input: Dictionary, ev: Array) -> void:
	if gun == "" or reload_left > 0.0 or mag >= mag_max or int(input.get("ammo", 0)) <= 0:
		return
	reload_left = reload_time
	_jammed = false
	ev.append({"kind": "fx", "what": "reload", "at": pos, "gun": gun, "time": reload_time})


## Goes on while you move, roll or guard. An attack or a hit stops it
func _reload(dt: float, input: Dictionary, ev: Array) -> void:
	if input.get("reload_hit", false) and act != "ult" and act != "hurt" and act != "broken" and not SWINGS.has(act):
		if reload_left > 0.0 and traits.has("justintime") and not _jammed:
			var done := 1.0 - reload_left / reload_time
			if done >= Gear.TUNE.jit_from and done <= Gear.TUNE.jit_to:
				reload_left = dt * 0.5
				hot = mag_max
				_show("justintime", ev)
			else:
				_jammed = true
				reload_left += Gear.TUNE.jam
				ev.append({"kind": "fx", "what": "dry", "at": pos})
		_start_reload(input, ev)
	if reload_left <= 0.0:
		return
	reload_left -= dt
	if reload_left <= 0.0:
		reload_left = 0.0
		var n := mini(mag_max - mag, int(input.get("ammo", 0)))
		if n > 0:
			mag += n
			ev.append({"kind": "reload", "n": n, "gun": gun, "hot": hot > 0})
			ev.append({"kind": "fx", "what": "reloaded", "at": pos, "gun": gun})


# ---- spells ----

func _cast(id: String, input: Dictionary, ev: Array) -> void:
	var to: Vector2 = input.get("aim", pos + Vector2.from_angle(dir) * 3.0)
	match id:
		"blink":
			var move: Vector2 = input.get("move", Vector2.ZERO)
			var way := move.normalized() if move.length() > 0.2 else Vector2.from_angle(dir)
			var from := pos
			for i in 20:
				var q := (pos + way * (BLINK - i * 0.25)).clamp(Vector2.ONE * 0.5, Vector2(Defs.MAP) * Defs.CELL - Vector2.ONE * 0.5)
				if _open(q):
					pos = q
					break
			if pos.distance_to(from) < 0.2:
				mana = minf(max_mana, mana + Gear.mana_cost(skills, "blink"))
				ev.append({"kind": "fx", "what": "no_room", "at": pos})
				return
			iframes = maxf(iframes, 0.3)
			ev.append({"kind": "fx", "what": "blink", "from": from, "at": pos})
			to = pos
		"bull":
			bull = Arsenal.Spells.T.bull_time
		"ward":
			shield = WARD
			_shield_left = WARD_TIME
			ev.append({"kind": "fx", "what": "ward", "at": pos})
	ev.append({"kind": "cast", "spell": id, "at": pos, "dir": dir, "to": to})


func _open(p: Vector2) -> bool:
	if not _blocked.is_valid():
		return true
	for q: Vector2 in [Vector2.ZERO, Vector2(RADIUS, 0), Vector2(-RADIUS, 0), Vector2(0, RADIUS), Vector2(0, -RADIUS)]:
		if _blocked.call(p + q):
			return false
	return true


# ---- the ultimate ----

## The locked enemy, or else the nearest one
func ult_target() -> int:
	var best := 0
	var near := Ult.REACH
	for fid: int in _foes:
		var f: Dictionary = _foes[fid]
		if f.get("cid", 0) != 0 or f.act == "dead" or f.hp <= 0:
			continue
		var d := pos.distance_to(Vector2(f.x, f.y)) - Attacks.radius_of(f)
		if fid == lock and d < Ult.REACH + 4.0:
			return fid
		if d < near:
			near = d
			best = fid
	return best


func _begin_ult(input: Dictionary, ev: Array) -> bool:
	if can_join() != 0:                   # 6.4: a friend has just fired theirs: the two become one
		join_left = 0.0
		ult = 0.0
		reload_left = 0.0
		combo = 0
		iframes = maxf(iframes, 0.25)
		_go("merge")
		ev.append({"kind": "move", "what": "merge"})
		ev.append({"kind": "fx", "what": "merge", "at": pos})
		return true
	if klass != "":                       # a class has an ultimate of its own, and it needs no target
		return _begin_klass(input, ev)
	var fid := ult_target()
	if ult < 100.0 or fid == 0:
		ev.append({"kind": "fx", "what": "no_target", "at": pos})
		return false
	ult = 0.0
	reload_left = 0.0
	_loose = 0.0
	combo = 0
	stage = Ult.make(weapon, randi() % 1000000, fid)
	iframes = maxf(iframes, 0.25)
	_go("ult")
	ev.append({"kind": "ult", "what": "start", "fid": fid, "grade": 0, "n": 0})
	return true


func _perform(dt: float, input: Dictionary, ev: Array) -> void:
	iframes = maxf(iframes, 0.25)
	stage.t += dt
	var f: Dictionary = _foes.get(stage.fid, {})
	if not stage.done:
		var gone: bool = f.is_empty() or f.act == "dead" or f.hp <= 0
		# a guest hears from the host a moment later, so give it time to take hold
		_loose = 0.0 if not gone and f.act == "held" else _loose + dt
		if gone or _loose > 0.8:
			_end_ult(ev)
			return
	if input.get("tap") is Vector2:
		var grade := Ult.tap(stage, input.tap)
		if grade >= 0:
			_beat(grade, ev)
	var left := 0
	for note: Dictionary in stage.notes:
		if note.got == -1 and stage.t > note.at + Ult.GOOD:
			note.got = 0
			_beat(0, ev)
		left += 1 if note.got == -1 else 0
	if left == 0 and not stage.done and stage.t >= stage.notes[-1].at + 0.4:
		stage.done = true
		var hits := _hits()
		ev.append({"kind": "ult", "what": "finish", "fid": stage.fid, "grade": 2 if hits[1] == stage.notes.size() else (1 if hits[0] * 2 >= stage.notes.size() else 0), "n": hits[0]})
	if stage.t >= stage.dur:
		stage = {}
		iframes = 0.6
		_go("idle")


func _hits() -> Array:                # [hit, of which perfect]
	var out := [0, 0]
	for note: Dictionary in stage.notes:
		out[0] += 1 if note.got > 0 else 0
		out[1] += 1 if note.got == 2 else 0
	return out


func _beat(grade: int, ev: Array) -> void:
	stage.combo = stage.combo + 1 if grade > 0 else 0
	if grade > 0 and traits.has("theatrical"):
		heal(Gear.TUNE.theatre / stage.notes.size())
	ev.append({"kind": "ult", "what": "beat", "fid": stage.fid, "grade": grade, "n": stage.combo})


## It died or got away: stop, and keep some of the charge for the beats you never got to play
func _end_ult(ev: Array) -> void:
	var left := 0
	for note: Dictionary in stage.notes:
		left += 1 if note.got == -1 else 0
	ult = minf(60.0, 100.0 * left / stage.notes.size())
	ev.append({"kind": "ult", "what": "finish", "fid": stage.fid, "grade": 0, "n": _hits()[0], "cut": true})
	stage = {}
	iframes = 0.6
	_go("idle")


# ---- drawn attacks (5.6) ----

## Where the mouse is on the ground, never further than DRAW_FAR from us
func _mouse(input: Dictionary, far := DRAW_FAR) -> Vector2:
	var m: Vector2 = input.get("mouse", input.get("aim", pos + Vector2.from_angle(dir)))
	return pos + (m - pos).limit_length(far)


## Alone the world is slow while we draw, so our own clock is counted up to match real seconds
func _real_k(input: Dictionary, what: String) -> float:
	return float(slow_time(what, input.get("solo", false))[0])


func _begin_draw(input: Dictionary, ev: Array) -> void:
	path.clear()
	marks.clear()
	_path_len = 0.0
	_mark_on = 0
	path.append(_mouse(input) if klass in DRAWS_AWAY else pos)
	reload_left = 0.0
	combo = 0
	_go("draw")
	ev.append({"kind": "fx", "what": "draw", "at": pos, "klass": klass})


## Adds the mouse to the line. most: metres of line allowed
func _trace(m: Vector2, most: float) -> void:
	var last := path[path.size() - 1]
	var d := last.distance_to(m)
	if d < DRAW_STEP or _path_len >= most or path.size() >= DRAW_PTS:
		return
	if _path_len + d > most:
		d = most - _path_len
		m = last.move_toward(m, d)
	path.append(m)
	_path_len += d


func _drawing(input: Dictionary, ev: Array) -> void:
	if _wants_out():
		_drop_draw(ev)
		return
	var k := _real_k(input, "draw")
	var m := _mouse(input)
	if klass == "gun":
		_mark_under(m, ev)
	else:
		_trace(m, DRAW_LEN)
	if input.get("draw", false) and act_t < DRAW_TIME * k:
		return
	if act_t < DRAW_MIN * k or (klass == "gun" and marks.is_empty()):
		_drop_draw(ev)
		return
	ult = maxf(0.0, ult - DRAW_COST)
	match klass:
		"blade", "medic":
			path[0] = pos
			if _path_len < DASH_LEAST or path.size() < 2:
				var way := (m - pos).normalized() if m.distance_to(pos) > 0.3 else Vector2.from_angle(dir)
				path.resize(2)
				path[1] = pos + way * DASH_LEAST
			_path_len = _measure()
			_dash_d = 0.0
			iframes = maxf(iframes, 0.15)
			_go("dash")
			ev.append({"kind": "move", "what": "dash" if klass == "blade" else "rounds", "pts": path.duplicate()})
		"gun":
			_volley_i = -1
			_go("volley")
			ev.append({"kind": "move", "what": "volley", "fids": Array(marks), "gun": gun})
		_:
			_go("lob")
			ev.append({"kind": "move", "what": {"engineer": "wire", "mage": "spines"}.get(klass, "trail"), "pts": path.duplicate()})
	ev.append({"kind": "fx", "what": "draw_end", "at": pos, "klass": klass, "done": true})


## Let go too soon, rolled away, or nothing marked: nothing is spent
func _drop_draw(ev: Array) -> void:
	path.clear()
	marks.clear()
	_go("idle")
	ev.append({"kind": "fx", "what": "draw_end", "at": pos, "klass": klass, "done": false})


func _measure() -> float:
	var n := 0.0
	for i in range(1, path.size()):
		n += path[i - 1].distance_to(path[i])
	return n


## The Gunner's mouse over a creature marks it. To mark it again the mouse must leave it first
func _mark_under(m: Vector2, ev: Array) -> void:
	var best := 0
	var near := INF
	for fid: int in _foes:
		var f: Dictionary = _foes[fid]
		if Attacks.on_side(f, cid) or f.act == "dead" or f.hp <= 0:
			continue
		var d := m.distance_to(Vector2(f.x, f.y)) - Attacks.radius_of(f)
		if d <= MARK_R and d < near:
			near = d
			best = fid
	if best == _mark_on:
		return
	_mark_on = best
	if best == 0 or marks.size() >= MARK_MOST or marks.count(best) >= MARK_SAME:
		return
	marks.append(best)
	ev.append({"kind": "fx", "what": "marked", "at": Vector2(_foes[best].x, _foes[best].y), "fid": best, "n": marks.size()})


## Along the drawn line. Nothing stops us but rock, and nothing hurts us on the way
func _dashing(dt: float) -> void:
	iframes = maxf(iframes, 0.12)
	_dash_d += DASH_SPEED * dt
	var left := minf(_dash_d, _path_len)
	var to := path[path.size() - 1]
	for i in range(1, path.size()):
		var d := path[i - 1].distance_to(path[i])
		if left <= d and d > 0.0:
			to = path[i - 1].lerp(path[i], left / d)
			dir = (path[i] - path[i - 1]).angle()
			break
		left -= d
	var wall: bool = _blocked.is_valid() and _blocked.call(to) and not _blocked.call(pos)
	if not wall:
		pos = to
	if wall or _dash_d >= _path_len:
		_rolled = 0.0                     # a click right out of it is a Rush
		iframes = maxf(iframes, DASH_SAFE)
		_go("idle")


## Faces each mark as its shot goes. The host does the shooting
func _volley(ev: Array) -> void:
	var n := marks.size()
	var i := mini(n - 1, int(act_t / MARK_GAP))
	if i != _volley_i and i >= 0:
		_volley_i = i
		var f: Dictionary = _foes.get(marks[i], {})
		if not f.is_empty():
			dir = (Vector2(f.x, f.y) - pos).angle()
		ev.append({"kind": "fx", "what": "shoot", "at": pos + Vector2.from_angle(dir) * 0.8, "gun": gun if gun != "" else "pistol", "dir": dir})
	if act_t >= n * MARK_GAP + 0.12:
		_go("idle")


# ---- the flash ----

## Does the flash exist in this game? Only where players share one company
func flash_can() -> bool:
	return String(_state.get("mode", "")) == FLASH_MODE


## A perfect parry, a roll through a blow or a kill: the next click may carry us to an enemy. A new reason starts the time again, it never adds a second flash
func _flash_open(by: String, ev: Array) -> void:
	if not flash_can() or down or ride != 0 or act == "cuts" or act == "sheathe":
		return
	if not (by == "kill" and flash_left > 0.0 and flash_by in FLASH_BOSS):
		flash_by = by                     # a kill never takes away what a parry or a roll opened
	flash_left = FLASH_WINDOW
	ev.append({"kind": "fx", "what": "flash_open", "at": pos, "by": by})


## A blow that would have hit went through our roll. Once for each blow; the host is told, because it cannot see it
func _slip(by: int, extra: Dictionary, ev: Array) -> void:
	if not flash_can():
		return
	var key: Variant = "s%d" % int(extra.shot) if extra.has("shot") else by
	var n := int(extra.get("seq", 0))
	if _slipped.has(key) and int(_slipped[key]) == n:
		return
	if _slipped.size() > 40:
		_slipped.clear()
	_slipped[key] = n
	var e := {"kind": "move", "what": "slip", "fid": by}
	e.merge(extra)
	ev.append(e)
	_flash_open("roll", ev)


## Who a click would flash to, and where we would land: [fid, spot], or [0, Vector2.INF].
## The enemy under the mouse, or else the one nearest the way we aim, no further than FLASH_REACH and with a clear straight walk to the landing.
## gunner: the Gunner's flash, away from that enemy. Only a Gunner has it, and only with the gun in the hand
func _flash_plan(aim: Vector2, gunner: bool) -> Array:
	var none := [0, Vector2.INF]
	if flash_left <= 0.0 or not flash_can() or (gunner and (klass != "gun" or gun == "")):
		return none
	var look := aim - pos
	var best := 0
	var best_n := 1e9
	for fid: int in _foes:
		var f: Dictionary = _foes[fid]
		if Attacks.on_side(f, cid) or f.hp <= 0 or f.act == "dead" or f.act == "sleep" or f.has("back") or f.has("rider"):
			continue
		if Attacks.FOES.get(f.kind, {}).get("boss", false) and not flash_by in FLASH_BOSS:
			continue
		var at := Vector2(f.x, f.y)
		var rad := Attacks.radius_of(f)
		if pos.distance_to(at) - rad > FLASH_REACH:
			continue
		var n := aim.distance_to(at) - rad
		if n > FLASH_AIM:
			var off := absf(angle_difference(look.angle(), (at - pos).angle())) if look.length() > 0.05 and at.distance_to(pos) > 0.05 else 9.0
			if off > FLASH_CONE:
				continue
			n = FLASH_AIM + off * 8.0
		if n < best_n and _flash_spot(f, gunner) != Vector2.INF:
			best = fid
			best_n = n
	return [best, _flash_spot(_foes[best], gunner)] if best != 0 else none


## Where a flash to this enemy ends: just past it, or in front of it when there is no room behind. The Gunner's ends away from it.
## Vector2.INF when the straight way there is not open ground: no flash through a building, up a cliff, or to somebody we could not walk to
func _flash_spot(f: Dictionary, gunner: bool) -> Vector2:
	var at := Vector2(f.x, f.y)
	var way := (at - pos).normalized() if at.distance_to(pos) > 0.05 else Vector2.from_angle(dir)
	var room := Attacks.radius_of(f) + RADIUS + FLASH_GAP
	if gunner:
		var most := minf(FLASH_BACK, FLASH_BACK_FAR - pos.distance_to(at))
		var to := pos
		var d := 0.5
		while d <= most + 0.001 and _open(pos - way * d):
			to = pos - way * d
			d += 0.5
		return to if to.distance_to(pos) >= FLASH_BACK_LEAST else Vector2.INF
	for to: Vector2 in [at + way * room, at - way * room]:
		if (to - pos).dot(way) < 0.0:
			to = pos                      # we already stand closer than that
		if _open(to) and _clear(pos, to):
			return to
	return Vector2.INF


## A flash with a shot is the Gunner's: a hop back. 6.2: the others whose main weapon shoots go in and strike, whatever is in the hand
func _hops(shot: bool) -> bool:
	return shot and (klass == "gun" or Gear.main_hand(klass) != "gun")


## A click or a shot is remembered, the flash is open and somebody is in reach: a swing or a roll may end early for it
func _flash_waits(input: Dictionary) -> bool:
	if flash_left <= 0.0 or _buf_left <= 0.0 or _buf_hold or not (_buf == "attack" or _buf == "shoot"):
		return false
	return int(_flash_plan(input.get("aim", pos + Vector2.from_angle(dir)), _hops(_buf == "shoot"))[0]) != 0


## The click in the window. False when nobody is in reach: then it is a normal swing, counter or shot
func _begin_flash(input: Dictionary, shot: bool, ev: Array) -> bool:
	shot = _hops(shot)
	var plan := _flash_plan(input.get("aim", pos + Vector2.from_angle(dir)), shot)
	var fid := int(plan[0])
	if fid == 0:
		return false
	_take()
	var f: Dictionary = _foes[fid]
	flash_left = 0.0                      # one flash each
	flash_fid = 0
	_flash_from = pos
	_flash_to = plan[1]
	_flash_on = fid
	_flash_gun = shot
	combo = 0
	_combo_left = 0.0
	_lvl = 0
	_shape = ""
	_rolled = 99.0
	if Vector2(f.x, f.y).distance_to(pos) > 0.05:
		dir = (Vector2(f.x, f.y) - pos).angle()
	if not shot:
		reload_left = 0.0
	iframes = maxf(iframes, FLASH_TIME)   # untouchable on the way, and no longer
	_go("flash")
	ev.append({"kind": "move", "what": "flash", "fid": fid, "at": pos, "to": _flash_to, "gun": shot})
	ev.append({"kind": "fx", "what": "flash", "at": pos, "to": _flash_to, "fid": fid, "gun": shot})
	return true


## On the way, then the strike. The host deals it (Moves): here is only what the fighter itself gains
func _flashing(input: Dictionary, ev: Array) -> void:
	if act_t < FLASH_TIME:
		pos = _flash_from.lerp(_flash_to, act_t / FLASH_TIME)
		return
	if not _done:
		_done = true
		pos = _flash_to
		var f: Dictionary = _foes.get(_flash_on, {})
		var there: bool = not f.is_empty() and f.act != "dead" and f.hp > 0
		if there and Vector2(f.x, f.y).distance_to(pos) > 0.05:
			dir = (Vector2(f.x, f.y) - pos).angle()
		if _flash_gun:
			_gun_wait = Gear.GUNS[gun].wait
			_go("shoot")
			ev.append({"kind": "fx", "what": "shoot", "at": pos + Vector2.from_angle(dir) * 0.8, "gun": gun, "dir": dir})
			return
		_parried = maxf(_parried, COUNTER_TIME)      # it stood in for the Counter
		if there:
			hit_landed()
			_gain(POWER_GAIN)
			mana = minf(max_mana, mana + MANA_HIT)
			_fill(FILL.hit * FLASH_DMG)
			stacks += 1
			chain += 1
			_chain_left = CHAIN_TIME
		ev.append({"kind": "fx", "what": "flash_cut", "at": pos, "fid": _flash_on, "hit": there})
	if act_t >= FLASH_END or (act_t >= FLASH_TIME + 0.06 and (_wants_out() or _flash_waits(input))):
		_go("idle")


# ---- Throw it back ----

## Every caught shot flies where we aim
func _throw(input: Dictionary, ev: Array) -> void:
	var aim: Vector2 = input.get("aim", pos + Vector2.from_angle(dir))
	var way := (aim - pos).angle() if aim.distance_to(pos) > 0.05 else dir
	ev.append({"kind": "move", "what": "throw", "dir": way, "n": caught})
	ev.append({"kind": "fx", "what": "throw", "at": pos, "dir": way, "n": caught})
	caught = 0


# ---- the ultimates of the three classes ----

func _begin_klass(input: Dictionary, ev: Array) -> bool:
	ult = 0.0
	reload_left = 0.0
	combo = 0
	iframes = maxf(iframes, 0.25)
	match klass:
		"blade":
			_cut_t = CUTS_FIRST
			_cut_n = 0
			_cut_last = 0
			_cut_mouse = _mouse(input)
			_go("cuts")
			ev.append({"kind": "move", "what": "cuts"})
		"gun":
			_tick = 0.0
			_go("storm")
			ev.append({"kind": "move", "what": "storm"})
		"engineer":
			_go("lob")
			ev.append({"kind": "move", "what": "mech", "to": _mouse(input, MECH_FAR)})
		"medic":
			_go("lob")
			ev.append({"kind": "move", "what": "nobody"})
		_:
			path.clear()
			path.append(_mouse(input, CARPET_FAR))
			_path_len = 0.0
			_go("call")
	ev.append({"kind": "fx", "what": "ult_go", "at": pos, "klass": klass})
	return true


## Thousand Cuts: gone from sight, from one to the next, the way the mouse is flicked
func _cutting(dt: float, input: Dictionary, ev: Array) -> void:
	iframes = maxf(iframes, 0.3)
	if act_t >= CUTS_TIME:
		_go("sheathe")
		return
	_cut_t -= dt
	if _cut_t > 0.0:
		return
	_cut_t += CUTS_GAP
	var m := _mouse(input)
	var fid := _cut_pick(m)
	if fid == 0:
		return
	_cut_mouse = m
	_cut_last = fid
	_cut_n += 1
	var f: Dictionary = _foes[fid]
	var there := Vector2(f.x, f.y)
	var from := pos
	var way := (there - from).normalized() if there.distance_to(from) > 0.1 else Vector2.from_angle(dir)
	var to := there + way * (Attacks.radius_of(f) + CUTS_PAST)
	if _blocked.is_valid() and _blocked.call(to):
		to = there - way * (Attacks.radius_of(f) + CUTS_PAST)
		if _blocked.call(to):
			to = from
	pos = to
	dir = (there - pos).angle() if there.distance_to(pos) > 0.05 else dir
	ev.append({"kind": "move", "what": "cut", "fid": fid})
	ev.append({"kind": "fx", "what": "cut", "from": from, "at": there, "to": pos, "n": _cut_n})


## The next one to cut: where the mouse was flicked, else the nearest, and rather not the same one twice
func _cut_pick(m: Vector2) -> int:
	var flick := m - _cut_mouse
	var aimed := flick.length() >= CUTS_FLICK
	var best := 0
	var least := INF
	for fid: int in _foes:
		var f: Dictionary = _foes[fid]
		if Attacks.on_side(f, cid) or f.act == "dead" or f.act == "sleep" or f.hp <= 0:
			continue
		var to := Vector2(f.x, f.y) - pos
		var d := to.length() - Attacks.radius_of(f)
		if d > CUTS_REACH:
			continue
		var score := d
		if aimed and fid != _cut_last:
			var off := absf(angle_difference(flick.angle(), to.angle()))
			score = off * 4.0 + d * 0.1 - 30.0 if off <= CUTS_CONE else d
		if fid == _cut_last:
			score += 60.0
		if score < least:
			least = score
			best = fid
	return best


## One click sheathes the sword and every cut bursts. The nearer to SHEATHE_AT, the harder
func _sheathing(input: Dictionary, ev: Array) -> void:
	iframes = maxf(iframes, 0.3)
	if _done:
		if act_t >= _sheathed + SHEATHE_END:
			iframes = maxf(iframes, 0.6)
			_go("idle")
		return
	var grade := -1
	if input.get("attack_hit", false) or input.get("ult_hit", false):
		var off := absf(act_t - SHEATHE_AT)
		grade = 3 if off <= SHEATHE_PERFECT else (2 if off <= SHEATHE_GOOD else 1)
	elif act_t >= SHEATHE_WINDOW:
		grade = 0
	if grade < 0:
		return
	_done = true
	_sheathed = act_t
	if _cut_n == 0:
		ult = CUTS_BACK                   # there was nothing to cut: most of the meter stays
	ev.append({"kind": "move", "what": "sheathe", "grade": grade, "n": _cut_n})
	ev.append({"kind": "fx", "what": "sheathe", "at": pos, "grade": grade, "n": _cut_n})


## Bullet Storm: it fires where we aim for as long as it lasts. Nothing to hold, nothing to reload
func _storming(dt: float, ev: Array) -> void:
	iframes = maxf(iframes, 0.3)
	_tick -= dt
	if _tick <= 0.0 and act_t < STORM_TIME:
		_tick += STORM_TICK
		ev.append({"kind": "move", "what": "spray", "at": pos, "dir": dir})
	if act_t >= STORM_TIME + 0.1:
		iframes = maxf(iframes, 0.4)
		_go("idle")


## Carpet Bomb: the mouse draws the bomber's path. A click, or the end of the time, sends it
func _calling(input: Dictionary, ev: Array) -> void:
	iframes = maxf(iframes, 0.25)
	var k := _real_k(input, "call")
	var m := _mouse(input, CARPET_FAR)
	_trace(m, CARPET_LEN)
	if act_t < CARPET_DRAW * k and not (input.get("attack_hit", false) and act_t > 0.15 * k):
		return
	if _path_len < CARPET_LEAST:
		var way := (m - pos).normalized() if m.distance_to(pos) > 0.3 else Vector2.from_angle(dir)
		path.resize(2)
		path[0] = pos + way * 2.0
		path[1] = pos + way * (2.0 + CARPET_STRAIGHT)
	_go("idle")
	if klass == "mage":
		ev.append({"kind": "move", "what": "dragon", "pts": path.duplicate()})
		return
	_carpet_left = CARPET_CLICK
	ev.append({"kind": "move", "what": "carpet", "pts": path.duplicate()})
	ev.append({"kind": "fx", "what": "carpet", "at": pos})


# ---- what hits you ----

## Keeps its own clock for every attack, so sparse updates from the host don't make hits early or late
func _foes_hit(dt: float, foes: Dictionary, ev: Array) -> void:
	for fid: int in _seen.keys():
		if not foes.has(fid):
			_seen.erase(fid)
	for fid: int in _dead.keys():
		if not foes.has(fid):
			_dead.erase(fid)
	for fid: int in foes:
		var f: Dictionary = foes[fid]
		if f.act == "dead" and not _dead.has(fid):
			_dead[fid] = true
			if f.get("cid", 0) == 0 and f.get("dealt", {}).get(pid, 0.0) > 0.0:
				_fill(FILL.kill)
			if int(f.get("slain", 0)) == pid and pid != 0:
				_flash_open("kill", ev)       # the host says the kill was ours: the next one is a click away
		if f.act != "attack" or Attacks.on_side(f, cid) or f.atk.is_empty() or (f.atk.dmg <= 0 and not f.atk.has("shots")):
			_seen.erase(fid)
			continue
		var atk: Dictionary = f.atk
		var m: Array = _seen.get(fid, [])
		var before := -1.0
		if m.is_empty() or m[0] != atk.seq:
			m = [atk.seq, f.act_t, false, f.act_t]
			_seen[fid] = m
		else:
			before = m[1]
			# news from the host can only push the clock on, never hold it back, or cues and hits would drift apart
			m[1] = maxf(minf(before + dt * (Attacks.SLOW if f.get("slow", 0.0) > 0.0 else 1.0), f.act_t + 0.25), before)
			if f.act_t != m[3]:
				m[3] = f.act_t
				m[1] = maxf(f.act_t, m[1])
		if m[2] or atk.dmg <= 0:
			continue
		var t: float = m[1]
		var last: float = atk.windup + atk.active
		if t < atk.windup or (t > last and (before < 0.0 or before >= atk.windup)):
			continue
		var now := atk
		if f.act_t < atk.windup and atk.has("lunge"):
			# our clock is ahead of the host's last word, which still has it in the middle of its lunge
			now = atk.duplicate()
			now.merge(Attacks.forecast(atk, f, _me(atk), RADIUS), true)
		if Attacks.hits(now, f, pos, RADIUS, minf(t, last)):
			var safe := iframes > 0.0
			# a ring that meets you in a roll has gone by, even if you roll along with it
			m[2] = _incoming(Vector2(f.x, f.y), atk, fid, {"seq": atk.seq}, ev) or (safe and atk.shape == "ring")
			if down:
				return


func _shots_hit(dt: float, shots: Array, ev: Array) -> void:
	var live := {}
	for s: Dictionary in shots:
		if s.get("cid", 0) != 0 or int(s.get("from", 0)) == cid:
			continue
		var id: int = s.id
		live[id] = true
		var said := Vector2(s.x, s.y)
		var k: Dictionary = Attacks.SHOTS.get(s.kind, Attacks.SHOTS.spit)
		var m: Array = _shots.get(id, [])
		if m.is_empty():
			m = [said, said, false, s]
			_shots[id] = m
			m[3] = s
			continue                  # it only just appeared: seen for at least a moment before it can hit
		m[3] = s
		var from: Vector2 = m[0]
		var way := Vector2.from_angle(s.dir)
		m[0] = from + way * k.spd * dt
		if m[1] != said:
			m[1] = said
			if (said - m[0]).dot(way) > 0.0:
				m[0] = said
		if m[2]:
			continue
		var near := Geometry2D.get_closest_point_to_segment(pos, from, m[0])
		if near.distance_to(pos) <= RADIUS + k.rad:
			m[2] = _incoming(pos - way, {"dmg": k.dmg, "posture": k.posture, "red": false}, s.get("fid", 0), {"shot": id, "dir": dir}, ev)
			if down:
				return
	for id: int in _shots.keys():
		if not live.has(id):
			_shots.erase(id)


## Returns false when the hit passed through a roll, so a long one can still catch you after it
func _incoming(from: Vector2, atk: Dictionary, by: int, extra: Dictionary, ev: Array) -> bool:
	if iframes > 0.0:
		if act == "roll" and traits.has("reciprocal"):
			_dodged = Gear.TUNE.dodge_time
		if act == "roll":
			stamina = minf(max_stamina, stamina + _stats.slip)
			_slip(by, extra, ev)
		return false
	if act == "swing3" and weapon == "sabre" and act_t < _swing().w + _swing().a + 0.05 and not atk.red and absf(angle_difference(dir, (from - pos).angle())) <= FRONT:
		ev.append({"kind": "fx", "what": "clash", "at": pos + Vector2.from_angle(dir) * 0.7})      # 6.3: its last cut turns a blow aside
		var turned := {"kind": "parry", "fid": by, "perfect": false}
		turned.merge(extra)
		ev.append(turned)
		return true
	var front := from.distance_to(pos) < 0.05 or absf(angle_difference(dir, (from - pos).angle())) <= FRONT
	if (act == "guard" or act == "parry") and front and not atk.red:
		if guard_t <= _window(_spam):
			stamina = minf(max_stamina, stamina + 22.0 + float(perks.get("parry_sta", 0.0)))
			mana = minf(max_mana, mana + MANA_PARRY + _stats.parry_mana)
			if _stats.parry_heal > 0.0:
				heal(_stats.parry_heal)
			_spam = 0
			_press = 99.0             # a clean parry never counts as spam
			_since_press = 99.0
			_riposte = RIPOSTE_TIME
			_parried = 0.0
			var perfect := guard_t <= _lim * PERFECT_PART
			if perfect:
				built = minf(POWER_MAX, built + POWER_PARRY)      # a perfect parry is worth a whole level
			_built_left = maxf(_built_left, POWER_HOLD)
			_fill((FILL.perfect * (EDGE_FILL if weapon == "edge" else 1.0)) if perfect else FILL.parry)
			if perfect and traits.has("vampiric"):
				heal(Gear.TUNE.vampiric)
				_show("vampiric", ev)
			if perfect and traits.has("fasttracked"):
				_fast = Gear.TUNE.fast_time
				_show("fasttracked", ev)
			if traits.has("rearming") and gun != "" and mag < mag_max:
				mag += 1
			if perks.quick:
				_top_up(_last_input, ev)
			_go("parry")
			if extra.has("shot") and caught < CATCH_MOST:
				caught += 1                   # it hangs beside us until the next click throws it back
				_caught_left = CATCH_HOLD
			var e := {"kind": "parry", "fid": by, "perfect": perfect}
			e.merge(extra)
			ev.append(e)
			ev.append({"kind": "fx", "what": "clash", "at": pos + Vector2.from_angle(dir) * 0.7})
			if perfect:
				ev.append({"kind": "fx", "what": "perfect", "at": pos + Vector2.from_angle(dir) * 0.7})
				_flash_open("parry", ev)
			return true
		_timing(ev)
		stamina = maxf(0.0, stamina - atk.posture)
		_wait = REGEN_WAIT
		_harm(atk.dmg * CHIP * (1.0 - Defs.ARMOR[armor].guard), by, extra, ev)
		if down:
			return true
		if stamina <= 0.0:
			_stun = BROKEN_TIME
			_go("broken")
			ev.append({"kind": "fx", "what": "broken", "at": pos})
		else:
			ev.append({"kind": "fx", "what": "block", "at": pos + Vector2.from_angle(dir) * 0.6})
		return true
	if not atk.red:
		_timing(ev)
	if _harm(atk.dmg * (1.0 - Defs.ARMOR[armor].guard), by, extra, ev) <= 0.0:
		return true                   # the ward took all of it
	reload_left = 0.0
	ev.append({"kind": "fx", "what": "hurt", "at": pos})
	built = maxf(0.0, built - POWER_HURT)
	if not down:
		_stun = atk.get("stun", HURT_TIME)
		_yank = from + (pos - from).normalized() * 2.3 if atk.get("drag", false) and from.distance_to(pos) > 2.6 else Vector2.INF
		iframes = maxf(iframes, _stun)
		combo = 0
		_take()
		_go("hurt")
	return true


## A parryable hit got through. Was the guard early? If not, a press just after this was late
func _timing(ev: Array) -> void:
	var by := _since_press - _lim
	if by > 0.0 and by <= NEAR_MISS:
		ev.append({"kind": "fx", "what": "early", "at": pos, "by": by})
		_since_press = 99.0
	elif by > 0.0:
		_since_hit = 0.0


func _harm(n: float, by: int, extra: Dictionary, ev: Array) -> float:
	n *= easing.hurt * maxf(0.2, 1.0 + _stats.get("hurt", 0.0))
	if Own.on(_foes.get(by, {}), "bonesaw") > 50.0:
		n *= Own.T.limb                   # the Medic took a limb of it
	if (act == "draw" or act == "call") and not _last_input.get("solo", false):
		n *= DRAW_GUARD                   # with friends nothing slows for you, so you draw behind a shield
	if _less_left > 0.0:
		n *= 1.0 - _less
	if plates > 0 and n > 0.0:
		plates -= 1
		ev.append({"kind": "fx", "what": "ward", "at": pos, "n": n})
		n = 0.0
	if shield > 0.0 and n > 0.0:
		var soak := minf(shield, n)
		shield -= soak
		n -= soak
		ev.append({"kind": "fx", "what": "ward", "at": pos, "n": soak})
	if traits.has("leveraged"):
		n *= 1.0 + Gear.TUNE.debt_hurt
	if n > 0.0:
		stacks = 0
		if act != "guard":            # a block keeps the chain
			chain = 0
		if traits.has("clawback"):
			_claw = _claw + minf(n, hp) * Gear.TUNE.claw
			_claw_left = Gear.TUNE.claw_time
	if n >= hp and insured and traits.has("insured") and not down:
		insured = false
		_claw = 0.0                   # one policy at a time
		n = maxf(0.0, hp - 1.0)
		iframes = maxf(iframes, 1.5)
		_show("insured", ev)
	if saved > 0.0 and n >= hp:
		n = maxf(0.0, hp - 1.0)
	if n >= hp and _stats.wind > 0.0 and _wind <= 0.0 and not down:
		_wind = SkillTree.WIND_WAIT
		hp = minf(max_hp, SkillTree.WIND_HP)
		n = 0.0
		iframes = maxf(iframes, 1.5)
		ev.append({"kind": "fx", "what": "flask", "at": pos})
	hp = maxf(0.0, hp - n)
	var e := {"kind": "hurt", "by": by, "n": n}
	e.merge(extra)
	ev.append(e)
	if hp <= 0.0:
		down = true
		_go("down")
		stage = {}
		caught = 0
		_carpet_left = 0.0
		flash_left = 0.0
		reload_left = 0.0
		ev.append({"kind": "down"})
	return n


func _zones(dt: float, zones: Array, ev: Array) -> void:
	var fire := false
	for z: Dictionary in zones:
		if Vector2(z.x, z.y).distance_to(pos) > z.r + RADIUS:
			continue
		if z.kind == "heal":
			heal(HEAL_RATE * z.get("power", 1.0) * dt)
		elif z.kind == "fire":
			fire = true
		elif z.kind == "frost" and z.get("foe", false):
			_chill = 0.25
		elif z.kind == "card" and z.id == "grab" and (_less_left <= 0.05 or _less <= DeckFx.GRAB_PART):
			_less = DeckFx.GRAB_PART
			_less_left = 0.1
	if not fire or iframes > 0.0:
		return
	_burn += dt
	if _burn >= 0.4 and not down:
		_burn = 0.0
		_harm(FIRE_RATE * 0.4, 0, {}, ev)


# ---- the parry cue ----

## The next thing about to land: {} or {"fid","shot","left","windup","red","at","sure"} (see CONTRACT.md), plus
## "front": the guard faces it, "ready": a guard press would go up right away. Attacks that would really hit come first, then the soonest.
## Pressing guard once left <= parry_window() parries it, unless it's red or comes from behind.
func incoming() -> Dictionary:
	var best := {}
	if down or act == "ult" or act == "ride":
		return best
	for fid: int in _seen:
		var m: Array = _seen[fid]
		var f: Dictionary = _foes.get(fid, {})
		if m[2] or f.is_empty() or f.act != "attack" or f.atk.is_empty() or f.atk.seq != m[0]:
			continue
		var c := _cue_shot(f, m[1]) if f.atk.dmg <= 0 else _cue_blow(f, m[1])
		if not c.is_empty():
			c.fid = fid
			best = _sooner(best, c)
	for id: int in _shots:
		var m: Array = _shots[id]
		if m[2]:
			continue
		var s: Dictionary = m[3]
		var k: Dictionary = Attacks.SHOTS.get(s.kind, Attacks.SHOTS.spit)
		var c := _cue_flight(m[0], s.dir, k)
		if c.is_empty() or c.left > s.get("left", 9.0) + 0.05:
			continue
		c.merge({"fid": s.get("fid", 0), "shot": id, "windup": 0.0, "red": false, "at": pos - Vector2.from_angle(s.dir) * maxf(0.5, c.far)})
		c.erase("far")
		best = _sooner(best, c)
	if not best.is_empty():
		best.front = best.at.distance_to(pos) < 0.05 or absf(angle_difference(dir, (best.at - pos).angle())) <= FRONT
		best.ready = (_free() or act == "shoot") and stamina > 0.0
	return best


func _sooner(a: Dictionary, b: Dictionary) -> Dictionary:
	if b.left > CUE:
		return a
	return b if a.is_empty() or (b.sure and not a.sure) or (b.sure == a.sure and b.left < a.left) else a


## Real seconds until its clock has moved on by n. Frost slows the clock while it lasts
func _real(n: float, f: Dictionary) -> float:
	var slow: float = f.get("slow", 0.0)
	if slow > 0.0:
		slow += 0.12                  # word of its end can come this much later
	return n / Attacks.SLOW if n <= slow * Attacks.SLOW else n + slow * (1.0 - Attacks.SLOW)


## The point an attack is aimed at, when that's us
func _me(atk: Dictionary) -> Variant:
	return pos if atk.get("who", pid) == pid else null


func _cue_blow(f: Dictionary, now: float) -> Dictionary:
	var atk: Dictionary = f.atk
	var plan := Attacks.forecast(atk, f, _me(atk), RADIUS)
	var c := {"shot": 0, "windup": atk.windup, "red": atk.red, "at": Vector2(f.x, f.y), "sure": false}
	var need: float = atk.windup
	var here: Vector2 = plan.at
	if atk.shape == "ring":
		var d := here.distance_to(pos) - Attacks.RING_BAND - RADIUS
		need += atk.active * maxf(0.0, d / atk.r)
		c.sure = d <= atk.r and (now < need or Attacks.hits(atk, f, pos, RADIUS, now))
	elif atk.shape == "line" and atk.get("travel", false):
		var rel := (pos - here).rotated(-float(plan.dir))
		var body := 1.2 + RADIUS
		var v: float = atk.r / atk.active
		need += clampf((rel.x - body) / maxf(1.0, v - maxf(0.0, _shove.dot(Vector2.from_angle(plan.dir)))), 0.0, atk.active)
		var bump := Attacks.radius_of(f) + RADIUS - body
		if bump > 0.0:                # a big one shoves you along for a moment before it counts
			need += bump / maxf(1.0, v - 6.0) - bump / v
		c.sure = absf(rel.y) <= atk.width * 0.5 + RADIUS and rel.x >= -body and rel.x <= atk.r + body and (now < need + 0.02 or Attacks.hits(atk, f, pos, RADIUS, now)) and _clear(here, pos)
	else:
		var then := atk.duplicate()
		then.at = here
		then.dir = plan.dir
		c.sure = Attacks.hits(then, f, pos, RADIUS, atk.windup)
	if now > atk.windup + atk.active:
		return {}
	c.left = _real(maxf(0.0, need - now), f)
	return c


## Something in flight, from the place and way it's going. far: how far off it is
func _cue_flight(from: Vector2, way: float, k: Dictionary) -> Dictionary:
	var rel := (pos - from).rotated(-way)
	var r: float = RADIUS + k.rad
	if rel.x < -r:
		return {}
	var edge := sqrt(maxf(0.0, r * r - rel.y * rel.y))
	return {"left": maxf(0.0, rel.x - edge) / k.spd, "far": rel.x, "sure": absf(rel.y) <= r and rel.x + edge >= 0.0 and _clear(from, pos)}


## Still drawing: when its next shot would get here. Never says "now" before the shot really exists
func _cue_shot(f: Dictionary, now: float) -> Dictionary:
	var atk: Dictionary = f.atk
	var k: Dictionary = Attacks.SHOTS.get(atk.get("shot", "spit"), Attacks.SHOTS.spit)
	var every: float = atk.get("every", 0.0)
	var next := 0
	if every > 0.0:
		next = maxi(0, ceili((now - atk.windup) / every))
	if next >= (atk.shots if every > 0.0 else 1) or now > atk.windup + next * every + 0.07:
		return {}
	var plan := Attacks.forecast(atk, f, _me(atk), RADIUS)
	var here := Vector2(f.x, f.y)
	var best := {}
	for i: int in (1 if every > 0.0 else atk.shots):
		var way: float = plan.dir + (0.0 if every > 0.0 else (i - (atk.shots - 1) * 0.5) * Attacks.FAN)
		var c := _cue_flight(here + Vector2.from_angle(way) * 0.6, way, k)
		if not c.is_empty() and c.left <= k.left:
			c.erase("far")
			c.left += _real(maxf(0.0, atk.windup + next * every - now), f)
			c.left = maxf(c.left, PARRY * easing.parry + 0.02)
			c.merge({"shot": 0, "windup": atk.windup, "red": false, "at": here})
			best = _sooner(best, c)
	return best


## No rock or building between, as far as we can tell from here
func _clear(a: Vector2, b: Vector2) -> bool:
	if not _blocked.is_valid():
		return true
	var n := ceili(a.distance_to(b) / 0.9)
	for i in range(1, n):
		if _blocked.call(a.lerp(b, float(i) / n)):
			return false
	return true
