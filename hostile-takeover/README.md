# Hostile Takeover

Modern companies rush through a portal to get rich off a magical land that fights back.
Build an empire, bet against your rivals, and parry the thing you woke up.

## Run it
Double-click `Play Hostile Takeover.bat`. To open it in the editor, import `project.godot` in Godot 4.7 or newer.

**Fight the Warden** on the title screen goes straight to the boss.

## Play with friends
One person clicks **Host a game** and shares their computer's address on the network (`ipconfig` shows it as "IPv4 Address").
The others type it in and click **Join**. Everyone needs a copy of this folder. Windows may ask the host to allow it through the
firewall. Over the internet, the host's router must forward UDP port 24650.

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

A gold ring closes in on you before a hit: **guard as it touches you.** A broken red ring means you can't parry: **roll.**
Fall in battle and you drop cash where you died. Walk back to pick it up.

## Running the company
| Key | Does |
|---|---|
| E | Open the nearest building, or wake the Warden at the portal |
| G | Wake the Foreman at the portal, once you've beaten the Warden |
| B | Build and buy land. Hold and drag for fences |
| M, N, K | Market, bank, stocks |
| Tab, I, O | Company, gear, skills |
| Right-click or Esc | Close a menu |
| L, F11 | Sound, full screen |

Every key can be changed in Settings.

The game never pauses. Standing orders, under Company, keep things running while you fight.

## Change things
Prices, recipes and buildings are in `data/defs.gd`. Weapons, guns, spells and skills are in `data/gear.gd`. Attack timings are in `combat/attacks.gd`.

## How it's organised
- `sim/` the land, industries, market, bank, stocks and rivals
- `combat/` your fighter, the creatures and the Warden
- `net/` hosting and joining. The host runs the rules, and each player runs their own fighter
- `view/` everything you see and hear, `ui/` the menus
- `CONTRACT.md` how the parts talk to each other
