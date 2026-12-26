# Animating creatures

One 3D body in, one packed sheet of small pictures out. The hero's moves are copied onto the body, so a new creature needs a model and no new moves.

You need Python 3.13 with `pip install bpy numpy pillow` (bpy is Blender as a Python package). Godot skips this folder.

## A new creature

1. **A clean picture** of it from the front in a T-pose: arms straight out, legs apart, nothing hanging between them, plain background. About 1 Higgsfield credit.
2. **A rigged model** from that picture: Higgsfield `generate_3d`, model `auto`, use case `low_poly`, `enable_rigging` and `texture` on, no animation. 26.5 credits. Its skeleton has the same 24 joints as the hero's.
3. **A settings file** in `creatures/`. Copy `brute.json`.
4. **A draft** to choose moments and colours, from the front only:
   `python film.py creatures/brute.json brute.glb --only swipe,heavy --every 4 --look look.png`
5. **The whole thing:** `python film.py creatures/brute.json brute.glb`. It writes `assets/art/beast_<kind>.png` and `.json`. The game uses them as soon as they exist. A 6.5 m boss takes about 15 minutes. For quick drafts of one, halve `wide`, `tall` and `feet` and double `per` in a copy of its settings.
6. Say in `BLOWS` in `view/beast.gd` which move each attack uses.

The tool prints `LOOK AT` when a picture is cut off at the edge or the feet slide. To see the creature in the game, run `test/beast_film.gd`.

## The settings

- `height`: metres from the ground to the top of the model in its T-pose.
- `wide`, `tall`, `feet`: pixels of a whole picture, and the row its feet stand on. Empty edges are cut off, so being generous costs nothing.
- `per`: metres a pixel.
- `sheet`: pixels across the packed sheet, 4096 unless a big creature needs 8192. `thin`: 2 keeps every second picture of a blow but all of them around the hit, so a boss stays a reasonable size.
- `colors_from`: older pictures whose colours it borrows. `glow`: which colour of its skin shines; `wide` thickens thin cracks (pixels of the skin, an odd number) and `eyes` is how much harder the head shines.
- `light`, `gamma`, `bright`, `crisp`, `hue`: the look. `crisp` draws edges and cracks harder. `hue` above 1 makes it keep to the right tint before the right brightness.
- `spread` and `nod`: turn a joint away from the trunk, or forward (less than 0 is up), for bodies that are too wide or too hunched. `always` is the same in every direction ([forward, turned, sideways] from the way it faces), for example a crouch.
- `front`, `back`: how far the body is turned from the camera in the two views. 40 shows the face, 60 more of its side.
- `tail`: a tail for a body that was made without one. `path` goes down its middle in metres, each point as behind the hips, above them, how thick. `swing` is how many degrees the tip sways, `aside` turns the whole tail so the camera sees it.
- `clips`: each move. `move` is one from `moves.npz`; `from`, `to` and `hit` are seconds in it, `hit` being when the blow lands. `lead` and `home` are pictures added to get there from standing and back. `loop` is for idle and walk, `stay` takes out the steps of a blow, `arms` borrows the arms of another moment (outside `clips` it counts for every move that does not say `false`), `breath` lifts the shoulders a few degrees once a round.
- `keys`: a move made by hand, for free, when the hero has none that fits. Each key gives the picture it is `at` and the `turn` of some joints in degrees: forward, turned, sideways, measured from the way the creature faces. A leg goes up in front with less than 0. `fast` is for the blow itself. See `stomp` in `brute.json`; `n` and `hit` are pictures here, not seconds.

## Things in its hands

Ask for the picture with empty hands: a weapon in it gets melted into the body. `held.py` builds the weapon from the settings, for free, as `held` in `needler.json` (bow and arrow) and `bulwark.json` (stone shield).

