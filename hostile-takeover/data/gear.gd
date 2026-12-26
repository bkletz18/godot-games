class_name Gear
extends RefCounted
## Everything a fighter can hold, cast or learn. Owned by the combat agent. Defs passes WEAPONS, ARMOR and SPELLS on.

const Forge := preload("res://data/forge.gd")      # 6.3: abilities a player puts on a weapon
const Signature := preload("res://data/signature.gd")      # and the one each weapon can do that no other can, which is earned

## needs = goods taken from your own stock, so your industry arms you. relic = a boss drop money can't buy.
## heavy: what the held attack does. "swing" wide blow, "thrust" long narrow stab, "flurry" three quick cuts, "slam" circle in front, "spin" all round you, "saw" keeps cutting while held
const WEAPONS := {
	"pipe": {"title": "Lead pipe", "klass": "blast", "dmg": 16, "posture": 10, "speed": 1.0, "reach": 2.3, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 0, "needs": {}, "relic": 0, "about": "Honest work. Does everything, excels at nothing"},
	"sabre": {"title": "Steel sabre", "klass": "blade", "dmg": 24, "posture": 12, "speed": 1.12, "reach": 2.6, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"steel": 10}, "relic": 0, "about": "Quick and even. The one to learn parries with"},
	"daggers": {"title": "Letter openers", "klass": "gun", "dmg": 18, "posture": 6, "speed": 1.6, "reach": 1.9, "half": 0.9, "heavy": "flurry", "bleed": 4, "cost": 1400, "needs": {"steel": 14, "crystal": 4}, "relic": 0, "about": "Very fast and cheap on stamina. Cuts bleed"},
	"spear": {"title": "Flagpole", "klass": "blade", "dmg": 33, "posture": 13, "speed": 0.95, "reach": 3.9, "half": 0.35, "heavy": "thrust", "bleed": 0, "cost": 1800, "needs": {"steel": 20, "crystal": 4}, "relic": 0, "about": "Long and narrow. Hits before they reach you"},
	"hammer": {"title": "Pile driver", "klass": "blast", "dmg": 44, "posture": 30, "speed": 0.72, "reach": 2.7, "half": 1.0, "heavy": "slam", "bleed": 0, "cost": 2600, "needs": {"parts": 6, "steel": 20}, "relic": 0, "about": "Slow. Breaks posture and shields"},
	"ripper": {"title": "Ripper saw", "klass": "blast", "dmg": 40, "posture": 9, "speed": 0.9, "reach": 2.5, "half": 0.8, "heavy": "saw", "bleed": 6, "cost": 4200, "needs": {"parts": 8, "fuel": 15}, "relic": 0, "about": "A chainsaw. It cuts for as long as your stamina lasts"},
	"edge": {"title": "Warden's edge", "klass": "blade", "dmg": 41, "posture": 20, "speed": 1.05, "reach": 3.0, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 6000, "needs": {"arms": 6, "crystal": 20}, "relic": 1, "about": "Cut from the Warden. Perfect parries fill your ultimate faster"},
	"glaive": {"title": "Foreman's glaive", "klass": "blade", "dmg": 37, "posture": 15, "speed": 0.98, "reach": 3.6, "half": 1.35, "heavy": "spin", "bleed": 5, "cost": 9000, "needs": {"arms": 8, "parts": 10}, "relic": 2, "about": "A saw on a pole. Sweeps whole groups"},
	# 6.1: weapons of one class ("klass"). "like": the older weapon each is held and swung like, and looks like until it has a mesh of its own
	"wrench": {"title": "Pipe wrench", "klass": "engineer", "like": "pipe", "dmg": 23, "posture": 12, "speed": 1.02, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"steel": 10}, "relic": 0, "about": "Fixes machines and arguments. Hard on balance"},
	"breaker": {"title": "Jackhammer", "klass": "engineer", "like": "hammer", "dmg": 43, "posture": 30, "speed": 0.74, "reach": 2.7, "half": 1.0, "heavy": "slam", "bleed": 0, "cost": 2600, "needs": {"parts": 6, "steel": 20}, "relic": 0, "about": "Slow. Breaks posture and shields"},
	"drip": {"title": "Drip stand", "klass": "medic", "like": "spear", "dmg": 22, "posture": 11, "speed": 1.05, "reach": 3.6, "half": 0.45, "heavy": "thrust", "bleed": 0, "cost": 900, "needs": {"steel": 10}, "relic": 0, "about": "Long and narrow. Keeps trouble at arm's length"},
	"bonesaw": {"title": "Bone saw", "klass": "medic", "like": "daggers", "dmg": 20, "posture": 7, "speed": 1.55, "reach": 2.0, "half": 0.9, "heavy": "flurry", "bleed": 6, "cost": 2400, "needs": {"steel": 16, "crystal": 6}, "relic": 0, "about": "Very fast. Cuts bleed. It says sterile on the box"},
	"cane": {"title": "Crystal cane", "klass": "mage", "like": "sabre", "dmg": 24, "posture": 11, "speed": 1.1, "reach": 2.7, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"steel": 10}, "relic": 0, "about": "Quick and even, and cold to the touch"},
	"scythe": {"title": "Ice scythe", "klass": "mage", "like": "glaive", "dmg": 35, "posture": 15, "speed": 0.98, "reach": 3.5, "half": 1.35, "heavy": "spin", "bleed": 0, "cost": 6000, "needs": {"parts": 8, "crystal": 20}, "relic": 1, "about": "Sweeps whole groups, which suits what you do to them"},
	# 6.2: four to choose from for either hand of every class
	"bayonet": {"title": "Bayonet", "klass": "gun", "like": "spear", "dmg": 28, "posture": 12, "speed": 1.0, "reach": 3.4, "half": 0.4, "heavy": "thrust", "bleed": 0, "cost": 1600, "needs": {"steel": 16}, "relic": 0, "about": "For whoever got past the gun. Long and narrow"},
	"knuckles": {"title": "Brass bonus", "klass": "gun", "like": "daggers", "dmg": 22, "posture": 10, "speed": 1.45, "reach": 1.7, "half": 0.9, "heavy": "flurry", "bleed": 0, "cost": 2400, "needs": {"steel": 18, "crystal": 4}, "relic": 0, "about": "Quick fists that break balance. Paid out personally"},
	"bar": {"title": "Gold bar", "klass": "gun", "like": "hammer", "dmg": 42, "posture": 30, "speed": 0.74, "reach": 2.6, "half": 1.0, "heavy": "slam", "bleed": 0, "cost": 5000, "needs": {"parts": 8, "crystal": 10}, "relic": 1, "about": "Heavy metal on a grip. Slow, and nobody argues with it"},
	"wrecker": {"title": "Wrecking ball", "klass": "blast", "like": "glaive", "dmg": 40, "posture": 24, "speed": 0.82, "reach": 3.6, "half": 1.4, "heavy": "spin", "bleed": 0, "cost": 9000, "needs": {"arms": 8, "parts": 10}, "relic": 1, "about": "A ball on a chain. Clears everything around you"},
	"grinder": {"title": "Angle grinder", "klass": "engineer", "like": "ripper", "dmg": 37, "posture": 9, "speed": 0.95, "reach": 2.4, "half": 0.8, "heavy": "saw", "bleed": 5, "cost": 4200, "needs": {"parts": 8, "fuel": 15}, "relic": 0, "about": "Made for metal. Works on everything else too"},
	"cable": {"title": "Live cable", "klass": "engineer", "like": "glaive", "dmg": 35, "posture": 14, "speed": 1.0, "reach": 3.9, "half": 1.35, "heavy": "spin", "bleed": 0, "cost": 6500, "needs": {"parts": 10, "crystal": 15}, "relic": 1, "about": "A long whip with the power left on"},
	"crutch": {"title": "Crutch", "klass": "medic", "like": "sabre", "dmg": 25, "posture": 13, "speed": 1.08, "reach": 2.7, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 1600, "needs": {"steel": 14}, "relic": 0, "about": "Quick and even. The patient won't need it back"},
	"paddles": {"title": "Defibrillator", "klass": "medic", "like": "hammer", "dmg": 40, "posture": 32, "speed": 0.78, "reach": 2.4, "half": 1.0, "heavy": "slam", "bleed": 0, "cost": 5200, "needs": {"parts": 8, "crystal": 12}, "relic": 1, "about": "Clear! Slow, and stops almost anything"},
	"fan": {"title": "Frost fan", "klass": "mage", "like": "daggers", "dmg": 19, "posture": 6, "speed": 1.55, "reach": 2.0, "half": 0.9, "heavy": "flurry", "bleed": 0, "cost": 1600, "needs": {"steel": 8, "crystal": 6}, "relic": 0, "about": "Very fast, so the third blow is never far away"},
	"mace": {"title": "Crystal mace", "klass": "mage", "like": "hammer", "dmg": 41, "posture": 30, "speed": 0.75, "reach": 2.7, "half": 1.0, "heavy": "slam", "bleed": 0, "cost": 4200, "needs": {"steel": 15, "crystal": 15}, "relic": 0, "about": "Slow. Made for breaking ice"},
	# 6.3: magic items for the second hand of the classes that shoot. "magic": no swing, combat/own.gd holds what they do
	"ball": {"title": "Crystal ball", "klass": "gun", "magic": true, "like": "daggers", "dmg": 15, "posture": 6, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"crystal": 6}, "relic": 0, "about": "Marks an enemy. Your next shot at it hits twice as hard"},
	"ledger": {"title": "Golden ledger", "klass": "gun", "magic": true, "like": "daggers", "dmg": 17, "posture": 7, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 4800, "needs": {"parts": 6, "crystal": 14}, "relic": 0, "about": "Its pages note debts. Collect them all at once"},
	"case": {"title": "Cursed briefcase", "klass": "blast", "magic": true, "like": "pipe", "dmg": 25, "posture": 14, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"crystal": 6}, "relic": 0, "about": "Something in there grabs and slaps. Open it wide and it eats"},
	"skull": {"title": "Ember skull", "klass": "blast", "magic": true, "like": "pipe", "dmg": 22, "posture": 8, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 4800, "needs": {"fuel": 20, "crystal": 14}, "relic": 0, "about": "Spits fire ghosts. Its scream blows up whatever burns"},
	"vials": {"title": "Mixed vials", "klass": "medic", "magic": true, "like": "daggers", "dmg": 19, "posture": 8, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"crystal": 6}, "relic": 0, "about": "Acid, ice, fire, one after the other. Or all at once"},
	"heart": {"title": "Beating heart", "klass": "medic", "magic": true, "like": "daggers", "dmg": 13, "posture": 6, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 4800, "needs": {"parts": 6, "crystal": 14}, "relic": 0, "about": "A pulse all round you. In time with the beat it hits double"},
	"globe": {"title": "Snow globe", "klass": "mage", "magic": true, "like": "sabre", "dmg": 20, "posture": 8, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"crystal": 6}, "relic": 0, "about": "Shake it and a snowstorm travels with you"},
	"stormorb": {"title": "Storm orb", "klass": "mage", "magic": true, "like": "sabre", "dmg": 20, "posture": 7, "speed": 1.0, "reach": 2.5, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 4800, "needs": {"parts": 6, "crystal": 14}, "relic": 0, "about": "Floats where you send it and zaps. You can swap places with it"}}
