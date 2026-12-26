extends RefCounted
## Signature abilities: every weapon and magic item has one that no other has, built on its own light and heavy attack. Nobody can buy one.
## You earn it by fighting with that weapon, in three ranks: a deed of its own, then KILLS, then elites or a boss. The last rank adds a twist.
## players[pid].mastery = {weapon id: [rank, count towards the next]}. It belongs to the player and to the kind of weapon, so a found one has it too.
## What they do is in combat/signature.gd, the counting in sim/smith.gd (Sim.Smith.deed), the page in ui/p_forge.gd.
## No class_name on purpose: a new global name needs the project to be imported again. Others reach it as Gear.Signature.

const MOST := 3
const KILLS := 30                      # for the second rank
const BIG := 3                         # for the third: an elite counts one, a boss all of it
const NAMES := ["Not earned yet", "Rank 1", "Rank 2", "Mastered"]

## deed: [what counts, how often]. What counts is one of
##   "hit" any hit, "heavy" its heavy attack hits, "far:2.4" / "near:2.5" a hit from at least / at most that many metres, "crowd" one attack hits three at once, "ice" it hits something frozen,
##   "burning" it kills something that burns, "stack:5" it hits something with that many of its marks (foe.own), "fourth" a Severance pistol's fourth bullet hits,
##   "tell:pin" the host tells that of its attack (Own.tell).
## task: the same in words. v: its number for each rank, show: the same for the page, say: what it does, twist: what mastery adds
const ALL := {
	# ---- the Lawyer
	"sabre": {"title": "Cross-examination", "deed": ["heavy", 20], "task": "Cut 20 enemies with the dash", "v": [0.7, 0.9, 1.1], "show": ["70%", "90%", "110%"],
		"say": "Your next swing at an enemy the dash cut lands a second time, for %s", "twist": "The second cut also hits everyone beside it"},
	"spear": {"title": "Full stop", "deed": ["far:2.6", 25], "task": "Hit 25 enemies with the far end", "v": [0.3, 0.42, 0.55], "show": ["30%", "42%", "55%"],
		"say": "Hits with the far end hurt %s more and shake balance", "twist": "The point comes out at the back and hits whoever stands behind"},
	"edge": {"title": "Unfinished business", "deed": ["heavy", 20], "task": "Catch 20 enemies with the tear", "v": [0.7, 0.95, 1.2], "show": ["70%", "95%", "120%"],
		"say": "Whoever it kills leaves a rift that cuts everyone near for %s of a swing", "twist": "What a rift kills leaves a rift too"},
	"glaive": {"title": "Time and a half", "deed": ["heavy", 20], "task": "Hit 20 enemies with the thrown saw", "v": [0.25, 0.35, 0.45], "show": ["25%", "35%", "45%"],
		"say": "Each enemy the thrown saw hits makes your next swing %s stronger, five times at most", "twist": "At five the swing throws a second saw"},
	"scales": {"title": "Class action", "deed": ["tell:knees", 15], "task": "Bring 15 enemies to their knees", "v": [0.5, 0.7, 0.9], "show": ["50%", "70%", "90%"],
		"say": "Everyone else you have weighed feels %s of each weighing", "twist": "When one of them dies, the others fall to their knees"},
	"contract": {"title": "Terms and conditions", "deed": ["tell:tie", 15], "task": "Tie 15 pairs together", "v": [1.0, 1.5, 2.0], "show": ["one hit", "one and a half hits", "two hits"],
		"say": "When one of a pair dies, the other takes %s", "twist": "The contract passes on: the one left is tied to the next enemy"},
	"returner": {"title": "Loyalty card", "deed": ["hit", 100], "task": "Hit 100 times with it", "v": [0.35, 0.45, 0.55], "show": ["35%", "45%", "55%"],
		"say": "An enemy hit on the way out and on the way back takes %s more", "twist": "And the blade jumps on to one more enemy"},
	"cards": {"title": "Thousand cuts", "deed": ["stack:6", 15], "task": "Hit 15 times an enemy with 6 cards in it", "v": [6.0, 9.0, 12.0], "show": ["6", "9", "12"],
		"say": "An enemy with 6 cards in it bleeds: %s a hit", "twist": "When it dies, its cards fly into the two nearest"},
	"writ": {"title": "Contempt of court", "deed": ["tell:pin", 15], "task": "Pin 15 enemies", "v": [0.2, 0.28, 0.36], "show": ["20%", "28%", "36%"],
		"say": "Whoever stands beside a pinned enemy takes %s of the javelin", "twist": "And cannot move for a moment either"},
	"gavel": {"title": "Final ruling", "deed": ["heavy", 40], "task": "Hit 40 times with the three knocks", "v": [0.8, 1.1, 1.4], "show": ["80%", "110%", "140%"],
		"say": "The three knocks are followed by a fourth, wider, for %s of a throw", "twist": "The fourth knocks them off their feet"},
	# ---- the Banker
	"pistol": {"title": "Fourth quarter", "deed": ["fourth", 20], "task": "Hit with 20 fourth bullets", "v": [0.6, 0.8, 1.0], "show": ["60%", "80%", "100%"],
		"say": "The strong fourth bullet jumps to another enemy for %s", "twist": "After a kill the next bullet is a strong one too"},
	"ticker": {"title": "Rising rates", "deed": ["hit", 200], "task": "Hit 200 times with it", "v": [1.6, 2.4, 3.2], "show": ["1.6", "2.4", "3.2"],
		"say": "Every tenth hit in a row on one enemy pays out %s extra hits", "twist": "The payout hits everyone near it"},
	"shotgun": {"title": "Firm handshake", "deed": ["near:2.8", 25], "task": "Hit 25 times from up close", "v": [0.2, 0.3, 0.4], "show": ["20%", "30%", "40%"],
		"say": "Hits from up close hurt %s more", "twist": "A kill from up close throws the pellets on: everyone near the body is hit"},
	"magnum": {"title": "Golden streak", "deed": ["heavy", 12], "task": "Hit 12 enemies with the golden shot", "v": [0.1, 0.14, 0.18], "show": ["10%", "14%", "18%"],
		"say": "Each kill makes its shots %s stronger for 8 seconds, three times at most", "twist": "At three, every kill pays $80"},
	"ball": {"title": "Seen it coming", "deed": ["tell:crit", 15], "task": "Shoot 15 enemies the ball has marked", "v": [0.8, 1.1, 1.4], "show": ["80%", "110%", "140%"],
		"say": "A marked enemy that is shot bursts: everyone near takes %s of a blow of the ball", "twist": "And the mark moves on to the nearest"},
	"ledger": {"title": "Inherited debt", "deed": ["tell:burst", 15], "task": "Collect the debts of 15 enemies", "v": [2.0, 3.0, 4.0], "show": ["2", "3", "4"],
		"say": "When an enemy in debt dies, the nearest one inherits %s debts", "twist": "Everyone near inherits them"},
	"daggers": {"title": "Behind your back", "deed": ["heavy", 20], "task": "Hit 20 enemies as you step through them", "v": [0.35, 0.5, 0.65], "show": ["35%", "50%", "65%"],
		"say": "For 2 seconds after the step your cuts hurt %s more", "twist": "A kill in that time starts it again and heals you 4"},
	"bayonet": {"title": "Fixed terms", "deed": ["heavy", 15], "task": "Run 15 enemies through", "v": [3.0, 4.0, 5.0], "show": ["3", "4", "5"],
		"say": "After the charge the next %s hits on that enemy fire a round into it", "twist": "The last round blows up"},
	"knuckles": {"title": "Bonus round", "deed": ["hit", 60], "task": "Land 60 punches", "v": [0.9, 1.2, 1.5], "show": ["90%", "120%", "150%"],
		"say": "Every fifth punch without a pause lands again, for %s", "twist": "And knocks it off its feet"},
	"bar": {"title": "Bounced cheque", "deed": ["heavy", 20], "task": "Drop gold on 20 enemies", "v": [0.7, 1.0, 1.3], "show": ["70%", "100%", "130%"],
		"say": "The dropped gold bounces and lands once more, for %s of a blow", "twist": "It pulls everyone in before it lands again"},
	# ---- the Liquidator
	"launcher": {"title": "Chain letter", "deed": ["tell:burst", 12], "task": "Set off 12 parcels", "v": [2.0, 3.0, 4.0], "show": ["2", "3", "4"],
		"say": "A parcel throws out %s small ones when it bursts", "twist": "The small ones set fire"},
	"flamer": {"title": "Flash sale", "deed": ["burning", 15], "task": "Beat 15 burning enemies with it", "v": [5.0, 7.0, 9.0], "show": ["5", "7", "9"],
		"say": "Every twelfth lick on one enemy flares up, for %s licks at once", "twist": "The flare leaves the ground burning"},
	"cluster": {"title": "Domino effect", "deed": ["crowd", 8], "task": "Hit three enemies at once 8 times", "v": [0.6, 0.8, 1.0], "show": ["60%", "80%", "100%"],
		"say": "Whoever it kills throws a grenade at the next enemy, for %s", "twist": "It throws two"},
	"cannon": {"title": "Two-way door", "deed": ["tell:through", 12], "task": "Fire 12 shells through the gates", "v": [0.35, 0.45, 0.55], "show": ["35%", "45%", "55%"],
		"say": "Where a shell bursts a small portal opens and spits it out again, for %s", "twist": "The portal pulls enemies in first"},
	"case": {"title": "Second helping", "deed": ["tell:swallow", 12], "task": "Let it eat 12 enemies", "v": [0.4, 0.55, 0.7], "show": ["40%", "55%", "70%"],
		"say": "For each enemy it ate, its next three slaps hurt %s more", "twist": "It spits the bones at three enemies"},
	"skull": {"title": "Choir", "deed": ["hit", 50], "task": "Hit 50 times with a fire ghost", "v": [2.0, 3.0, 4.0], "show": ["2", "3", "4"],
		"say": "The scream also sends out %s fire ghosts", "twist": "Every kill sends out one more"},
	"pipe": {"title": "Home run", "deed": ["heavy", 25], "task": "Send 25 enemies flying", "v": [0.4, 0.5, 0.6], "show": ["40%", "50%", "60%"],
		"say": "Whoever you send flying lands hard: everyone there takes %s of a blow", "twist": "A shot you knock back bursts as well"},
	"hammer": {"title": "Deep foundations", "deed": ["heavy", 25], "task": "Hit 25 enemies with the leap", "v": [0.9, 1.2, 1.5], "show": ["90%", "120%", "150%"],
		"say": "The crater sends out a second, wider wave for %s of a blow", "twist": "And a third"},
	"ripper": {"title": "Through the bone", "deed": ["hit", 120], "task": "Keep the saw in for 120 bites", "v": [0.05, 0.07, 0.09], "show": ["5%", "7%", "9%"],
		"say": "Each bite in a row on one enemy hurts %s more, ten times at most", "twist": "At ten it also cuts whoever stands beside it"},
	"wrecker": {"title": "Momentum", "deed": ["crowd", 10], "task": "Hit three enemies at once 10 times", "v": [0.08, 0.11, 0.14], "show": ["8%", "11%", "14%"],
		"say": "Each turn that hits makes the next hits %s stronger, six times at most", "twist": "At six each hit also strikes whoever stands beside it"},
	# ---- the Engineer
	"wrench": {"title": "Loose screws", "deed": ["tell:clamp", 15], "task": "Clamp 15 enemies", "v": [0.4, 0.55, 0.7], "show": ["40%", "55%", "70%"],
		"say": "Hits on a clamped enemy knock a bolt off that flies into another, for %s", "twist": "Two bolts"},
	"breaker": {"title": "Hairline crack", "deed": ["heavy", 25], "task": "Hit 25 enemies with the split", "v": [0.6, 0.85, 1.1], "show": ["60%", "85%", "110%"],
		"say": "The split opens a second time, for %s of a blow", "twist": "And throws everyone on it off their feet"},
	"grinder": {"title": "Sparks fly", "deed": ["heavy", 30], "task": "Hit 30 times with the loose disc", "v": [0.9, 1.2, 1.5], "show": ["90%", "120%", "150%"],
		"say": "Each hit of the disc throws sparks at the nearest other enemy, for %s", "twist": "They set both on fire"},
	"cable": {"title": "Overload", "deed": ["tell:crack", 20], "task": "Hit 20 enemies with the tip", "v": [0.6, 0.8, 1.0], "show": ["60%", "80%", "100%"],
		"say": "Every third hit with the tip lets the charge out: everyone near takes %s", "twist": "And is shorted"},
	"magnet": {"title": "Scrap value", "deed": ["hit", 40], "task": "Hit 40 times with thrown scrap", "v": [0.08, 0.11, 0.14], "show": ["8%", "11%", "14%"],
		"say": "Each enemy it hits leaves scrap. Every third throw takes it all along, %s more for each piece, six at most", "twist": "With six pieces it bursts wide"},
	"watch": {"title": "Compound time", "deed": ["tell:lands", 12], "task": "Let time go on for 12 stopped enemies", "v": [0.25, 0.35, 0.45], "show": ["25%", "35%", "45%"],
		"say": "When time goes on, everyone near takes %s of what was kept", "twist": "And they stand still for a moment"},
	"rivet": {"title": "Assembly line", "deed": ["stack:4", 25], "task": "Hit 25 times an enemy with 4 rivets", "v": [0.25, 0.35, 0.45], "show": ["25%", "35%", "45%"],
		"say": "Enemies with 4 rivets are wired together: all of them feel %s of each hit on one", "twist": "And the wire slows them"},
	"arc": {"title": "Closed circuit", "deed": ["near:3.5", 30], "task": "Hit 30 times from up close", "v": [0.2, 0.28, 0.36], "show": ["20%", "28%", "36%"],
		"say": "Hitting an enemy near your fence lights the whole fence up, for %s", "twist": "Everyone it hits is stunned for a moment"},
	"spiker": {"title": "Volume discount", "deed": ["tell:nail", 10], "task": "Nail 10 enemies to a wall", "v": [0.15, 0.2, 0.25], "show": ["15%", "20%", "25%"],
		"say": "Each enemy the spike goes through makes it hurt the next %s more", "twist": "An enemy nailed to a wall bursts into splinters"},
	"tube": {"title": "Zeroed in", "deed": ["hit", 40], "task": "Hit 40 times with it", "v": [0.12, 0.17, 0.22], "show": ["12%", "17%", "22%"],
		"say": "Each shell on the same place as the last hurts %s more, five times at most", "twist": "The fifth calls three more down"},
	# ---- the Medic
	"dart": {"title": "Side effects", "deed": ["tell:overdose", 15], "task": "Give 15 overdoses", "v": [1.0, 2.0, 3.0], "show": ["1 dose", "2 doses", "3 doses"],
		"say": "An overdose passes %s on to the two nearest", "twist": "A kill with the poison in it heals you 6"},
	"flushot": {"title": "Patient zero", "deed": ["tell:sneeze", 15], "task": "Make 15 enemies sneeze", "v": [0.7, 1.0, 1.3], "show": ["70%", "100%", "130%"],
		"say": "A sick enemy that dies sneezes once more: everyone near falls sick and takes %s", "twist": "You are healed 2 for each"},
	"sprayer": {"title": "Going under", "deed": ["hit", 200], "task": "Hit 200 times with the cloud", "v": [1.0, 1.4, 1.8], "show": ["1", "1.4", "1.8"],
		"say": "An enemy that breathes it 8 times falls asleep for %s seconds", "twist": "It wakes with a headache: eight hits at once"},
	"needle": {"title": "Blood bank", "deed": ["heavy", 15], "task": "Thread 15 enemies", "v": [2.0, 3.0, 4.0], "show": ["2", "3", "4"],
		"say": "Each hit also heals the most hurt friend within 10 m, or you, by %s", "twist": "It takes all the blood an enemy still has to lose at once"},
	"vials": {"title": "Shake well", "deed": ["hit", 50], "task": "Hit 50 times with a vial", "v": [0.6, 0.8, 1.0], "show": ["60%", "80%", "100%"],
		"say": "An enemy that has had acid, ice and fire reacts: everyone near takes %s of a vial", "twist": "And gets all three"},
	"heart": {"title": "Arrhythmia", "deed": ["tell:beat", 30], "task": "Hit the beat 30 times", "v": [0.15, 0.2, 0.25], "show": ["15%", "20%", "25%"],
		"say": "Each beat in a row in time hurts %s more, four times at most", "twist": "At four each beat heals friends near you by 3"},
	"drip": {"title": "House call", "deed": ["heavy", 10], "task": "Hit 10 enemies as you set the stand down", "v": [0.2, 0.28, 0.36], "show": ["20%", "28%", "36%"],
		"say": "Your hits near your stand hurt %s more", "twist": "And each heals the most hurt friend there by 2"},
	"bonesaw": {"title": "Deep cut", "deed": ["stack:8", 15], "task": "Hit 15 times an enemy with 8 cuts", "v": [0.3, 0.45, 0.6], "show": ["30%", "45%", "60%"],
		"say": "At 8 cuts each hit takes %s of the blood it still has to lose at once", "twist": "A tenth of that heals you"},
	"crutch": {"title": "Physiotherapy", "deed": ["tell:trip", 10], "task": "Trip 10 enemies", "v": [0.4, 0.55, 0.7], "show": ["40%", "55%", "70%"],
		"say": "Hits on somebody who is down hurt %s more", "twist": "Whoever trips takes the nearest one down as well"},
	"paddles": {"title": "Full charge", "deed": ["tell:jolt", 25], "task": "Jolt 25 enemies", "v": [0.3, 0.42, 0.55], "show": ["30%", "42%", "55%"],
		"say": "Each blow leaves a charge, four at most. The heavy attack lets them out, %s for each", "twist": "The charge also hits everyone near"},
	# ---- the Mage
	"wand": {"title": "Three wishes", "deed": ["hit", 80], "task": "Hit 80 times with its sparks", "v": [0.6, 0.8, 1.0], "show": ["60%", "80%", "100%"],
		"say": "Every seventh hit lets out three small sparks that look for other enemies, for %s", "twist": "They freeze whoever is slowed already"},
	"shard": {"title": "Kaleidoscope", "deed": ["tell:break", 15], "task": "Break the splinters in 15 enemies", "v": [4.0, 6.0, 8.0], "show": ["4", "6", "8"],
		"say": "Breaking 4 splinters or more sends %s shards out in a ring", "twist": "They leave splinters in whoever they hit"},
	"storm": {"title": "Eye of the storm", "deed": ["heavy", 25], "task": "Hit 25 enemies with the row of bolts", "v": [0.4, 0.5, 0.6], "show": ["40%", "50%", "60%"],
		"say": "Every third hit on one enemy calls thunder down on it, for %s", "twist": "And on one more near it"},
	"icicle": {"title": "Avalanche", "deed": ["hit", 40], "task": "Hit 40 times with it", "v": [0.6, 0.8, 1.0], "show": ["60%", "80%", "100%"],
		"say": "A shot that bursts beside one of your ice walls brings it down on everyone near, for %s", "twist": "And knocks them off their feet"},
	"globe": {"title": "Whiteout", "deed": ["tell:trap", 15], "task": "Trap 15 enemies in the globe", "v": [0.3, 0.45, 0.6], "show": ["0.3", "0.45", "0.6"],
		"say": "Every kill makes the snowstorm %s m wider and last longer, up to 5.5 m", "twist": "At full size it freezes whoever it hits"},
	"stormorb": {"title": "Two places at once", "deed": ["heavy", 20], "task": "Hit 20 enemies as you swap places", "v": [3.0, 4.0, 5.0], "show": ["3", "4", "5"],
		"say": "After the swap the orb zaps %s times at once", "twist": "Each of these zaps goes on to a second enemy"},
	"cane": {"title": "Cold reading", "deed": ["ice", 15], "task": "Hit 15 frozen enemies", "v": [0.4, 0.55, 0.7], "show": ["40%", "55%", "70%"],
		"say": "Hits on slowed or frozen enemies hurt %s more", "twist": "When a frozen one dies, the nearest freezes"},
	"fan": {"title": "Second wind", "deed": ["heavy", 25], "task": "Blow 25 enemies away", "v": [0.5, 0.65, 0.8], "show": ["50%", "65%", "80%"],
		"say": "The gust is followed by another, for %s of a blow", "twist": "The second one is so cold it freezes"},
	"mace": {"title": "Crystal garden", "deed": ["heavy", 25], "task": "Hit 25 enemies with the smash", "v": [0.8, 1.1, 1.4], "show": ["80%", "110%", "140%"],
		"say": "The smash also breaks every crystal on the ground within 6 m, each for %s of a blow", "twist": "You still get their mana"},
	"scythe": {"title": "Harvest", "deed": ["crowd", 12], "task": "Hit three enemies at once 12 times", "v": [0.25, 0.35, 0.45], "show": ["25%", "35%", "45%"],
		"say": "A swing that hits three or more hurts them all %s more", "twist": "Every kill gives you 3 health and 4 mana"},
	"rail": {"title": "Bottom line", "deed": ["hit", 30], "task": "Hit 30 times with it", "v": [0.15, 0.2, 0.26], "show": ["15%", "20%", "26%"],
		"say": "Each enemy the shot goes through adds %s to the last one in line", "twist": "The last one bursts"}}


static func has(id: String) -> bool:
	return ALL.has(id)


## [rank, count towards the next] of a player (a players entry or Sim.look) with a weapon
static func book(p: Dictionary, id: String) -> Array:
	var all: Variant = p.get("mastery")
	var b: Variant = all.get(id) if all is Dictionary else null
	return [clampi(int(b[0]), 0, MOST), maxi(0, int(b[1]))] if b is Array and b.size() == 2 else [0, 0]


static func rank(p: Dictionary, id: String) -> int:
	return book(p, id)[0] if ALL.has(id) else 0


## How many it takes for the step after this rank
static func need(id: String, at: int) -> int:
	return int(ALL[id].deed[1]) if at == 0 else KILLS if at == 1 else BIG


## What there is to do for the step after this rank
static func task(id: String, at: int) -> String:
	return String(ALL[id].task) if at == 0 else "Beat %d enemies with it" % KILLS if at == 1 else "Beat %d elites with it, or a boss" % BIG


static func say(id: String, at: int) -> String:
	var d: Dictionary = ALL[id]
	return String(d.say) % d.show[clampi(at, 1, MOST) - 1]
