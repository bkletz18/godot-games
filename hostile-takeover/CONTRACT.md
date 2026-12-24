# How the parts fit together (read fully before writing code)
Godot 4.7.2, typed GDScript, tabs, gl_compatibility renderer. Binary: /home/claude/godot-bin/Godot_v4.7.2-stable_linux.x86_64
Only write files in the folders you own. Owners: combat agent = combat/, data/gear.gd, test/combat_test.gd. Business agent = sim/, data/defs.gd, test/sim_*.gd. View agent = view/, test/view_*.gd. UI agent = ui/, test/ui_*.gd. Lead = everything else (main.gd, net/, project.godot, data/settings.gd, this file, assets). If something is missing outside your folder, work around it and report it.
All positions in the rules are Vector2 metres on a flat map (0,0)-(192,144). The view shows (x,y) as Vector3(x,0,y).

## Who runs what
- The host runs `Sim` (sim/sim.gd, class Sim). `sim.step(dt)` 30 times a second. Nothing in sim/ or combat/ may touch nodes, input or drawing.
- Each player's OWN fighter runs on that player's machine (combat/fighter.gd), so parries are judged on their own screen.
- Creatures and bosses run on the host (combat/foes.gd). Clients get `state` copies and draw them.
- Solo is just a host with no guests. Never assume a paused game or a single company.