## Fired with the shoot key while any melee weapon is in hand. Every shot uses "ammo" from the magazine; a reload takes "ammo" goods from your own stock.
## Guns are support: they finish, interrupt and pull, but a player who never parries should still lose to a boss.
const GUNS := {
	"pistol": {"title": "Severance pistol", "klass": "gun", "dmg": 16, "posture": 4, "shots": 1, "spread": 0.03, "wait": 0.34, "mag": 8, "reload": 1.5, "range": 15.0, "speed": 30.0, "pierce": 0, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "Light and quick to reload"},
	"shotgun": {"title": "Golden handshake", "klass": "gun", "dmg": 9, "posture": 7, "shots": 7, "spread": 0.32, "wait": 0.95, "mag": 2, "reload": 1.9, "range": 7.5, "speed": 26.0, "pierce": 0, "cost": 2400, "needs": {"steel": 20, "parts": 3}, "relic": 0, "about": "Close range. Staggers small creatures"},
	"rail": {"title": "Rail rifle", "klass": "gun", "dmg": 78, "posture": 16, "shots": 1, "spread": 0.0, "wait": 1.6, "mag": 1, "reload": 2.1, "range": 26.0, "speed": 70.0, "pierce": 5, "cost": 5500, "needs": {"arms": 5, "crystal": 15}, "relic": 0, "about": "One shot goes through everything in line"},
	"cannon": {"title": "Portal cannon", "klass": "blast", "dmg": 60, "posture": 30, "shots": 1, "spread": 0.0, "wait": 1.2, "mag": 2, "reload": 2.8, "range": 14.0, "speed": 15.0, "pierce": 0, "blast": 2.8, "cost": 9500, "needs": {"arms": 10, "golem": 2}, "relic": 1, "about": "Slow shot, big blast"},
	"rivet": {"title": "Rivet gun", "klass": "engineer", "like": "pistol", "dmg": 13, "posture": 5, "shots": 1, "spread": 0.03, "wait": 0.34, "mag": 8, "reload": 1.5, "range": 15.0, "speed": 30.0, "pierce": 0, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "Light and quick to reload. Puts things in their place"},
	"arc": {"title": "Arc thrower", "klass": "engineer", "like": "shotgun", "dmg": 9, "posture": 6, "shots": 7, "spread": 0.3, "wait": 0.95, "mag": 2, "reload": 1.9, "range": 8.0, "speed": 26.0, "pierce": 0, "cost": 2400, "needs": {"steel": 20, "parts": 3}, "relic": 0, "about": "A handful of lightning, close up"},
	"dart": {"title": "Dart pistol", "klass": "medic", "like": "pistol", "dmg": 12, "posture": 4, "shots": 1, "spread": 0.03, "wait": 0.34, "mag": 8, "reload": 1.5, "range": 15.0, "speed": 30.0, "pierce": 0, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "Light and quick to reload. This may sting"},
	"needle": {"title": "Needle rifle", "klass": "medic", "like": "rail", "dmg": 74, "posture": 15, "shots": 1, "spread": 0.0, "wait": 1.55, "mag": 1, "reload": 2.0, "range": 26.0, "speed": 70.0, "pierce": 5, "cost": 5500, "needs": {"arms": 5, "crystal": 15}, "relic": 0, "about": "One needle goes through everybody in line"},
	"shard": {"title": "Shard caster", "klass": "mage", "like": "pistol", "dmg": 13, "posture": 4, "shots": 1, "spread": 0.03, "wait": 0.34, "mag": 8, "reload": 1.5, "range": 15.0, "speed": 30.0, "pierce": 0, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "Throws splinters of ice. Quick to reload"},
	"icicle": {"title": "Icicle launcher", "klass": "mage", "like": "cannon", "dmg": 58, "posture": 28, "shots": 1, "spread": 0.0, "wait": 1.2, "mag": 2, "reload": 2.8, "range": 14.0, "speed": 15.0, "pierce": 0, "blast": 2.8, "cost": 9500, "needs": {"arms": 10, "golem": 2}, "relic": 1, "about": "Slow shot, big blast"},
	"returner": {"title": "Returning Customer", "klass": "blade", "like": "pistol", "dmg": 9, "posture": 4, "shots": 1, "spread": 0.03, "wait": 0.34, "mag": 8, "reload": 1.5, "range": 15.0, "speed": 30.0, "pierce": 0, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "A throwing blade. They always come back"},
	"launcher": {"title": "Severance Package", "klass": "blast", "like": "pistol", "dmg": 27, "posture": 9, "shots": 1, "spread": 0.03, "wait": 0.45, "mag": 6, "reload": 1.7, "range": 11.0, "speed": 20.0, "pierce": 0, "blast": 1.4, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "Small grenades, one at a time"},
	# 6.2
	"cards": {"title": "Paper cuts", "klass": "blade", "like": "shotgun", "dmg": 7, "posture": 5, "shots": 6, "spread": 0.38, "wait": 0.7, "mag": 3, "reload": 1.7, "range": 8.0, "speed": 24.0, "pierce": 0, "cost": 2400, "needs": {"steel": 12, "crystal": 4}, "relic": 0, "about": "A fan of business cards. Very sharp ones"},
	"writ": {"title": "Subpoena", "klass": "blade", "like": "rail", "dmg": 66, "posture": 20, "shots": 1, "spread": 0.0, "wait": 1.5, "mag": 1, "reload": 1.9, "range": 24.0, "speed": 55.0, "pierce": 4, "cost": 5000, "needs": {"arms": 4, "crystal": 12}, "relic": 0, "about": "A javelin that is served to everybody in line"},
	"gavel": {"title": "Thrown gavel", "klass": "blade", "like": "cannon", "dmg": 46, "posture": 34, "shots": 1, "spread": 0.0, "wait": 1.0, "mag": 2, "reload": 2.4, "range": 12.0, "speed": 18.0, "pierce": 0, "blast": 1.8, "cost": 8000, "needs": {"arms": 8, "crystal": 15}, "relic": 1, "about": "Order! Lands hard on everything near it"},
	"ticker": {"title": "Money counter", "klass": "gun", "like": "pistol", "dmg": 7, "posture": 1.5, "shots": 1, "spread": 0.1, "wait": 0.21, "fast": 0.075, "mag": 30, "reload": 2.2, "range": 13.0, "speed": 30.0, "pierce": 0, "cost": 2600, "needs": {"steel": 20, "parts": 4}, "relic": 0, "about": "Hold it down and it counts. Very fast, small bullets"},
	"magnum": {"title": "Gold standard", "klass": "gun", "like": "pistol", "dmg": 36, "posture": 14, "shots": 1, "spread": 0.01, "wait": 0.62, "mag": 6, "reload": 2.0, "range": 18.0, "speed": 38.0, "pierce": 1, "cost": 6000, "needs": {"arms": 6, "crystal": 15}, "relic": 1, "about": "Six slow, heavy shots that go through one body"},
	"flamer": {"title": "Fire sale", "klass": "blast", "like": "shotgun", "dmg": 2.5, "posture": 1, "shots": 4, "spread": 0.35, "wait": 0.13, "mag": 24, "reload": 2.4, "range": 5.5, "speed": 16.0, "pierce": 2, "burn": 1.2, "cost": 3000, "needs": {"steel": 15, "fuel": 20}, "relic": 0, "about": "Everything must go. Sets what it touches on fire"},
	"cluster": {"title": "Mass layoff", "klass": "blast", "like": "shotgun", "dmg": 12, "posture": 8, "shots": 3, "spread": 0.4, "wait": 0.9, "mag": 3, "reload": 2.4, "range": 10.0, "speed": 17.0, "pierce": 0, "blast": 1.5, "shell": true, "cost": 4200, "needs": {"parts": 8, "fuel": 15}, "relic": 0, "about": "Three grenades side by side"},
	"spiker": {"title": "Rail spiker", "klass": "engineer", "like": "rail", "dmg": 62, "posture": 24, "shots": 1, "spread": 0.0, "wait": 1.5, "mag": 1, "reload": 2.0, "range": 24.0, "speed": 60.0, "pierce": 3, "cost": 5000, "needs": {"arms": 4, "steel": 30}, "relic": 0, "about": "Nails a whole queue together"},
	"tube": {"title": "Pocket mortar", "klass": "engineer", "like": "cannon", "dmg": 50, "posture": 26, "shots": 1, "spread": 0.0, "wait": 1.2, "mag": 2, "reload": 2.7, "range": 16.0, "speed": 15.0, "pierce": 0, "blast": 2.6, "cost": 8000, "needs": {"arms": 8, "parts": 10}, "relic": 1, "about": "Slow shot, big blast, fits in a toolbox"},
	"flushot": {"title": "Flu shot", "klass": "medic", "like": "shotgun", "dmg": 8.5, "posture": 6, "shots": 6, "spread": 0.3, "wait": 0.85, "mag": 3, "reload": 1.9, "range": 8.5, "speed": 26.0, "pierce": 0, "cost": 2400, "needs": {"steel": 18, "parts": 3}, "relic": 0, "about": "Six needles at once. Best up close"},
	"sprayer": {"title": "Ether sprayer", "klass": "medic", "like": "pistol", "dmg": 6.5, "posture": 1.5, "shots": 1, "spread": 0.16, "wait": 0.1, "mag": 28, "reload": 2.1, "range": 8.0, "speed": 18.0, "pierce": 1, "slow": 1.0, "cost": 3200, "needs": {"steel": 15, "fuel": 15}, "relic": 0, "about": "A cloud of sleep. Slows whoever breathes it"},
	"wand": {"title": "Magic wand", "klass": "mage", "like": "pistol", "dmg": 15, "posture": 5, "shots": 1, "spread": 0.02, "wait": 0.36, "mag": 10, "reload": 1.1, "range": 14.0, "speed": 22.0, "pierce": 0, "seeks": true, "cost": 700, "needs": {"crystal": 4}, "relic": 0, "about": "Its sparks turn towards the enemy"},
	"storm": {"title": "Storm staff", "klass": "mage", "like": "rail", "dmg": 40, "posture": 10, "shots": 1, "spread": 0.0, "wait": 0.9, "mag": 4, "reload": 2.0, "range": 16.0, "speed": 40.0, "pierce": 0, "jumps": 2, "cost": 5500, "needs": {"arms": 4, "crystal": 20}, "relic": 0, "about": "A bolt that jumps on to two more enemies"},
	# 6.3: magic items for the second hand of the Lawyer and the Engineer. They fill up again out of nothing
	"scales": {"title": "Scales of justice", "klass": "blade", "magic": true, "like": "pistol", "dmg": 20, "posture": 10, "shots": 1, "spread": 0.0, "wait": 0.6, "mag": 5, "reload": 1.6, "range": 11.0, "speed": 30.0, "pierce": 0, "cost": 900, "needs": {"crystal": 6}, "relic": 0, "about": "What an enemy did to you comes back to it"},
	"contract": {"title": "Binding contract", "klass": "blade", "magic": true, "like": "pistol", "dmg": 18, "posture": 8, "shots": 1, "spread": 0.0, "wait": 0.6, "mag": 4, "reload": 1.8, "range": 12.0, "speed": 22.0, "pierce": 0, "cost": 4800, "needs": {"steel": 20, "crystal": 14}, "relic": 0, "about": "Ties two enemies together. Hurt one and you hurt both"},
	"magnet": {"title": "Horseshoe magnet", "klass": "engineer", "magic": true, "like": "pistol", "dmg": 21, "posture": 12, "shots": 1, "spread": 0.0, "wait": 0.55, "mag": 6, "reload": 1.7, "range": 12.0, "speed": 19.0, "pierce": 0, "cost": 900, "needs": {"steel": 10, "crystal": 4}, "relic": 0, "about": "Throws the scrap that lies about. Turned round, it sends shots back"},
	"watch": {"title": "Clockwork watch", "klass": "engineer", "magic": true, "like": "pistol", "dmg": 14, "posture": 6, "shots": 1, "spread": 0.0, "wait": 0.7, "mag": 4, "reload": 1.8, "range": 10.0, "speed": 30.0, "pierce": 0, "cost": 4800, "needs": {"parts": 8, "crystal": 14}, "relic": 0, "about": "Stops one enemy in time. Wound back, it takes you 3 seconds into the past"}}


