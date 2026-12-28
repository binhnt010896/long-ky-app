"""Builds the home screen's citadel from the generated art (needs PIL).

    /usr/bin/python3 docs/battle/sprite-test/build_home.py

Writes apps/battle_proto/assets/images/home/citadel.png, 1376x768. Where each
building stands on it is set in apps/battle_proto/lib/home/home_screen.dart.
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../apps/battle_proto/assets/images/home")

os.makedirs(OUT, exist_ok=True)
im = Image.open(f"{HERE}/raw/citadel-generated.png").convert("RGB")
im = im.resize((1376, 768), Image.LANCZOS)
im.quantize(256, dither=0).save(f"{OUT}/citadel.png", optimize=True)
