extends RefCounted
## What the lessons teach: "Learn to play" on the title page. One function for each lesson gives its steps, ui/school.gd runs them.
## To teach something new, add a step to the lesson it belongs to, or a line to LIST and a function with the same name. test/school.gd plays every step.
##
## A step: {"id", "title", "text": words with {action} where a key belongs ({walk} is the four walking keys), or a function that gives them,
##   "enter": once, when the step begins, "tick": about 60 times a second,
##   "done": true when it has been done, or "count": [how many so far, how many it takes]. With neither the step is only read, and has a Next button,
##   "goal": what to light up in the menus, as Guide.todo gives it, "guide": a step of the start guide (its goal, and when it is done),
##   "look": [menu, page]: open that page, look round, close it again,
##   "point": [where, icon, line, second line] of a marker in the world, or [],
##   "foes": [[kind, how (SimSchool.foe), how many, metres away]]: there are always that many. The same list in the next step keeps them standing,
##   "hint": what went wrong just now, or "", "fast": the rules run that many times faster}

const LIST := [
	{"id": "fight", "title": "Fighting", "icon": "melee", "about": "Hit, dodge, guard and parry"},
	{"id": "guns", "title": "Guns and spells", "icon": "gun", "about": "Swap weapons, reload, your spells"},
	{"id": "moves", "title": "Big moves", "icon": "boss", "about": "Flash, throw it back, take over a brute"},
	{"id": "klass", "title": "Your class", "icon": "skills", "about": "What it does, and how it grows"},
	{"id": "company", "title": "Your company", "icon": "company", "about": "Farm, mine, power, make and sell"},
	{"id": "money", "title": "Growing bigger", "icon": "market", "about": "Factory, defense, contracts, skills"},
	{"id": "land", "title": "Out in the land", "icon": "map", "about": "Map, crates, creatures, nests, the Rift"},
	{"id": "cards", "title": "Cards", "icon": "bag", "about": "Rip a pack, put cards on your moves"},
	{"id": "depot", "title": "The ore depot", "icon": "defend", "about": "Shells, bells and the Foreman"},
	{"id": "files", "title": "Company files", "icon": "mail", "about": "What opens the Warden's lair"},
	{"id": "siege", "title": "The siege", "icon": "camp", "about": "Camp, mortar, cannon, the Warden"},
	{"id": "friends", "title": "With friends", "icon": "people", "about": "One company, up to six of you"}]
const PUNCH := {"hp": 5.0, "still": true}      # a target: it takes a beating and gives none

var s                                  # the runner, ui/school.gd
var mate: Fighter                      # the friend in the lesson about friends


static func info(id: String) -> Dictionary:
	for l: Dictionary in LIST:
		if l.id == id:
			return l
	return {}


## The lesson after this one, "" after the last.
static func after(id: String) -> String:
	for i in LIST.size() - 1:
		if LIST[i].id == id:
			return LIST[i + 1].id
	return ""


func steps(id: String) -> Array:
	return call("_" + id)


## What the last page of a lesson says, one line each.
func recap(id: String) -> Array:
	match id:
		"fight": return ["Red means roll. Gold means guard as the ring touches you.", "Every hit builds charge. The heavy blow spends it.", "Too hard or too easy? Settings has Easy, Normal and Hard fights."]
		"guns": return ["Your gun and your blade feed each other: hit, swap, shoot, swap.", "A Gunner, an Explosives expert, a Medic and a Mage start with the gun in hand, and theirs needs no ammo.", "Every class has four spells of its own. Mana comes back by itself."]
		"moves": return ["A kill, a perfect parry or a roll through a blow opens a flash.", "Leaders come with some of the groups. Each one carries another move."]
		"klass": return ["Two items: your first trick. Four: the strong one. Six: a better ultimate.", "The factory makes them. You take them at headquarters or at the siege camp."]
		"company": return ["In a real game the card at the top left leads you through these steps again, with real money.", "The game saves by itself, every half minute and when you leave."]
		"money": return ["Watch the income by your cash. It is what comes in minute after minute.", "Finish the first steps of a real game and your first factory is free."]
		"land": return ["The further out you go, the tougher the creatures and the better the finds.", "Fall in the Rift and you lose two thirds of the bag."]
		"cards": return ["Nests, crates, tough enemies and bosses hold packs. Your first one comes when the first steps of a real game are done.", "The same card twice raises its level. More moves open as your company grows."]
		"depot": return ["A mortar and about 60 shells are enough. Friends can man the cannon while you point.", "After the counterattack you get a pack of cards, a company file and the key to the town, one after the other."]
		"files": return ["Three of the five open the lair. It doesn't matter which.", "Lost one? The page Company files says where each of them is, and one that was missed turns up somewhere else."]
		"siege": return ["Change how you hit him when he hardens.", "Lose, and he is a little weaker the next time. The run goes on."]
		"friends": return ["Play with friends on the title page gives you a code to read out.", "Your friends need the same version of the game."]
	return []


# ---------------------------------------------------------------- 1: fighting

func _fight() -> Array:
	var bite := [["crawler", {"hp": 8.0, "only": ["bite"]}, 1, 6.0]]
	var slow := [["crawler", {"hp": 8.0, "only": ["late_bite"], "eager": true}, 1, 6.0]]
	var stomp := [["brute", {"hp": 6.0, "only": ["stomp"], "eager": true}, 1, 7.0]]
	var goal := {}
	return [
		{"id": "walk", "title": "Walk", "text": "Walk with {walk}. When nothing is near you start to run by yourself. Go to the marker.",
			"enter": func() -> void: goal["at"] = s.beside(13.0),
			"done": func() -> bool: return s.pos().distance_to(goal["at"]) < 2.5,
			"point": func() -> Array: return [goal["at"], "mark", "Walk here", "%d m" % roundi(s.pos().distance_to(goal["at"]))]},
		{"id": "combo", "title": "Three hits are a combo", "text": "Point with the mouse and hit with {attack}. The third hit in a row is the strongest and throws a creature back. You can also hold the button down.",
			"foes": [["crawler", PUNCH, 1, 5.0]], "count": func() -> Array: return [s.n("act:swing3"), 2]},
		{"id": "heavy", "title": "Spend your charge", "text": "Every hit builds charge: up to three marks beside your stamina. {heavy} spends all of it on your weapon's own big move. This one dashes through a row of them. More marks, harder hit. Build one or more, then let go.",
			"foes": [["crawler", PUNCH, 1, 5.0]], "count": func() -> Array: return [s.n("power"), 2],
			"hint": func() -> String: return "No charge yet. Hit a few times first" if s.recent("weak_heavy") else ""},
		{"id": "roll", "title": "Roll", "text": "{roll} rolls the way you walk. For a moment nothing can hit you. Hits and rolls cost stamina, and it comes back when you rest.",
			"count": func() -> Array: return [s.n("fx:roll"), 3]},
		{"id": "red", "title": "Red means roll", "text": "A broken red ring can't be guarded. Roll through the blow, or out of the red shape on the ground, just before it lands.",
			"foes": stomp, "count": func() -> Array: return [s.n("dodged"), 2],
			"hint": func() -> String: return "It hit you. Roll a moment later, when the ring is almost closed" if s.recent("fx:hurt") else ""},
		{"id": "guard", "title": "Guard", "text": "Turn to the creature and hold {guard}. A blocked blow costs stamina, not health. With no stamina left your guard breaks.",
			"foes": bite, "count": func() -> Array: return [s.n("fx:block") + s.n("fx:clash"), 2]},
		{"id": "parry", "title": "Gold means parry", "text": "A gold ring closes in on you before a blow. Press {guard} just as it touches you. A parry costs nothing, gives stamina back and throws the creature off balance.",
			"foes": slow, "count": func() -> Array: return [s.n("fx:clash"), 3],
			"hint": func() -> String: return "Too early. Wait until the ring touches you" if s.recent("fx:early") or s.recent("fx:block") else ("A little too late" if s.recent("fx:late") or s.recent("fx:hurt") else "")},
		{"id": "counter", "title": "Strike back", "text": "Right after a parry, hit it with {attack}. That is a Counter: quick and hard. A creature that has lost its balance can't fight back for a moment.",
			"foes": slow, "count": func() -> Array: return [s.n("act:counter") + s.n("fx:flash"), 2],
			"hint": func() -> String: return "Parry first, then hit at once" if s.recent("act:swing1") else ""},
		{"id": "flask", "title": "Drink a flask", "text": "You are hurt. {flask} drinks a flask, and it takes a moment, so find some room first. Headquarters fills your flasks again.",
			"enter": func() -> void: s.fighter().hp = s.fighter().max_hp * 0.35,
			"tick": func() -> void: s.fighter().hp = minf(s.fighter().hp, s.fighter().max_hp * 0.6) if s.n("fx:flask") == 0 else s.fighter().hp,
			"count": func() -> Array: return [s.n("fx:flask"), 1]},
		{"id": "lock", "title": "Lock on", "text": "{lock} keeps your eyes on one creature, whatever the mouse does. The wheel goes to the next one. The same button lets go. Lock on now, then let go.",
			"foes": [["crawler", PUNCH, 2, 6.0]], "done": func() -> bool: return s.n("locked") > 0 and not s.locked()},
		{"id": "pack", "title": "Now all of it", "text": "A group of three. Hit, build charge, spend it. Roll from red, guard against gold.",
			"foes": [["crawler", {}, 3, 7.0, true]], "count": func() -> Array: return [s.n("ev:foe_dead"), 3]}]