- A long thing has a `path` down its middle, each point [left, up, ahead, how thick] from the joint that holds it, and `flat` for blades. A flat thing has an `outline`, `thick` and `bevel`.
- `color` and `plates` make its skin. `glow` is what shines: the part between `lit`, or the biggest `cracks`.
- `rough` on a flat thing makes it a slab broken out of rock instead (`boulder`): how far its plates stand out, with `bulge` for a thicker middle and `curl` for sides that bend back. Its skin gets worn edges and pits.
- `at` shifts it from the joint, `rest` is how it is held [tip down, turned left, sideways] whatever the hand does. In a clip with `"swing": {"baton": "back"}` it goes with the hand and returns to rest; `"go"` never returns, for dying.
- `hidden` things only appear in a clip that has `show`, such as the arrow. In `keys` a thing can be turned like a joint.
- `recolor` swaps a bright colour of the older pictures for another, since teal now only means the player.

## A creature on many legs

The crawler has six legs, so the hero's moves do not fit it. `legs.py` gives its body bones and moves it; `creatures/crawler.json` is the example.

1. Its picture shows every leg apart from the others, and its model is bought without rigging: 19.75 credits instead of 26.5.
2. `legs` lists four places for each leg in the model's own units: hip, knee, claw joint, tip. `thick` is how far the skin reaches from each of the three bones. `neck`, `jaw`, `middle` (what the body turns about) and `floor` (the height of the tips) are in the same units.
3. `stance` pulls the feet in or out, `raise` lifts the body off the ground in metres, `step` says when in the walk each leg starts.
4. A clip is a walk (`span` metres a foot stays down for, `duty` the part of the round it is down, `lift`, `bob`), a still `pose` with `breath`, or `keys`. A key says where the `body` is [ahead, up, left], its `tilt` and `head` [nose down, turned left, leaning right], how far the `jaws` open, and where `feet` are [ahead, up, outward, claw reaching out] from where they stand. Knees follow from that, so feet on the ground never slide. `loose` lets go of the ground and `curl` pulls the legs in, for dying. `fast` and `soft` change how it gets to a key.

## Clips the game knows

`idle`, `walk`, `stagger` and `down` are needed, and one per blow in `BLOWS`. `hurt` is for light creatures. `run` is played while an attack that travels covers its ground, or `leap` once from start to end, beginning and ending in the pose the blow's own clip has at `hit`. `roar` is for bosses. A sleeping creature kneels as in `stagger`.

## The moves

`moves.npz` holds the hero's ten: idle, walk, run, roll, parry, combo, heavy, cast, hurt, down. `python moves.py slam=slam.glb` adds another one from any model with the same skeleton.

## True 3D bodies (5.5)
1. `python3 tools/anim/bodies.py hero <model.glb> <raw folder>`, or a creature's json from tools/anim/creatures/ in place of `hero`. Writes `<raw folder>/<kind>.bin` and `.json`, and the skin `assets/bodies/<kind>.webp`.
2. `godot --headless --path . --import`, then `godot --headless --path . -s res://tools/anim/bodies_bake.gd -- <raw folder>` writes `assets/bodies/<kind>.res`.
   Tails (`tail`) and things in its hands (`held`) from the settings above come along: a tail as five bones that sway, a thing as one bone. Triangles that would face inward are turned round.
   `tone` [darkest, brightest, how much of its own colour is left] and `curve` (0.8, less is lighter) lighten a skin that is too black for the dark land; what glows is left alone. Without `tone` the skin stays as it was painted.
   Then look at it: `test/foe_look.gd` shows several kinds close up beside each other, `test/beast_film.gd` a whole life. Check it on the dark rock and on the red earth, from behind too, and beside the brute and the crawler: they are the measure for how light, how grey and how detailed a creature is.
   A kind with a body needs `beast_<kind>.json` (how long its moves are, in which picture a blow lands) but no `beast_<kind>.png`. Leave that picture sheet out, or it only takes memory.
3. A model made again loses the hero's moves made by hand: do the next part after it, before `bodies_bake.gd`.

## Moves of the hero made by hand (5.11)
`hero_keys.json` holds them, `keyed.py` explains the settings. No model and no credits needed: his joints are worked out from `assets/bodies/hero.res`.
1. `godot --headless --path . -s res://tools/anim/bodies_open.gd -- hero <raw folder>` writes the body out.
2. `python3 tools/anim/keyed.py tools/anim/hero_keys.json <raw folder>` adds the moves, or makes them again.
3. `bodies_bake.gd -- <raw folder>` as above.
4. Say in `Hero.keyed` (view/hero.gd) when a new one plays, and look at it with `test/hero_moves_film.gd`.