## 6.1: the older weapon this one is held, swung, heard and (until it has a picture of its own) seen as. Itself for the first twelve
static func twin(id: String) -> String:
	return String(WEAPONS.get(id, GUNS.get(id, {})).get("like", id))


## The class whose weapon this is, "" for everybody's
static func made_for(id: String) -> String:
	return String(WEAPONS.get(id, GUNS.get(id, {})).get("klass", ""))


## May somebody of this class (a FAMILIES key) hold it? A seat without a class (versus, an old save before the pick) may hold everything
static func can_hold(f: String, id: String) -> bool:
	return f == "" or made_for(id) in ["", f]


## A Liquidator hits this much harder with the lead pipe than somebody without a class, or it would be the weakest start of all
## 6.2: the classes whose main weapon shoots. They start with it in the hand, and it reloads out of nothing. The blade is their second hand
const SHOOTERS := ["gun", "blast", "medic", "mage"]


## Which hand a class fights with: "gun" or "blade"
static func main_hand(f: String) -> String:
	return "gun" if f in SHOOTERS else "blade"


## Does the gun of this player (Sim.look or a players entry) reload without ammo?
static func free_ammo(p: Dictionary) -> bool:
	return main_hand(klass_of(p)) == "gun" or bool(GUNS.get(String(p.get("gun", "")), {}).get("magic", false))      # 6.3: magic never runs out


## What the two weapon pages are called for a class: [melee, guns]
static func hands(f: String) -> Array:
	return ["Melee", "Guns"] if f == "" else (["Second", "Main"] if main_hand(f) == "gun" else ["Main", "Second"])


const OWN_PIPE := 0.5
static func own_part(f: String, id: String) -> float:
	return OWN_PIPE if f == "blast" and id == "pipe" else 0.0


const ARMOR := {
	"suit": {"title": "Business suit", "guard": 0.0, "hp": 0, "cost": 0, "needs": {}, "relic": 0, "about": "No protection. Looks sharp"},
	"vest": {"title": "Kevlar waistcoat", "guard": 0.15, "hp": 20, "cost": 1000, "needs": {"steel": 8}, "relic": 0, "about": "Light cover under the jacket"},
	"plate": {"title": "Executive plate", "guard": 0.3, "hp": 45, "cost": 5000, "needs": {"parts": 8, "crystal": 12}, "relic": 1, "about": "Full plate, tailored"}}
## 6.2: every class has four of its own ("klass"): three from the start (cost 0) and one to learn. "-": nobody's any more, only for a seat without a class
const SPELLS := {
	"bolt": {"title": "Fire bolt", "klass": "blast", "mana": 18, "cost": 0, "needs": {}, "about": "A fast bolt that bursts where it hits"},
	"frost": {"title": "Frost burst", "klass": "mage", "mana": 30, "cost": 0, "needs": {}, "about": "Slows everything around you"},
	"chain": {"title": "Chain lightning", "klass": "engineer", "mana": 38, "cost": 0, "needs": {}, "about": "Jumps between up to 5 enemies"},
	"heal": {"title": "Healing circle", "klass": "medic", "mana": 45, "cost": 0, "needs": {}, "about": "Slowly heals everyone inside"},
	"lance": {"title": "Ice lance", "klass": "mage", "mana": 26, "cost": 0, "needs": {}, "about": "Pierces a line and slows what it hits"},
	"blink": {"title": "Objection", "klass": "blade", "mana": 22, "cost": 0, "needs": {}, "about": "Step 5 m through anything, untouchable for a moment"},
	"ward": {"title": "Ward", "klass": "medic", "mana": 35, "cost": 0, "needs": {}, "about": "Soaks up the next 40 damage within 8 seconds. Friends close by get a shield too"},
	"spikes": {"title": "Stone spikes", "klass": "-", "mana": 34, "cost": 0, "needs": {}, "about": "A line of spikes that breaks posture"},
	"void": {"title": "Magnet well", "klass": "engineer", "mana": 48, "cost": 4000, "needs": {"crystal": 45}, "about": "Pulls enemies together for 3 seconds"},
	"meteor": {"title": "Meteor", "klass": "blast", "mana": 60, "cost": 6500, "needs": {"crystal": 60, "fuel": 20}, "about": "Lands on your aim a second later. Enormous"},
	"injunction": {"title": "Injunction", "klass": "blade", "mana": 24, "cost": 0, "needs": {}, "about": "Stamps one enemy, and it can't move or strike for 2 seconds"},
	"blades": {"title": "Fine print", "klass": "blade", "mana": 38, "cost": 0, "needs": {}, "about": "Six ghost blades circle you for 5 seconds and cut what comes near"},
	"verdict": {"title": "Final verdict", "klass": "blade", "mana": 58, "cost": 6000, "needs": {"crystal": 55, "steel": 20}, "about": "A giant sword falls on your aim"},
	"coins": {"title": "Coin toss", "klass": "gun", "mana": 20, "cost": 0, "needs": {}, "about": "Five gold coins in a fan. They pin what they hit"},
	"smoke": {"title": "Smoke screen", "klass": "gun", "mana": 30, "cost": 0, "needs": {}, "about": "Smoke on your aim for 4 seconds. Nothing in it can shoot or charge from afar"},
	"bull": {"title": "Bull market", "klass": "gun", "mana": 36, "cost": 0, "needs": {}, "about": "You shoot half again as fast for 6 seconds"},
	"crash": {"title": "Market crash", "klass": "gun", "mana": 56, "cost": 6000, "needs": {"crystal": 50, "arms": 4}, "about": "Bullets rain on your aim for 3 seconds"},
	"mines": {"title": "Notice period", "klass": "blast", "mana": 34, "cost": 0, "needs": {}, "about": "Three mines on your aim. They go off when something comes near, or after 10 seconds"},
	"shock": {"title": "Golden parachute", "klass": "blast", "mana": 28, "cost": 0, "needs": {}, "about": "A blast around you that throws everything back"},
	"coil": {"title": "Tesla coil", "klass": "engineer", "mana": 40, "cost": 0, "needs": {}, "about": "A coil on your aim zaps up to 3 enemies every second, for 8 seconds"},
	"barrier": {"title": "Firewall", "klass": "engineer", "mana": 30, "cost": 0, "needs": {}, "about": "A wall in front of you stops shots and slows creatures for 6 seconds"},
	"transfuse": {"title": "Transfusion", "klass": "medic", "mana": 32, "cost": 0, "needs": {}, "about": "A red beam. Part of the damage heals you and friends close by"},
	"quarantine": {"title": "Quarantine", "klass": "medic", "mana": 54, "cost": 5500, "needs": {"crystal": 50, "fuel": 15}, "about": "Gas on your aim for 5 seconds. It hurts, and what breathes it takes 25% more"},
	"orb": {"title": "Frozen orb", "klass": "mage", "mana": 36, "cost": 0, "needs": {}, "about": "A slow orb rolls ahead and freezes what it passes"},
	"blizzard": {"title": "Blizzard", "klass": "mage", "mana": 58, "cost": 6500, "needs": {"crystal": 70}, "about": "A storm on your aim for 4 seconds. It slows, chills and hurts"}}


static func can_cast(f: String, id: String) -> bool:
	return SPELLS.has(id) and (f == "" or String(SPELLS[id].klass) == f)


## The spells of a class, the one to learn last. Without a class: all the older ones
static func spells_of(f: String) -> Array:
	if f == "":
		return OLD_SPELLS.duplicate()
	var own := SPELLS.keys().filter(func(id: String) -> bool: return String(SPELLS[id].klass) == f)
	return own.filter(func(id: String) -> bool: return int(SPELLS[id].cost) == 0) + own.filter(func(id: String) -> bool: return int(SPELLS[id].cost) > 0)


const OLD_SPELLS := ["bolt", "frost", "chain", "heal", "lance", "blink", "ward", "spikes", "void", "meteor"]


static func knows(c: Dictionary, id: String) -> bool:
	return SPELLS.has(id) and (int(SPELLS[id].cost) == 0 or id in c.get("known_spells", []))


## What a class has on its four keys: what it knows of its own, in the order of SPELLS. An empty key is ""
static func spell_keys(f: String, c: Dictionary) -> Array:
	var out := spells_of(f).filter(func(id: String) -> bool: return knows(c, id)).slice(0, 4)
	while out.size() < 4:
		out.append("")
	return out


## Spells of another class leave the keys, and the class's own take their place
static func own_spells(p: Dictionary, c: Dictionary, f: String) -> void:
	if f == "" or not p.get("spells") is Array:
		return
	if p.spells.size() != 4 or p.spells.any(func(id: Variant) -> bool: return String(id) != "" and not can_cast(f, String(id))):
		p.spells = spell_keys(f, c)