# ---------------------------------------------------------------- 2: guns and spells

func _guns() -> Array:
	var target := [["crawler", {"hp": 8.0, "still": true}, 1, 8.0]]
	var near := [["crawler", {"hp": 8.0, "still": true}, 1, 4.0]]
	var spells := {}
	var own := Gear.spells_of(Gear.klass_of(s.me())).slice(0, 3)
	return [
		{"id": "swap", "title": "Blade and gun", "text": "You carry both. {swap} changes which one is in your hand. The mouse button uses that one. Take the gun.",
			"enter": func() -> void: s.arm("pistol"), "done": func() -> bool: return s.fighter().hand == "gun"},
		{"id": "shoot", "title": "Shoot", "text": "Point and press {attack}. A gun shoots faster than you swing, but it hits softer. The numbers by your health are the bullets left.",
			"foes": target, "enter": func() -> void: s.arm("pistol", "gun"), "count": func() -> Array: return [s.n("hit:gun"), 5]},
		{"id": "reload", "title": "Reload", "text": "{reload} reloads. An empty gun does it by itself. You can walk, roll and guard while it goes on, but a blow stops it. Bullets come from the company's storage.",
			"enter": func() -> void: s.fighter().mag = 2, "tick": func() -> void: s.have({"ammo": 60}), "count": func() -> Array: return [s.n("fx:reloaded"), 1]},
		{"id": "heavy", "title": "Heavy shot", "text": "Bullets build charge too. With the gun in your hand {heavy} spends it on your gun's own big move. This one empties the whole magazine from the hip. Every weapon has a different one: Gear tells you which.",
			"foes": target, "tick": func() -> void: s.have({"ammo": 60}), "count": func() -> Array: return [s.n("power_shot"), 1]},
		{"id": "feed", "title": "The blade loads the gun", "text": "Your gun is almost empty. Take the blade with {swap} and hit. Every blow that lands puts a bullet back.",
			"foes": near, "enter": func() -> void: s.last_bullet(), "tick": func() -> void: s.fighter().mag = mini(s.fighter().mag, s.fighter().mag_max - 1), "count": func() -> Array: return [s.n("ev:move:load"), 3]},
		{"id": "breath", "title": "Swap for a second breath", "text": "Swap right after a hit and you get stamina back, once every 6 seconds. Hit, then press {swap} at once.",
			"foes": near, "tick": func() -> void: s.fighter().stamina = minf(s.fighter().stamina, s.fighter().max_stamina * 0.7), "count": func() -> Array: return [s.n("breath"), 2],
			"hint": func() -> String: return "Swap sooner, right after the hit lands" if s.recent("fx:swap") and not s.recent("breath") else ""},
		{"id": "spells", "title": "Spells of your class", "text": func() -> String: return "%s. They cost mana, the blue bar, and it comes back by itself. Every class has its own, and the fourth is learned on the Gear page. Try all three." % ", ".join(own.map(func(id: String) -> String: return "{spell_%d} %s" % [own.find(id) + 1, String(Gear.SPELLS[id].title).to_lower()])),
			"foes": near, "tick": func() -> void:
				s.fighter().mana = s.fighter().max_mana
				for id: String in own:
					if s.n("cast:" + id) > 0:
						spells[id] = true,
			"enter": func() -> void: spells.clear(), "count": func() -> Array: return [spells.size(), own.size()]},
		{"id": "pack", "title": "Now all of it", "text": "Two that bite and one that spits from the back. Shoot, close in, swap, and keep moving. Your spells help too.",
			"foes": [["crawler", {}, 2, 7.0, true], ["spitter", {}, 1, 10.0, true]], "tick": func() -> void: s.have({"ammo": 60}), "count": func() -> Array: return [s.n("ev:foe_dead"), 3]}]


# ---------------------------------------------------------------- 3: big moves

