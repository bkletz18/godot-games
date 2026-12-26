class_name Attacks
extends RefCounted
## Every creature, every attack and the shape tests that fighters and the host share.

const SLOW := 0.6                     # how fast a frosted creature moves and swings
const CRIT := 2.0                     # damage multiplier while staggered
const RING_BAND := 0.5                # half the thickness of an expanding ring

const LOCK := 0.2                     # an attack stops turning this long before it lands, and its lunge happens in that time
const FAN := 0.3                      # radians between shots fired at once
const BIG := 1.35                     # posture bonus for parrying the slow, heavy blows

## gun: share of gun damage a boss takes while on its feet. shield: half-angle of a front that shrugs off light blows and bullets. circle: how fast it strafes
## gun_sway: share of a bullet's posture damage. phases: share of health at which each phase begins. phase_of: moves borrowed from others, and the phase they join in. opens: seconds its shield hangs aside after a parry
## power_posture (5.8): how many times the posture damage a full-power blow (level Fighter.POWER_MAX) does to it. Missing = 1. Read by Attacks.power_posture
## resist: how much of a hit's posture damage gets through. parry: posture damage taken when parried. calm: posture recovered a second
const FOES := {
	"crawler": {"hp": 45, "speed": 5.2, "rad": 0.5, "turn": 9.0, "resist": 2.6, "parry": 100, "calm": 8.0, "stagger": 1.8, "keep": 3.8, "gap": Vector2(0.7, 1.7), "flinch": true, "vs_build": 1.0,
		"moves": ["bite", "late_bite", "pounce"]},
	"spitter": {"hp": 40, "speed": 3.5, "rad": 0.55, "turn": 7.0, "resist": 2.8, "parry": 100, "calm": 8.0, "stagger": 2.2, "keep": 8.0, "gap": Vector2(1.2, 2.4), "flinch": true, "vs_build": 0.8, "ranged": true,
		"moves": ["claw", "spit", "volley"]},
	"brute": {"hp": 190, "speed": 2.5, "rad": 0.9, "turn": 3.2, "resist": 0.9, "parry": 42, "calm": 4.0, "stagger": 3.2, "keep": 4.2, "gap": Vector2(0.8, 1.6), "flinch": false, "vs_build": 2.4,
		"moves": ["swipe", "slam", "haymaker", "stomp"]},
	"guard": {"hp": 160, "speed": 4.4, "rad": 0.45, "turn": 8.0, "resist": 1.0, "parry": 0, "calm": 10.0, "stagger": 1.5, "keep": 3.0, "gap": Vector2(0.5, 1.1), "flinch": false, "vs_build": 0.0,
		"moves": ["baton", "shove"]},
	"warden": {"hp": 4000, "speed": 3.5, "rad": 1.5, "turn": 3.6, "resist": 0.22, "parry": 17, "calm": 2.2, "stagger": 4.5, "keep": 4.5, "gap": Vector2(0.5, 1.1), "flinch": false, "vs_build": 3.0,
		"moves": ["fist1", "overhead", "sweep", "charge", "quake", "grab", "rocks", "summon"], "boss": true, "gun": 0.85, "power_posture": 2.0},
	"bulwark": {"hp": 230, "speed": 2.4, "rad": 0.8, "turn": 2.6, "resist": 0.85, "parry": 45, "calm": 4.0, "stagger": 3.2, "keep": 3.6, "gap": Vector2(0.7, 1.5), "flinch": false, "vs_build": 1.8,
		"moves": ["bash", "crush", "ram"], "shield": 1.15},
	"stalker": {"hp": 95, "speed": 6.0, "rad": 0.5, "turn": 10.0, "resist": 1.9, "parry": 65, "calm": 8.0, "stagger": 2.2, "keep": 4.6, "gap": Vector2(0.7, 1.7), "flinch": true, "vs_build": 0.8, "circle": 0.85,
		"moves": ["cut1", "feint", "dash"]},
	"needler": {"hp": 55, "speed": 3.3, "rad": 0.5, "turn": 6.0, "resist": 2.4, "parry": 100, "calm": 8.0, "stagger": 2.2, "keep": 11.0, "gap": Vector2(1.2, 2.2), "flinch": true, "vs_build": 0.8, "ranged": true,
		"moves": ["jab", "needle"]},
	"foreman": {"hp": 5600, "speed": 3.9, "rad": 1.6, "turn": 4.2, "resist": 0.2, "parry": 13, "calm": 2.4, "stagger": 4.0, "keep": 4.2, "gap": Vector2(0.3, 0.8), "flinch": false, "vs_build": 3.0,
		"moves": ["saw1", "bucket", "hold", "sawline", "scrap", "shred", "whirl"], "boss": true, "gun": 0.3},
	"repo": {"hp": 2150, "speed": 2.9, "rad": 1.3, "turn": 2.5, "resist": 0.26, "parry": 21, "calm": 2.0, "stagger": 5.0, "keep": 4.0, "gap": Vector2(0.9, 1.6), "flinch": false, "vs_build": 2.5,
		"moves": ["baton1", "notice", "ledger", "chain", "bull"], "boss": true, "gun": 0.2, "gun_sway": 0.3, "phases": [1.0, 0.5], "shield": 1.0, "opens": 3.0},
	"board": {"hp": 14500, "speed": 3.9, "rad": 1.6, "turn": 4.6, "resist": 0.18, "parry": 10, "calm": 2.4, "stagger": 3.8, "keep": 4.2, "gap": Vector2(0.3, 0.8), "flinch": false, "vs_build": 3.0,
		"moves": ["cane1", "lunge", "pause", "clause", "merger", "memos", "fineprint", "hire", "charge", "sawline", "whirl"], "boss": true, "gun": 0.28, "phase_of": {"charge": 3, "sawline": 3, "whirl": 3}},
	"thug": {"hp": 80, "speed": 5.4, "rad": 0.45, "turn": 9.0, "resist": 1.9, "parry": 75, "calm": 8.0, "stagger": 2.2, "keep": 4.0, "gap": Vector2(0.6, 1.5), "flinch": true, "vs_build": 1.3, "circle": 0.6, "hop": 3.4,
		"moves": ["club1", "cosh", "rush"]},
	"enforcer": {"hp": 210, "speed": 2.7, "rad": 0.65, "turn": 4.0, "resist": 0.8, "parry": 45, "calm": 4.0, "stagger": 3.2, "keep": 5.0, "gap": Vector2(0.9, 1.7), "flinch": false, "vs_build": 1.8, "gun": 0.6,
		"moves": ["buckshot", "stock", "boot"]},
	# 6.1: the Engineer's Mech Drop. It fights for the company with the Foreman's own blows (combat/six.gd)
	"mech": {"hp": 1400, "speed": 5.2, "rad": 0.9, "turn": 7.0, "resist": 0.2, "parry": 0, "calm": 10.0, "stagger": 1.0, "keep": 2.5, "gap": Vector2(0.2, 0.4), "flinch": false, "vs_build": 0.0,
		"moves": ["saw1", "bucket"]},
}
## How much more an elite has than others of its kind: rank 1 is a tougher one of the pack, rank 2 a mini-boss with two traits
const ELITE_HP := [1.0, 2.2, 5.0]

