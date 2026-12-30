"""Builds the wooded hills at nightfall, the battlefield for forest battles (numpy + PIL).

    /usr/bin/python3 docs/battle/sprite-test/build_forest.py

Writes apps/battle_proto/assets/images/backgrounds/forest.png, 480x270, drawn
at 2x.
"""
import os

import numpy as np

from scene import H, lengthen, load, save

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../apps/battle_proto/assets/images/backgrounds")
EDGE = 172         # where the grass starts in the art, below the trees
GROUND = 124       # where it has to start: the back row stands at 139

art = load(f"{HERE}/raw/forest-generated.png")
top = art[EDGE - GROUND:EDGE]
save(np.concatenate([top, lengthen(art[EDGE:], H - GROUND)]), f"{OUT}/forest.png")