func _moves() -> Array:
	var brute := [["brute", {"hp": 2.0, "eager": true}, 1, 6.0], ["crawler", {"hp": 2.0, "still": true}, 2, 8.0]]
	return [
		{"id": "flash", "title": "The flash", "text": "Good timing carries you across the fight. After a kill, a perfect parry or a roll through a blow, one enemy glows for a second. Press {attack} and you are there, blade first. Try it with a kill.",
			"foes": [["crawler", {"hp": 0.4, "still": true}, 4, 5.0]], "count": func() -> Array: return [s.n("fx:flash"), 2],
			"hint": func() -> String: return "Now! Hit once more" if s.fighter().flash_left > 0.0 and s.fighter().flash_fid != 0 else ""},
		{"id": "back", "title": "Throw it back", "text": "Shots can be parried too. Press {guard} as the ring closes and the shot hangs beside you. Your next {attack} throws it where you point.",
			"foes": [["spitter", {"hp": 6.0, "only": ["spit"], "eager": true}, 1, 8.0]], "count": func() -> Array: return [s.n("me:move:throw"), 2],
			"hint": func() -> String: return "You caught it. Point at the spitter and throw" if s.fighter().caught > 0 else ("Too early. Wait until the ring touches you" if s.recent("fx:early") or s.recent("fx:block") else "")},
		{"id": "over", "title": "Take over a brute", "text": "Parries and heavy blows break a brute's balance: the bar under its health. When it kneels, stand close and press {use}. You jump inside.",
			"foes": brute, "tick": func() -> void: s.shake("brute", 55.0), "count": func() -> Array: return [s.n("me:ride:start"), 1],
			"hint": func() -> String: return "It kneels. Go close and press %s" % UiSkin.key("use") if s.any_act("brute", "stagger") else ""},
		{"id": "ride", "title": "Its fists are yours", "text": "Walk it into the others. {attack} swings, {heavy} slams. Nothing hurts you in there, but it lasts only 8 seconds. {use} leaps out and bursts the body.",
			"foes": brute, "tick": func() -> void: s.shake("brute", 55.0), "count": func() -> Array: return [s.n("me:ride:end"), 1],
			"hint": func() -> String: return "" if s.fighter().ride != 0 else "Take over a brute again: break its balance, then %s" % UiSkin.key("use")},
		{"id": "leader", "skip": func() -> void: s.win_move("slash"), "title": "Beat a leader", "text": "Some groups have a leader with a name. It carries a special move, and the move is yours when it falls. This one throws a cutting wave. Parry it, or roll.",
			"foes": [["stalker", {"lead": "slash", "hp": 0.45}, 1, 8.0]], "count": func() -> Array: return [s.n("ev:special:won"), 1]},
		{"id": "put_on", "skip": func() -> void: s.put_move("sabre", "slash"), "title": "Put the move on", "text": func() -> String: return "Moves are changed at headquarters. Pick your sabre on the Gear page, press Change beside the special move, then Put on.",
			"goal": func() -> Dictionary: return {} if s.far_from_home(11.0) else {"id": "move", "nav": "gear", "tab": "melee", "in": "Press Change, then Put on beside Flying slash"},
			"point": func() -> Array: return s.home_sign() if s.far_from_home(11.0) else [], "count": func() -> Array: return [s.n("ev:special:set"), 1]},
		{"id": "slash", "title": "Let it fly", "text": "At two marks of charge or more {heavy} now throws a Flying slash. At three it is longer and wider. Your charge is full: try it.",
			"foes": [["crawler", {"hp": 3.0, "still": true}, 2, 7.0]], "tick": func() -> void:
				s.fighter().built = maxf(s.fighter().built, 3.0) if s.fighter()._free() else s.fighter().built,
			"count": func() -> Array: return [s.n("me:move:slash"), 2],
			"hint": func() -> String: return "Close the menu first: right click, or %s" % UiSkin.key("close") if s.ui.panel_open() else ""}]


# ---------------------------------------------------------------- 4: your class

const DRAWN := {"blade": ["me:move:dash", "Hold {draw} and draw a line with the mouse, then let go. You dash along it and cut everything on the way."],
	"gun": ["me:move:volley", "Hold {draw} and pass the mouse over creatures to mark them, then let go. Every mark is shot. One creature can be marked three times."],
	"blast": ["me:move:trail", "Hold {draw} and draw a line on the ground, then let go. Bombs land all along it."],
	"engineer": ["me:move:wire", "Hold {draw} and draw a line on the ground, then let go. Live wire lies there and bites whatever stands on it."],
	"medic": ["me:move:rounds", "Hold {draw} and draw a line with the mouse, then let go. You run along it, cut what is in the way, and shield and heal every teammate you pass."],
	"mage": ["me:move:spines", "Hold {draw} and draw a line on the ground, then let go. Ice comes up all along it and freezes what it hits."]}
const ULTS := {"blade": ["fx:sheathe", "Thousand Cuts", "{ultimate} and you are gone from sight, cutting one after another. Flick the mouse to choose who is next. At the end click once: the sword goes home and every cut bursts."],
	"gun": ["act:storm", "Bullet Storm", "{ultimate} and your gun fires without stopping for a few seconds. Just aim. Nothing can hurt you while it lasts."],
	"blast": ["me:move:carpet", "Carpet Bomb", "{ultimate}, then draw the bomber's path with the mouse and click. Click again when the bombs lie there and they all go off."],
	"engineer": ["me:move:mech", "Mech Drop", "Point where it should land and press {ultimate}. It hits hard as it comes down, then fights beside you for 12 seconds."],
	"medic": ["me:move:nobody", "Nobody Dies", "{ultimate}, and for 6 seconds nobody on your team can fall. Everybody heals and hits harder, and whoever was down gets up."],
	"mage": ["me:move:dragon", "Storm Dragon", "{ultimate}, then draw the dragon's path with the mouse and click. It freezes and strikes whatever is under it."]}


