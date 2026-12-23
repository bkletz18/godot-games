# Sprites

Save a PNG here with one of these names and the game uses it instead of the placeholder.
No code changes needed. Transparent background, pixel art, seen from above at a slight angle.

Sizes are a guide: one pixel in the PNG is one pixel in the game, and only much taller art is
shrunk. Things stand on the bottom edge of the picture, centred left to right.

Everything already here came from SpriteCook, some of it recoloured.

| File | Size | What it is |
|---|---|---|
| `player.png` | 66x144 | You: 3 across (standing, step, step), 4 down (facing down, up, right, left), 22x36 each |
| `sam.png`, `maya.png`, `trader.png`, `shopkeeper.png` | 66x144 | Farmhand, baker, market trader, shopkeeper (same layout) |
| `townsperson_0.png` to `townsperson_7.png` | 66x144 | People on the street (same layout) |
| `wheat_0.png` to `wheat_3.png` | 22x28 | Sprout, young, turning gold, ripe |
| `strawberry_0.png` to `_3`, `pumpkin_0.png` to `_3` | 23x23 | The other crops, same four stages |
| `soil.png` | 18x22 | One plot of ground |
| `icon_wheat.png`, `icon_bread.png`, `icon_cake.png` | 15x15 | Goods, as seen in the town |
| `icon_big_wheat.png`, `icon_big_bread.png`, `icon_big_cake.png` | 34x34 | The same goods in the menus |
| `item_gloves.png`, `item_boots.png`, … | 34x34 | Gear, named after the files in `data/items` |
| `store.png` | 174x140 | General store |
| `barn_0.png` to `barn_2.png` | 106x85 | Run-down, tidy, high-tech |
| `bakery_0.png` to `bakery_2.png` | 174x140 | Shack, brick, neon. Door in the middle at the bottom |
| `bakery_room.png` | 126x120 | The floor and walls inside the bakery |
| `oven_0.png` to `oven_2.png` | 50x46 | Small to large. Add `_smart` for the automatic kitchen |
| `fire_0.png` to `fire_2.png`, `done_0.png` to `done_2.png` | same as the oven | Drawn over the oven while baking and when it is ready |
| `house_0.png` to `house_13.png` | 70x76 | Townhouses |
| `home_0.png` to `home_3.png` | 80 to 122 wide | Your home, from run-down to grand |
| `b_cafe.png`, `b_bench.png`, … | any | Everything you can place, named after the files in `data/buildings` |
| `f_bed.png`, `f_sofa.png`, … | any | Furniture, named after its upgrade in `data/upgrades` |
| `portrait_0.png` to `portrait_13.png` | about 56x56 | The neighbors, in the order of `NEIGHBORS` in `systems/economy.gd` |
| `ui_green_thumb.png`, … | about 52x52 | Perks (named after `data/perks`) and world view tabs |
| `face_boss.png`, `face_pinewood.png`, … | about 56x56 | The MegaLoaf boss and each town's contact |
| `guard.png`, `guard_big.png`, `boss.png`, `pizzacook.png` | 66x144 | More people, same layout as `player.png` |
| `raid_safe.png`, `raid_rack.png`, … | up to 46 wide | Furniture in the break-ins |
| `tractor.png`, `combine.png`, `robot.png`, `longtruck.png` | 28 to 78 wide | Machines, facing right |
| `region.png` | 512x288 | The region map |
| `title.png` | 512x288 | Title screen |
| `ground_grass.png`, `ground_planks.png`, `ground_cobble.png` | 128 or 256 square | Ground that repeats |
| `stall.png` | 98x79 | Market stall |
| `tree_0.png` to `tree_3.png` | 45x60 | Trees |
| `crate.png`, `crate_wheat.png` | 26x30 | Storage crate, empty and full |
| `flour_bin.png`, `shelf.png` | 26x21, 32x22 | Inside the bakery |
| `lamp.png` | 10x49 | Street lamp |
| `truck.png`, `van.png` | 64x32 | Facing right |
| `drone.png` | 30x16 | Farm drone |
| `bike.png` | 34x22 | E-bike, facing right |
| `fountain.png` | 60x50 | Town fountain |

The barn and bakery also have a `_solar` version (`barn_1_solar.png`) for after you buy solar panels.
