"""Builds the Bạch Đằng river scene from the generated art (needs numpy + PIL).

    /usr/bin/python3 docs/battle/sprite-test/build_river.py

Writes to apps/battle_proto/assets/images/backgrounds/:
  river-0..6.png  480x270, drawn at 2x; 0 low water, 6 high. The stakes are
                  under water from step 4 up
  ship-afloat.png, ship-wrecked.png  drawn at 1x, bow to the left
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../../apps/battle_proto/assets/images/backgrounds")
W, H = 480, 270
SHORE = 125        # shoreline row at high tide; the back row stands at 139
FALL = 18          # rows the shoreline retreats by low tide
rng = np.random.default_rng(1288)

# --- the scene on its own pixel grid (one art pixel is 5.733 source pixels)
src = np.asarray(Image.open(f"{HERE}/raw/bach-dang-river-generated.png").convert("RGB"))
cx = np.clip(((np.arange(W) + 0.5) * 5.733 + 0.4).astype(int), 0, src.shape[1] - 1)
cy = np.clip(((np.arange(267) + 0.5) * 5.733 + 0.4).astype(int), 0, src.shape[0] - 1)
art = src[np.ix_(cy, cx)].astype(int)

water = (art[..., 2] > art[..., 0] + 40) & (art[..., 1] > art[..., 0] + 20)
rows = np.nonzero(water.mean(1) > 0.5)[0]
horizon, shore = rows.min(), rows.max() + 1
art = art[shore - SHORE:]          # drop sky so the bank reaches the back row
water = water[shore - SHORE:]
horizon -= shore - SHORE

# --- lengthen the bank by doubling its quietest seams, so pixels stay square
bank = art[SHORE + 3:].copy()
need = H - (SHORE + 3) - len(bank)
used = np.zeros(bank.shape[:2])
while need > 0:
    e = np.abs(np.diff(bank, axis=0, prepend=bank[:1])).sum(2) + \
        np.abs(np.diff(bank, axis=0, append=bank[-1:])).sum(2) + used
    cost = e.copy()
    for x in range(1, W):
        p = np.pad(cost[:, x - 1], 1, constant_values=1e9)
        cost[:, x] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
    seam = np.zeros(W, int)
    seam[-1] = cost[:, -1].argmin()
    for x in range(W - 2, -1, -1):
        y = seam[x + 1]
        lo = max(0, y - 1)
        seam[x] = lo + cost[lo:y + 2, x].argmin()
    n = len(bank)
    keep = np.arange(n)[:, None]
    idx = np.where(np.arange(n + 1)[:, None] <= seam, np.arange(n + 1)[:, None],
                   np.arange(n + 1)[:, None] - 1)
    used = np.take_along_axis(used, idx, 0)
    used[seam, np.arange(W)] += 260
    used[seam + 1, np.arange(W)] += 260
    bank = np.take_along_axis(bank, idx[..., None].repeat(3, 2), 0)
    need -= 1
art = np.concatenate([art[:SHORE + 3], bank])
water = np.concatenate([water[:SHORE + 3], np.zeros((H - SHORE - 3, W), bool)])

# --- the tide: the water's edge climbs away from the bank as it falls
edge = np.array([np.nonzero(water[:, x])[0].max() if water[:, x].any() else SHORE
                 for x in range(W)])
wob = np.convolve(rng.normal(size=W + 40), np.ones(21) / 21, "same")[20:-20] * 9
wob = np.round(wob).astype(int)
MUD = np.array([[86, 70, 66], [98, 80, 70], [76, 62, 64]])
FOAM = np.array([134, 184, 190])

# stakes: (x, foot row, height), in loose rows across the channel
stakes = sorted(
    [(int(x + rng.integers(-4, 5)), int(y + rng.integers(-2, 3)), int(h + rng.integers(-2, 3)))
     for y, h, step, off in ((90, 9, 21, 8), (98, 12, 25, 18), (106, 15, 29, 5))
     for x in range(off, W, step)], key=lambda s: s[1])
LIGHT, MID, DARK, TIP = [np.array(c) for c in
                         ((142, 104, 74), (106, 74, 56), (52, 36, 40), (196, 158, 118))]

for step in range(7):
    level = step / 6
    im = art.copy()
    back = np.round(FALL * (1 - level)).astype(int)
    for x in range(W):
        if back == 0:
            break
        top = edge[x] - max(1, back + (wob[x] if back > 4 else 0))
        for y in range(max(top, horizon + 12), edge[x] + 1):
            if water[y, x]:
                k = (x // 5 + y * 3 + int(wob[(x + y * 7) % W])) % 7
                im[y, x] = MUD[1 if k == 0 else 2 if k == 3 or y - top < 3 else 0]
        im[max(top, horizon + 12), x] = FOAM
    for x, y, h in stakes:
        up = int(round(h * max(0, 1 - level * 1.5)))
        if up < 2:
            continue
        lean = 1 if (x * 7 + y) % 3 else -1
        for i in range(up):
            sx = x + (lean * i) // 6
            tip = i >= up - 3
            for dx, c in ((0, DARK), (1, MID), (2, LIGHT), (3, DARK)):
                if tip and dx in (0, 3) and i >= up - 2:
                    continue
                if tip and i == up - 1 and dx == 2:
                    continue
                if 0 <= sx + dx < W:
                    im[y - i, sx + dx] = TIP if tip and dx in (1, 2) else c
        for dx in range(-2, 6):            # ripple round the foot
            if 0 <= x + dx < W and water[y + 1, x + dx] and (im[y + 1, x + dx] == art[y + 1, x + dx]).all():
                im[y + 1, x + dx] = FOAM
    Image.fromarray(im.clip(0, 255).astype(np.uint8)).quantize(220, dither=0) \
        .save(f"{OUT}/river-{step}.png", optimize=True)

# --- the ship, keyed off magenta and shrunk to the sprites' pixel size
sheet = np.asarray(Image.open(f"{HERE}/raw/ship-nguyen-generated.png").convert("RGB")).astype(int)
SCALE = 132 / 550
for name, x0, x1 in (("afloat", 12, 680), ("wrecked", 698, 1364)):
    cell = sheet[8:760, x0:x1]
    key = (np.minimum(cell[..., 0], cell[..., 2]) - cell[..., 1]) > 70
    a = (~key).astype(float)
    ys, xs = np.nonzero(a)
    cell, a = [v[ys.min():ys.max() + 1, xs.min():xs.max() + 1] for v in (cell, a)]
    size = (round(a.shape[1] * SCALE), round(a.shape[0] * SCALE))
    def shrink(v):
        return np.asarray(Image.fromarray(v.astype(np.float32)).resize(size, Image.BOX))
    al = shrink(a)
    rgb = np.stack([shrink(cell[..., c] * a) / np.maximum(al, 1e-3) for c in range(3)], -1)
    out = np.dstack([rgb.clip(0, 255), np.where(al > 0.45, 255, 0)]).astype(np.uint8)
    if name == "afloat":               # sit in the water, with foam at the hull
        out = out[:-11]
        hull = np.nonzero(out[-1, :, 3])[0]
        lo, hi = max(0, hull.min() - 4), min(out.shape[1], hull.max() + 5)
        foam = np.zeros((2, out.shape[1], 4), np.uint8)
        foam[0, lo:hi] = (*FOAM, 255)
        foam[1, [x for x in range(lo, hi) if (x // 7) % 3]] = (*FOAM, 255)
        out = np.concatenate([out, foam])
    Image.fromarray(out[:, ::-1]).save(f"{OUT}/ship-{name}.png", optimize=True)
    print(name, size)
print("horizon", horizon, "stakes", len(stakes))