func _klass() -> Array:
	var k: String = s.klass
	var name_ := String(Gear.FAMILIES[k].title)
	var out: Array = [
		{"id": "page", "title": "You are %s" % Gear.a_klass(k), "text": "Your class decides what your fighting style gives you. It grows with items: rank 1 with two, rank 2 with four, rank 3 with six. You start with two. Read the page, then close it.",
			"look": ["gear", "kit"]}]
	match k:
		"blade":
			var foes := [["crawler", {"hp": 10.0, "only": ["late_bite"], "eager": true}, 1, 5.0]]
			out.append_array([
				{"id": "trick", "title": "Your parry exposes them", "text": "Parry the bite: {guard} as the gold ring touches you. The creature is exposed for 6 seconds: look for the sign above it.",
					"foes": foes, "count": func() -> Array: return [s.n("fx:clash"), 2], "hint": _ring_hint},
				{"id": "use", "title": "Hit who is exposed", "text": "An exposed creature takes 25% more from everything, yours and your friends'. Parry, then hit it while the sign is there.",
					"foes": foes, "count": func() -> Array: return [s.n("boost"), 5], "hint": func() -> String: return "It is exposed. Hit!" if s.marked("mark") else ""}])
		"gun":
			var foes := [["brute", {"hp": 6.0, "still": true}, 1, 8.0]]
			out.append_array([
				{"id": "trick", "title": "Your bullets expose them", "text": "Shoot with {attack}. For 2 seconds the creature is slow and exposed. That gives you room, so step back and shoot again.",
					"foes": foes, "enter": func() -> void: s.arm("pistol", "gun"), "tick": func() -> void: s.have({"ammo": 60}), "count": func() -> Array: return [s.n("ev:kit:pin"), 1]},
				{"id": "use", "title": "Hit who is exposed", "text": "An exposed creature takes 25% more from everything, yours and your friends'. Keep shooting, and spend your charge with {heavy} while the sign is there.",
					"foes": foes, "tick": func() -> void: s.have({"ammo": 60}), "count": func() -> Array: return [s.n("boost"), 6]}])
		"engineer":
			var foes := [["crawler", {"hp": 10.0, "still": true}, 2, 5.0]]
			out.append_array([
				{"id": "trick", "title": "Your roll sets a turret", "text": "Roll with {roll}. A small turret stays where you started and shoots what comes near for 8 seconds. The next one is ready after a short wait.",
					"foes": foes, "count": func() -> Array: return [s.n("ev:move:turret"), 2]},
				{"id": "use", "title": "Hit who is exposed", "text": "Your turret exposes what it hits: for 4 seconds it takes 25% more from everything, yours and your friends'. Stay near your turret and hit with {attack}.",
					"foes": foes, "count": func() -> Array: return [s.n("boost"), 5], "hint": func() -> String: return "They are exposed. Hit!" if s.marked("short") else ""}])
		"medic":
			var foes := [["crawler", {"hp": 10.0, "only": ["late_bite"], "eager": true}, 1, 5.0]]
			out.append_array([
				{"id": "trick", "title": "Your parry is a shield", "text": "Parry the bite: {guard} as the gold ring touches you. It shields you, and the teammate nearest to you.",
					"foes": foes, "count": func() -> Array: return [mini(s.n("ev:move:cover"), 1), 1], "hint": _ring_hint},
				{"id": "use", "title": "Expose it", "text": "Your bullets and the third blow of a combo expose a creature. For 5 seconds it takes 25% more from everything, yours and your friends'. Hit three times, then go on.",
					"foes": [["crawler", {"hp": 12.0, "still": true}, 1, 4.0]], "count": func() -> Array: return [s.n("boost"), 5], "hint": func() -> String: return "It is exposed. Hit!" if s.marked("dose") else ""}])
		"mage":
			var foes := [["crawler", {"hp": 12.0, "still": true}, 2, 4.0]]
			out.append_array([
				{"id": "trick", "title": "Two chills freeze", "text": "Spells, bullets and the third blow of a combo chill a creature. Chill it twice and it freezes, and what is frozen is exposed. Try {spell_1}, then your wand.",
					"foes": foes, "tick": func() -> void: s.fighter().mana = s.fighter().max_mana, "count": func() -> Array: return [s.n("ev:kit:freeze"), 2]},
				{"id": "use", "title": "Break the ice", "text": "A heavy blow on something frozen bursts the ice and hurts everything near it. A heavy shot counts too. Freeze one, then {heavy}.",
					"foes": foes, "tick": func() -> void: s.fighter().mana = s.fighter().max_mana, "count": func() -> Array: return [s.n("ev:kit:shatter"), 1]}])
		_:
			var foes := [["crawler", {"hp": 10.0, "still": true}, 2, 3.5]]
			out.append_array([
				{"id": "trick", "title": "Your roll leaves a bomb", "text": "Roll through them with {roll}. A bomb stays where you started and goes off a second later. The next one is ready after a short wait.",
					"foes": foes, "count": func() -> Array: return [s.n("crack_roll"), 2],
					"hint": func() -> String: return "Start the roll right beside them: the bomb stays where you begin" if s.recent("fx:roll") else ""},
				{"id": "burst", "title": "Your heavy blows burst", "text": "{heavy} makes a blast round what it hits, with either weapon. Blasts expose a creature for 5 seconds.",
					"foes": foes, "count": func() -> Array: return [s.n("act:heavy") + s.n("act:rise") + s.n("act:crush") + s.n("act:light") + s.n("power_shot"), 2]},
				{"id": "use", "title": "Hit who is exposed", "text": "An exposed creature takes 25% more from everything, yours and your friends'. Roll in, let the bomb go off, then hit or shoot with {attack}.",
					"foes": foes, "count": func() -> Array: return [s.n("boost"), 5], "hint": func() -> String: return "They are exposed. Hit!" if s.marked("crack") else ""}])
	var crowd := [["crawler", {"hp": 2.5, "still": true}, 4, 5.5]]
	out.append_array([
		{"id": "drawn", "title": "The drawn attack", "text": "Fighting fills the round meter by your health. It has three bars, and one buys this. " + DRAWN[k][1],
			"foes": crowd, "tick": func() -> void: s.fighter().ult = maxf(s.fighter().ult, 34.0) if s.fighter().act != "draw" else s.fighter().ult,
			"count": func() -> Array: return [s.n(DRAWN[k][0]), 2],
			"hint": func() -> String: return "Hold the key a little longer while you draw" if s.recent("draw_off") else ""},
		{"id": "ult", "title": ULTS[k][1], "text": "All three bars buy the ultimate of your class. " + ULTS[k][2],
			"foes": crowd, "tick": func() -> void: s.fighter().ult = 100.0 if s.fighter()._free() and s.n("fx:ult_go") == 0 else s.fighter().ult,
			"count": func() -> Array: return [mini(s.n(ULTS[k][0]), 1), 1]},
		{"id": "make", "skip": func() -> void: s.kit_up(3), "title": "Make your next item", "text": "Two more items and you reach rank 2. Your factory makes them out of goods from storage. The Class page always knows which one is next.",
			"enter": func() -> void: s.have(_kit_goods()), "goal": func() -> Dictionary: return {"id": "klass", "nav": "gear", "tab": "kit", "in": "Press Make this"},
			"count": func() -> Array: return [s.n("ev:kit:order"), 1]},
		{"id": "wait", "skip": func() -> void: s.kit_up(3), "title": "The factory works on it", "text": "It takes a few seconds, then the factory goes back to what it made before. You don't have to wait beside it.",
			"fast": 1, "done": func() -> bool: return SimSiege.make_plan(s.ui.state, s.ui.pid).fix == "take" or Gear.standing(s.ui.my()).n >= 3},
		{"id": "take", "skip": func() -> void: s.kit_up(3), "title": "Take it", "text": "Items are handed out at headquarters and at the siege camp. Open your Class page there and press Take it.",
			"goal": func() -> Dictionary: return {} if s.far_from_home(11.0) else {"id": "klass", "nav": "gear", "tab": "kit", "in": "Press Take it"},
			"point": func() -> Array: return s.home_sign() if s.far_from_home(11.0) else [],
			"done": func() -> bool: return Gear.standing(s.ui.my()).n >= 3},
		{"id": "fourth", "skip": func() -> void: s.kit_up(4), "title": "And a fourth", "text": "We made the next one for you. Take that too: it is the fourth, and it wakes your strong power.",
			"enter": func() -> void: s.have({Defs.kit_good(Gear.next_item(s.ui.my())): 1}),
			"goal": func() -> Dictionary: return {} if s.far_from_home(11.0) else {"id": "klass", "nav": "gear", "tab": "kit", "in": "Press Take it"},
			"point": func() -> Array: return s.home_sign() if s.far_from_home(11.0) else [],
			"done": func() -> bool: return Gear.standing(s.ui.my()).rank >= 2}])
	match k:
		"blade":
			out.append({"id": "rank2", "title": "Rank 2: the sweep", "text": "Now a parry strikes everything within 4 metres. Let them come close, then parry with {guard}.",
				"foes": [["crawler", {"hp": 6.0, "only": ["late_bite"]}, 3, 5.0]], "count": func() -> Array: return [s.n("ev:kit:sweep"), 2], "hint": _ring_hint})
		"gun":
			out.append({"id": "rank2", "title": "Rank 2: never empty", "text": "Now every roll and every parry reloads your gun. Shoot it empty, roll with {roll}, and go on shooting.",
				"foes": [["brute", {"hp": 6.0, "still": true}, 1, 8.0]], "enter": func() -> void: s.arm("pistol", "gun"), "tick": func() -> void: s.have({"ammo": 60}),
				"count": func() -> Array: return [s.n("roll_load"), 2]})
		"engineer":
			out.append({"id": "rank2", "title": "Rank 2: two turrets", "text": "Now two of your turrets can stand at once, and they fire faster. Roll with {roll}, wait for the next one, and roll again.",
				"foes": [["crawler", {"hp": 8.0, "still": true}, 3, 5.0]], "count": func() -> Array: return [s.n("ev:move:turret"), 2]})
		"medic":
			out.append({"id": "rank2", "title": "Rank 2: hits that heal", "text": "Now every parry, and every creature that falls near you, heals you and your friends close by. Beat these three.",
				"foes": [["crawler", {"hp": 1.0}, 3, 5.0]], "count": func() -> Array: return [mini(s.n("ev:move:mend"), 2), 2]})
		"mage":
			out.append({"id": "rank2", "title": "Rank 2: the cold spreads", "text": "Now freezing one creature chills those within 3 metres, and shatters hit harder. Freeze the group with {spell_1} and your wand.",
				"foes": [["crawler", {"hp": 8.0, "still": true, "apart": 1.5}, 4, 4.0]], "tick": func() -> void: s.fighter().mana = s.fighter().max_mana, "count": func() -> Array: return [s.n("ev:kit:freeze"), 3]})
		_:
			out.append({"id": "rank2", "title": "Rank 2: twice, and in a chain", "text": "Now every bomb goes off twice, and what you kill explodes and hurts the rest. Roll in with {roll} and start the chain.",
				"foes": [["crawler", {"hp": 0.8, "still": true}, 5, 3.5]], "count": func() -> Array: return [s.n("ev:foe_dead"), 5]})
	out.append({"id": "mix", "title": "Classes work together", "text": "A Swordsman marks, a Gunner pins, an Explosives expert cracks, an Engineer's turret shorts, a Medic doses and a Mage freezes. Each mark helps the others' blows, so a mixed team is the strongest. You can change class at headquarters, free, on the same page. %s is only where you start." % name_})
	return out


