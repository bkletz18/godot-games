# Hostile Takeover

Modern companies rush through a portal to get rich off a magical land that fights back.
Build an empire, bet against your rivals, and parry the thing you woke up.

## Run it
Double-click `Play Hostile Takeover.bat`. To open it in the editor, import `project.godot` in Godot 4.7 or newer.

**Practice** on the title screen goes straight to any of the four bosses.

## Play with friends
One person clicks **Host a game**, or **With friends** under Continue, and shares the join code on screen. The others paste it under **Join**.
Everyone needs the same version of the game. Windows may ask the host to allow it through the firewall.

The game asks the host's router to let friends in. If the router refuses, the code still works on the same home network. For friends elsewhere,
forward UDP port 24650 on the router. The code contains the host's internet address, so only share it with people you trust.

## Fighting
| Input | Does |
|---|---|
| Left-click | Attack. Hold for the weapon's heavy attack |
| Right-click | Guard. Press just before a hit lands to parry |
| Space | Roll. For a moment nothing can hit you |
| Middle mouse | Lock on to one enemy. The wheel switches target |
| F, R | Shoot, reload. Ammo comes from your own storage |
| V | Ultimate, when the meter is full: click the circles as the rings close |
| 1 to 4 | The four spells you have ready |
| Q | Drink a flask |

**X** opens the map. East of the farmland lie the Iron Hills: richer ore, creature nests and a place for an outpost.

**H** calls a pack of creatures to beat for cash. Settings has Easy, Normal and Hard fights.

A gold ring closes in on you before a hit: **guard as it touches you.** A broken red ring means you can't parry: **roll.**
Fall in battle and you drop cash where you died. Walk back to pick it up.

## Running the company
| Key | Does |
|---|---|
| E | Open the nearest building, or the portal (the Rift and the bosses) |
| B | Build and buy land. Hold and drag for fences |
| M, N, K | Market, bank, stocks |
| Tab, I, O | Company, gear, skills |
| J, P | Chapter goals, mail |
| Right-click or Esc | Close a menu |
| L, F11 | Sound, full screen |

Every key can be changed in Settings.

## The story
Four chapters: Startup, Expansion, Monopoly, Takeover. Finish a chapter's goals, then beat its boss at the portal: the Repo Man, the Warden, the Foreman, the Chairman.
The **Rift**, also at the portal, is a fighting trip for rare materials and weapons with traits. Go deeper for more, or go home before you lose it.
Rivals hold grudges and send thugs. You can send some back, under Stocks, Rivals.

The game never pauses. Standing orders, under Company, keep things running while you fight.

## Change things
Prices, recipes and buildings are in `data/defs.gd`. Weapons, guns, spells, skills and traits are in `data/gear.gd`. Attack timings are in `combat/attacks.gd`.

## How it's organised
- `sim/` the land, industries, market, bank, stocks and rivals
- `combat/` your fighter, the creatures and the bosses
- `net/` hosting and joining. The host runs the rules, and each player runs their own fighter
- `view/` everything you see and hear, `ui/` the menus
- `CONTRACT.md` how the parts talk to each other