## branch -> skills in order. A skill opens once "after" points are spent in its branch. add: what each rank adds to fighter or company stats
const BRANCHES := {"fight": "Fighter", "gun": "Gunner", "magic": "Mage", "trade": "Tycoon"}
const SKILLS := {
	"stamina": {"branch": "fight", "title": "Stamina", "most": 5, "after": 0, "add": {"stamina": 12.0, "regen": 0.05}, "about": "+12 stamina, and it returns 5% faster"},
	"health": {"branch": "fight", "title": "Health", "most": 5, "after": 0, "add": {"hp": 12.0}, "about": "+12 health"},
	"blade": {"branch": "fight", "title": "Blade work", "most": 4, "after": 2, "add": {"melee": 0.07}, "about": "+7% melee damage"},
	"roll": {"branch": "fight", "title": "Light feet", "most": 3, "after": 3, "add": {"roll_cost": -0.1, "speed": 0.03}, "about": "Rolls cost 10% less, and you move 3% faster"},
	"riposte": {"branch": "fight", "title": "Riposte", "most": 3, "after": 5, "add": {"parry_posture": 0.12, "riposte": 0.2}, "about": "Parries break posture 12% faster. Your next hit within 2 s deals +20%"},
	"leech": {"branch": "fight", "title": "Bloodthirst", "most": 2, "after": 8, "add": {"leech": 0.03}, "about": "Heal 3% of the melee damage you deal"},
	"aim": {"branch": "gun", "title": "Marksman", "most": 5, "after": 0, "add": {"gun": 0.08}, "about": "+8% gun damage"},
	"mag": {"branch": "gun", "title": "Bigger magazines", "most": 3, "after": 0, "add": {"mag": 0.25}, "about": "+25% shots before a reload, at least one"},
	"reload": {"branch": "gun", "title": "Fast hands", "most": 3, "after": 2, "add": {"reload": 0.15}, "about": "Reload 15% faster"},
	"weak": {"branch": "gun", "title": "Weak spots", "most": 3, "after": 4, "add": {"gun_stagger": 0.25}, "about": "+25% gun damage to staggered enemies"},
	"pierce": {"branch": "gun", "title": "Hard points", "most": 2, "after": 6, "add": {"pierce": 1.0}, "about": "Bullets pass through 1 more enemy"},
	"blast": {"branch": "gun", "title": "Explosive exit", "most": 1, "after": 8, "add": {"gun_blast": 1.0}, "about": "Enemies you shoot dead explode"},
	"mana": {"branch": "magic", "title": "Deep reserves", "most": 5, "after": 0, "add": {"mana": 12.0}, "about": "+12 mana"},
	"flow": {"branch": "magic", "title": "Flow", "most": 3, "after": 0, "add": {"mana_regen": 0.3}, "about": "+0.3 mana a second"},
	"power": {"branch": "magic", "title": "Spell power", "most": 5, "after": 2, "add": {"spell": 0.08}, "about": "+8% spell damage"},
	"thrift": {"branch": "magic", "title": "Thrifty casting", "most": 3, "after": 4, "add": {"spell_cost": -0.07}, "about": "Spells cost 7% less"},
	"mend": {"branch": "magic", "title": "Field medic", "most": 3, "after": 5, "add": {"heal": 0.15}, "about": "Flasks and healing circles heal 15% more"},
	"finale": {"branch": "magic", "title": "Finale", "most": 3, "after": 7, "add": {"ult": 0.12}, "about": "Ultimate charges and hits 12% harder"},
	"deals": {"branch": "trade", "title": "Better deals", "most": 4, "after": 0, "add": {"sell": 0.02}, "about": "Sell goods for 2% more"},
	"terms": {"branch": "trade", "title": "Good terms", "most": 3, "after": 0, "add": {"loan": 0.1}, "about": "Loans cost 10% less interest"},
	"frugal": {"branch": "trade", "title": "Procurement", "most": 3, "after": 2, "add": {"build_cost": -0.04}, "about": "Buildings cost 4% less"},
	"hardhat": {"branch": "trade", "title": "Safety standards", "most": 3, "after": 3, "add": {"build_hp": 0.12}, "about": "Your buildings take 12% less damage"},
	"output": {"branch": "trade", "title": "Efficiency", "most": 4, "after": 5, "add": {"output": 0.04}, "about": "Everything you own works 4% faster"},
	"crown": {"branch": "trade", "title": "Market maker", "most": 2, "after": 8, "add": {"dividend": 0.05}, "about": "Companies you own pay 5% more of their profit"}}


## Skills that do nothing in a shared company (no other company can be owned there): not shown and not learned in together mode
const NOT_TOGETHER := ["crown"]


## Adds up what a company's or fighter's skills give, e.g. stat(c.skills, "stamina")
static func stat(skills: Dictionary, what: String) -> float:
	var n := 0.0
	for id: String in skills:
		if SKILLS.has(id):
			n += float(SKILLS[id].add.get(what, 0.0)) * int(skills[id])
		else:                             # 6.3: a class's own tree
			n += float(SkillTree.node(id).get("add", {}).get(what, 0.0))
	return n


## What casting a spell costs, after the skills that make spells cheaper: all of them, or this one
static func mana_cost(skills: Dictionary, id: String) -> float:
	return float(SPELLS[id].mana) * maxf(0.2, 1.0 + stat(skills, "spell_cost") - stat(skills, "less_" + id))


static func spent(skills: Dictionary, branch: String) -> int:
	var n := 0
	for id: String in skills:
		if SKILLS.has(id) and SKILLS[id].branch == branch:
			n += int(skills[id])
	return n


## "" = this rank can be learned, otherwise why not
static func can_learn(c: Dictionary, id: String) -> String:
	if not SKILLS.has(id):
		return "No such skill"
	var d: Dictionary = SKILLS[id]
	if int(c.skills.get(id, 0)) >= d.most:
		return "Fully learned"
	var miss: int = d.after - spent(c.skills, d.branch)
	if miss > 0:
		return "Spend %d more in %s first" % [miss, BRANCHES[d.branch]]
	return "" if int(c.points) > 0 else "You need a skill point"


const XP_FIRST := 120                 # experience for level 2 (was 60: a nest and its guards gave two levels)
const XP_MORE := 45                   # and this much more for each level after


static func xp_for(level: int) -> int:      # experience from this level to the next
	return XP_FIRST + XP_MORE * (level - 1)


# ---- items with traits ----

## 6.3: what the light and the heavy key do with every item, for the Gear page. The rules are in combat/own.gd
const ATTACKS := {
	"sabre": ["The third cut turns a blow aside", "Dash through a row of them and cut them all"],
	"spear": ["Hits before they reach you", "Plant a flag. Near it your team hits 20% harder"],
	"edge": ["Each cut hangs in the air and cuts again a second later", "Tear the air open. It drags them in"],
	"glaive": ["Wide sweeps for whole groups", "Throw it. It saws its way out and back"],
	"scales": ["Hits harder the more an enemy hurt you", "Everyone you weighed falls to their knees"],
	"contract": ["Ties two enemies. Hurt one and the other feels it", "Yank them all into one heap"],
	"returner": ["Cuts on the way out and on the way back", "It circles over one spot for 2 seconds"],
	"cards": ["Cards stay stuck in them", "All the cards fly back to you, through everyone"],
	"writ": ["Nails one to the spot", "Rip it out, and them with it, back to you"],
	"gavel": ["Lands hard on everything near it", "Three knocks, each wider than the last"],
	"pistol": ["Every fourth shot hits twice as hard", "Empty the whole magazine from the hip"],
	"ticker": ["Fires faster the longer you hold it", "A stream of bullets while you hold the key"],
	"shotgun": ["Strong up close. It shoves you back a step", "Both barrels. Throws everyone in front of you"],
	"rail": ["Goes through everyone in line", "A beam you can sweep with the mouse"],
	"magnum": ["Six slow, heavy shots", "A golden bullet. If it kills, it pays you"],
	"ball": ["Marks one. Your next shot at it hits twice as hard", "Everyone around you slows down"],
	"ledger": ["Three pages note a debt on whoever they hit", "Collect. Old debts burst hardest"],
	"daggers": ["Very fast, and cuts bleed", "Vanish and come out behind them, cutting"],
	"bayonet": ["Every stab fires a shot too", "Charge with one of them on the point"],
	"knuckles": ["Faster with every hit in a row", "An uppercut that knocks them over"],
	"bar": ["Slow and heavy. Slows what it hits", "A stack of gold falls where you aim"],
	"launcher": ["Small grenades that bounce once", "Leave a parcel. Press again to set it off"],
	"flamer": ["Leaves the ground burning", "A fire ball. It sets off every burning patch"],
	"cluster": ["Three grenades side by side", "Six fall in a ring around you"],
	"cannon": ["A slow shot with a big blast", "Open a portal. Your shots come out of it"],
	"case": ["A hand drags one closer and slaps it", "It opens wide and swallows small ones whole"],
	"skull": ["Fire ghosts that find their own way", "A scream that blows up whatever burns"],
	"pipe": ["Swing at a shot and it flies back", "Hit one out of the park"],
	"hammer": ["Breaks shields", "Leap, land and leave a crater"],
	"ripper": ["Hold it and it keeps cutting", "It drags you straight through them"],
	"wrecker": ["Clears everything around you", "Hold to whirl it, then let the ball go"],
	"wrench": ["Hits hard, and keeps your turrets running", "Clamp one, then rip its armour off"],
	"breaker": ["Short, hard jabs that break balance", "Split the ground in front of you"],
	"grinder": ["Hold it. The sparks set them on fire", "Shoot the disc. It bounces off walls"],
	"cable": ["The tip cracks harder than the rest", "Wrap one up and shock everyone near it"],
	"magnet": ["Throws the scrap that lies about", "Turned round, it sends shots back"],
	"watch": ["One stops in time. Later all your damage lands at once", "Go back 3 seconds, with the health you had"],
	"rivet": ["Rivets stay in them", "Send a current through every rivet"],
	"arc": ["A handful of lightning up close", "A fence of current for 5 seconds"],
	"spiker": ["Nails them to the wall behind them", "A row of spikes comes out of the ground"],
	"tube": ["A slow shot with a big blast", "Stand it up. It fires by itself"],
	"dart": ["Each dart adds more poison", "Overdose: all the poison at once"],
	"flushot": ["Six needles. They make one sick", "The sick sneeze on everyone near them"],
	"sprayer": ["A slowing cloud", "A cloud of sleep where you aim"],
	"needle": ["Draws blood, and you heal", "A thread through everyone, pulled tight"],
	"vials": ["Acid, ice, fire, one after the other", "All three at once"],
	"heart": ["A pulse around you. In time with the beat it hits double", "Tie your health to a friend's for a while"],
	"drip": ["Long and narrow. Pushes them back", "Put it down. Whoever stands near it heals"],
	"bonesaw": ["Every cut in the same one goes deeper", "Take a limb. After that it hits half as hard"],
	"crutch": ["The third blow trips them", "Vault over them and land with both feet"],
	"paddles": ["Each jolt slows them", "Clear! A big shock. It gets a friend back up"],
	"wand": ["Sparks that turn towards the enemy", "Draw a rune. It keeps shooting"],
	"shard": ["Splinters stay stuck in them", "Break every splinter at once"],
	"storm": ["Jumps on to two more enemies", "Five bolts walk away from you"],
	"icicle": ["Leaves a wall of ice where it lands", "Hold it and the icicle grows, then let go"],
	"globe": ["A snowstorm that travels with you", "Catch one inside the globe"],
	"stormorb": ["Send it out and it keeps zapping", "Swap places with it. Thunder at both ends"],
	"cane": ["The third blow freezes", "A ring of ice around you"],
	"fan": ["Every stroke sends a cutting wind", "A gust that blows everyone away, shots too"],
	"mace": ["Breaks off crystals. Pick them up for mana", "Smash what is frozen, and the pieces hit the rest"],
	"scythe": ["Sweeps and slows whole groups", "Ride it. It leaves ice behind you"]}
