"""Takes the moves out of animated GLB models and keeps them in moves.npz, so the big models are only needed once.
python moves.py idle=idle.glb walk=walk.glb ...      adds or replaces those moves"""
import os
import sys

import numpy as np

from rig import Model

HOME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "moves.npz")

if __name__ == "__main__":
    kept = dict(np.load(HOME)) if os.path.exists(HOME) else {}
    for arg in sys.argv[1:]:
        name, path = arg.split("=", 1)
        m = Model(path)
        turns, hips = m.move()
        names = np.array(m.names)
        if "names" in kept and list(kept["names"]) != list(names):
            sys.exit(f"{path} has other joints than the moves kept so far")
        kept["names"], kept["rest"] = names, m.rest.astype(np.float32)
        kept["turn_" + name], kept["hips_" + name] = turns.astype(np.float32), hips.astype(np.float32)
        print(f"{name}: {len(turns)} pictures at 30 a second")
    np.savez_compressed(HOME, **kept)