## sim.state (plain Dictionaries, Arrays, numbers, Strings, Vector2 only)
{"t": float, "seed": int, "anger": 0..100, "goal": int,
 "companies": {cid:int -> {"name","color":int,"ai":bool,"cash":float,"ceo":String,"stock":{good:int},"cap":int,"auto":{good: floor price, 0 = never sell},"keep":{good: amount auto-sell leaves alone},
    "machine":0..2,"robots":bool,"research":[id],"loans":[{"id","from":0 bank or cid,"left":float,"rate":float per minute,"missed":int}],"insured":bool,
    "shares":{owner cid:int count, 0 = for sale} (always sum 100),"shorts":[{"on":cid,"n","at":price}],"price":float,"price_hist":[float],"profit":float per minute,"worth":float,
    "relics":int,"weapon","armor","owned_gear":[id],"hq_level":0..3,"orders":{"sell":bool,"repair":bool,"guard":bool},"pow_made":int,"pow_used":int,"owner":0 or cid that took it over}},
 "claims": {"cx,cy" -> cid}, "claim_cost": {"cx,cy" -> int} is NOT stored: call sim.claim_cost(cid, cx, cy)
 "left": {"x,y" of a deposit cell -> int remaining}, only cells already dug
 "builds": {bid:int -> {"kind","x","y" (top-left cell),"cid","hp","on":bool,"make":good or "" ,"next":String,"n":int,"t":progress 0..1,"level":0..2,"short":String why it's idle}},
 "market": {good -> {"price":float,"hist":[float]}}, "news":[{"t","text"}] newest last max 30,
 "contracts":[{"id","good","n","pay","ends":t,"done":{cid:int}}], "vote": {} or {"id","text","ends","yes":{cid:bool},"effect"},
 "auctions":[{"id","claim","bid","by","ends"}],
 "foes": {fid:int -> {"kind","x","y","dir":radians,"hp","max","posture":0..100,"cid":owner if tamed or a guard else 0,"act":String,"act_t":seconds into it,"atk":Dictionary or {},"stag":seconds left,"slow":seconds left,"phase":int}},
 "shots":[{"id","kind","x","y","dir"}], "zones":[{"kind":"heal"|"frost"|"fire","x","y","r","left"}],
 "fighters": {cid -> last fighter.to_net()}, "boss": fid or 0}

## sim API (sim/sim.gd, owned by the economy agent)
Sim.new(seed) ; add_company(name, ai, ceo) -> cid ; step(dt) ; command(cid, what:String, args:Dictionary) -> String ("" = done, otherwise a short reason to show the player)
drain_events() -> Array of {"kind",...} since the last call ; to_save()/from_save(d) ; claim_cost(cid,cx,cy) ; can_build(cid,kind,x,y) -> String ; net_worth(cid)
World layout is a pure function of the seed: World.new(seed) (sim/world.gd): soil(x,y)->float 0..1, deposit(x,y)->good or "", rich(x,y)->int start amount, blocked(x,y)->bool (rock or water), claim_of(x,y).
commands: claim{cx,cy} build{kind,x,y} demolish{bid} upgrade{bid} make{bid,good} (field: the crop painted on it; plants: the recipe) toggle{bid}
 sell{good,n} buy{good,n} auto{good,floor} keep{good,n} machine{} robots{} research{id} hq{} gear{id} equip{id} orders{key,on}
 loan{amount} repay{id,amount} insure{on} lend{to,amount,rate} accept_loan{id} shares_buy{of,n} shares_sell{of,n} short{on,n} cover{i} buyout_free{} bid{id,amount} deliver{id,n} propose{effect} vote{id,yes} name{text}
events: {"kind":"news","text"} {"kind":"cash","cid","n","why","at":Vector2} {"kind":"built"|"wrecked","bid","at"} {"kind":"foe_hit","fid","n","at"} {"kind":"foe_dead","fid","at"} {"kind":"stagger","fid"} {"kind":"boss","what":"wake"|"phase"|"dead"} {"kind":"takeover","of","by"}

## combat API (combat/, owned by the combat agent)
Fighter (fighter.gd, RefCounted): new(cid, gear:Dictionary) ; step(dt, input, foes:Dictionary, blocked:Callable(Vector2)->bool) -> Array of events; to_net()
 input: {"move":Vector2,"aim":Vector2 world point,"attack":bool held,"attack_hit":bool pressed this tick,"guard":bool held,"guard_hit":bool,"roll_hit":bool,"flask_hit":bool,"spell":0..4}
 public: pos, dir(radians), hp, max_hp, stamina, mana, flasks, act, act_t, combo, down, iframes, guard_t
 net: {"x","y","dir","hp","max","sta","mana","flasks","act","act_t","combo","down","weapon","armor"}
 events it returns are sent to the host: {"kind":"strike","fid","dmg","posture","heavy"} {"kind":"parry","fid"} {"kind":"cast","spell","at","dir"} {"kind":"hurt","by","n"} {"kind":"down"} ; plus local-only effects {"kind":"fx","what":"clash"|"block"|"swing"|"roll"|"hurt"|"no_stamina","at"}
Foes (foes.gd): new(sim) ; step(dt) ; spawn(kind, at, cid) -> fid ; from_fighter(cid, event) ; wake_boss()
 foe attack "atk": {"name","windup":s,"active":s,"recover":s,"shape":"arc"|"circle"|"line"|"ring","r","half":radians,"width","at":Vector2,"dir","dmg","posture","red":bool,"seq":int}
 The hit lands when act=="attack" and act_t passes windup. Each fighter checks that itself, once per (fid, seq).
 acts: idle walk attack stagger flinch dead spawn roar. Fighter acts: idle walk swing1 swing2 swing3 heavy guard parry roll flask cast hurt broken down

## view (view/, owned by the view agent): WorldView (Node3D), only reads state and draws. ui (ui/, owned by the UI agent): reads state, sends commands.
main.gd, net/ and project.godot belong to the lead. Art: `Art.tex("name")` in view/art.gd (view agent) loads res://assets/art/<name>.png, or makes a plain stand-in when it's missing.
Art names: build_<kind>, deposit_<good>, crop_<crop>_0..2, icon_<good>, spell_<id>, gear_<id>, foe_<kind>_<pose> (pose idle walk windup strike stagger), ceo_<0..3>_<front|back>_<pose> (pose idle walk windup swing heavy guard roll down), ground_rock, ground_soil, tree_0..2, rock_0..2, portal, title. Sprites face right; mirror for left.
Foe kinds: crawler (fast, light, packs), spitter (ranged, keeps away), brute (slow, breaks buildings, big wind-ups), guard (hired, on your side), warden (boss).
Input actions (project.godot): move_* attack guard roll flask spell_1..4 use build market bank stocks company gear close rotate mute fullscreen.
Testing: copy the project to your own folder under /tmp first (cp -r), run Godot there, never leave files or .godot in the project. The machine has 2 cores and four agents, so keep runs short and headless unless you need a picture (xvfb-run -a -s "-screen 0 1280x720x24" ... --rendering-driver opengl3). Always use `timeout`.

# VERSION 2 (this section wins where it differs from the above)
New shared files, already written: data/gear.gd (class Gear: WEAPONS, GUNS, ARMOR, SPELLS, SKILLS, BRANCHES, HONE_*, hone_cost, stat, spent, can_learn, xp_for), data/settings.gd (class Settings: this computer's options and keys).
Defs has the new good "ammo" and buildings fence, armory, shield, reactor, exchange. Read those files first. Numbers there are a first guess: owners tune them.
Saves from version 1 must still load: from_save fills in every missing field, market good and stock.

## New company fields (business agent creates them in add_company and from_save)
"gun": "" or a Gear.GUNS id. "owned_gear" also holds guns. "spells": [4 spell ids ready, in key order, default bolt frost chain heal], "known_spells": [ids], "hone": {gear id: steps 0..5},
"skills": {id: rank}, "points": int, "xp": float into the current level, "level": int from 1, "bosses": int bosses this company helped kill (share of 10% or more)
Company passed to Fighter.set_gear(c) is this dictionary (weapon armor gun spells hone skills ceo).
state.graves: {cid: {"x","y","cash":float,"t"}} money dropped where a fighter died. state.boss_kind: "warden" | "foreman" (the one awake or last awake). state.goal: worth needed to win.
FAST snapshot keys stay as they are; companies and graves travel in the slow one.

## New commands
gear{id} and equip{id} also take guns (equip a gun you hold = put it away). hone{id} (cost Gear.hone_cost; steps 3 to 5 need an armory of your own). learn{id} spends a skill point. respec{} gives all points back for $2,000 + 500 a level.
spell_learn{id} buys a spell. spell_set{slot 0..3, id} readies a known spell (swaps when it is already in another slot).
wake{boss:"warden"|"foreman", practice} : the foreman needs one Warden kill by the company (bosses >= 1; practice may always pick it) and costs $8,000. Consts SimAnger.WAKE_COST (warden) and SimAnger.WAKE_FOREMAN. static SimAnger.can_wake(state, cid, boss) -> "" or reason, works on a guest's state too.
build{kind:"fence",x,y} one cell at a time (the UI/lead drag sends several, also as "cells": Array of Vector2i up to 40, which builds as many as are allowed and affordable and returns "" if at least one stood).

## New events
{"kind":"xp","cid","n","why"} {"kind":"level","cid","level"} {"kind":"grave","cid","what":"dropped"|"taken"|"lost","n","at"} {"kind":"zap","bid","fid","at"} (fence shock, at most one a second per fence) {"kind":"shot","cid","gun","at","dir"} {"kind":"boom","at","r"} {"kind":"ult","cid","what":"start"|"beat"|"finish","fid","at","grade":0..2,"n":combo,"weapon"}
"foe_hit" also gets "how": "melee"|"heavy"|"gun"|"spell"|"ult"|"tower"|"fence"|"bleed" and "cid","crit":bool. "foe_dead" keeps its fields.

## Money, experience, death (business agent)
- Money is too easy early on. The first 10 minutes should make you choose; see your brief.
- Experience: creatures (shared by damage dealt), bosses (large), and business firsts and milestones (first of each building, each $10k of worth reached for the first time, contracts, takeovers). About one level every 3-5 minutes of good play. One skill point a level.
- Death in a normal game: no hospital bill any more. You drop 12% of your cash (at least $50, at most $5,000) as a grave where you fell. Walk within 2 m of it to take it back (only its owner; the sim checks state.fighters). Dying again first loses the old one for good (say so in news). Not in practice.
- Fences: creatures cannot walk through any; the owner's fighter and guards can. A creature that touches or attacks one is shocked about once a second (damage about 7, slow for 1 s) while the owner has power. Every 4 fences use 1 power. Creatures path around a line when a short way round exists, and otherwise attack the fence. Combat agent does the walking, business agent the shock and power (SimAnger).

## Combat (combat agent)
Fighter.step(input) gets more keys: "shoot":bool held, "shoot_hit":bool, "reload_hit":bool, "ult_hit":bool, "tap": Vector2 or null (where the player clicked, in ultimate-stage units, see below), "lock": fid or 0, "ammo": int goods in stock. While locked, "aim" is already the target's position.
More public fields: gun, mag:int, mag_max:int, reload_left:float (0 = not reloading), reload_time, ult:float 0..100, max_stamina, max_mana, spells:Array, shield:float (ward left).
to_net() adds "gun","mag","mag_max","ult","reload" (0..1 progress, 0 = no),"max_sta","max_mana","shield","spells","lock".
New acts: "shoot" (short; you may walk, slowly), "reload" is NOT an act (you can move and roll, not attack), "ult", "thrust","flurry","slam","spin","saw" (heavies by weapon; anything that treated "heavy" specially must use Fighter.is_heavy(act)). static Fighter.swing_of(act, weapon) -> {"w","a","end","half","reach"} real seconds: view uses it instead of SWINGS.
New events to the host: {"kind":"shoot","gun","at","dir"} {"kind":"reload","n"} (the host takes n ammo from stock; the fighter only fills what input.ammo allows) {"kind":"ult","what":"start"|"beat"|"finish","fid","grade","n"} . Host clamps and checks everything a guest claims.
New local fx: "shoot" "dry" "reload" "reloaded" "ult_ready" "perfect" (parry in the best third) "early" "late" (a guard press that missed the window by up to 0.25 s, with "by": seconds) "blink" "ward" .
Parry cues: Fighter.incoming() -> {} or {"fid","shot","left": seconds until it lands on me as I stand,"windup","red","at": Vector2 of the attacker,"sure": would hit me where I stand}; the soonest one within 1.2 s, from the fighter's own clocks. It must be accurate: pressing guard at left <= parry_window() parries. A blocked perfect-timing contract is tested in combat_test.
PARRY difficulty stays as it is. Only the information gets better.
Ultimate: fills by parries (most), hits, kills. At 100 the ultimate key starts it on the lock target or the nearest enemy within 8 m. act "ult" for 4-6 s: the fighter cannot be hurt, the target is held in place (foe act "held") and other creatures keep off. Fighter.stage -> {} or {"t","dur","fid","notes":[{"at": time of the beat,"p":Vector2 in -1..1 (x right, y down),"n":number shown,"got": -1 waiting, 0 missed, 1 good, 2 perfect}],"lead": seconds a ring is visible before its beat,"combo","done"}.
 A note is hit by a tap within 0.28 of p (stage units) and in time: perfect +-0.07 s, good +-0.16 s. Only the earliest waiting note can be hit. Each weapon has its own pattern (count, rhythm, shape) built from a seed: 7-14 notes. Every hit deals damage, a perfect more, the finisher scales with how many you got; all perfect = a big bonus. It may not skip a boss phase.
Bosses: foe kinds "warden" and "foreman". New foes: bulwark (stone shield: light hits and bullets from the front do almost nothing; heavies, parries, spikes and hits from behind work), stalker (fast, circles, feints, double cut, short dash), needler (ranged, long clear draw, one hard fast shot that can be parried back). They join waves as anger and time rise (business agent picks waves).
Foe poses available: idle walk windup strike hurt stagger; foreman: idle walk windup strike slam stagger.

## View (view agent)
view.lock = fid (lead sets it): draw a clear lock marker. view.cue = Fighter.incoming() result (lead sets it every frame). view.stage is NOT drawn by the view: the UI draws the ultimate's circles.
Held weapon: ceo sprites no longer have a sword painted in. Lead supplies assets/art/hands.json {"front_idle":{"x","y" pixels from the sprite's bottom centre (y up),"a": degrees the blade points, 0 = right, positive = down,"behind":bool}, ... for every side and pose} and held_<weapon or gun>.png drawn pointing right with "grip" fractions in assets/art/held.json {"sabre":{"x":0.12,"y":0.5,"m": length in metres}}. View draws it as a second sprite that follows pose, flip, tilt, recoil and swing. Guns show while act is "shoot", pointing along the aim.
New art names: held_*, gear_* and spell_* for all new ids, skill_<id>, build_fence/armory/shield/reactor/exchange, foe_bulwark_*, foe_stalker_*, foe_needler_*, foe_foreman_*, grave, icon_ammo. Until the files land, Art.tex makes stand-ins.

## Lead (main.gd) owns input: target lock (middle mouse, wheel switches target while locked, zooms otherwise), right click closes menus when one is open and otherwise guards, drag to build fences, taps during the ultimate, sending view.lock / view.cue, calling ui.show_stage(fighter.stage, screen_center: Vector2, radius: float) each frame.
view needs: `var allow_zoom := true` (lead turns it off while locked), and `place` help: view.set_help(kind: String) shows good spots for that building on the ground while building ("" = off).
Checks (business agent) adds: static spot_info(state, world, cid, kind, x, y) -> {"ok":bool,"why":String,"line":String such as "Digs coal, 83% of full speed, about $62 a minute","good":0..1} and static help_cells(state, world, cid, kind) -> Array of {"x","y","good":0..1} for every allowed top-left corner on the company's land, plus for drills/fields {"land":true,"cx","cy","good","text"} for unowned neighbouring plots worth claiming for it. Must be fast enough to call on demand (cache it by build count in the caller).

# VERSION 3 (wins where it differs from the above). An untouched copy of version 2 is in /tmp/v2
Keep: combat hard and Souls-like, parry windows and boss timings unchanged; the opening guide (ui/guide.gd, test/guide.gd) flowing with no wait over about 200 s; a fast click never charges (test/clicks.gd). Owners are as in VERSION 2 (ui/guide.gd = UI agent). Old saves load.

## 1 Expeditions ("the Rift")
- The rules map grows downwards: Defs.MAP becomes (96, 112). Claims, deposits, building and waves stay in the old 96x72 part (Defs.LAND := Vector2i(96, 72)); rows 72-75 are always blocked. The Rift is cells x 28..67, y 76..107 (Defs.RIFT := Rect2i(28, 76, 40, 32)). So fighters, foes, paths, shots and zones work there unchanged.
- World.set_rift(seed, depth): lays out rocks for that depth inside RIFT (organic arena, always connected, entrance Vector2 World.rift_door()). blocked(x, y) answers for it. World.rift_key changes when it does. Everybody rebuilds from state.rift: {} or {"seed","depth":1..,"phase":"fight"|"choose"|"boss","left": creatures to go,"party":[cid],"bag":{cid:{good:n}},"items":{cid:[item]},"t0"}.
- One Rift is open at a time and everyone may join. rift{enter} at the portal (within 9 m; not while a boss is awake; first time free, then $250 x chapter), rift{deeper} and rift{leave} in "choose" (any member goes deeper for all who stay; each may leave alone). Fighters are moved by event {"kind":"warp","cid","at"}: the owner's machine sets its position.
- A depth takes about 1.5-2.5 minutes: two or three waves, more and harder with depth and party size; every third depth ends with a mini-boss (an elite version of a creature: more health, two traits). Clearing it drops loot in everybody's bag and opens "choose". Loot grows about 1.5 times a depth. Death in the Rift: you lose two thirds of the bag and wake at headquarters; the Rift closes when nobody is left. No waves hit a base whose owner is inside, and nothing else there is lost.
- New goods, kind "rift", not traded in the market unless said: "essence" (common), "voidglass" (depth 2+), "heartstone" (mini-bosses). Recipe "relicware" (factory: 2 voidglass, 2 steel; base about 900, traded) and "tonic" (kitchen: 1 essence, 2 bread; base about 120, traded), so trips feed the factories. Traits and late buildings also use them.

## 2 Rivals that act like rivals
- company.feud: {cid: until t}, company.grudge: {cid: 0..100}. Rivals get grudges when you outgrow them, buy their shares, poach or raid. They send thugs (foe kinds "thug", "enforcer": people, on foot, cid = company they attack, new field "from" = who sent them) to wreck or rob one building, take contracts from under you, and say so in mail and news. Always warned 15 s ahead like waves, never in the first 8 minutes, never two raids at once.
- raid{on: cid, squad: 1..3}: hire thugs against a rival ($ by size). It starts a feud of 4 minutes both ways. During a feud your own fighter can also hurt that rival's buildings: Fighter event {"kind":"hit_build","bid","dmg"} (host checks feud, reach, rate). Wrecking one steals part of its stock. A headquarters can't be wrecked. truce{with} costs money and ends it.

## 3 Loot with traits
- company.items: [{"id":int,"base": weapon or gun id,"traits":[ids],"tier":0..3}] and company.item (melee item in hand, 0 = the plain one), company.gun_item. Gear.TRAITS {id: {"title","about","for":"melee"|"gun"|"both","tier"}} at least 24, each changing how you play (parry sets fire, rolls leave frost, last bullet explodes, kills refill mana, heavy pulls enemies in, ultimate heals ...), not just +5%. Fighter and Foes apply them. Elites may carry traits too.
- Dropped by bosses, mini-bosses, elites and Rift chests. Commands: item_equip{id}, item_scrap{id} (gives essence), item_reroll{id, slot} (essence, voidglass). At most 24 items.

## 4 Chapters
- company.chapter 1..4: Startup, Expansion, Monopoly, Takeover. Defs.CHAPTERS [{"title","text","goals":[{"id","text","need"}],"boss","unlock":[text]}], SimStory.progress(state, cid) -> [{"id","text","have","need","done"}]. When all goals are met the chapter's boss can be woken; beating it opens the next chapter. Bosses: 1 "repo" (the Repo Man, a hulking debt collector with a chain and a riot shield; fought at the portal; the easiest, teaches parry and red attacks), 2 "warden", 3 "foreman", 4 "board" (the Chairman, final: a suited giant of contracts and light, 3 phases that borrow tricks from the others). Winning the game = beating the Chairman, or the old worth goal in old saves. Chapter unlocks: 1 the basics up to refinery and factory, 2 the Rift below depth 3, armory, trucks upgrades, 3 shield, reactor, 4 exchange. Never lock anything the opening guide needs. can_wake follows this.

## 5 Trucks
- A building within 16 m of your headquarters or a warehouse hands goods over by itself, as now. Further out, what it makes piles up in build.load {good:n} (drawn as crates) until a truck takes it: state.trucks {id:{"cid","x","y","dir","load":{good:n},"to": bid,"state":"idle"|"go"|"back"}}, moving on the host along paths, about 7 m/s, 30 units. The first two are free; trucks{buy} for more. Plants far away get their ingredients the same way. Creatures and thugs may attack trucks on their way; a wrecked truck drops crates its owner can walk over to pick up. A base near headquarters must never earn less than before. trucks travel in the FAST snapshot, keep them small.

## 6 Personality
- company.mail: newest last, at most 40: [{"id","t","from": "board"|"assistant"|"rival:<cid>"|"bank"|"land","subject","text","read":bool,"choices":[{"id","text"}],"chosen"}]. mail_read{id}, mail_choose{id, choice} (choices have real effects). Written with dry, dark office humour, at least 60 different mails tied to what really happened (first death, big sale, raid, bankruptcy scare, boss, chapter), rarely repeated, never more than one in 40 s. The assistant is called Pam.

## 7 Joining (lead): join code instead of an address. The title sends menu_choice("join", {"code" or "address"}); session.code: String is what the host reads out ("" while it is being worked out); session.code_note says if the router did not cooperate.

## Drawing and names
Art names: foe_repo_*, foe_board_* (idle walk windup strike slam stagger), foe_thug_*, foe_enforcer_* (idle walk windup strike hurt stagger), truck_front, truck_side, truck_back, icon_essence, icon_voidglass, icon_heartstone, icon_relicware, icon_tonic, trait_<id> (fallback: draw a rune), rift_ground, rift_rock_0..2, rift_crystal, chest_0, chest_1, face_board, face_assistant, face_bank, face_land, face_rival_0..3. They will come later: stand-ins must look acceptable.
The view shows the Rift as its own place: different light, sky-void beyond the edge, nothing of the home map in sight; the camera cuts with a flash on "warp".
Events: {"kind":"rift","what":"open"|"wave"|"clear"|"deeper"|"closed"|"loot","cid","at","items","goods"} {"kind":"raid","what":"warn"|"start"|"over","from","on","at"} {"kind":"item","cid","item"} {"kind":"chapter","cid","chapter"} {"kind":"mail","cid","id"} {"kind":"truck","what":"lost"|"crate","cid","at"} {"kind":"warp","cid","at"}

# VERSION 3.1 (wins where it differs from the above)
- Hunting: `sim/hunt.gd`, `state.hunt {cid: {x, y, left, all, pay, ends}}`, command `hunt {}`, event `{"kind": "hunt", "what": "start"|"clear", cid, n, at}`. Company gains `hunts`.
- Difficulty: `Settings.fights` easy | normal | hard, `Fighter.EASE`. Damage taken, parry window and flasks are each player's own. Boss health is the host's (`Sim.boss_hp`). Hard = the version 3 numbers.
- Movement: SPEED 5.6, a run (x1.65) when nothing hostile is within 13 m, swings can be left early by moving, rolling or guarding, but the next swing still waits (`_next_blow`).
- Fields: within `Checks.FARM_REACH` free squares of a farm or a joined field. `build` takes `good` for a field. In the UI a seed in hand means `ui.picked == "field"` and `ui.crop` is the seed.

# VERSION 4, first piece (wins where it differs from the above). Untouched copy of 3.1: /tmp/v31
What the player asked for: keep the dark, gritty feel; a real 3D feel; an open world; smooth at 1440p and, on good cards, 4K; better performance. THIS PIECE is only: renderer + performance + lighting, a world that loads in pieces, and the big map with TWO finished regions (farmland, iron hills) with 3D ground and 3D buildings. NOT now: new HUD look, character animation, other regions' content, boss lairs, controller, corruption of the land.
Characters, creatures and crops stay pixel-art cards. Combat numbers, parry timing, guide flow and money pace of 3.1 stay as they are. Saves from before version 4 don't load: refuse them with a clear sentence, never crash.

## Map
- Defs.CELL 2 m, CLAIM 8 stay. Defs.LAND := (288, 216) cells, Defs.CLAIMS := (36, 27), Defs.MAP := (288, 256), Defs.RIFT := Rect2i(28, 220, 40, 32); rows 216-219 are always blocked. All code uses the constants, nothing hard-codes 96/72/112.
- Defs.REGIONS: Array of {"id","title","rect": Rect2i in CLAIMS, "open": bool, "about"}; a 3 x 3 grid, each 12 x 9 claims. (0,0) "farm" The Lowlands, (1,0) "hills" The Iron Hills; both open. The other seven are closed: marsh, forest, dead, ... named, "open": false.
- The Lowlands keep the OLD land exactly where it was (cells 0..95, 0..71): same HQ_CLAIMS and PORTAL_CLAIM, same generator and balance. The hills lie east of it, joined by at least three broad passes.
- static Defs.region_at(cell: Vector2i) -> Dictionary ({} outside). Closed regions are solid (World.blocked true) and are drawn as land fading into a wall of dark mist, so the world visibly goes on. Nothing may be claimed, spawned or walked there.
- World.height(at: Vector2 metres) -> float metres, a pure function of the seed, smooth (bilinear over cell-centre samples), and World.height_image() -> Image FORMAT_RF, LAND size, one texel per cell centre. ONLY FOR DRAWING: rules, paths, shots and combat stay flat 2D. Lowlands gentle (0..1.5 m), hills dramatic (0..9 m) in terraces. Inside one claim the buildable cells differ by at most 0.35 m; big steps happen on rock cells (blocked) or on ramps at least 4 cells long. Portal arena and headquarters claims are flat. The Rift is at height 0.
- Hills content: two to three times richer iron and coal, little soil, more crystal; harder wandering packs that pay more; `state.nests {id: {"x","y","hp","max","tier","left","again": time it returns}}` creature nests that send out guards and pay well when destroyed (hit by any player weapon, spell or gun; about as hard as a chapter 2 pack; never adjacent to a claimed plot); `state.caches {id: {"x","y","kind","open"}}` one-time crates found by walking within 2 m (cash, goods or an item).
- Outpost claims: in the hills a company may claim ONE plot that touches none of its land, for 1.6 x the normal price, once it has 4 plots; from there plots touch as usual. A warehouse there makes it a delivery point (as trucks already treat warehouses).
- state.seen {cid: PackedByteArray} fog of the map: one byte per CLAIM (36 x 27), 1 = seen (a fighter came within 2 claims, or land is owned within 2). Slow snapshot, sent only when changed if that is easy.

## Drawing
- Renderer Forward+ ("forward_plus"), with a fallback to gl_compatibility that still looks acceptable. Test both here (Vulkan runs in software: lavapipe).
- Height is applied on the graphics card: a project-wide shader global `height_map` (sampler2D) + `height_size` (vec2, metres), and an include file `view/height.gdshaderinc` with `float land_h(vec2 xz)`. Every world shader (ground, sprite, cliff, decal, sparks, marks, motes, models) adds land_h at the object's foot (sprites/models: the MODEL_MATRIX origin; ground/decals: each vertex). CPU code goes on using y = 0 as "on the ground"; real lights, picking and labels use WorldView.ground_y(at: Vector2) -> float. WorldView.mouse_ground(screen) must hit the raised ground (used by building AND aiming, so it must be exact to about 0.1 m); ui/rules.gd corner() and ui/hud.gd _screen() call the view for this (`WorldView.now: WorldView`, static, set while live).
- 3D buildings come from `class_name BuildModels` (view/models.gd): static has(kind: String) -> bool; static make(kind: String, level: int, color: Color) -> Node3D, origin at the middle of the footprint on the ground, +z towards the camera, size to fit Defs.BUILDS[kind].size * CELL; static set_state(n: Node3D, on: bool, hurt: float 0..1, flash: float); static lamps(kind) -> Array of {"at": Vector3, "color", "energy", "range"}; static step(n, now: float) for moving parts. Meshes and materials are shared between copies (cached per kind + level); company colour through an instance uniform. WorldView uses a model when has(kind), else the old card. Sprites are still used for menu icons.
- Saves: user://hostile-takeover-4.json, so 3.1 and its save stay playable beside it.
- Settings (data/settings.gd, all in a new Graphics tab): quality low|medium|high|ultra, render_scale (0.5..1.0 or auto), upscaler, shadows, fps_limit, vsync, window mode/resolution, show_fps. Menus and text are always drawn at full window resolution.
- `view/height.gdshaderinc` also has `bool hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, foot_z)`: every tall thing (buildings too) calls it in fragment() and discards when true (not in shadow passes). And `land_n(vec2 xz)`, the ground's normal. Globals: height_map, height_size, see_player (the view sets them).

## Version 4 events (world agent)
All carry "at": Vector2 in metres. "id" is the key in state.nests / state.caches.
- `{"kind": "nest", "what": "send", "id", "at", "fid"}` a guard crawls out. `{"kind": "nest", "what": "hit", "id", "at", "cid", "n", "how": "melee"|"heavy"|"gun"|"spell", "hp", "max"}` hp is what is left. `{"kind": "nest", "what": "dead", "id", "at", "cid" (who did most), "tier" 1..3, "n" cash paid in all, "goods" {good: n}, "dealt" {cid: damage}}`; cash, xp, item and news events come on their own as well. `{"kind": "nest", "what": "back", "id", "at"}` it has grown back.
- `{"kind": "cache", "what": "open", "id", "cid", "at", "cash": n, "goods": {good: n}, "item": item or {}}`.
- state.nests[id].hp == 0 means destroyed (draw a burnt-out stump, or nothing), "again" is the time it returns. state.caches[id].open == true: draw it empty or not at all. Art names "nest" and "cache". A nest is about 1.3 m in radius, nothing walks into it on purpose, but it does not block walking.
- For drawing and menus: World.steep(x, y) = a ramp (open to walk on, nothing can be built there), World.open_land() -> Rect2i of cells that holds every open region, Defs.region_at(cell), Defs.region_of(claim), Checks.is_outpost(state, cid, cx, cy), Checks.claim_free gives the reason, company.outpost = "cx,cy" or "", Sim.save_ok(saved.sim) -> "" or the sentence why a save can't be played.

# DIRECTION (what every new idea is checked against)
Greed: a company strips a living land and the land fights back. Take more, get richer, and it gets worse. Each region: arrive, set up, get greedy, its boss wakes, win and it is yours. Adventure and quests carry the player from one place to the next. Combat has combos and good animation. All industries stay.

# VERSION 4.1
- Combos: acts rush, counter, rise, crush in Fighter.SWINGS (`Fighter.MOVES` names them), `chain` in the fighter's net data. test/combos.gd
- ui/p_assets.gd, action "assets" (U): every building, its level, state, switch and upgrade.

# VERSION 4.2
- The hero is drawn from 740 pictures: assets/art/hero.png (places in a palette, not colours) and hero.json: clips {move: [first, count]}, at (place in hero.png), box (kept part of a 240 x 192 picture), hand ([x, y, angle, length, behind]).
- view/hero.gd turns an act and its seconds into a picture (`blow`, `move`), so Fighter.SWINGS stays the only place for timing. A new act needs a line there. The four looks are one set of pictures with different palettes.
- WorldView._trace follows the blade in fine steps and _draw_trails draws it (view/slash.gdshader), at the screen's own rate.
- test/hero_sheet.gd shows any move with any weapon as a strip. test/film.tscn films real play.
- The ceo_* pictures are still used for faces and hired people.

# VERSION 4.2.1
- The ground has rises and hollows a few steps wide (`form` in view/ground.gdshader). They exist only as light, shade and material: ash in the hollows, bare stone on the rises. Heights, rules and buildings know nothing of them.
- Ground must stay calmer than whoever stands on it, or shadows get lost in it. test/land_shots.tscn takes pictures from fixed places for a before and after. A computer without a graphics card starts on low, which has no shadows: that scene sets the quality itself.

# VERSION 5, first piece: TOGETHER (wins where it differs from everything above)
The direction changed. Greed, the anger meter and rival companies are out of the main mode. New pitch: **1 to 4 players share ONE company, stranded in a monster-held land. They take it region by region in live sieges, reopen the portal and beat the Chairman. Money is fuel, not the score.** The game is the same alone or with friends.
THIS PIECE is a test of the main idea, played inside the existing game: one shared company, the Iron Hills, ONE siege against the Warden who changes his defences twice, trucks carrying supplies to the front, three classes built from carried items (swordsman, gunner, explosives expert) that help each other, and a failed siege that pushes you back instead of ending the run. It passes if whoever was building says they helped win.
Godot is `godot` on the PATH (4.7.2). Forward+ is the main renderer: for pictures use `xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method forward_plus --rendering-driver vulkan ...` (software Vulkan: slow, about 2 minutes for 5 pictures). A machine without a graphics card starts on quality low (no shadows): set `Settings._all.quality` after main has loaded, as test/land_shots.gd does. Headless for everything that needs no picture. 4 cores, several agents: copy the project to your own folder under /tmp to run it, always with `timeout`, never leave .godot or other files in the project. Never commit: the lead commits.
Owners as before: business agent = sim/, data/defs.gd, test/sim_*.gd. Combat agent = combat/, data/gear.gd, test/combat_test.gd, test/combos.gd. View agent = view/, test/view_*.gd, test/land_shots.*, test/film.*. UI agent = ui/, test/ui_*.gd, test/guide.gd, test/clicks.gd. Lead = main.gd, net/, project.godot, data/settings.gd, this file, assets, test/together*.gd. The hero's look and animation (view/hero.*, assets/art/hero.*) and the ground (view/ground.gdshader) were just approved by the player: do not change how they look.

## A. Players are no longer companies
- `state.mode`: "together" (every new game: Session sets it right after Sim.new) or "versus" (what a bare Sim.new() gives, so the old tests and a later Last Company Standing mode keep working: several companies, rivals, anger, as before). Everything in sections B to E applies only when mode == "together".
- `state.players {pid:int -> {"name","color":int 0..3 (the ring and name tag, Defs.COLORS), "ceo": look, "cid": the company they work for, "on":bool at the table now, "weapon","armor","gun","item","gun_item","spells":[4 ids],"kit":[up to 6 Gear.KIT ids], "stats": {} see D}}`. What a player HOLDS is theirs; what can be held is the company's: `owned_gear`, `items`, `known_spells`, `hone`, and for now also `skills`, `points`, `xp`, `level` (shared; the skill tree is to be replaced by kits later, do not extend it). An item (company.items) can be in one player's hand at a time.
- `sim.add_player(cid, name, ceo) -> pid` (0 = full; at most 4 in together). pid 1 is always the host. In versus every company gets one player with pid == cid, made by add_company, so old code that passes a cid where a pid is meant keeps working there.
- `static Sim.firm(state, pid) -> int` = state.players[pid].cid (0 if unknown). Works on a guest's copy.
- `state.fighters` is keyed by pid. `sim.command(pid, what, args)` and `sim.fighter_event(pid, e)` take a pid. Inside, gear commands (equip, item_equip, spell_set, kit_take, kit_drop) change the player; everything else acts for Sim.firm(pid). Anybody in the company may give any company command.
- Combat: `Fighter.new(pid, look)` and `set_gear(look)` get `Sim.look(state, pid)` = the player's dictionary plus the company's "hone","skills","items","research","stock" (a small merged Dictionary, made fresh on each call: do not keep it across frames). In Foes and Arsenal, an id on a shot, zone, "dealt" table or strike is a pid; `f.cid` on a creature (guards, tamed) and `b.cid` on a building stay companies. Wherever those meet (walking through your own fence, friendly guards, bounties, ammo taken from stock, feuds) use Sim.firm. Rewards for "dealt" go to the firm; `player.stats` counts per person.
- Fights scale with the number of fighters who are on (state.fighters.size()), not with companies.
- Net (lead): Session.MOST_PLAYERS 4. `my_pid` beside `my_cid` (the firm). A guest who joins gets a seat in the host's company; one who drops is `on: false`, their fighter leaves, the company carries on; coming back under the same name gives the same pid. Save file user://hostile-takeover-5.json, Sim.VERSION 5 (older saves are refused with a sentence).
- View and UI: everything about "me as a fighter" uses pid (view.me, ui.pid), everything about "my company" uses cid. Team mates get their own ring colour and a small name tag; a compact team list (name, health, down or up, class) sits on the HUD when more than one player is on.

## B. Together rules (business agent)
- No anger: state.anger stays 0 and nothing reads it; no anger-woken boss, no council, no shares, shorts, lending between companies, auctions, rival AI, takeovers or worth goal. The bank (loans, insurance) and the market stay. Chapters are off: `Checks` unlocks everything the test needs from the start (all buildings up to factory, armory, barracks, tower, fence, warehouse, trucks, shield later is fine). The Repo Man, Foreman and Chairman are not met in this piece.
- Danger comes from where you are, never from a clock: the Lowlands are nearly safe (the hunts and nests that exist stay as they are); creatures in the hills come for what you build THERE, harder the deeper in. Waves on the Lowlands base stop.
- `state.regions {"farm": {"held": "ours"}, "hills": {"held": "boss"|"ours", "fails": int}}`.
- The lair: `World.lair("hills") -> Vector2` (metres), a fixed open flat arena of about 14 m radius deep in the hills, reachable on foot and by truck from the passes, never claimable, nothing else spawns in it. The Warden sleeps there from the start (a creature with act "sleep", visible, harmless) until a siege starts.
- New buildings: "camp" (Siege camp, 2x2, $300, no power): ONE at a time, on any open unclaimed ground in the hills between 22 and 60 m from the lair. It is a truck depot with its own store `b.store {good:n}` (cap 40 each) for siege goods, and the ground within 16 m of it counts as the company's for towers, fences, guard posts and mortars. "mortar" (Siege mortar, 2x2, $600): on camp ground; every 4 s it takes one shell from the camp and lobs it at the Warden's armour, else his anchors, else the biggest pack within 70 m (event {"kind":"shell","from","to","t": seconds in flight}; it lands as a blast that hurts creatures only).
- New goods, kind "siege", never traded: "shell" (factory: 1 steel + 1 fuel -> 4 in 8 s) and "ration" (food plant: 2 bread -> 3 in 6 s). Company order `orders.supply` (default true): trucks carry shells and rations from headquarters or warehouses to the camp while it holds less than its cap; they go first during a siege. A standing camp with rations heals fighters within 10 m and refills one flask each 20 s for 1 ration.
- Kit items are goods too, kind "kit", never traded, made in the factory: good id = "k_" + Gear.KIT id, recipe from Gear.KIT[id].in (Defs builds these entries from Gear.KIT, so the combat agent's table is the one source). Commands kit_take{id} (one from stock into the player's first free kit slot, at most 6 held, at most 2 of one id; only within 12 m of headquarters or the camp) and kit_drop{slot}.
- The siege: `state.siege {} or {"region":"hills","phase":"fight"|"lost","t0","stage":0|1|2,"armor","armor_max","anchors":[{"id","x","y","hp","max"}],"camp": bid or 0,"until": when a lost siege may be tried again,"stats":{}}`.
  - `siege{start}` by any player within 20 m of the lair, or the first blow on the sleeping Warden, starts it. No price, no level, no lock: never make players save up. The Rift and hunts are closed meanwhile.
  - Stage 0, above 66% health: the Warden as he is. A pack goes for the road or the trucks about once a minute.
  - Stage 1 at 66%, "stone": armour = 100 x fighters^0.6. While it holds he takes 12% of every hit, 60% from blasts. A mortar shell takes 10 armour off; a fighter's blast takes off 15% of its damage. At 0 he cracks: staggered 4 s, then mortal again.
  - Stage 2 at 33%, "roots": three anchors rise 25 to 35 m from the lair, well apart. While any stands he takes half damage and regrows 0.6% of his health a second, and the packs go for the camp. Anchors are hurt by anything a nest is hurt by, and by mortars.
  - Down in a siege: a team mate standing within 2 m for 3 s gets you up at 40% health (event {"kind":"revive","pid","by"}); otherwise you wake at the camp after 20 s for 5 rations, or at headquarters after 15 s if there is no camp or food.
  - Lost: nobody on their feet within 60 m of the lair for 20 s, or `siege{retreat}`. The Warden walks home and heals; phase "lost" for 120 s. He takes ground: the camp and everything on its ground is wrecked, the company's hills claim nearest the lair is lost with what stands on it, the hills nests grow back. regions.hills.fails += 1 and each failure makes him 8% weaker, to 24% at most. Nothing else is lost; only the headquarters falling ends a run (it cannot fall in this piece).
  - Won: the Warden dies -> regions.hills.held = "ours", hoard and relic as before, hills nests die for good, event {"kind":"siege","what":"won","stats"}. The game goes on.
  - Events: {"kind":"siege","what":"start"|"stage"|"crack"|"anchor"|"lost"|"won"|"retreat","stage","at","text"}.
  - `siege.stats {pid: {"dmg","parries","shells": shells of theirs that landed (credited to whoever set the factory or built the mortar or camp, shared if several),"hauled": goods that reached the camp while they kept the road (killed a creature within 12 m of a truck),"revives","built"}}`, shown at the end so the builder can see what they did.
- Alone: `orders.escort`: "camp"|"road"|"me" tells the company's guards where to be (default "camp"), and with robots bought `orders.auto_shells` (default true) switches one factory to shells when the armour goes up and back when it cracks.
- A light touch of the Chairman's security force is welcome if cheap (a thug crew at the Lowlands base now and then, warned, with a mail from the Chairman), but it is not needed for this piece.

## C. Combat (combat agent)
- The Warden gets act "sleep", and reads state.siege: armour (hits show {"blocked": true} and a dull sound while it holds; blasts bite), the crack stagger, and stage 2 (half damage, regrowth, a rooted stance with more ranged and ring attacks so the anchors can be reached). His parry timings and existing attacks stay. Anchors are struck like nests.
- `Gear.KIT {id: {"title","family":"blade"|"gun"|"blast","about","in":{good:n},"stat":{...}}}`: nine items, three per family (blade from steel, gun from parts, blast from fuel; cheap enough that a first kit is ready about when the first shells are). `Gear.FAMILIES {id: {"title": "Swordsman"|"Gunner"|"Explosives expert","two": text,"four": text}}`. `static Gear.klass(kit: Array) -> {"id": family or "", "title", "n": {family: count}}`: four of a family names you.
  - blade: two = a parry MARKS the creature for 6 s (marked: +25% from guns and blasts, anybody's). Four = a parry strikes everyone within 4 m.
  - gun: two = bullets PIN for 2 s (pinned: slowed by 30%, +25% from blasts and heavy blows). Four = every parry or roll reloads your gun.
  - blast: two = heavy blows and the last bullet of a magazine burst, and your blasts CRACK for 5 s (cracked: +25% from blades). Four = what you kill explodes, and the chain keeps going. One blast item makes a roll leave a charge that goes off after a second, so the class has something of its own to do without a new key.
  - Marks live on the creature for the view: `f.mark`, `f.pin`, `f.crack` seconds left. "blast" is a damage kind beside melee, heavy, gun, spell ("how": "blast").
- Revive: Fighter act "down" in a siege waits for the host's {"kind":"revive"} or {"kind":"warp"} instead of the old respawn. Downed fighters are ignored by creatures.

## D. View (view agent)
- Team mates: ring in their player colour, name tag, a clear "down, hold to revive" marker with the 3 s ring filling. The Warden asleep in his lair (a still, breathing pose from the art that exists, dimmed, with something that reads as "this is his place": standing stones or the like built in code). Stone armour that reads at a glance (grey plates and a hard rim over the same pictures, breaking off at the crack), anchors (rooted glowing stones, built in code or from rock art), the roots stage.
- BuildModels for "camp" (tents, crates, a flag in company colour, a lamp) and "mortar" (it turns and recoils); shells in the air along an arc from the "shell" event with a blast where they land; crates at the camp that show how full its store is; marks over creatures (three small distinct signs for mark, pin, crack).
- Sounds for: siege start, stage change, crack, shell fired and landed, anchor broken, lost, won, revive.

## E. UI (UI agent)
- Together has no stocks, council, rivals, anger bar, worth goal or chapters: take them off the HUD and out of the menus (keep the code for versus). In their place a "Venture" panel (same key as chapters, J): the regions, who holds them, and for the hills the next sensible step in one line (make shells, make a kit, set a camp, bring a mortar, start the siege).
- Siege HUD while state.siege is on: the Warden's health with the two thresholds marked, the armour bar or the anchors left, what the camp holds (shells, rations) and what is on the road, the regroup countdown when lost. One row of orders for a player alone: supply on/off, guards camp/road/me, auto shells.
- Gear panel: a Kit tab with six slots, what the company has in stock, what the factory could make and what it costs, the class you are and how far from the next step. Build menu: camp and mortar with clear reasons when a spot is wrong.
- The end card after "won" or "lost": per player what they did (siege.stats), in plain words ("Dana's shells broke the armour: 14 landed").
- Title screen: New game (alone), Play with friends (host or join: one company, up to 4), Fight a boss. The join screen no longer asks for a company name when joining: only your own name and look.
- The opening guide must still flow (test/guide.gd) with the chapter talk replaced by the venture.