func _ring_hint() -> String:
	return "Too early. Wait until the ring touches you" if s.recent("fx:early") or s.recent("fx:block") else ("A little too late" if s.recent("fx:late") or s.recent("fx:hurt") else "")


func _kit_goods() -> Dictionary:
	var out := {"steel": 30, "fuel": 30, "parts": 10}
	return out


# ---------------------------------------------------------------- 5: your company

func _company() -> Array:
	return [
		{"id": "top", "title": "What the top bar says", "text": "Left to right: your cash, what comes in every minute, and the power you use of the power you make. Rest the mouse on a figure and it explains itself. In this lesson you have more cash than you need."},
		{"id": "farm", "guide": "farm", "title": "Start with a farm", "text": "A farm works the fields around it. While you place something, green spots are good ones. Right click puts it down again."},
		{"id": "fields", "guide": "fields", "title": "Plant wheat", "text": "Fields touch the farm or each other. The darker the soil, the faster they grow."},
		{"id": "harvest", "title": "The first harvest", "text": "Grain grows by itself and the farm brings it in. Fields near you are worked faster. What you don't keep is sold, and the cash shows up at the left. Here time runs faster.",
			"fast": 3, "count": func() -> Array: return [mini(s.n("ev:cash"), 1), 1]},
		{"id": "drill", "guide": "drill", "title": "Dig for ore", "text": "Drills stand on ore. Land without it has a neighbour that does: you buy land plot by plot, always next to your own."},
		{"id": "power", "guide": "power", "title": "Power for everything", "text": "Drills, food plants and factories draw power. Use more than you make and all of them slow down. A generator gives more."},
		{"id": "kitchen", "guide": "kitchen", "title": "Make something of it", "text": "Raw goods are cheap. A food plant bakes your wheat into bread, worth three times as much. It takes the wheat out of storage by itself."},
		{"id": "switch", "title": "Tell it what to make", "text": "Every plant can make several things. Stand by the food plant and press {use}, or click it while you build. Pick another line under What to make.",
			"point": func() -> Array: return s.build_sign("kitchen", "Food plant", "Press %s here" % UiSkin.key("use")) if s.ui.target == 0 else [],
			"hint": func() -> String: return s.wrong_build("kitchen"), "count": func() -> Array: return [s.n("cmd:make"), 1]},
		{"id": "sell", "title": "Sell by hand", "text": "Prices move. Every sale pushes one down a little, then it recovers. Pick a good you have, choose how many, and press Sell.",
			"enter": func() -> void: s.have({"bread": 60, "wheat": 60}),
			"goal": func() -> Dictionary: return {"id": "sell", "nav": "market", "tab": "goods", "in": "Pick a good in your storage, then press Sell"},
			"count": func() -> Array: return [s.n("cmd:sell"), 1]},
		{"id": "keep", "title": "Or let it sell itself", "text": "Under Sell by itself you say how many to keep. The rest is sold as it comes in. Change a number, or switch it off for one good.",
			"goal": func() -> Dictionary: return {"id": "keep", "nav": "market", "tab": "goods", "in": "At the bottom: press + or - beside Keep"},
			"count": func() -> Array: return [mini(s.n("cmd:keep") + s.n("cmd:auto"), 1), 1]}]


# ---------------------------------------------------------------- 6: growing bigger

func _money() -> Array:
	return [
		{"id": "refinery", "guide": "refinery", "title": "A refinery", "text": "Iron ore and coal become steel, and steel is in almost everything that comes later: better weapons, shells, machine parts."},
		{"id": "factory", "skip": func() -> void: s.put("factory"), "title": "A factory", "text": "The most useful building you will own. It makes machine parts and weapons to sell, shells for the siege, and the items of your class.",
			"goal": func() -> Dictionary: return s.build_goal("factory", "make", "Click any green spot"), "done": func() -> bool: return s.has("factory")},
		{"id": "upgrade", "title": "Better, not only more", "text": "Stand by your factory and press {use}. Upgrade makes it 40% faster, and it goes twice. The same page switches a building off or knocks it down.",
			"enter": func() -> void: s.have({"steel": 200, "parts": 60, "fuel": 60, "crystal": 60}),
			"point": func() -> Array: return s.build_sign("factory", "Factory", "Press %s here" % UiSkin.key("use")) if s.ui.target == 0 else [],
			"hint": func() -> String: return s.wrong_build("factory"), "count": func() -> Array: return [s.n("ev:built:upgrade"), 1]},
		{"id": "tower", "title": "Guard what you have", "text": "Creatures come near your buildings now and then. A tower shoots at them by itself. Fences hold them up, and a guard post sends people.",
			"goal": func() -> Dictionary: return s.build_goal("tower", "defend", "Click a spot close to your buildings"), "done": func() -> bool: return s.built("tower")},
		{"id": "tractor", "guide": "tractor", "title": "Machines", "text": "A tractor works the fields faster than hands. A combine is faster still, and robots drive it for you."},
		{"id": "contracts", "title": "Contracts", "text": "Somebody wants a load of one good and pays well above the market. Deliver it all before the clock runs out. You have what this one asks for.",
			"enter": func() -> void: s.contract(), "tick": func() -> void: s.contract(),
			"goal": func() -> Dictionary: return {"id": "job", "nav": "market", "tab": "contracts", "in": "Press Deliver"},
			"count": func() -> Array: return [mini(s.n("cmd:deliver"), 1), 1]},
		{"id": "bank", "title": "The bank", "text": "A loan pays for a building that earns it back. Interest runs until you repay. Insurance pays part of what creatures wreck. Look at both tabs, then close the page.", "look": ["bank", ""]},
		{"id": "hq", "title": "Research and orders", "text": "The Company page has upgrades for headquarters, research that helps everything you own, and standing orders such as repairs. Look round, then close it.", "look": ["company", ""]},
		{"id": "skill", "title": "Skill points", "text": "Fighting, selling and exploring give experience. Every level is a skill point for your class's own tree: Spells, Weapons and Survival.",
			"enter": func() -> void: s.points(1),
			"goal": func() -> Dictionary: return {"id": "skill", "nav": "skills", "in": "Pick a skill with a bright ring, then press Learn"}, "count": func() -> Array: return [s.n("cmd:learn"), 1]},
		{"id": "gear", "title": "Better gear", "text": "The Gear page has weapons, guns, armor and spells. Each costs cash and goods, and belongs to the company, so friends can use it too. Make the Kevlar waistcoat.",
			"goal": func() -> Dictionary: return {"id": "armor", "nav": "gear", "tab": "armor", "in": "Pick the Kevlar waistcoat, then press Make it"},
			"count": func() -> Array: return [mini(s.n("cmd:gear"), 1), 1]},
		{"id": "mail", "title": "Mail", "text": "Letters tell you what happened, and some ask you to choose. A choice has a small real effect. Open your mail and read one.",
			"enter": func() -> void: s.letter(), "look": ["mail", ""]}]


