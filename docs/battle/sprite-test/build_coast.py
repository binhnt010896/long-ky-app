"""Builds the shore among limestone islets, the battlefield for coast battles (numpy + PIL).

    /usr/bin/python3 docs/battle/sprite-test/build_coast.py

Writes apps/battle_proto/assets/images/backgrounds/coast.png, 480x270, drawn
at 2x.
"""
import os

import numpy as np

from scene import H, lengthen, load, save

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../apps/battle_proto/assets/images/backgrounds")
EDGE = 171         # where the sand starts in the art
GROUND = 126       # where it has to start: the back row stands at 139

art = load(f"{HERE}/raw/coast-generated.png")
top = art[EDGE - GROUND:EDGE]
save(np.concatenate([top, lengthen(art[EDGE:], H - GROUND)]), f"{OUT}/coast.png")