## The heavy one in two or three words, for the line above the keys (UiHud.special_now)
const HEAVY := {
	"sabre": "Dash cut",
	"spear": "Plant a flag",
	"edge": "Tear the air",
	"glaive": "Throw the saw",
	"scales": "Weigh them down",
	"contract": "Yank them in",
	"returner": "Circling throw",
	"cards": "Call the cards back",
	"writ": "Rip it out",
	"gavel": "Three knocks",
	"pistol": "Empty the magazine",
	"ticker": "Stream of bullets",
	"shotgun": "Both barrels",
	"rail": "Sweeping beam",
	"magnum": "Golden bullet",
	"ball": "Slow them all",
	"ledger": "Collect the debts",
	"daggers": "Vanish behind them",
	"bayonet": "Bayonet charge",
	"knuckles": "Uppercut",
	"bar": "Falling gold",
	"launcher": "Leave a parcel",
	"flamer": "Fire ball",
	"cluster": "Ring of grenades",
	"cannon": "Open a portal",
	"case": "Swallow them",
	"skull": "Scream",
	"pipe": "Out of the park",
	"hammer": "Leap and land",
	"ripper": "Drag through",
	"wrecker": "Whirl the ball",
	"wrench": "Rip their armor",
	"breaker": "Split the ground",
	"grinder": "Shoot the disc",
	"cable": "Wrap and shock",
	"magnet": "Send shots back",
	"watch": "Go back 3 seconds",
	"rivet": "Shock the rivets",
	"arc": "Fence of current",
	"spiker": "Row of spikes",
	"tube": "Set it up",
	"dart": "Overdose",
	"flushot": "Make them sneeze",
	"sprayer": "Cloud of sleep",
	"needle": "Pull the thread",
	"vials": "All three vials",
	"heart": "Tie your health",
	"drip": "Set it down",
	"bonesaw": "Take a limb",
	"crutch": "Vault over",
	"paddles": "Clear!",
	"wand": "Draw a rune",
	"shard": "Break the splinters",
	"storm": "Five bolts",
	"icicle": "Grow an icicle",
	"globe": "Catch one inside",
	"stormorb": "Swap places",
	"cane": "Ring of ice",
	"fan": "Big gust",
	"mace": "Smash the frozen",
	"scythe": "Ride the scythe"}


## Every trait changes how you play. title goes in front of an item's name, of behind it. for: "melee", "gun" or "both". tier: the lowest item tier that can have it.
## Both items in hand share one set of traits, so a gun's trait can set up a sword's. All numbers are in TUNE below.
## elite: what an elite creature with this trait does, tell: how you can see it coming. color: for its glow, on creatures and on items
const TRAITS := {
	# answers to a parry
	"litigious": {"title": "Litigious", "of": "Legal Action", "for": "melee", "tier": 1, "color": Color("ffe08a"), "about": "A parry serves papers. Your next heavy blow on that enemy within 6 s deals 60% more"},
	"inflammatory": {"title": "Inflammatory", "of": "Burning Bridges", "for": "melee", "tier": 0, "color": Color("ff6a2a"), "about": "Parries set the attacker on fire",
		"elite": "Its blows leave the ground burning", "tell": "Embers fall from it"},
	"vampiric": {"title": "Dividend", "of": "Regular Dividends", "for": "melee", "tier": 1, "color": Color("d8304a"), "about": "A perfect parry gives back 5 health"},
	"fasttracked": {"title": "Fast-Tracked", "of": "Early Promotion", "for": "melee", "tier": 1, "color": Color("9be564"), "about": "After a perfect parry you swing 25% faster for 3 s",
		"elite": "It moves faster and rests less between attacks", "tell": "It leaves a streak behind it"},
	"rearming": {"title": "Rearming", "of": "Restocking", "for": "melee", "tier": 1, "color": Color("c8b070"), "about": "Every parry slips a free shot into your gun"},
	"spellbound": {"title": "Spellbound", "of": "Quick Thinking", "for": "melee", "tier": 2, "color": Color("b06bff"), "about": "Within 2 s of a parry, a spell costs half as much mana"},
	# rolling and standing in the right place
	"coldcalling": {"title": "Cold-Calling", "of": "Cold Calls", "for": "melee", "tier": 0, "color": Color("7fd4ff"), "about": "Rolls leave frost behind. It slows creatures, and nothing on it recovers its balance",
		"elite": "Frost spreads where it strikes. It slows you", "tell": "Its breath smokes"},
	"reciprocal": {"title": "Reciprocal", "of": "Fair Exchange", "for": "melee", "tier": 1, "color": Color("8ad0c0"), "about": "Roll through an attack and your next blow within 1.5 s deals 70% more"},
	"backdated": {"title": "Backdated", "of": "Office Politics", "for": "melee", "tier": 0, "color": Color("a08cc0"), "about": "Blows from behind deal 45% more. From the front, 10% less"},
	# heavy blows
	"acquisitive": {"title": "Acquisitive", "of": "Mergers", "for": "melee", "tier": 1, "color": Color("7a5cff"), "about": "Winding up a heavy blow drags nearby creatures in front of you"},
	"disruptive": {"title": "Disruptive", "of": "Interruption", "for": "melee", "tier": 1, "color": Color("ffd23f"), "about": "A heavy blow that lands while the enemy winds up breaks twice the posture"},
	"terminating": {"title": "Terminating", "of": "Early Retirement", "for": "melee", "tier": 2, "color": Color("c0c0c8"), "about": "Heavy blows finish any ordinary creature below 30% health and give their stamina back"},
	"combustible": {"title": "Combustible", "of": "Hostile Combustion", "for": "melee", "tier": 2, "color": Color("ff8f1f"), "about": "A heavy blow on a burning enemy blows up the rest of the fire, three times as hot, over everything near it",
		"elite": "It blows up when it falls. Get away", "tell": "It swells and glows brighter as it weakens"},
	# rhythm
	"compounding": {"title": "Compounding", "of": "Compound Interest", "for": "melee", "tier": 2, "color": Color("35d0ba"), "about": "Every blow you land adds 2% damage, up to 25%. Being hurt sets it back to nothing"},
	"shocking": {"title": "Shocking", "of": "Shocking News", "for": "melee", "tier": 1, "color": Color("9ad8ff"), "about": "The third blow of a combo throws lightning at two more enemies"},
	"echoing": {"title": "Echoing", "of": "Endless Meetings", "for": "melee", "tier": 3, "color": Color("c9b8ff"), "about": "The third blow of a combo lands again half a second later, for half the damage",
		"elite": "Every blow comes twice", "tell": "A second shadow trails its arms"},
	"overworked": {"title": "Overworked", "of": "Overtime", "for": "melee", "tier": 1, "color": Color("ff9a9a"), "about": "Blows deal 35% more while your stamina is under a quarter"},
	# staying alive
	"theatrical": {"title": "Theatrical", "of": "the Grand Finale", "for": "melee", "tier": 2, "color": Color("ffb3e6"), "about": "Every beat you hit in your ultimate heals you, up to 12 health"},
	"insured": {"title": "Insured", "of": "the Golden Parachute", "for": "melee", "tier": 2, "color": Color("ffcf5a"), "about": "The blow that should kill you leaves you with 1 health instead. Works again after a rest at headquarters",
		"elite": "It gets up once after you kill it", "tell": "A golden shell surrounds it until it's used up"},
	"catered": {"title": "Catered", "of": "the Liquid Lunch", "for": "melee", "tier": 0, "color": Color("8fe0a0"), "about": "You move at full speed while you drink a flask, and the first blow after it deals 50% more"},
	"renewable": {"title": "Renewable", "of": "Renewal", "for": "melee", "tier": 0, "color": Color("5aa9ff"), "about": "Kills give back 12 mana. So does breaking an enemy's posture"},
	"leveraged": {"title": "Leveraged", "of": "Heavy Debt", "for": "melee", "tier": 3, "color": Color("ff3b30"), "about": "You deal 35% more damage and take 35% more",
		"elite": "It hits harder and is hurt more easily", "tell": "It glows red"},
	# guns
	"final": {"title": "Final", "of": "Final Notice", "for": "gun", "tier": 1, "color": Color("ff7a45"), "about": "The last shot in the magazine explodes"},
	"frozen": {"title": "Frozen-Asset", "of": "Frozen Assets", "for": "gun", "tier": 0, "color": Color("a8e6ff"), "about": "Shots slow creatures, and nothing you hit recovers its balance for 2 s"},
	"burnout": {"title": "Burnout", "of": "Burnout", "for": "gun", "tier": 1, "color": Color("ff5a1f"), "about": "Every third shot sets what it hits on fire"},
	"networking": {"title": "Networking", "of": "Good Connections", "for": "gun", "tier": 1, "color": Color("66d9e8"), "about": "A shot that hits jumps on to the nearest other enemy for 60% of the damage"},
	"punctual": {"title": "Punctual", "of": "Perfect Timing", "for": "gun", "tier": 0, "color": Color("d0e890"), "about": "Shots fired within a second of a roll or a parry deal 60% more"},
	"facetoface": {"title": "Face-to-Face", "of": "Personal Service", "for": "gun", "tier": 0, "color": Color("f0a070"), "about": "Within 4 m your shots break twice the posture and hurt 30% more. Past 8 m they do half"},
	"justintime": {"title": "Just-in-Time", "of": "Lean Logistics", "for": "gun", "tier": 2, "color": Color("9be5c0"), "about": "Press reload again halfway through to finish at once and load shots that hurt 30% more. Miss the moment and it jams"},
	"predatory": {"title": "Predatory", "of": "Predatory Pricing", "for": "gun", "tier": 2, "color": Color("e05a8a"), "about": "Shots aimed at a staggered enemy take nothing from the magazine"},
	"weighty": {"title": "Weighty", "of": "Weighty Arguments", "for": "gun", "tier": 1, "color": Color("b0a090"), "about": "Shots push creatures back, and into a wall hurts",
		"elite": "Nothing makes it flinch, and its balance is hard to break", "tell": "Stone plates cover its shoulders"},
	"overdrawn": {"title": "Overdrawn", "of": "the Overdraft", "for": "gun", "tier": 3, "color": Color("a0102a"), "about": "With an empty magazine you keep shooting, and pay for each shot in health"},
	"targeted": {"title": "Targeted", "of": "Targeted Marketing", "for": "gun", "tier": 2, "color": Color("ff66c4"), "about": "Shots bend towards the enemy you're locked on to"},
	# either
	"clawback": {"title": "Clawback", "of": "Clawbacks", "for": "both", "tier": 1, "color": Color("e04848"), "about": "After you're hurt, landing hits within 3 s wins back up to a fifth of what you lost",
		"elite": "It heals when it hurts you", "tell": "Red threads run from you to it"},
	"desperate": {"title": "Desperate", "of": "Last Resorts", "for": "both", "tier": 2, "color": Color("ff8080"), "about": "Below 30% health you deal 30% more and get your breath back twice as fast"},
	"sponsored": {"title": "Sponsored", "of": "Generous Sponsors", "for": "both", "tier": 1, "color": Color("ffa94d"), "about": "Every fifth hit also throws a fire bolt",
		"elite": "It throws bolts between its blows. They can be parried back", "tell": "A spark circles it"},
	"contagious": {"title": "Contagious", "of": "Going Viral", "for": "both", "tier": 2, "color": Color("88cc44"), "about": "An enemy that dies burning, bleeding or slowed passes it on to everything near it"}}