# ---------------------------------------------------------------- 7: out in the land

func _land() -> Array:
	var spot := {}
	return [
		{"id": "map", "title": "The map", "text": "{map} opens it. Drag to move, turn the wheel to come closer. Click anywhere to put your marker there: the screen then points the way.",
			"goal": func() -> Dictionary: return {} if s.ui.map_open() else {"id": "map", "nav": "map", "in": ""}, "enter": func() -> void: s.ui.set_mark(null), "done": func() -> bool: return s.ui.mark != null},
		{"id": "crate", "title": "Crates", "text": "Old crates lie about in the land, with cash, goods or a weapon. Walk up to one and it opens. The map shows those you have seen.",
			"enter": func() -> void:
				s.ui.close_map()
				s.ui.set_mark(null)
				spot["crate"] = s.near_place("cache", 14.0),
			"point": func() -> Array: return s.marker(spot["crate"], "bag", "A crate"), "count": func() -> Array: return [s.n("ev:cache:open"), 1]},
		{"id": "item", "title": "Use what you find", "text": "Found weapons have traits that change how you fight. This one was in the crate. Pick it on the Gear page under Loot and press Use it. The others can be sold for parts.",
			"enter": func() -> void: s.find_item(), "goal": func() -> Dictionary: return {"id": "item", "nav": "gear", "tab": "items", "in": "Pick the weapon, then press Use it"},
			"count": func() -> Array: return [s.n("cmd:item_equip"), 1]},
		{"id": "hunt", "title": "Call creatures", "text": "{hunt} calls a group of creatures near you. Beat all of them for cash and experience. Groups also come by themselves, and they are how you earn money when the company is slow.",
			"count": func() -> Array: return [s.n("ev:hunt:clear"), 1], "hint": func() -> String: return "" if s.ui.state.get("hunt", {}).is_empty() else "Follow the marker and beat all of them"},
		{"id": "nest", "title": "Burn a nest", "text": "Nests keep sending creatures, and nobody can buy the land around them. Hit the nest itself. It pays well, and the plots beside it are for sale again.",
			"enter": func() -> void: spot["nest"] = s.near_place("nest", 15.0), "point": func() -> Array: return s.marker(spot["nest"], "nest", "Creature nest"),
			"count": func() -> Array: return [s.n("ev:nest:dead"), 1]},
		{"id": "portal", "skip": func() -> void: s.enter_rift(), "title": "The Rift", "text": "The portal in the middle of the Lowlands leads down. Walk up to it, press {use} and choose Go in.",
			"enter": func() -> void: s.go(UiFacts.portal() + Vector2(0, 13)), "point": func() -> Array: return s.marker(UiFacts.portal(), "portal", "The portal"),
			"done": func() -> bool: return s.ui.facts.inside()},
		{"id": "depth", "skip": func() -> void: s.weaken(0.0), "title": "Clear the depth", "text": "Beat everything down here. The card above counts what is left. Your bag fills as you go, and only what you bring home is yours.",
			"tick": func() -> void: s.weaken(0.5), "done": func() -> bool: return s.ui.facts.rift().get("phase", "") == "choose" or s.n("ev:rift:clear") > 0,
			"back": func() -> bool: return not s.ui.facts.inside()},
		{"id": "chest", "skip": func() -> void: s.leave_rift(), "title": "Deeper, or home", "text": "A chest waits in the middle: walk to it. Then you choose. Deeper is harder and richer. Fall, and two thirds of the bag are gone. For now, go home.",
			"done": func() -> bool: return not s.ui.facts.inside(), "hint": func() -> String: return "The clock runs. When it ends you go home by yourself" if s.t() > 12.0 else ""}]


# ---------------------------------------------------------------- 8: cards

func _cards() -> Array:
	var weak := [["crawler", {"hp": 12.0, "still": true}, 2, 6.0]]
	var page := func(how: String) -> Dictionary: return {"id": "cards", "nav": "cards", "tab": "build", "in": how}
	return [
		{"id": "rip", "title": "A pack of cards", "text": "Cards make your moves do more. They come in packs of three, and here is one. Open the Cards page and rip it, then click it until all three are turned over.",
			"enter": func() -> void: s.give_pack(), "skip": func() -> void: s.rip(), "goal": func() -> Dictionary: return page.call("Press Rip a pack at the top"),
			"count": func() -> Array: return [mini(s.n("ev:pack:open"), 1), 1]},
		{"id": "effect", "title": "An effect goes first", "text": "Two more are in your hand now: Burn notice and Expansion. Burn notice is an effect card: it is what happens. Pick it, then click Attack. Your attack will leave fire on every third hit in a row.",
			"enter": func() -> void: s.deal(["burn", "wide"]), "skip": func() -> void: s.stack(["burn"]), "goal": func() -> Dictionary: return page.call("Pick Burn notice in your hand, then click Attack"),
			"done": func() -> bool: return not s.stacked().is_empty()},
		{"id": "boost", "title": "A booster goes on top", "text": "Expansion is a booster: it makes the card under it stronger, and does nothing alone. This one makes the fire wider. Put it on Attack too.",
			"skip": func() -> void: s.stack(["burn", "wide"]), "goal": func() -> Dictionary: return page.call("Pick Expansion in your hand, then click Attack"),
			"done": func() -> bool: return s.stacked().size() >= 2},
		{"id": "try", "title": "Try it", "text": "Close the page and hit these. The third hit in a row sets the ground on fire. With a gun it is every fifth bullet that lands.",
			"foes": weak, "count": func() -> Array: return [s.n("ev:card:use"), 2],
			"hint": func() -> String: return "Close the page with {close}" if s.ui.panel_open() else ""},
		{"id": "where", "title": "Where and when", "text": "Cards change places at headquarters, at the siege camp and in the town, and never in a fight. Roll, Spell and Ultimate open later, and each says on the page what opens it."}]


# ---------------------------------------------------------------- 9: the ore depot