## windup/active/recover in seconds. near/far: distance to the target's edge at which it's picked. lock: it stops turning this long before the hit.
## lunge: metres stepped forward just before the hit. ahead: how far in front a circle can land. next: follow-up; next3: follow-up in phase 3 only; next2: from phase 2 on.
## shots + shot: what it fires. every: seconds between them (none = all at once in a fan). slam: raised overhead, for the pose
## posture is also the stamina a fighter pays to block it. dmg 0 = the wind-up only announces something else (a shot, a summon).
const MOVES := {
	"bite": {"windup": 0.45, "active": 0.09, "recover": 0.6, "shape": "arc", "r": 1.9, "half": 0.7, "dmg": 10, "posture": 14, "near": 0.0, "far": 2.2, "lunge": 1.0, "cd": 1.0, "w": 3.0},
	"late_bite": {"windup": 0.92, "active": 0.09, "recover": 0.75, "shape": "arc", "r": 2.1, "half": 0.7, "dmg": 13, "posture": 18, "near": 0.0, "far": 2.4, "lunge": 1.3, "cd": 3.5, "w": 1.6},
	"pounce": {"windup": 0.7, "active": 0.32, "recover": 0.95, "shape": "line", "r": 5.0, "width": 1.0, "travel": true, "dmg": 14, "posture": 20, "near": 2.4, "far": 4.6, "cd": 4.0, "w": 2.0},
	"claw": {"windup": 0.55, "active": 0.09, "recover": 0.8, "shape": "arc", "r": 1.9, "half": 0.8, "dmg": 9, "posture": 14, "near": 0.0, "far": 1.7, "lunge": 0.6, "cd": 1.5, "w": 2.0},
	"spit": {"windup": 0.75, "active": 0.05, "recover": 0.7, "shape": "line", "r": 14.0, "width": 0.6, "dmg": 0, "posture": 0, "near": 2.0, "far": 11.0, "shots": 1, "cd": 1.2, "w": 3.0, "ranged": true},
	"volley": {"windup": 1.15, "active": 0.05, "recover": 1.1, "shape": "line", "r": 14.0, "width": 0.6, "dmg": 0, "posture": 0, "near": 3.0, "far": 10.0, "shots": 3, "cd": 6.0, "w": 1.4, "ranged": true},
	"swipe": {"windup": 0.7, "active": 0.12, "recover": 0.95, "shape": "arc", "r": 3.1, "half": 1.15, "dmg": 20, "posture": 28, "near": 0.0, "far": 2.4, "lunge": 0.7, "cd": 1.5, "w": 2.5},
	"slam": {"windup": 1.05, "active": 0.12, "recover": 1.3, "shape": "circle", "r": 2.2, "ahead": 3.0, "dmg": 27, "posture": 36, "near": 0.0, "far": 3.2, "cd": 2.5, "w": 2.0},
	"haymaker": {"windup": 1.3, "active": 0.12, "recover": 1.4, "shape": "arc", "r": 3.4, "half": 0.8, "dmg": 30, "posture": 40, "near": 0.0, "far": 3.0, "lunge": 1.4, "cd": 5.0, "w": 1.5},
	"stomp": {"windup": 0.9, "active": 0.12, "recover": 1.2, "shape": "circle", "r": 3.3, "ahead": 0.0, "dmg": 22, "posture": 0, "red": true, "near": 0.0, "far": 2.0, "cd": 7.0, "w": 1.4},
	"baton": {"windup": 0.45, "active": 0.09, "recover": 0.55, "shape": "arc", "r": 2.1, "half": 0.8, "dmg": 13, "posture": 14, "near": 0.0, "far": 1.7, "lunge": 0.5, "cd": 0.4, "w": 3.0},
	"shove": {"windup": 0.8, "active": 0.1, "recover": 0.8, "shape": "arc", "r": 2.3, "half": 0.7, "dmg": 18, "posture": 34, "near": 0.0, "far": 1.8, "lunge": 0.8, "cd": 4.0, "w": 1.0},
	"fist1": {"windup": 0.6, "active": 0.1, "recover": 0.12, "shape": "arc", "r": 4.3, "half": 0.95, "dmg": 26, "posture": 28, "near": 0.0, "far": 3.2, "lunge": 1.3, "next": "fist2", "cd": 2.0, "w": 3.0},
	"fist2": {"windup": 0.5, "active": 0.1, "recover": 1.15, "shape": "arc", "r": 4.5, "half": 0.95, "dmg": 28, "posture": 30, "lunge": 1.3, "next3": "fist3", "cd": 0.0, "w": 0.0},
	"fist3": {"windup": 1.0, "active": 0.12, "recover": 1.35, "shape": "arc", "r": 4.8, "half": 0.8, "dmg": 34, "posture": 40, "lunge": 1.8, "cd": 0.0, "w": 0.0},
	"overhead": {"windup": 1.3, "active": 0.12, "recover": 1.5, "shape": "circle", "r": 3.0, "ahead": 4.5, "dmg": 36, "posture": 44, "near": 0.0, "far": 4.0, "cd": 5.0, "w": 2.2, "slam": true},
	"sweep": {"windup": 0.82, "active": 0.14, "recover": 1.2, "shape": "arc", "r": 5.2, "half": 1.9, "dmg": 29, "posture": 34, "near": 0.0, "far": 3.8, "cd": 4.0, "w": 2.2},
	"charge": {"windup": 0.95, "active": 0.8, "recover": 1.4, "shape": "line", "r": 14.0, "width": 3.2, "travel": true, "dmg": 31, "posture": 42, "near": 5.0, "far": 16.0, "cd": 7.0, "w": 3.5},
	"quake": {"windup": 1.1, "active": 1.0, "recover": 0.7, "shape": "ring", "r": 11.0, "dmg": 28, "posture": 0, "red": true, "near": 0.0, "far": 8.0, "cd": 11.0, "w": 2.0, "slam": true},
	"grab": {"windup": 0.85, "active": 0.1, "recover": 1.5, "shape": "arc", "r": 4.0, "half": 0.6, "dmg": 38, "posture": 0, "red": true, "stun": 0.9, "near": 0.0, "far": 3.0, "lunge": 1.6, "cd": 9.0, "w": 1.8},
	"rocks": {"windup": 1.25, "active": 0.12, "recover": 0.8, "shape": "circle", "r": 2.0, "dmg": 26, "posture": 0, "red": true, "near": 3.0, "far": 20.0, "cd": 10.0, "w": 2.5, "phase": 2, "slam": true, "spots": true},
	"summon": {"windup": 1.0, "active": 0.1, "recover": 0.9, "shape": "circle", "r": 1.0, "ahead": 0.0, "dmg": 0, "posture": 0, "near": 2.0, "far": 20.0, "cd": 26.0, "w": 2.0, "phase": 2, "slam": true, "brings": "crawler", "most": 5},
	"bash": {"windup": 0.62, "active": 0.1, "recover": 0.9, "shape": "arc", "r": 2.6, "half": 0.8, "dmg": 16, "posture": 30, "near": 0.0, "far": 2.2, "lunge": 1.0, "cd": 1.4, "w": 3.0},
	"crush": {"windup": 1.15, "active": 0.12, "recover": 1.35, "shape": "circle", "r": 2.1, "ahead": 2.6, "dmg": 28, "posture": 40, "near": 0.0, "far": 2.8, "cd": 4.0, "w": 1.6, "slam": true},
	"ram": {"windup": 0.85, "active": 0.55, "recover": 1.3, "shape": "line", "r": 7.0, "width": 1.6, "travel": true, "dmg": 22, "posture": 34, "near": 3.0, "far": 7.0, "cd": 7.0, "w": 2.0},
	"cut1": {"windup": 0.48, "active": 0.08, "recover": 0.1, "shape": "arc", "r": 2.2, "half": 0.8, "dmg": 11, "posture": 14, "near": 0.0, "far": 2.4, "lunge": 1.2, "next": "cut2", "cd": 1.6, "w": 3.0},
	"cut2": {"windup": 0.42, "active": 0.08, "recover": 0.8, "shape": "arc", "r": 2.3, "half": 0.8, "dmg": 13, "posture": 16, "lunge": 1.0, "cd": 0.0, "w": 0.0},
	"feint": {"windup": 1.05, "active": 0.08, "recover": 0.8, "shape": "arc", "r": 2.3, "half": 0.8, "dmg": 17, "posture": 20, "near": 0.0, "far": 2.4, "lunge": 1.5, "cd": 5.0, "w": 1.6},
	"dash": {"windup": 0.6, "active": 0.28, "recover": 0.85, "shape": "line", "r": 5.5, "width": 1.0, "travel": true, "dmg": 15, "posture": 20, "near": 2.4, "far": 5.0, "cd": 4.0, "w": 2.2},
	"jab": {"windup": 0.55, "active": 0.09, "recover": 0.9, "shape": "arc", "r": 1.9, "half": 0.7, "dmg": 9, "posture": 12, "near": 0.0, "far": 1.7, "lunge": 0.6, "cd": 2.0, "w": 2.0},
	"needle": {"windup": 1.5, "active": 0.05, "recover": 1.1, "shape": "line", "r": 20.0, "width": 0.4, "dmg": 0, "posture": 0, "near": 4.0, "far": 16.0, "shots": 1, "shot": "needle", "cd": 2.2, "w": 3.0, "ranged": true},
	"saw1": {"windup": 0.55, "active": 0.1, "recover": 0.1, "shape": "arc", "r": 4.4, "half": 1.0, "dmg": 24, "posture": 26, "near": 0.0, "far": 3.4, "lunge": 1.4, "next": "saw2", "cd": 1.6, "w": 3.2},
	"saw2": {"windup": 0.44, "active": 0.1, "recover": 0.62, "shape": "arc", "r": 4.6, "half": 1.0, "dmg": 25, "posture": 28, "lunge": 1.3, "next2": "saw3", "cd": 0.0, "w": 0.0},
	"saw3": {"windup": 0.4, "active": 0.1, "recover": 0.9, "shape": "arc", "r": 4.6, "half": 1.0, "dmg": 26, "posture": 28, "lunge": 1.3, "next3": "saw4", "cd": 0.0, "w": 0.0},
	"saw4": {"windup": 0.92, "active": 0.12, "recover": 1.2, "shape": "circle", "r": 3.0, "ahead": 4.4, "dmg": 34, "posture": 40, "cd": 0.0, "w": 0.0, "slam": true},
	"bucket": {"windup": 1.15, "active": 0.12, "recover": 1.1, "shape": "circle", "r": 3.2, "ahead": 4.6, "dmg": 36, "posture": 44, "near": 0.0, "far": 4.2, "next2": "backhand", "cd": 4.5, "w": 2.2, "slam": true},
	"backhand": {"windup": 0.46, "active": 0.12, "recover": 1.15, "shape": "arc", "r": 5.0, "half": 1.7, "dmg": 27, "posture": 32, "cd": 0.0, "w": 0.0},
	"hold": {"windup": 1.55, "active": 0.1, "recover": 1.0, "shape": "arc", "r": 4.8, "half": 1.0, "dmg": 33, "posture": 38, "near": 0.0, "far": 3.6, "lunge": 1.8, "next3": "saw2", "cd": 5.0, "w": 2.0},
	"sawline": {"windup": 0.85, "active": 0.75, "recover": 1.1, "shape": "line", "r": 16.0, "width": 3.4, "travel": true, "dmg": 31, "posture": 40, "near": 4.5, "far": 18.0, "next3": "sawback", "cd": 5.5, "w": 3.5},
	"sawback": {"windup": 0.7, "active": 0.7, "recover": 1.2, "shape": "line", "r": 14.0, "width": 3.4, "travel": true, "dmg": 29, "posture": 38, "cd": 0.0, "w": 0.0},
	"scrap": {"windup": 0.8, "active": 0.05, "recover": 0.8, "shape": "line", "r": 18.0, "width": 0.8, "dmg": 0, "posture": 0, "near": 4.0, "far": 18.0, "shots": 3, "shot": "scrap", "every": 0.42, "cd": 6.0, "w": 2.4, "ranged": true},
	"shred": {"windup": 0.85, "active": 0.12, "recover": 1.3, "shape": "arc", "r": 4.4, "half": 0.7, "dmg": 38, "posture": 0, "red": true, "stun": 0.8, "near": 0.0, "far": 3.2, "lunge": 1.6, "cd": 8.0, "w": 1.8},
	"whirl": {"windup": 1.0, "active": 0.15, "recover": 1.0, "shape": "circle", "r": 5.4, "ahead": 0.0, "dmg": 30, "posture": 0, "red": true, "near": 0.0, "far": 4.0, "cd": 11.0, "w": 1.6, "slam": true, "phase": 2},
	# the Repo Man
	"baton1": {"windup": 0.85, "active": 0.1, "recover": 0.95, "shape": "arc", "r": 3.8, "half": 0.9, "dmg": 22, "posture": 22, "near": 0.0, "far": 2.8, "lunge": 1.2, "next2": "baton2", "cd": 1.2, "w": 3.2},
	"baton2": {"windup": 0.62, "active": 0.1, "recover": 1.15, "shape": "arc", "r": 4.0, "half": 0.95, "dmg": 22, "posture": 24, "lunge": 1.2, "cd": 0.0, "w": 0.0},
	"notice": {"windup": 1.5, "active": 0.1, "recover": 1.25, "shape": "arc", "r": 4.0, "half": 0.8, "dmg": 30, "posture": 32, "near": 0.0, "far": 3.0, "lunge": 1.5, "cd": 5.0, "w": 1.6},
	"ledger": {"windup": 1.1, "active": 0.12, "recover": 1.35, "shape": "circle", "r": 2.6, "ahead": 3.8, "dmg": 29, "posture": 34, "near": 0.0, "far": 3.4, "cd": 4.0, "w": 2.0, "slam": true},
	"chain": {"windup": 1.05, "active": 0.1, "recover": 1.5, "shape": "line", "r": 9.0, "width": 1.3, "dmg": 29, "posture": 0, "red": true, "stun": 0.8, "drag": true, "near": 1.0, "far": 7.5, "cd": 7.0, "w": 2.4},
	"bull": {"windup": 1.0, "active": 0.8, "recover": 1.4, "shape": "line", "r": 12.0, "width": 2.8, "travel": true, "dmg": 27, "posture": 34, "near": 3.5, "far": 13.0, "cd": 6.0, "w": 2.4},
	# the Chairman
	"cane1": {"windup": 0.55, "active": 0.09, "recover": 0.1, "shape": "arc", "r": 4.4, "half": 0.95, "dmg": 30, "posture": 26, "near": 0.0, "far": 3.4, "lunge": 1.4, "next": "cane2", "cd": 1.5, "w": 3.2},
	"cane2": {"windup": 0.44, "active": 0.09, "recover": 0.4, "shape": "arc", "r": 4.6, "half": 0.95, "dmg": 31, "posture": 28, "lunge": 1.3, "next2": "cane3", "cd": 0.0, "w": 0.0},
	"cane3": {"windup": 0.6, "active": 0.1, "recover": 0.7, "shape": "arc", "r": 4.6, "half": 0.95, "dmg": 33, "posture": 30, "lunge": 1.4, "next3": "cane4", "cd": 0.0, "w": 0.0},
	"cane4": {"windup": 0.42, "active": 0.1, "recover": 1.2, "shape": "arc", "r": 4.8, "half": 1.0, "dmg": 33, "posture": 30, "lunge": 1.4, "cd": 0.0, "w": 0.0},
	"lunge": {"windup": 0.75, "active": 0.4, "recover": 0.9, "shape": "line", "r": 8.0, "width": 2.4, "travel": true, "dmg": 34, "posture": 34, "near": 2.6, "far": 9.0, "next2": "riposte", "cd": 4.5, "w": 3.0},
	"riposte": {"windup": 0.48, "active": 0.1, "recover": 1.1, "shape": "arc", "r": 4.8, "half": 1.5, "dmg": 32, "posture": 30, "cd": 0.0, "w": 0.0},
	"pause": {"windup": 1.65, "active": 0.1, "recover": 1.0, "shape": "arc", "r": 4.8, "half": 1.0, "dmg": 42, "posture": 40, "near": 0.0, "far": 3.6, "lunge": 1.8, "next3": "cane2", "cd": 5.0, "w": 2.0},
	"clause": {"windup": 1.1, "active": 1.0, "recover": 0.5, "shape": "ring", "r": 12.0, "dmg": 34, "posture": 0, "red": true, "near": 0.0, "far": 9.0, "next2": "clause2", "cd": 10.0, "w": 2.0, "slam": true},
	"clause2": {"windup": 0.7, "active": 0.8, "recover": 0.9, "shape": "ring", "r": 12.0, "dmg": 32, "posture": 0, "red": true, "cd": 0.0, "w": 0.0, "slam": true},
	"merger": {"windup": 0.88, "active": 0.1, "recover": 1.4, "shape": "arc", "r": 4.4, "half": 0.65, "dmg": 46, "posture": 0, "red": true, "stun": 0.9, "near": 0.0, "far": 3.2, "lunge": 1.6, "cd": 8.5, "w": 1.8},
	"memos": {"windup": 0.85, "active": 0.05, "recover": 0.8, "shape": "line", "r": 18.0, "width": 0.8, "dmg": 0, "posture": 0, "near": 4.0, "far": 18.0, "shots": 3, "shot": "memo", "every": 0.45, "cd": 6.5, "w": 2.2, "ranged": true},
	"fineprint": {"windup": 1.3, "active": 0.12, "recover": 0.8, "shape": "circle", "r": 2.1, "dmg": 33, "posture": 0, "red": true, "near": 3.0, "far": 20.0, "cd": 11.0, "w": 2.0, "phase": 2, "slam": true, "spots": true},
	"hire": {"windup": 1.0, "active": 0.1, "recover": 0.9, "shape": "circle", "r": 1.0, "ahead": 0.0, "dmg": 0, "posture": 0, "near": 2.0, "far": 20.0, "cd": 45.0, "w": 2.5, "phase": 2, "slam": true, "brings": "enforcer", "most": 1},
	# people
	"club1": {"windup": 0.45, "active": 0.08, "recover": 0.2, "shape": "arc", "r": 2.1, "half": 0.8, "dmg": 9, "posture": 13, "near": 0.0, "far": 2.2, "lunge": 1.1, "next": "club2", "cd": 1.4, "w": 3.0},
	"club2": {"windup": 0.46, "active": 0.08, "recover": 0.75, "shape": "arc", "r": 2.2, "half": 0.8, "dmg": 11, "posture": 15, "lunge": 0.9, "cd": 0.0, "w": 0.0},
	"cosh": {"windup": 0.95, "active": 0.09, "recover": 0.8, "shape": "arc", "r": 2.2, "half": 0.7, "dmg": 15, "posture": 20, "near": 0.0, "far": 2.3, "lunge": 1.4, "cd": 4.5, "w": 1.4},
	"rush": {"windup": 0.6, "active": 0.26, "recover": 0.85, "shape": "line", "r": 4.6, "width": 1.0, "travel": true, "dmg": 12, "posture": 18, "near": 2.4, "far": 4.4, "cd": 4.0, "w": 1.8},
	"buckshot": {"windup": 1.1, "active": 0.05, "recover": 1.2, "shape": "line", "r": 11.0, "width": 0.8, "dmg": 0, "posture": 0, "near": 2.0, "far": 9.0, "shots": 3, "shot": "slug", "cd": 3.2, "w": 3.0, "ranged": true},
	"stock": {"windup": 1.15, "active": 0.1, "recover": 1.3, "shape": "arc", "r": 2.7, "half": 0.8, "dmg": 26, "posture": 38, "near": 0.0, "far": 2.4, "lunge": 1.0, "cd": 2.5, "w": 2.4},
	"boot": {"windup": 0.62, "active": 0.09, "recover": 0.9, "shape": "arc", "r": 2.2, "half": 0.6, "dmg": 11, "posture": 26, "near": 0.0, "far": 1.7, "lunge": 0.6, "cd": 3.5, "w": 1.6},
	# what elites add: a bolt to turn back, and one last mistake
	"spark": {"windup": 0.8, "active": 0.05, "recover": 0.5, "shape": "line", "r": 14.0, "width": 0.6, "dmg": 0, "posture": 0, "near": 1.5, "far": 11.0, "shots": 1, "shot": "memo", "cd": 4.0, "w": 3.0, "ranged": true},
	# what a pack's leader adds (5.9): its own use of the move it carries. Each is a shot, so it can be parried, thrown back or rolled through
	"lead_slash": {"windup": 1.1, "active": 0.05, "recover": 1.0, "shape": "line", "r": 11.0, "width": 1.8, "dmg": 0, "posture": 0, "near": 0.0, "far": 10.0, "shots": 1, "shot": "wave", "cd": 5.5, "w": 6.0, "ranged": true},
	"lead_skip": {"windup": 1.25, "active": 0.05, "recover": 1.1, "shape": "line", "r": 16.0, "width": 0.6, "dmg": 0, "posture": 0, "near": 2.0, "far": 15.0, "shots": 1, "shot": "skip", "cd": 6.0, "w": 6.0, "ranged": true},
	"lead_stick": {"windup": 1.2, "active": 0.05, "recover": 1.2, "shape": "line", "r": 9.0, "width": 0.8, "dmg": 0, "posture": 0, "near": 1.0, "far": 9.0, "shots": 1, "shot": "stick", "cd": 6.5, "w": 6.0, "ranged": true, "slam": true},
	"burst": {"windup": 1.1, "active": 0.12, "recover": 0.0, "shape": "circle", "r": 3.4, "ahead": 0.0, "dmg": 26, "posture": 0, "red": true, "cd": 0.0, "w": 0.0, "slam": true},
}
const SHOTS := {
	"spit": {"spd": 11.0, "left": 1.6, "rad": 0.3, "dmg": 12, "posture": 18},
	"needle": {"spd": 22.0, "left": 1.0, "rad": 0.28, "dmg": 26, "posture": 34},
	"scrap": {"spd": 13.0, "left": 1.6, "rad": 0.4, "dmg": 17, "posture": 20},
	"memo": {"spd": 13.0, "left": 1.6, "rad": 0.35, "dmg": 16, "posture": 20},
	"ball": {"spd": 17.0, "left": 1.6, "rad": 0.45, "dmg": 20, "posture": 26},      # a gun of an enemy base
	"slug": {"spd": 15.0, "left": 0.75, "rad": 0.28, "dmg": 13, "posture": 18},
	"wave": {"spd": 13.0, "left": 0.85, "rad": 0.9, "dmg": 24, "posture": 28},
	"skip": {"spd": 14.0, "left": 1.2, "rad": 0.32, "dmg": 18, "posture": 22},      # comes back at you SKIP_TURNS times
	"stick": {"spd": 12.0, "left": 0.8, "rad": 0.4, "dmg": 12, "posture": 20},       # where it lands it lies, then bursts (STUCK)
	"bolt": {"spd": 17.0, "left": 1.1, "rad": 0.35, "dmg": 34, "posture": 14},
	"lance": {"spd": 24.0, "left": 0.7, "rad": 0.4, "dmg": 42, "posture": 12, "pierce": 99, "slow": 3.0},
	"stamp": {"spd": 20.0, "left": 0.65, "rad": 0.45, "dmg": 18, "posture": 20},     # 6.2: the Lawyer's Injunction
	"coin": {"spd": 22.0, "left": 0.42, "rad": 0.22, "dmg": 13, "posture": 8},       # the Banker's
	"own": {"spd": 20.0, "left": 0.6, "rad": 0.35, "dmg": 12, "posture": 6},        # 6.3: what a weapon's own attacks throw (combat/own.gd). "id" in the shot says whose
	# speed, reach, damage and pierce of these come from the gun
	"bullet": {"spd": 30.0, "left": 0.5, "rad": 0.12, "dmg": 13, "posture": 4}, "pellet": {"spd": 26.0, "left": 0.3, "rad": 0.12, "dmg": 9, "posture": 7},
	"rail": {"spd": 70.0, "left": 0.4, "rad": 0.2, "dmg": 78, "posture": 16}, "shell": {"spd": 15.0, "left": 0.95, "rad": 0.3, "dmg": 60, "posture": 30}}