## The numbers behind them. Fighter and Foes read these
const TUNE := {
	"mark_time": 6.0, "mark": 0.6, "burn": 8.0, "burn_part": 0.4, "burn_most": 60.0, "blow_up": 3.0, "vampiric": 5.0, "fast": 1.25, "fast_time": 3.0, "spell_time": 2.0, "spell_part": 0.5,
	"frost_r": 2.0, "frost_time": 3.0, "dodge_time": 1.5, "dodge": 0.7, "behind": 0.45, "front": -0.1, "pull": 6.0, "disrupt": 2.0, "finish": 0.3,
	"compound": 0.02, "compound_most": 0.25, "shock": 0.6, "echo": 0.5, "echo_wait": 0.5, "tired": 0.25, "over": 0.35, "theatre": 12.0, "mana": 12.0, "drink": 0.5,
	"debt": 0.35, "debt_hurt": 0.35, "last_r": 2.4, "last": 0.6, "cold": 2.0, "jump": 6.0, "jump_part": 0.6, "prompt_time": 1.0, "prompt": 0.6, "close": 4.0, "close_part": 0.3, "far": 8.0,
	"jit_from": 0.45, "jit_to": 0.62, "jit": 0.3, "jam": 0.6, "push": 1.2, "slam": 18.0, "blood": 2.0, "blood_wait": 5.0, "bend": 3.2,
	"claw": 0.2, "claw_part": 0.15, "earned": 8.0, "claw_time": 3.0, "low": 0.3, "low_dmg": 0.3, "low_regen": 2.0, "every": 5, "bolt": 0.4, "spread_r": 4.0}
## Worth showing with any gun that has traits
const GUN_NOTE := "Bosses only feel a gun's traits for 8 s after you parry"
const TIERS := ["Common", "Fine", "Rare", "Legendary"]
const SLOTS := [1, 2, 2, 3]           # traits on an item of that tier
const TIER_VALUE := [250, 800, 2200, 5500]
## What can turn up at each tier. Later ones include some of what came before
const DROPS := [["pipe", "sabre", "daggers", "pistol"], ["sabre", "daggers", "spear", "hammer", "pistol", "shotgun"], ["spear", "hammer", "ripper", "sabre", "shotgun", "rail"], ["ripper", "hammer", "edge", "glaive", "rail", "cannon"]]


## What one ordinary blow does to a building, for weapons, or one pull of the trigger, for guns. Heavy tools wreck, blades scratch
const WRECK := {"pipe": 0.6, "sabre": 0.4, "daggers": 0.3, "spear": 0.35, "hammer": 0.8, "ripper": 0.65, "edge": 0.45, "glaive": 0.45, "pistol": 0.35, "shotgun": 0.35, "rail": 0.3, "cannon": 1.0}
static func vs_build(id: String) -> float:
	var d: Dictionary = WEAPONS.get(id, GUNS.get(id, {}))
	return float(d.get("dmg", 0)) * int(d.get("shots", 1)) * WRECK.get(twin(id), 0.4)


static func is_gun(base: String) -> bool:
	return GUNS.has(base)


## Can this trait sit on an item with this base and tier?
static func fits(trait_id: String, base: String, tier: int) -> bool:
	var d: Dictionary = TRAITS.get(trait_id, {})
	return not d.is_empty() and d.tier <= tier and d.for in ["both", "gun" if is_gun(base) else "melee"]


## 6.1: what can turn up at a tier for these classes: their own weapons, each at the tiers of the one it is like
static func drops(tier: int, classes: Array) -> Array:
	var out := []
	for id: String in WEAPONS.keys() + GUNS.keys():
		if made_for(id) in classes and twin(id) in DROPS[tier]:
			out.append(id)
	return out if not out.is_empty() else DROPS[tier]


## A new item without its id: {"base","traits","tier"}. base "" = whatever fits the tier and the classes who play (all of them without any). One trait is always as good as the tier allows
static func roll_item(rng: RandomNumberGenerator, tier: int, base := "", classes: Array = []) -> Dictionary:
	tier = clampi(tier, 0, 3)
	if not WEAPONS.has(base) and not GUNS.has(base):
		var pool := drops(tier, classes)
		base = pool[rng.randi() % pool.size()]
	var traits: Array = []
	for slot: int in SLOTS[tier]:
		traits.append(roll_trait(rng, tier, base, traits, slot == 0))
	return {"base": base, "traits": traits, "tier": tier}


## One trait that isn't in have. best: only from the item's own tier, as long as there is one.
static func roll_trait(rng: RandomNumberGenerator, tier: int, base: String, have: Array = [], best := false) -> String:
	var pool := TRAITS.keys().filter(func(id: String) -> bool: return fits(id, base, tier) and not id in have)
	var top := pool.filter(func(id: String) -> bool: return TRAITS[id].tier >= mini(tier, 2))      # there are few of the very best
	if best and not top.is_empty():
		pool = top
	return pool[rng.randi() % pool.size()] if not pool.is_empty() else ""


## "Litigious Steel Sabre of Compound Interest"
static func item_title(item: Dictionary) -> String:
	var d: Dictionary = WEAPONS.get(item.get("base", ""), GUNS.get(item.get("base", ""), {}))
	if d.is_empty():
		return "Unlabelled goods"
	var words: PackedStringArray = []
	for w: String in String(d.title).split(" "):
		words.append(w.left(1).to_upper() + w.substr(1))
	var name := " ".join(words)
	var traits: Array = item.get("traits", []).filter(func(id: Variant) -> bool: return TRAITS.has(id))
	if traits.size() > 0:
		name = TRAITS[traits[0]].title + " " + name
	if traits.size() > 1:
		name += " of " + TRAITS[traits[1]].of
	return name


## Its worth in dollars
static func item_value(item: Dictionary) -> int:
	var base: String = item.get("base", "")
	var n: float = 0.4 * WEAPONS.get(base, GUNS.get(base, {})).get("cost", 0) + TIER_VALUE[clampi(int(item.get("tier", 0)), 0, 3)]
	for id: Variant in item.get("traits", []):
		n += 150.0 * pow(2.0, TRAITS[id].tier) if TRAITS.has(id) else 0.0
	return roundi(n / 10.0) * 10


static func item_of(c: Dictionary, id: int) -> Dictionary:
	if id != 0:
		for it: Dictionary in c.get("items", []):
			if int(it.get("id", 0)) == id:
				return it
	return {}


## What a company's fighter holds: {"weapon","gun","traits":{id: true}}. An item in hand wins over the plain weapon or gun
static func held(c: Dictionary) -> Dictionary:
	var out := {"weapon": c.get("weapon", "pipe"), "gun": c.get("gun", ""), "traits": {}}
	for key: String in ["item", "gun_item"]:
		var it := item_of(c, int(c.get(key, 0)))
		var base: String = it.get("base", "")
		if base == "" or is_gun(base) != (key == "gun_item") or (key == "item" and not WEAPONS.has(base)):
			continue
		out["gun" if key == "gun_item" else "weapon"] = base
		for id: Variant in it.get("traits", []):
			if TRAITS.has(id):
				out.traits[id] = true
	return out


## Traits an elite creature can carry
static func elite_traits() -> Array:
	return TRAITS.keys().filter(func(id: String) -> bool: return TRAITS[id].has("elite"))


# ---------------------------------------------------------------- kits: six carried items make a class (version 5)

## The factory makes these (good "k_" + id, recipe "in"). "stat" is the small thing one of them does on its own; the combat agent owns the numbers.
const KIT := {
	"edge": {"title": "Whetted edge", "family": "blade", "about": "+6% melee damage", "in": {"steel": 6}, "stat": {"melee": 0.06}},
	"guard": {"title": "Parrying guard", "family": "blade", "about": "A parry gives back 10 more stamina", "in": {"steel": 6}, "stat": {"parry_sta": 10.0}},
	"plate": {"title": "Braced plate", "family": "blade", "about": "+12 health", "in": {"steel": 8}, "stat": {"hp": 12.0}},
	"sight": {"title": "Long sight", "family": "gun", "about": "+8% gun damage", "in": {"parts": 2}, "stat": {"gun": 0.08}},
	"drum": {"title": "Drum magazine", "family": "gun", "about": "+25% shots before a reload, at least one", "in": {"parts": 2}, "stat": {"mag": 0.25, "mag_n": 1.0}},
	"spring": {"title": "Quick spring", "family": "gun", "about": "Reload 12% faster", "in": {"parts": 2}, "stat": {"reload": 0.12}},
	"fuse": {"title": "Short fuse", "family": "blast", "about": "Your blasts reach 15% further", "in": {"fuel": 6}, "stat": {"blast_r": 0.15}},
	"satchel": {"title": "Satchel", "family": "blast", "about": "A new roll bomb is ready 1 second sooner", "in": {"fuel": 6}, "stat": {"charge_wait": -1.0}},
	"powder": {"title": "Black powder", "family": "blast", "about": "+10% blast damage", "in": {"fuel": 8}, "stat": {"blast": 0.10}},
	"coil": {"title": "Copper coil", "family": "engineer", "about": "Your turrets hit 15% harder", "in": {"parts": 2}, "stat": {"turret": 0.15}},
	"battery": {"title": "Fresh battery", "family": "engineer", "about": "A new turret is ready 1 second sooner", "in": {"parts": 2}, "stat": {"turret_wait": -1.0}},
	"apron": {"title": "Work apron", "family": "engineer", "about": "+12 health", "in": {"steel": 8}, "stat": {"hp": 12.0}},
	"gauze": {"title": "Gauze roll", "family": "medic", "about": "Flasks and healing circles heal 10% more", "in": {"steel": 6}, "stat": {"heal": 0.10}},
	"salts": {"title": "Vial of salts", "family": "medic", "about": "+6% melee damage", "in": {"fuel": 6}, "stat": {"melee": 0.06}},
	"scrubs": {"title": "Padded smock", "family": "medic", "about": "+12 health", "in": {"steel": 8}, "stat": {"hp": 12.0}},
	"prism": {"title": "Focus prism", "family": "mage", "about": "+10% spell damage", "in": {"fuel": 6}, "stat": {"spell": 0.10}},
	"vial": {"title": "Mana vial", "family": "mage", "about": "+12 mana", "in": {"fuel": 6}, "stat": {"mana": 12.0}},
	"rime": {"title": "Rime stone", "family": "mage", "about": "What you freeze stays frozen 0.3 s longer", "in": {"steel": 8}, "stat": {"freeze": 0.3}},
}
## "one": what a single item of the family already does, where it does anything. "two" and "four": with that many of the family
## What each rank of a class gives: "two" = rank 1 (the two items you start with), "four" = rank 2, "six" = rank 3 (RANK3, the same for every class).
## "one": what a single item of the family already does for its own class.
const FAMILIES := {
	"blade": {"title": "Swordsman", "two": "A parry leaves an enemy exposed for 6 s. Exposed enemies take 25% more from everything", "four": "A parry strikes everything within 4 m",
		"six": "Your ultimate fills 25% faster and hits 25% harder"},
	"gun": {"title": "Gunner", "two": "Bullets slow an enemy and leave it exposed for 2 s. Exposed enemies take 25% more from everything", "four": "Every parry or roll reloads your gun",
		"six": "Your ultimate fills 25% faster and hits 25% harder"},
	"blast": {"title": "Explosives expert", "one": "A roll leaves a bomb that goes off after a second",
		"two": "A roll leaves a bomb. Heavy blows burst. Your blasts leave enemies exposed for 5 s: they take 25% more from everything", "four": "Your bombs burst twice, and what you kill explodes",
		"six": "Your ultimate fills 25% faster and hits 25% harder"},
	"engineer": {"title": "Engineer", "two": "A roll sets down a small turret. What it hits is exposed for 4 s and takes 25% more from everything. The big cannon reloads faster for you", "four": "You can have two turrets, and they fire a third faster",
		"six": "Your ultimate fills 25% faster and hits 25% harder"},
	"medic": {"title": "Medic", "two": "A parry shields you and the nearest teammate. Third blows and bullets leave an enemy exposed for 5 s: it takes 25% more from everything. You revive in 1 second", "four": "Your parries, and kills near you, heal you and everyone within 8 m",
		"six": "Your ultimate fills 25% faster and hits 25% harder"},
	"mage": {"title": "Mage", "two": "Spells, bullets and third blows chill. Two chills freeze. Frozen enemies are exposed and take 25% more from everything. Heavy blows and blasts shatter them", "four": "What you freeze chills everything within 3 m, and shatters hit 50% harder",
		"six": "Your ultimate fills 25% faster and hits 25% harder"},
}
## The numbers behind kits. Fighter, Foes and Arsenal read these
const KIT_TUNE := {
	"mark_time": 6.0, "pin_time": 2.0, "crack_time": 5.0, "bonus": 0.25, "pin_slow": 0.3,
	"pin_boss": 0.5,                                                    # share of the slow that a boss feels
	"sweep_r": 4.0, "sweep": 1.0, "sweep_posture": 20.0,                # blade four: share of the weapon's damage
	"charge_wait": 3.0, "charge_least": 1.0, "charge_fuse": 1.0, "charge_dmg": 40.0, "charge_r": 2.6, "charge_posture": 30.0,
	"burst": 0.4, "burst_r": 2.2, "burst_posture": 10.0, "burst_wait": 0.35,      # blast two: share of the heavy blow's damage
	"last": 0.6, "last_r": 2.4,                                         # the last bullet: share of a whole pull of the trigger
	"chain_dmg": 30.0, "chain_r": 2.8, "chain_fuse": 0.3, "chain_posture": 20.0,
	# 6.1, the Engineer's turret
	"short_time": 4.0, "turret_wait": 7.0, "turret_least": 3.0, "turret_left": 8.0, "turret_r": 9.0, "turret_every": 0.6, "turret_dmg": 5.5, "turret_posture": 1.5, "turret_fast": 0.75,
	"cannon": 0.75,                                                     # share of the big cannon's reload when an Engineer fires it
	# the Medic
	"dose_time": 5.0, "cover": 30.0, "cover_self": 8.0, "cover_time": 6.0, "cover_wait": 6.0, "cover_r": 12.0, "mend": 2.0, "mend_r": 8.0, "mend_wait": 0.8, "revive": 1.0,
	# the Mage. A boss never stands frozen: he is only slowed for a moment
	"cold_time": 5.0, "chill_hold": 5.0, "freeze": 1.5, "freeze_elite": 0.6, "thaw": 3.0, "chill_r": 3.0, "chill_wait": 0.4,
	"shatter": 35.0, "shatter_r": 3.0, "shatter_posture": 20.0, "shatter_more": 1.5}