## Outfits: what each class wears
The hero has one body and one set of moves. What a class wears is laid over it: `assets/bodies/hero-<class>.res` holds only the masks, shoulders, chains and spikes, each hung on the hero's own bones, and `outfits.png` holds their metals and cloths. view/body.gd puts them together with `hero.res` when the game loads, so new moves in `hero.res` need nothing here.
1. `outfits/kit.js` draws them (`buildClass`). In a scratch copy of `outfits/`: `npm i three playwright`, then `node run.js` writes `kits.json`. `pose.json` is how he stands in the drawings.
2. `godot --headless --path . -s res://tools/anim/outfits_bake.gd -- out <hero.raw>`
3. `python3 tools/anim/wear.py <kits.json> <hero.raw> <raw folder>` hangs every part on the bones and writes `outfits.png`.
4. `godot --headless --path . -s res://tools/anim/outfits_bake.gd -- in <raw folder>`, then `--import` once.
Look with `KLASS=blast ZOOM=0.35` and test/bodies_film.gd. If the hero's body itself (not his moves) ever changes, do all four again.

## Guard, Thug and Enforcer
They are the hero's body too, in clothes of their own from the same `outfits/kit.js`, with their weapon hung on the right hand and moves of their own. Each is a whole body like the brute's: `assets/bodies/<kind>.res` and `.webp`, and `assets/art/beast_<kind>.json` (how long each move is, in which picture the blow lands, metres to a stride) without a picture sheet.
1. Steps 1 and 2 of "Outfits".
2. `python3 tools/anim/foes.py <kits.json> <hero.raw> <raw folder>`. It joins pieces of the hero's moves, or works a move out from a few held poses (`keys`): `turn` for the back, `reach` for an arm or a leg, `aim` for both hands on the shotgun.
3. `godot --headless --path . --import`, then `godot --headless --path . -s res://tools/anim/bodies_bake.gd -- <raw folder>`.
Look with test/beast_film.gd. If the hero's body or moves change, do it again: these keep a copy.

The Repo Man, the Chairman and the Foreman (`repo`, `board`, `foreman`) go the same way. In `kit.js` a part on `b<number>` hangs on that one bone. The Foreman is in `MACHINE`: no hero's body under him. To make only some, add their names: `foes.py <kits.json> <hero.raw> <raw folder> repo board`. After step 3, foes_stills.gd in this folder makes their pictures for the menus and the title page (Forward+, see its first lines).

## People of the town
Six of them (`folk-0` to `folk-5`: saint, widow, cardinal, clerk, pilgrim, knight) in robes, masks and crowns made of rings, spikes and chains in folk.py itself, not in `kit.js`. Of the hero only the head, hands and feet are left, thinned out, because thirty of them stand in one square.
1. Step 1 of "Outfits" for `<hero.raw>`.
2. `python3 tools/anim/folk.py <hero.raw> <raw folder>`. It also paints `assets/bodies/folk.webp`.
3. Step 3 of "Guard, Thug and Enforcer".
A new one is a function and a line in `KINDS`, and its number in `FOLK` in view/town.gd. If the hero's body changes, do it again.

## Weapons
What the players hold is drawn in `outfits/arms.js`, in metres from the palm, and laid out like the card it replaced, so the grips in `assets/art/held.json` still count.
A new weapon is one more drawing in `outfits/arms.js`. Without a `held_<id>.png`, `arms.py` measures it, writes its line in `held.json` and draws that picture; copy the line to `HELD` in view/held.gd. Its icon is `assets/art/gear_<id>.png`, 64 by 64.

1. Step 1 of "Outfits" (`kits.json` holds the weapons too).
2. `python3 tools/anim/arms.py <kits.json> <raw folder>`. It writes `outfits.png` again: new materials go at the end of `MATS` in `kit.js`, and there is room for 32 in all, which are used up.
3. Step 4 of "Outfits" with that raw folder makes `assets/bodies/arm-<weapon>.res`.
Look with `GUN=rail KLASS=gun ZOOM=0.25` and test/bodies_film.gd. A weapon without a mesh is made from its picture `held_<id>.png` as before. The icons `gear_<id>.png` are pictures of the same drawings.
