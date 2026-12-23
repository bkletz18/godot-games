class_name Gear
extends RefCounted
## Everything a fighter can hold, cast or learn. Owned by the combat agent. Defs passes WEAPONS, ARMOR and SPELLS on.

## needs = goods taken from your own stock, so your industry arms you. relic = a boss drop money can't buy.
## heavy: what the held attack does. "swing" wide blow, "thrust" long narrow stab, "flurry" three quick cuts, "slam" circle in front, "spin" all round you, "saw" keeps cutting while held
const WEAPONS := {
	"pipe": {"title": "Lead pipe", "dmg": 16, "posture": 10, "speed": 1.0, "reach": 2.3, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 0, "needs": {}, "relic": 0, "about": "Honest work. Does everything, excels at nothing"},
	"sabre": {"title": "Steel sabre", "dmg": 24, "posture": 12, "speed": 1.12, "reach": 2.6, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 900, "needs": {"steel": 10}, "relic": 0, "about": "Quick and even. The one to learn parries with"},
	"daggers": {"title": "Letter openers", "dmg": 15, "posture": 6, "speed": 1.6, "reach": 1.9, "half": 0.9, "heavy": "flurry", "bleed": 4, "cost": 1400, "needs": {"steel": 14, "crystal": 4}, "relic": 0, "about": "Very fast and cheap on stamina. Cuts bleed"},
	"spear": {"title": "Flagpole", "dmg": 26, "posture": 13, "speed": 0.95, "reach": 3.9, "half": 0.35, "heavy": "thrust", "bleed": 0, "cost": 1800, "needs": {"steel": 20, "crystal": 4}, "relic": 0, "about": "Long and narrow. Hits before they reach you"},
	"hammer": {"title": "Pile driver", "dmg": 44, "posture": 30, "speed": 0.72, "reach": 2.7, "half": 1.0, "heavy": "slam", "bleed": 0, "cost": 2600, "needs": {"parts": 6, "steel": 20}, "relic": 0, "about": "Slow. Breaks posture and shields"},
	"ripper": {"title": "Ripper saw", "dmg": 30, "posture": 9, "speed": 0.9, "reach": 2.5, "half": 0.8, "heavy": "saw", "bleed": 6, "cost": 4200, "needs": {"parts": 8, "fuel": 15}, "relic": 0, "about": "Hold the attack and it keeps cutting while your stamina lasts"},
	"edge": {"title": "Warden's edge", "dmg": 41, "posture": 20, "speed": 1.05, "reach": 3.0, "half": 1.0, "heavy": "swing", "bleed": 0, "cost": 6000, "needs": {"arms": 6, "crystal": 20}, "relic": 1, "about": "Cut from the Warden. Perfect parries fill your ultimate faster"},
	"glaive": {"title": "Foreman's glaive", "dmg": 37, "posture": 15, "speed": 0.98, "reach": 3.6, "half": 1.35, "heavy": "spin", "bleed": 5, "cost": 9000, "needs": {"arms": 8, "parts": 10}, "relic": 2, "about": "A saw on a pole. Sweeps whole packs"}}
## Fired with the shoot key while any melee weapon is in hand. Every shot uses "ammo" from the magazine; a reload takes "ammo" goods from your own stock.
## Guns are support: they finish, interrupt and pull, but a player who never parries should still lose to a boss.
const GUNS := {
	"pistol": {"title": "Severance pistol", "dmg": 13, "posture": 4, "shots": 1, "spread": 0.03, "wait": 0.34, "mag": 8, "reload": 1.5, "range": 15.0, "speed": 30.0, "pierce": 0, "cost": 700, "needs": {"steel": 8}, "relic": 0, "about": "Light and quick to reload"},
	"shotgun": {"title": "Golden handshake", "dmg": 9, "posture": 7, "shots": 7, "spread": 0.32, "wait": 0.95, "mag": 2, "reload": 1.9, "range": 7.5, "speed": 26.0, "pierce": 0, "cost": 2400, "needs": {"steel": 20, "parts": 3}, "relic": 0, "about": "Close range. Staggers small creatures"},
	"rail": {"title": "Rail rifle", "dmg": 78, "posture": 16, "shots": 1, "spread": 0.0, "wait": 1.6, "mag": 1, "reload": 2.1, "range": 26.0, "speed": 70.0, "pierce": 5, "cost": 5500, "needs": {"arms": 5, "crystal": 15}, "relic": 0, "about": "One shot goes through everything in line"},
	"cannon": {"title": "Portal cannon", "dmg": 60, "posture": 30, "shots": 1, "spread": 0.0, "wait": 1.2, "mag": 2, "reload": 2.8, "range": 14.0, "speed": 15.0, "pierce": 0, "blast": 2.8, "cost": 9500, "needs": {"arms": 10, "golem": 2}, "relic": 1, "about": "Slow shot, big blast"}}