## What leaves an enemy EXPOSED: one mark for each class, in one word for players. The ids stay as they were (saves, skills, the picture).
## 6.3: whoever is exposed takes KIT_TUNE.bonus more from every kind of damage, by anybody. Two marks at once don't add up: exposed is exposed
const EXPOSES: Array[String] = ["mark", "pin", "crack", "short", "dose", "cold"]
## The family a kind of damage belongs to, for the Warden's hardening. Anything else ("bleed", "burn", "tower", "fence") belongs to none
const FAMILY_OF := {"melee": "blade", "heavy": "blade", "ult": "blade", "gun": "gun", "blast": "blast", "spell": "spell"}
## What the Warden takes from the family he has hardened against
const HARD := 0.25


## Everything a kit gives, in one place: {"n": {family: count}, "klass": family or "", "rank": 0..3,
##  "mark","sweep" (blade rank 1, 2), "pin","quick" (gun rank 1, 2), "charge","burst","chain" (blast: one item, rank 1, 2): bool,
##  and every "stat" of the items added up: melee, parry_sta, hp, gun, mag, mag_n, reload, blast_r, charge_wait, blast, and "ult" from rank 3}
## as_: the class of whoever carries it (Gear.klass_of). Only that class's items wake powers: the others give their number and nothing else.
## Left out (a bare kit with no player: versus, old tests) every family counts by itself, as before 5.7.
static func kit_stats(kit: Array, as_ := ANY) -> Dictionary:
	var k := klass(kit)
	var n: Dictionary = k.n
	var out := {"n": n, "klass": k.id if as_ == ANY else as_, "rank": 0,
		"mark": false, "sweep": false, "pin": false, "quick": false, "charge": false, "burst": false, "chain": false,
		"turret": 0.0, "turrets": 0, "triage": false, "tonic": false, "chill": false, "frostbite": false}
	for f: String in FAMILIES:
		if as_ != ANY and f != as_:
			continue
		var have := int(n.get(f, 0))
		var r := rank_for(have)
		match f:
			"blade":
				out.mark = r >= 1
				out.sweep = r >= 2
			"gun":
				out.pin = r >= 1
				out.quick = r >= 2
			"blast":
				out.charge = have >= 1
				out.burst = r >= 1
				out.chain = r >= 2
			"engineer":
				out.turrets = mini(r, 2)
			"medic":
				out.triage = r >= 1
				out.tonic = r >= 2
			"mage":
				out.chill = r >= 1
				out.frostbite = r >= 2
		if f == out.klass:
			out.rank = r
	for id: Variant in kit:
		if KIT.has(id):
			for what: String in KIT[id].stat:
				out[what] = float(out.get(what, 0.0)) + float(KIT[id].stat[what])
	if out.rank >= 3:
		for what: String in RANK3:
			out[what] = float(out.get(what, 0.0)) + float(RANK3[what])
	return out


## One number of a kit, e.g. kit_stat(look.kit, "melee")
static func kit_stat(kit: Array, what: String) -> float:
	var n := 0.0
	for id: Variant in kit:
		if KIT.has(id):
			n += float(KIT[id].stat.get(what, 0.0))
	return n


## How much more a hit of this kind does to a creature that carries marks: 1.0, or more
static func marked(f: Dictionary) -> float:
	return 1.0 + KIT_TUNE.bonus if exposed(f) else 1.0


static func exposed(f: Dictionary) -> bool:
	return EXPOSES.any(func(m: String) -> bool: return float(f.get(m, 0.0)) > 0.0)


## How many items of each family a kit holds: {"id": the family with four or more, "title", "n": {family: count}}.
## Since 5.7 this is NOT a player's class (see klass_of): it only counts.
static func klass(kit: Array) -> Dictionary:
	var n := {}
	for id: Variant in kit:
		if KIT.has(id):
			n[KIT[id].family] = int(n.get(KIT[id].family, 0)) + 1
	var best := ""
	for f: String in n:
		if n[f] >= 4:
			best = f
	return {"id": best, "title": FAMILIES[best].title if best != "" else "", "n": n}


# ---------------------------------------------------------------- the class picked at the start (version 5.3)

const START_AMMO := 48                 # bullets a Gunner brings into the company's storage
const KIT_MOST := 6                    # the same numbers as SimSiege.KIT_SLOTS and KIT_SAME
const KIT_SAME_MOST := 2
const CASTERS := ["mage", "consultant"]  # characters whose spells hit harder and whose mana returns faster
const PICK_NONE := "none"              # a seat made without a class (practice, tests): never asked
const PICK_KEEP := "keep"              # an old save whose player chose to keep what they had
## What a player starts with for each class (the keys are the FAMILIES): a weapon or a gun, two kit items of the family, goods for storage.
## 6.1: every class starts with a blade and a gun of its own set. The plain lead pipe is too weak for that: see OWN_PIPE.
## "ceo": the character who plays it (a Defs.CEOS key). One pick gives both.
## "play": one line for the card. "start": what works from the first minute. "art": the hero still on the card (clip, frame).
const STARTERS := {
	"blade": {"ceo": "lawyer", "weapon": "sabre", "gun": "scales", "kit": ["edge", "guard"], "goods": {"ammo": START_AMMO}, "art": ["f_s2", 5],
		"play": "Up close. Parry, then cut", "start": "A parry exposes an enemy: it takes 25% more", "four": "A parry hits everything within 4 m"},
	"gun": {"ceo": "banker", "weapon": "ball", "gun": "pistol", "kit": ["sight", "spring"], "goods": {"ammo": START_AMMO}, "art": ["f_cast", 12],
		"play": "From a distance. Shoot, then step away", "start": "Bullets slow and expose: 25% more damage", "four": "Every parry or roll reloads your gun"},
	"blast": {"ceo": "liquidator", "weapon": "case", "gun": "launcher", "kit": ["fuse", "satchel"], "goods": {"ammo": START_AMMO}, "art": ["f_sh", 4],
		"play": "In the thick of it. Roll in, hit hard", "start": "Rolls leave a bomb. Blasts expose: 25% more damage", "four": "Bombs burst twice, and kills explode"},
	"engineer": {"ceo": "engineer", "weapon": "wrench", "gun": "magnet", "kit": ["coil", "battery"], "goods": {"ammo": START_AMMO}, "art": ["f_s2", 5],
		"play": "Build your backup. Roll, and a turret fights beside you", "start": "Rolls set a turret. What it hits is exposed: 25% more damage", "four": "Two turrets, and they fire faster"},
	"medic": {"ceo": "intern", "weapon": "vials", "gun": "dart", "kit": ["gauze", "salts"], "goods": {"ammo": START_AMMO}, "art": ["f_cast", 12],
		"play": "Keep everyone standing. Parry, and shield your team", "start": "Parries shield you and a teammate. You revive in 1 s", "four": "Parries and kills heal everyone near you"},
	"mage": {"ceo": "consultant", "weapon": "globe", "gun": "wand", "kit": ["prism", "rime"], "goods": {"ammo": START_AMMO}, "art": ["f_sh", 4],
		"play": "Freeze the room, then break it. Spells hit harder", "start": "Two chills freeze an enemy. Heavy blows shatter it", "four": "Freezing one enemy chills those around it"}}


## What a bare kit would make you, the way it was before 5.7: four of a family, and before that the family with the most items from two on.
## Only for a seat that has no class stored (versus, tests, a save from before the pick): everything else asks klass_of.
static func playing(kit: Array) -> Dictionary:
	var k := klass(kit)
	var best: String = k.id
	if best == "":
		for f: String in k.n:
			if int(k.n[f]) >= 2 and int(k.n[f]) > int(k.n.get(best, 0)):
				best = f
	return {"id": best, "title": String(FAMILIES[best].title) if best != "" else "", "n": mini(int(k.n.get(best, 0)), 4), "full": k.id != ""}