func _depot() -> Array:
	var raid := Sim.Raid
	var gate := 14
	return [
		{"id": "gate", "title": "The gate", "text": "The Warden's ore depot. Your mortar stands behind you. Walk to the marker, put the mouse on the gate and tap {ping}: the mortar fires where you point. You can also hit the gate yourself. In this lesson you can't fall.",
			"tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.break_part(gate),
			"point": func() -> Array: return s.marker(raid.at_of(s.depot(), gate), "mark", "The gate: tap %s on it" % UiSkin.key("ping")), "done": func() -> bool: return s.broken(gate)},
		{"id": "front", "title": "The front door", "text": "Go through the gate. The building's front door is armored, and only shells break it. Tap {ping} on it and stay out of the way of the guns.",
			"tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.break_part(raid.FRONT),
			"point": func() -> Array: return s.marker(raid.at_of(s.depot(), raid.FRONT), "mark", "Front door: tap %s on it" % UiSkin.key("ping")), "done": func() -> bool: return s.broken(raid.FRONT)},
		{"id": "in", "title": "Go inside", "text": "Walk through the hole where the front door was. Inside it is far bigger than it looks.",
			"tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.to_room(0),
			"point": func() -> Array: return s.marker(raid.at_of(s.depot(), raid.FRONT), "mark", "Walk in"), "done": func() -> bool: return s.room() >= 0},
		{"id": "plaque", "title": "Read the plaques", "text": "The ballroom is locked. Four bells open it, in the right order, and four plaques in the rooms give the order away. Three are read already. Break the door to the stores, on the right, and stand near the plaque on the wall.",
			"enter": func() -> void: s.read_plaques([0, 1, 3]), "tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.read_plaques([0, 1, 2, 3]),
			"point": func() -> Array: return s.marker(raid.Halls.spot(raid.Halls.PLAQUES[2][1]) + Vector2(0, 2) if s.room() == 3 else raid.at_of(s.depot(), 13), "mark", "The plaque" if s.room() == 3 else "Break this door"),
			"done": func() -> bool: return s.depot().get("clues", []).size() >= 4},
		{"id": "bells", "title": "Ring the bells", "text": func() -> String: return "Go back and through the big door at the far end of the hall, into the music room. Hit the bells in this order: %s. A wrong one only means you start again." % raid.order_line(s.depot()),
			"tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.open_ballroom(),
			"point": func() -> Array: return s.next_bell(), "count": func() -> Array: return [4 if s.broken(raid.VAULT) else int(s.depot().get("rung", 0)), 4]},
		{"id": "foreman", "title": "The Foreman", "text": "Walk into the ballroom and beat him. Twice he puts on armor that your blows can't hurt. Hold {ping} on him then: the cannon at home fires through the glass roof and breaks it.",
			"enter": func() -> void: s.have({"shell": 60}), "tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.beat_foreman(),
			"point": func() -> Array: return [] if s.room() == 8 else s.marker(raid.at_of(s.depot(), raid.VAULT), "boss", "The ballroom"),
			"hint": func() -> String: return "He wears armor. Hold {ping} on him, or wait until it wears off" if float(s.depot().get("ward", 0.0)) > 0.0 else "",
			"done": func() -> bool: return s.depot().get("boss", "") == "dead"},
		{"id": "core", "title": "Break the core", "text": "The core stands at the far end of the ballroom. Break it and the depot is yours. In a real game, look into the treasury first: its strongbox holds a company file.",
			"tick": func() -> void: s.ease_depot(), "skip": func() -> void: s.break_part(raid.CORE),
			"point": func() -> Array: return s.marker(raid.at_of(s.depot(), raid.CORE), "mark", "The core"), "done": func() -> bool: return raid.ours(s.ui.state)},
		{"id": "after", "title": "They want it back", "text": "In a real game they counterattack a minute and a half later. Keep your buildings there standing until it is over. Lose, and the depot is only shut down until you drive them off and repair it. Your siege camp goes on this ground.",
			"enter": func() -> void: s.no_storm()}]


# ---------------------------------------------------------------- 10: the company files

func _files() -> Array:
	var spot := {}
	return [
		{"id": "nest", "title": "Somebody was here before you", "text": "Another company tried this, and it went badly. Five of its files lie about in the hills, and the Warden's lair stays shut until you have three. Nests in the Iron Hills hold two of them. Hit this one until it breaks.",
			"enter": func() -> void:
				s.sim().state["files"] = {"found": []}
				spot["nest"] = s.near_hills_nest(),
			"skip": func() -> void: s.find_file("nest"),
			"point": func() -> Array: return s.marker(spot["nest"], "nest", "Creature nest"), "done": func() -> bool: return not s.files().is_empty()},
		{"id": "read", "title": "Read it", "text": "The page Company files shows the ones you have, and says where each of the others is. Open it with the button, look round, then close it.",
			"enter": func() -> void: s.ui.open("files"), "look": ["files", ""]},
		{"id": "leader", "title": "Leaders carry one", "text": "Some groups of creatures have a leader, with a name and a move of its own. The first leader you beat has a file on it. Beat this one.",
			"foes": [["thug", {"lead": "slash", "hp": 0.35}, 1, 9.0, true]], "skip": func() -> void: s.find_file("leader"),
			"done": func() -> bool: return s.files().size() >= 2},
		{"id": "lair", "title": "Three open the lair", "text": "The last two lie in the ore depot: one in its strongbox, one that you get for taking it. You have been given the strongbox's here. That makes three, so the lair is open. Go and look, he is still asleep.",
			"enter": func() -> void:
				s.go(s.Rules.open(s.sim(), World.lair("hills"), 34.0, 44.0, 5.0))
				s.find_file("box"),
			"skip": func() -> void: s.go(World.lair("hills") + Vector2(0, 16)),
			"point": func() -> Array: return s.marker(World.lair("hills"), "boss", "The Warden's lair"), "done": func() -> bool: return s.pos().distance_to(World.lair("hills")) < 22.0},
		{"id": "more", "title": "Why find all five", "text": "The fourth file keeps creatures from helping him, the fifth leaves him fewer anchors to heal from, and with all five he drops a Legendary weapon."}]


# ---------------------------------------------------------------- 11: the siege