const SKIP_TURNS := 1                 # times a leader's ricochet turns round for a fighter
const SKIP_FAR := 16.0                # metres it still finds one
const STUCK := {"r": 2.4, "left": 0.95, "dmg": 26.0}      # a leader's charge on the ground
const GUN_SHOT := {"pistol": "bullet", "shotgun": "pellet", "rail": "rail", "cannon": "shell"}


static func gun_shot(id: String) -> String:
	return "shell" if Gear.GUNS.get(id, {}).has("shell") else GUN_SHOT.get(Gear.twin(id), "bullet")



static func make(name: String, at: Vector2, dir: float, seq: int) -> Dictionary:
	var m: Dictionary = MOVES[name]
	var a := {"name": name, "windup": m.windup, "active": m.active, "recover": m.recover, "shape": m.shape, "r": m.r, "half": m.get("half", PI),
		"width": m.get("width", 0.0), "at": at, "dir": dir, "dmg": m.dmg, "posture": m.posture, "red": m.get("red", false), "seq": seq}
	for k: String in ["travel", "stun", "lunge", "ahead", "shots", "shot", "every", "slam", "drag"]:
		if m.has(k):
			a[k] = m[k]
	return a


## Is a body of this radius at point inside the attack right now? Shape only: the caller checks that it's landing (see landing).
## Rings and charges move, so they use t, the seconds into the attack (the creature's own act_t when left out).
static func hits(atk: Dictionary, foe: Dictionary, point: Vector2, radius: float, t := -1.0) -> bool:
	if atk.is_empty() or atk.dmg <= 0:
		return false
	if t < 0.0:
		t = foe.get("act_t", 0.0)
	var at: Vector2 = atk.at
	match atk.shape:
		"circle":
			var reach: float = atk.r + radius
			if atk.has("spots"):
				for s: Vector2 in atk.spots:
					if s.distance_squared_to(point) <= reach * reach:
						return true
				return false
			return at.distance_squared_to(point) <= reach * reach
		"arc":
			var to := point - at
			var d := to.length()
			if d > atk.r + radius:
				return false
			return d < 0.05 or absf(angle_difference(atk.dir, to.angle())) <= atk.half + atan2(radius, d)
		"ring":
			return absf(at.distance_to(point) - atk.r * progress(atk, t)) <= RING_BAND + radius
		"line":
			var rel := (point - at).rotated(-float(atk.dir))
			if absf(rel.y) > atk.width * 0.5 + radius:
				return false
			if atk.get("travel", false):
				var front: float = atk.r * progress(atk, t)
				return rel.x >= front - 1.2 - radius and rel.x <= front + 1.2 + radius
			return rel.x >= -radius and rel.x <= atk.r + radius
	return false