# ---------------------------------------------------------------- your pick is your class (version 5.7)

const ANY := "?"                       # kit_stats without a class
const RANK_ITEMS := [2, 4, 6]          # items of your own class for rank 1, 2 and 3
const RANK3 := {"ult": 0.25}           # rank 3: the ultimate fills this much faster and hits this much harder (the same number as the Showtime skill uses)
const KLASS := "klass"                 # the key on a player


## Rank 0..3 from the number of your own class's items
static func rank_for(have: int) -> int:
	var r := 0
	for need: int in RANK_ITEMS:
		if have >= need:
			r += 1
	return r


## THE class of a player (p: a player's dictionary, Sim.look or a fighter's gear): what is stored under "klass".
## A seat with nothing stored (versus, a test's bare look, a seat made without a class) is still named by its kit, as before 5.7.
static func klass_of(p: Dictionary) -> String:
	var k := String(p.get(KLASS, ""))
	if FAMILIES.has(k):
		return k
	var kit: Variant = p.get("kit", [])
	return String(playing(kit).id) if kit is Array else ""


## What a player's kit gives them: kit_stats read for their class
static func perks(p: Dictionary) -> Dictionary:
	var kit: Variant = p.get("kit", [])
	if not kit is Array:
		kit = []
	var out := kit_stats(kit, klass_of(p)) if p.has(KLASS) else kit_stats(kit)
	var skills: Variant = p.get("skills")
	if skills is Dictionary and not skills.is_empty():      # 6.3: skills that add to what kits give
		for what: String in SkillTree.BY_KIT:
			var n := stat(skills, what)
			if n != 0.0:
				out[what] = float(out.get(what, 0.0)) + n
	return out


## One number of what a player carries: the items' own numbers, and what the rank adds
static func carried(p: Dictionary, what: String) -> float:
	var kit: Variant = p.get("kit", [])
	if not kit is Array:
		return 0.0
	var n := kit_stat(kit, what)
	if RANK3.has(what) and standing(p).rank >= 3:
		n += float(RANK3[what])
	return n


## Where a player stands in their class: {"id","title","n": own items carried,"rank": 0..3,"next": rank to come or 0,"need": items it takes,"miss": items still missing}
static func standing(p: Dictionary) -> Dictionary:
	var f := klass_of(p)
	var kit: Variant = p.get("kit", [])
	var n := 0
	if kit is Array and f != "":
		for id: Variant in kit:
			n += 1 if KIT.has(id) and KIT[id].family == f else 0
	var r := rank_for(n)
	var need: int = RANK_ITEMS[r] if r < RANK_ITEMS.size() else 0
	return {"id": f, "title": String(FAMILIES[f].title) if f != "" else "", "n": n, "rank": r, "next": r + 1 if need > 0 else 0, "need": need, "miss": maxi(0, need - n)}


## What each rank of a class gives, in the words of FAMILIES: rank 1..3
static func rank_text(f: String, r: int) -> String:
	return String(FAMILIES.get(f, {}).get(["", "two", "four", "six"][clampi(r, 0, 3)], ""))


## The ONE item to make next: of your class, the one you carry fewest of (in KIT's order). "" without a class or with all six.
static func next_item(p: Dictionary) -> String:
	var f := klass_of(p)
	var kit: Variant = p.get("kit", [])
	if f == "" or not kit is Array:
		return ""
	var best := ""
	for id: String in KIT:
		if KIT[id].family == f and kit.count(id) < KIT_SAME_MOST and (best == "" or kit.count(id) < kit.count(best)):
			best = id
	return best


## The character who plays a class, or `other` for a seat without one.
static func character(f: String, other := "") -> String:
	return String(STARTERS.get(f, {}).get("ceo", other))


## "a Gunner", "an Explosives expert"
static func a_klass(f: String) -> String:
	var t := String(FAMILIES.get(f, {}).get("title", ""))
	return ("an " if t.left(1) in ["A", "E", "I", "O", "U"] else "a ") + t if t != "" else "nobody yet"


## Writes a class onto a seat that has none stored. Once: from the pick, or failing that from what the kit made them before 5.7.
static func settle(p: Dictionary) -> void:
	if FAMILIES.has(String(p.get(KLASS, ""))):
		return
	var pick := String(p.get("pick", ""))
	p[KLASS] = pick if FAMILIES.has(pick) else (String(playing(p.kit).id) if p.get("kit") is Array else "")


## 6.1: a weapon or gun of another class leaves the hand. The new class's own takes its place where one is needed
static func disarm(p: Dictionary, c: Dictionary, f: String) -> void:
	for key: String in ["item", "gun_item"]:
		var it := item_of(c, int(p.get(key, 0)))
		if not it.is_empty() and not can_hold(f, String(it.get("base", ""))):
			p[key] = 0
	if not can_hold(f, String(p.get("weapon", "pipe"))):
		p.weapon = String(STARTERS.get(f, {}).get("weapon", "pipe"))
	if not can_hold(f, String(p.get("gun", ""))):
		p.gun = ""
	own_spells(p, c, f)


## The command klass_change {id}, after the rules have checked the place: the old class's items go into storage (to),
## the new class's weapon comes into the hand's reach, its two starting items come once for each class, and what storage holds of it is picked up.
static func change(p: Dictionary, c: Dictionary, f: String) -> String:
	if not STARTERS.has(f):
		return "There is no such class"
	if klass_of(p) == f and String(p.get(KLASS, "")) == f:
		return "You are %s already" % a_klass(f)
	var stock: Dictionary = c.get("stock", {})
	if not p.get("kit") is Array:
		p.kit = []
	var keep := []
	for id: Variant in p.kit:
		if KIT.has(id) and KIT[id].family != f:
			stock["k_" + String(id)] = int(stock.get("k_" + String(id), 0)) + 1
		else:
			keep.append(id)
	p.kit = keep
	p[KLASS] = f
	if p.get("skills") is Dictionary:     # 6.3: the points stay where they were spent, in the new class's tree
		p.skills = SkillTree.swap(p.skills, f)
	var s: Dictionary = STARTERS[f]
	var owned: Array = c.get("owned_gear", [])
	disarm(p, c, f)
	if WEAPONS.has(s.weapon) and int(WEAPONS[s.weapon].cost) > 0 and s.weapon not in owned:
		owned.append(s.weapon)
	if GUNS.has(s.gun) and s.gun not in owned:
		owned.append(s.gun)
	if GUNS.has(s.gun) and p.get("gun", "") == "" and int(p.get("gun_item", 0)) == 0:
		p.gun = s.gun
	if not p.get("had") is Array:
		p["had"] = [String(p.get("pick", ""))] if STARTERS.has(String(p.get("pick", ""))) else []
	if f not in p.had:                    # the starting set of a class is handed out once a player, so changing back and forth makes nothing
		p.had.append(f)
		for id: String in s.kit:
			stock["k_" + id] = int(stock.get("k_" + id, 0)) + 1
		for g: String in s.goods:
			stock[g] = int(stock.get(g, 0)) + int(s.goods[g])
	var more := true                      # pick up what storage holds of the new class, fewest first
	while more and p.kit.size() < KIT_MOST:
		more = false
		var best := ""
		for id: String in KIT:
			if KIT[id].family == f and int(stock.get("k_" + id, 0)) > 0 and p.kit.count(id) < KIT_SAME_MOST and (best == "" or p.kit.count(id) < p.kit.count(best)):
				best = id
		if best != "":
			stock["k_" + best] -= 1
			p.kit.append(best)
			more = true
	return ""


## "Steel sabre, Returning Customer and ammo, Whetted edge, Parrying guard": the main weapon first
static func starter_line(f: String) -> String:
	var s: Dictionary = STARTERS.get(f, {})
	if s.is_empty():
		return ""
	var shoots := main_hand(f) == "gun"
	var out: PackedStringArray = [WEAPONS[s.weapon].title, GUNS[s.gun].title + ("" if shoots or GUNS[s.gun].get("magic", false) else " and ammo")]
	if shoots:
		out.reverse()
	for id: String in s.kit:
		out.append(KIT[id].title)
	return ", ".join(out)


## Hands a player (p) the starter set of a class and writes the pick down. c: their company, which owns what can be held.
## Nothing in hand is taken away: the weapon only replaces the lead pipe, and an item that does not fit goes into storage.
static func start_with(p: Dictionary, c: Dictionary, f: String) -> bool:
	if not STARTERS.has(f):
		return false
	var s: Dictionary = STARTERS[f]
	var owned: Array = c.get("owned_gear", [])
	var stock: Dictionary = c.get("stock", {})
	if WEAPONS.has(s.weapon):
		if int(WEAPONS[s.weapon].cost) > 0 and s.weapon not in owned:
			owned.append(s.weapon)
		if p.get("weapon", "pipe") == "pipe" and int(p.get("item", 0)) == 0:
			p.weapon = s.weapon
	if GUNS.has(s.gun):
		if s.gun not in owned:
			owned.append(s.gun)
		if p.get("gun", "") == "" and int(p.get("gun_item", 0)) == 0:
			p.gun = s.gun
	if not p.get("kit") is Array:
		p.kit = []
	for id: String in s.kit:
		if p.kit.size() < KIT_MOST and p.kit.count(id) < KIT_SAME_MOST:
			p.kit.append(id)
		else:
			stock["k_" + id] = int(stock.get("k_" + id, 0)) + 1
	for g: String in s.goods:
		stock[g] = int(stock.get(g, 0)) + int(s.goods[g])
	p["pick"] = f
	p[KLASS] = f                          # 5.7: the pick IS the class, for good
	own_spells(p, c, f)
	if not p.get("had") is Array:
		p["had"] = []
	if f not in p.had:
		p.had.append(f)
	return true


## A player sits down. fresh: a new seat, which is never asked later. A seat from an old save without a pick takes the class picked on the join page.
static func seat(p: Dictionary, c: Dictionary, f: String, fresh: bool) -> void:
	if p.has("pick") and String(p.pick) != "":
		settle(p)
		own_spells(p, c, String(p[KLASS]))
		return
	if not start_with(p, c, f) and fresh:
		p["pick"] = PICK_NONE
	if not p.has(KLASS):
		p[KLASS] = ""
	own_spells(p, c, String(p[KLASS]))


## Does this player still have the question to answer? Only seats from saves made before the class pick.
static func pick_open(p: Dictionary) -> bool:
	return not p.is_empty() and String(p.get("pick", "")) == ""


## The command klass_pick {id}: a class, "keep" (what I have), or "later" (the question was shown: do not bring it up again by itself).
static func pick_command(p: Dictionary, c: Dictionary, id: String, shared: bool) -> String:
	if not shared:
		return "Not in this mode"
	if id == "later":
		if not p.has("pick"):
			p["pick"] = ""
		return ""
	if not pick_open(p):
		return "You picked already. You can change class at headquarters"
	if id == PICK_KEEP:
		p["pick"] = PICK_KEEP
		p.erase(KLASS)
		settle(p)                         # what the kit made them is now theirs for good
		return ""
	if not STARTERS.has(id):
		return "There is no such class"
	start_with(p, c, id)
	return ""