func _siege() -> Array:
	return [
		{"id": "camp", "skip": func() -> void: s.put("camp"), "title": "A camp near the lair", "text": "The Iron Hills belong to the Warden. In a real game you take his ore depot first, and his lair stays shut until you have found three company files. Here the depot is yours already, so a siege camp may stand near his lair: a place to heal, where the trucks bring shells and rations.",
			"goal": func() -> Dictionary: return s.build_goal("camp", "siege", "Click a green spot near the lair"), "done": func() -> bool: return s.has("camp")},
		{"id": "mortar", "skip": func() -> void: s.put("mortar"), "title": "A mortar", "text": "It fires the camp's shells at him by itself, every few seconds. Shells hurt him whatever he has hardened against. Build it beside the camp.",
			"goal": func() -> Dictionary: return s.build_goal("mortar", "siege", "Click a green spot beside the camp"), "done": func() -> bool: return s.has("mortar")},
		{"id": "supply", "title": "Shells and rations", "text": "Your factory makes shells, your food plant rations, and trucks drive both to the camp. Rations heal you there and get you back on your feet. Stand by the camp, press {use} and look what it holds, then close the page.",
			"point": func() -> Array: return s.build_sign("camp", "Siege camp", "Press %s here" % UiSkin.key("use")) if s.ui.target == 0 else [], "hint": func() -> String: return s.wrong_build("camp"), "look": ["target", "camp"]},
		{"id": "orders", "title": "Orders on a wheel", "text": "Hold {orders}, point at an order and let go. Supply sends or stops the trucks, guards stand at the camp, on the road or with you, and a rush delivery is fast and costly. Give one now.",
			"count": func() -> Array: return [mini(s.n("cmd:orders") + s.n("cmd:rush"), 1), 1]},
		{"id": "warp_pad", "skip": func() -> void: s.put("warp_pad"), "title": "A warp pad", "text": "The quick way home. It works 20 seconds after you built it, and enemies can destroy it. Build it beside the camp.",
			"goal": func() -> Dictionary: return s.build_goal("warp_pad", "siege", "Click a green spot beside the camp"), "done": func() -> bool: return s.has("warp_pad")},
		{"id": "ride", "skip": func() -> void: s.go(s.home() + Vector2(0, 7)), "title": "Travel home", "text": "Headquarters has a cannon. Stand by the warp pad, press {ride} and stand still for 5 seconds. It doesn't work in a fight, and after a trip home you wait before the next.",
			"tick": func() -> void: s.warm_pad(),
			"point": func() -> Array: return s.build_sign("warp_pad", "Warp pad", "Press %s here" % UiSkin.key("ride")) if s.far_from("warp_pad", Sim.Warp.REACH) else [], "done": func() -> bool: return not s.far_from_home(12.0)},
		{"id": "cannon", "title": "The big cannon", "text": "Beside headquarters press {cannon}, then click a spot on the map. It reaches what lies near home or near your camp, and somebody has to see the spot: you, a friend or a building. One shot takes 4 shells from storage and lands 5 seconds later. Fire one beside your camp.",
			"tick": func() -> void: s.have({"shell": 24}), "point": func() -> Array: return s.home_sign() if s.far_from_home(11.0) else [],
			"count": func() -> Array: return [s.n("ev:cannon:fire"), 1]},
		{"id": "return", "skip": func() -> void: s.go(s.camp_at() + Vector2(0, 6)), "title": "Back to the front", "text": "The warp pad works both ways. Close the map, press {ride} beside headquarters and stand still.",
			"point": func() -> Array: return s.home_sign() if s.far_from_home(11.0) else [], "done": func() -> bool: return not s.far_from("camp", 14.0)},
		{"id": "wake", "skip": func() -> void: s.wake_warden(), "title": "Wake him", "text": "Walk up the hill to the lair and press {use}, or just hit him. In a real game he has far more health than here. This one is a small Warden, to learn on.",
			"tick": func() -> void: s.soften(), "point": func() -> Array: return s.marker(World.lair("hills"), "boss", "The Warden"), "done": func() -> bool: return s.ui.venture.fighting() or s.n("ev:siege:won") > 0},
		{"id": "harden", "skip": func() -> void: s.warden_to(0.6), "title": "He hardens", "text": "At two thirds of his health he roars and hardens against whatever hurt him most: blades, bullets, blasts or spells. That does less than half from then on. Bring him down that far.",
			"tick": func() -> void: s.soften(), "done": func() -> bool: return s.ui.venture.hard() != "" or s.ui.venture.stage() >= 2 or s.n("ev:siege:won") > 0, "back": func() -> bool: return s.n("ev:siege:won") == 0 and not s.ui.venture.fighting()},
		{"id": "change", "skip": func() -> void: s.warden_to(0.3), "title": "Change how you hit", "text": func() -> String: return s.hard_line() + " The line under his health always says it. So carry a blade and a gun when you go to him.",
			"tick": func() -> void:
				s.soften()
				s.have({"ammo": 60}),
			"done": func() -> bool: return s.ui.venture.stage() >= 2 or not s.ui.venture.anchors().is_empty() or s.n("ev:siege:won") > 0},
		{"id": "anchors", "skip": func() -> void: s.drop_anchors(), "title": "Break the anchors", "text": "In the last third he takes root, and three anchors rise around the lair. He heals while one of them stands. The marker shows the nearest: run up its ramp and break it.",
			"tick": func() -> void: s.soften(), "done": func() -> bool: return (s.n("ev:siege:stage") > 0 or s.t() > 3.0) and s.ui.venture.anchors().is_empty(),
			"hint": func() -> String: return "%d still standing" % s.ui.venture.anchors().size() if not s.ui.venture.anchors().is_empty() else ""},
		{"id": "win", "title": "Finish him", "text": "Nothing holds him up any more. Win and the hills are yours: ore, crystal and a road further on. If everybody falls the siege is lost, but the run goes on.",
			"tick": func() -> void: s.soften(), "done": func() -> bool: return s.n("ev:siege:won") > 0 or s.ui.venture.held("hills") == "ours"}]


# ---------------------------------------------------------------- 12: friends

func _friends() -> Array:
	return [
		{"id": "sam", "title": "Meet Sam", "text": "Friends join your company: one purse, one storage, one base. The list at the left shows everyone and how they are. Sam is made up, and stands over there. Walk up.",
			"enter": func() -> void: s.friend(), "point": func() -> Array: return s.marker(s.friend_at(), "people", "Sam") if s.pos().distance_to(s.friend_at()) > 3.0 else [],
			"done": func() -> bool: return s.pos().distance_to(s.friend_at()) < 3.0},
		{"id": "ping", "title": "Point at things", "text": "{ping} marks what is under your mouse for everybody: a spot, a creature or a building. Ping the creature.",
			"foes": [["crawler", {"hp": 10.0, "still": true}, 1, 7.0]], "count": func() -> Array: return [s.n("ping"), 1]},
		{"id": "look", "title": "Sam points back", "text": "A friend's ping shows in their colour, in the world and on the map. Go and see what Sam found.",
			"enter": func() -> void: s.friend_ping(), "tick": func() -> void: s.friend_ping(true),
			"point": func() -> Array: return s.marker(s.ping_at, "mark", "Sam's ping"), "done": func() -> bool: return s.pos().distance_to(s.ping_at) < 3.0},
		{"id": "crack", "title": "Exposed works for everyone", "text": "Sam is an Explosives expert and has exposed this creature: everything does 25% more to it, whoever deals it. Every class can expose enemies in its own way. Hit it.",
			"foes": [["crawler", {"hp": 12.0, "still": true}, 1, 5.0]], "tick": func() -> void: s.crack_all(), "count": func() -> Array: return [s.n("boost"), 4]},
		{"id": "revive", "title": "Get Sam up", "text": "A fallen friend waits 20 seconds for you. Stand beside them and hold {use} for 3 seconds, and they are back. Sam has fallen. Help.",
			"enter": func() -> void: s.friend_down(true), "point": func() -> Array: return s.marker(s.friend_at(), "people", "Sam is down"),
			"tick": func() -> void: s.friend_waits(), "count": func() -> Array: return [floori(s.held(2.0)), 3], "leave": func() -> void: s.friend_down(false)},
		{"id": "ask", "title": "Who may spend", "text": "Everybody spends from the same purse. As the host you can ask to be asked first: the switch is in the Esc menu. Sam wants to buy robots. Press Y for yes or N for no.",
			"enter": func() -> void: s.friend_buys(), "tick": func() -> void: s.friend_buys(), "count": func() -> Array: return [mini(s.n("ev:ask_spend_done"), 1), 1]},
		{"id": "code", "title": "How to meet", "text": "One of you picks Play with friends, then Host a game, and reads out the code. The others type it under Join. A game you play alone can be opened to friends later: Continue, then With friends."}]
