# Animating creatures

One 3D body in, one packed sheet of small pictures out. The hero's moves are copied onto the body, so a new creature needs a model and no new moves.

You need Python 3.13 with `pip install bpy numpy pillow` (bpy is Blender as a Python package). Godot skips this folder.

## A new creature

1. **A clean picture** of it from the front in a T-pose: arms straight out, legs apart, nothing hanging between them, plain background. About 1 Higgsfield credit.
2. **A rigged model** from that picture: Higgsfield `generate_3d`, model `auto`, use case `low_poly`, `enable_rigging` and `texture` on, no animation. 26.5 credits. Its skeleton has the same 24 joints as the hero's.
3. **A settings file** in `creatures/`. Copy `brute.json`.
4. **A draft** to choose moments and colours, from the front only:
   `python film.py creatures/brute.json brute.glb --only swipe,heavy --every 4 --look look.png`
5. **The whole thing:** `python film.py creatures/brute.json brute.glb`. It writes `assets/art/beast_<kind>.png` and `.json`. The game uses them as soon as they exist.
6. Say in `BLOWS` in `view/beast.gd` which move each attack uses.

The tool prints `LOOK AT` when a picture is cut off at the edge or the feet slide. To see the creature in the game, run `test/beast_film.gd`.

## The settings

- `height`: metres from the ground to the top of the model in its T-pose.
- `wide`, `tall`, `feet`: pixels of a whole picture, and the row its feet stand on. Empty edges are cut off, so being generous costs nothing.
- `per`: metres a pixel.
- `colors_from`: older pictures whose colours it borrows. `glow`: which colour of its skin shines.
- `light`, `gamma`, `bright`, `crisp`, `hue`: the look. `crisp` draws edges and cracks harder. `hue` above 1 makes it keep to the right tint before the right brightness.
- `spread` and `nod`: turn a joint away from the trunk, or forward (less than 0 is up), for bodies that are too wide or too hunched.
- `clips`: each move. `move` is one from `moves.npz`; `from`, `to` and `hit` are seconds in it, `hit` being when the blow lands. `lead` and `home` are pictures added to get there from standing and back. `loop` is for idle and walk, `stay` takes out the steps of a blow, `arms` borrows the arms of another moment.

## The moves

`moves.npz` holds the hero's ten: idle, walk, run, roll, parry, combo, heavy, cast, hurt, down. `python moves.py slam=slam.glb` adds another one from any model with the same skeleton.
