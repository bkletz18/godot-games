# Crumbton

Build a food empire from one tired farm, and push the MegaLoaf chain out of the region.

## Run it
Double-click `Play Crumbton.bat`. To open the project in the editor instead:

1. Get Godot 4.7 or newer (the standard version, free) from godotengine.org. It's one file, with no installer.
2. Open it, choose Import, and pick `project.godot` in this folder.
3. Press F5.

## Controls
| Key | Does |
|---|---|
| WASD or arrows | Walk |
| E | Use things. Hold it to harvest or sell |
| T | Routes: the region map, your road trucks, supply lines and break-ins |
| G | Farm planner: paint crops onto your plots with the mouse |
| B | World view: place, move and remove buildings, pave paths, buy land |
| Q | Open a crate, the pantry, the shelf, the market or a cafe to see and move what's inside |
| I | Your backpack and what you're wearing |
| 1 to 9 | Pick the backpack slot to sell from |
| F | Change which crop you plant, on plots you haven't painted |
| R | Next recipe, at the oven |
| Tab | Your phone: prices, upgrades, your home, deliveries |
| M, F11 | Sound (off at first), full screen |

In the world view: WASD or right-drag looks around, the wheel zooms, R changes a cottage's color, and a
right-click puts down what you're holding.

In a break-in: click throws bread to lure guards, right-click throws a pie to knock one out, Shift dashes,
and holding E cracks the safe.

"Test game" on the title screen has unlimited money, level 15 and break-ins at any time. It keeps its own save.

The game saves by itself.

## Change things
| To change | Look in |
|---|---|
| Buildings and decorations | `data/buildings/*.tres` |
| Upgrades and furniture | `data/upgrades/*.tres` (click one in Godot and edit it on the right) |
| Crops and recipes | `data/goods/*.tres` |
| Perks and gear | `data/perks/*.tres`, `data/items/*.tres` |
| Towns and supply lines | `data/towns/*.tres` |
| Trucks, MegaLoaf and road events | top of `systems/empire.gd` |
| Break-in size, guards and cameras | top of `world/raid.gd` |
| Events | `data/events/*.tres` |
| Day length, XP, orders, backpack size, land for sale | top of `systems/economy.gd` |
| Art | drop PNGs in `assets/sprites` (names are in the README there) |

To add something new, copy a `.tres` file, change it, and list it in `systems/catalog.gd`.

## How it's organised
- `autoload/` the running game, saving and sound
- `systems/` the rules, with no drawing, so they can be tested alone
- `entities/` the player, people, plots and vehicles
- `world/` the town, everything you place in it, the inside of your home, and the art
- `ui/` the phone, world view, status display and menus