## The attack as it'll be when it lands, if everyone stands still: where from and which way. who: the point it's aimed at, or null when that isn't known.
## Uses only what the host last said, so it stays right however old the fighter's own clock makes it look.
static func forecast(atk: Dictionary, foe: Dictionary, who: Variant, who_rad: float) -> Dictionary:
	var at: Vector2 = atk.at
	var dir: float = atk.dir
	var left: float = atk.windup - foe.get("act_t", 0.0)
	if left > 0.0 and not atk.has("spots"):
		var here := Vector2(foe.x, foe.y)
		var rad := radius_of(foe)
		if who != null and left > LOCK:
			dir = rotate_toward(dir, (who - here).angle(), float(FOES[foe.kind].turn) * (left - LOCK)) if FOES.has(foe.kind) else dir
			if atk.has("ahead"):
				at = here + Vector2.from_angle(dir) * clampf(here.distance_to(who), rad + 0.6, atk.ahead) if atk.ahead > 0.0 else here
		if atk.has("lunge"):
			var go: float = atk.lunge * minf(left, LOCK) / LOCK
			at = here + Vector2.from_angle(dir) * (go if who == null else clampf(here.distance_to(who) - rad - who_rad - 0.3, 0.0, go))
	return {"at": at, "dir": dir}


static func progress(atk: Dictionary, t: float) -> float:
	return clampf((t - atk.windup) / maxf(atk.active, 0.001), 0.0, 1.0)


static func landing(atk: Dictionary, t: float) -> bool:
	return t >= atk.windup and t <= atk.windup + atk.active


static func radius_of(foe: Dictionary) -> float:
	return FOES[foe.kind].rad if FOES.has(foe.kind) else 0.5


static func phases_of(kind: String) -> Array:
	return FOES.get(kind, {}).get("phases", [1.0, 0.65, 0.3])


## Hired by this company to hurt someone else: they leave each other alone. Also true for its own guards and tamed creatures
static func on_side(f: Dictionary, cid: int) -> bool:
	return f.get("cid", 0) != 0 or (cid != 0 and int(f.get("from", 0)) == cid)


## How much more posture damage a blow with this much power does to this kind of creature: FOES[kind].power_posture at full power, else 1
static func power_posture(kind: String, lvl: int) -> float:
	return float(FOES.get(kind, {}).get("power_posture", 1.0)) if lvl >= 3 else 1.0