const ARMOR := {
	"suit": {"title": "Business suit", "guard": 0.0, "hp": 0, "cost": 0, "needs": {}, "relic": 0, "about": "No protection. Looks sharp"},
	"vest": {"title": "Kevlar waistcoat", "guard": 0.15, "hp": 20, "cost": 1000, "needs": {"steel": 8}, "relic": 0, "about": "Light cover under the jacket"},
	"plate": {"title": "Executive plate", "guard": 0.3, "hp": 45, "cost": 5000, "needs": {"parts": 8, "crystal": 12}, "relic": 1, "about": "Full plate, tailored"}}
## Four can be ready at once (company.spells). cost 0 = known from the start
const SPELLS := {
	"bolt": {"title": "Fire bolt", "mana": 18, "cost": 0, "needs": {}, "about": "A fast bolt towards your aim"},
	"frost": {"title": "Frost burst", "mana": 30, "cost": 0, "needs": {}, "about": "Slows everything around you"},
	"chain": {"title": "Chain lightning", "mana": 38, "cost": 0, "needs": {}, "about": "Jumps between up to 5 enemies"},
	"heal": {"title": "Healing circle", "mana": 45, "cost": 0, "needs": {}, "about": "Slowly heals everyone inside"},
	"lance": {"title": "Ice lance", "mana": 26, "cost": 1200, "needs": {"crystal": 12}, "about": "Pierces a line and slows what it hits"},
	"blink": {"title": "Blink", "mana": 22, "cost": 1500, "needs": {"crystal": 15}, "about": "Step 5 m through anything, untouchable for a moment"},
	"ward": {"title": "Ward", "mana": 35, "cost": 2200, "needs": {"crystal": 25}, "about": "Soaks up the next 40 damage within 8 seconds"},
	"spikes": {"title": "Stone spikes", "mana": 34, "cost": 2600, "needs": {"crystal": 25, "steel": 20}, "about": "A line of spikes that breaks posture"},
	"void": {"title": "Void well", "mana": 48, "cost": 4000, "needs": {"crystal": 45}, "about": "Pulls enemies together for 3 seconds"},
	"meteor": {"title": "Meteor", "mana": 60, "cost": 6500, "needs": {"crystal": 60, "fuel": 20}, "about": "Lands on your aim a second later. Enormous"}}
## Honing the weapon or gun in hand: +10% damage a step
const HONE_MOST := 5
const HONE_DMG := 0.10
static func hone_cost(id: String, level: int) -> Dictionary:   # {"cash","needs"} for the next step
	var d: Dictionary = WEAPONS.get(id, GUNS.get(id, {}))
	return {"cash": roundi((600.0 + float(d.get("cost", 0)) * 0.6) * pow(1.9, level) / 50.0) * 50, "needs": {"steel": 8 * (level + 1)} if level < 2 else {"parts": 3 * level, "crystal": 6 * level}}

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
	"flow": {"branch": "magic", "title": "Flow", "most": 3, "after": 0, "add": {"mana_regen": 0.6}, "about": "+0.6 mana a second"},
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


## Adds up what a company's or fighter's skills give, e.g. stat(c.skills, "stamina")
static func stat(skills: Dictionary, what: String) -> float:
	var n := 0.0
	for id: String in skills:
		if SKILLS.has(id):
			n += float(SKILLS[id].add.get(what, 0.0)) * int(skills[id])
	return n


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


static func xp_for(level: int) -> int:      # experience from this level to the next
	return 60 + 45 * (level - 1)
