"""Draws the chapter maps (needs numpy + PIL + scipy).

    /usr/bin/python3 docs/battle/sprite-test/build_map.py

Every chapter has its own landscape and its own road through it. Where the
stages stand comes from apps/battle_proto/assets/maps/chapter-N.json, which the
game reads too; the scenery round them is laid out here, one function per
chapter. Peaks, reeds and ships are cut from the art we already have.

Writes apps/battle_proto/assets/images/maps/chapter-N.png. The ground is drawn on a
grid half that size, like the battle backgrounds; ships are at full size.
"""
import json
import os
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "../../../apps/battle_proto/assets")
BG = f"{ASSETS}/images/backgrounds"

GRASS = np.array([110, 108, 55])
DIRT = np.array([134, 107, 72])
EARTH = np.array([98, 76, 55])
SHADE = np.array([84, 84, 42])
SAND = np.array([176, 148, 98])
WATER = np.array([62, 128, 160])
DEEP = np.array([43, 100, 140])
FOAM = np.array([128, 192, 204])
WOOD = np.array([112, 74, 48])
WOOD_DARK = np.array([64, 42, 32])
INK = np.array([38, 30, 34])

river_art = np.asarray(Image.open(f"{BG}/river-0.png").convert("RGB")).astype(int)


# ----------------------------------------------------------------- pieces

def cut_peak(x0, y0, x1, y1=76):
    """A karst peak out of the river scene's skyline: (pixels, mask)."""
    p = river_art[y0:y1, x0:x1]
    r, g, b = p[..., 0], p[..., 1], p[..., 2]
    rock = (b > g + 12) & (r < 150) & (b < 178) & (r > g)
    plant = (g >= r - 12) & (b < 95) & (r < 150)
    mask = ndimage.binary_closing(rock | plant, iterations=1) | rock
    lab, n = ndimage.label(mask)
    if n > 1:
        sizes = ndimage.sum(mask, lab, range(1, n + 1))
        mask = lab == 1 + int(np.argmax(sizes))
    mask = ndimage.binary_fill_holes(mask)
    # Greyer than at dusk, and green where it meets the ground.
    grey = p.mean(2, keepdims=True)
    out = p * 0.62 + grey * 0.38 + np.array([2, 8, -8])
    h = y1 - y0
    for y in range(h):
        t = max(0, (y - h * 0.62) / (h * 0.38))
        out[y] = out[y] * (1 - 0.45 * t) + (GRASS * 0.8) * (0.45 * t)
    return out.astype(int), mask


def tree(rng, kind=0):
    """A small round tree, or a taller one."""
    w, h = (13, 15) if kind == 0 else (11, 19)
    px, mask = np.zeros((h, w, 3), int), np.zeros((h, w), bool)
    greens = [np.array([52, 66, 38]), np.array([74, 88, 44]), np.array([102, 114, 54])]
    trunk = w // 2
    mask[h - 5:, trunk:trunk + 2] = True
    px[h - 5:, trunk:trunk + 2] = WOOD_DARK
    yy, xx = np.mgrid[:h, :w]
    ry = (h - 4) / 2
    leaf = ((xx - w / 2 + 0.5) / (w / 2)) ** 2 + ((yy - ry + 0.5) / ry) ** 2
    leaf = leaf + rng.random((h, w)) * 0.22 <= 1.08
    mask |= leaf
    px[leaf] = greens[1]
    px[leaf & (yy + xx * 0.4 > ry * 1.75)] = greens[0]
    px[leaf & (yy + xx * 0.7 < ry * 1.0) & (rng.random((h, w)) < 0.75)] = greens[2]
    rim = leaf & ~ndimage.binary_erosion(leaf)
    px[rim & (yy > ry * 0.8)] = np.array([36, 46, 30])
    return px, mask


def tent():
    px, mask = np.zeros((15, 22, 3), int), np.zeros((15, 22), bool)
    for y in range(15):
        half = 1 + y * 10 // 14
        mask[y, 11 - half:11 + half] = True
        px[y, 11 - half:11 + half] = np.array([150, 134, 108])
        px[y, 11 + half // 3:11 + half] = np.array([112, 98, 82])
        if y > 4:
            gap = (y - 4) // 4
            px[y, 11 - gap:11 + gap] = INK
        px[y, [11 - half, 10 + half]] = np.array([70, 58, 50])
    return px, mask


def flag(color):
    px, mask = np.zeros((20, 11, 3), int), np.zeros((20, 11), bool)
    mask[:, 0:1] = True
    px[:, 0:1] = WOOD_DARK
    for y in range(1, 8):
        n = 9 - abs(y - 4)
        mask[y, 1:1 + n] = True
        px[y, 1:1 + n] = color if y % 7 else (np.array(color) * 0.8).astype(int)
    return px, mask


def gatehouse():
    """A gate with a two-tiered roof."""
    w, h = 40, 40
    px, mask = np.zeros((h, w, 3), int), np.zeros((h, w), bool)
    roof, roof_lit = np.array([120, 58, 44]), np.array([160, 84, 56])
    wall, wall_dark = np.array([156, 128, 96]), np.array([112, 90, 72])

    def box(x0, y0, x1, y1, c):
        px[y0:y1, x0:x1] = c
        mask[y0:y1, x0:x1] = True

    def eaves(y, half):
        for i in range(6):
            n = half - 5 + i + (1 if i == 5 else 0)
            box(20 - n, y + i, 20 + n, y + i + 1, roof_lit if i < 2 else roof)
        # Upturned corners.
        for s in (-1, 1):
            x = 20 + s * half - (1 if s > 0 else 0)
            box(x, y + 3, x + 1, y + 6, roof)
        box(20 - half, y + 6, 20 + half, y + 7, INK)

    box(9, 24, 31, 40, wall)
    for y in range(24, 40, 3):
        px[y, 9:31] = wall_dark
    box(15, 29, 25, 40, INK)
    box(16, 28, 24, 29, INK)
    box(12, 13, 28, 18, wall)
    for x in range(13, 28, 4):
        px[13:18, x] = WOOD_DARK
    eaves(17, 17)
    eaves(6, 12)
    box(18, 4, 22, 6, roof)
    return px, mask


def ship():
    im = np.asarray(Image.open(f"{BG}/ship-afloat.png").convert("RGBA")).astype(int)
    return im[..., :3], im[..., 3] > 127


# ----------------------------------------------------------------- canvas

class Canvas:
    def __init__(self, chapter, seed):
        with open(f"{ASSETS}/maps/chapter-{chapter}.json") as f:
            data = json.load(f)
        self.chapter = chapter
        self.w, self.h = data["size"][0] // 2, data["size"][1] // 2
        self.stages = [np.array(p) / 2 for p in data["stages"]]
        self.rng = np.random.default_rng(seed)
        self.yy, self.xx = np.mgrid[:self.h, :self.w]
        self.px = np.zeros((self.h, self.w, 3), int)
        self.wet = np.zeros((self.h, self.w), bool)
        self.road = np.zeros((self.h, self.w), bool)
        self.things = []        # (base y, x centre, pixels, mask)
        self.ships = []

    def noise(self, cx, cy):
        """Smooth noise in 0..1, one bump every (cx, cy) pixels."""
        g = self.rng.random((self.h // cy + 3, self.w // cx + 3))
        return ndimage.map_coordinates(
            g, [self.yy / cy, self.xx / cx], order=1, mode="nearest")

    def ground(self):
        self.px[:] = GRASS
        drift = self.noise(46, 13) * 0.7 + self.noise(9, 3) * 0.3
        self.px[drift > 0.6] = (GRASS * 0.92).astype(int)
        self.px[drift < 0.34] = (GRASS * 1.06).astype(int)
        for _ in range(self.w * self.h // 330):
            x, y = self.rng.integers(3, self.w - 3), self.rng.integers(5, self.h)
            for dx, tall in ((-2, 2), (0, 4), (2, 3)):
                self.px[y - tall:y, x + dx] = SHADE

    def water(self, inside, bank=4, sand=False):
        """Water wherever [inside] (a signed distance, in pixels) is over 0."""
        d = inside + (self.noise(9, 6) - 0.5) * 7
        rim = (d > -bank) & (d <= 0)
        self.px[rim] = SAND if sand else EARTH
        self.px[rim & (self.noise(3, 2) > 0.6)] = (SAND * 0.9 if sand else EARTH * 0.85).astype(int)
        wet = d > 0
        self.px[wet] = WATER
        self.px[d > 16] = (WATER * 0.6 + DEEP * 0.4).astype(int)
        self.px[d > 44] = DEEP
        self.px[(d > 0) & (d <= 1.6)] = FOAM
        # Glints: short flat dashes.
        for _ in range(int(wet.sum()) // 150):
            x, y = self.rng.integers(4, self.w - 12), self.rng.integers(2, self.h - 2)
            n = self.rng.integers(3, 9)
            if (d[y, x:x + n] > 5).all():
                self.px[y, x:x + n] = (self.px[y, x:x + n] * 0.7 + FOAM * 0.3).astype(int)
        self.wet |= wet

    def island(self, x, y, rx, ry):
        d = 1 - np.sqrt(((self.xx - x) / rx) ** 2 + ((self.yy - y) / ry) ** 2)
        d = d * min(rx, ry) + (self.noise(8, 5) - 0.5) * 6
        self.px[(d > -2.5) & (d <= -1)] = FOAM
        land = d > -1
        self.px[land] = SAND
        self.px[d > 3.5] = GRASS
        self.px[(d > 3.5) & (self.noise(5, 3) > 0.62)] = SHADE
        self.wet &= ~land

    def line(self, points, step=0.8):
        """A smooth line through [points], as many close points."""
        p = [np.array(q, float) for q in points]
        out = []
        for i in range(len(p) - 1):
            a, b = p[max(0, i - 1)], p[i]
            c, d = p[i + 1], p[min(len(p) - 1, i + 2)]
            n = max(2, int(np.linalg.norm(c - b) / step))
            for t in np.linspace(0, 1, n, endpoint=False):
                out.append(0.5 * (2 * b + (c - a) * t
                                  + (2 * a - 5 * b + 4 * c - d) * t ** 2
                                  + (3 * b - a - 3 * c + d) * t ** 3))
        return np.array(out + [p[-1]])

    def distance(self, line):
        m = np.ones((self.h, self.w), bool)
        x = np.clip(line[:, 0].round().astype(int), 0, self.w - 1)
        y = np.clip(line[:, 1].round().astype(int), 0, self.h - 1)
        m[y, x] = False
        return ndimage.distance_transform_edt(m)

    def path(self, points):
        """The road: dirt on land, planks over rivers."""
        line = self.line(points)
        d = self.distance(line) + (self.noise(5, 4) - 0.5) * 2.4
        self.px[(d < 6) & ~self.wet] = EARTH
        self.px[(d < 4.4) & ~self.wet] = DIRT
        self.px[(d < 4.4) & ~self.wet & (self.noise(7, 3) > 0.7)] = (DIRT * 0.93).astype(int)
        flat = self.distance(line)
        over = (flat < 6) & self.wet
        self.px[over] = np.where((self.xx[over] % 4 == 0)[:, None], WOOD_DARK, WOOD)
        self.px[(flat >= 5) & over] = WOOD_DARK
        self.road |= d < 6

    def sail(self, points):
        """The way across the sea: a dotted wake."""
        for i, (x, y) in enumerate(self.line(points, step=1)):
            x, y = int(x), int(y)
            if i % 9 < 5 and self.wet[y, x]:
                self.px[y:y + 2, x:x + 2] = np.array([222, 226, 206])

    def put(self, thing, x, y, flip=False):
        px, mask = thing
        if flip:
            px, mask = px[:, ::-1], mask[:, ::-1]
        self.things.append((y, x, px, mask))

    def clear(self, x, y, stage=30, road=10):
        """Whether something tall may stand at (x, y)."""
        for sx, sy in self.stages:
            # Trees behind a troop are fine; in front they would cover it.
            if abs(x - sx) < stage and -26 < y - sy < 24:
                return False
        x, y = int(x), int(y)
        r = road
        near = self.road[max(0, y - r // 2):y + r, max(0, x - r):x + r]
        wet = self.wet[max(0, y - 2):y + 3, max(0, x - 5):x + 6]
        return not near.any() and not wet.any()

    def woods(self, x, y, rx, ry, n):
        for _ in range(n):
            a, r = self.rng.random() * 2 * np.pi, np.sqrt(self.rng.random())
            tx, ty = x + rx * r * np.cos(a), y + ry * r * np.sin(a)
            if 0 < tx < self.w and 12 < ty < self.h + 6 and self.clear(tx, ty):
                self.put(tree(self.rng, int(self.rng.random() < 0.35)), tx, ty)

    def fields(self, x, y, cols, rows, cw=17, ch=9):
        """Flooded rice fields between low dykes, slanting a little."""
        dyke = np.array([128, 118, 62])
        for j in range(rows):
            for i in range(cols):
                x0, y0 = x + i * cw + j * 4, y + j * ch
                box = np.s_[y0:y0 + ch, x0:x0 + cw]
                if self.wet[box].any() or self.road[box].any():
                    continue
                self.px[box] = dyke
                inner = np.s_[y0 + 1:y0 + ch - 1, x0 + 1:x0 + cw - 1]
                shade = self.rng.random()
                self.px[inner] = np.array([86, 122, 108]) if shade < 0.5 else \
                    np.array([104, 126, 62]) if shade < 0.8 else np.array([124, 134, 58])
                for yy in range(y0 + 2, y0 + ch - 1, 2):
                    self.px[yy, x0 + 2:x0 + cw - 2:3] = np.array([134, 150, 74])

    def stakes(self, x, y):
        tall = int(self.rng.integers(7, 12))
        if not (4 < x < self.w - 6 and tall < y < self.h - 2) or not self.wet[y, x]:
            return
        self.px[y - tall:y, x:x + 3] = WOOD
        self.px[y - tall:y, x + 2] = WOOD_DARK
        self.px[y - tall, x:x + 3] = np.array([206, 150, 104])
        self.px[y, x - 2:x + 5] = FOAM

    def wall(self, x0, x1, y, tall, gap=None):
        """A brick wall with battlements, its foot at [y]."""
        brick, dark = np.array([148, 122, 94]), np.array([112, 90, 72])
        for x in range(x0, x1):
            if gap and gap[0] <= x < gap[1]:
                continue
            top = y - tall - (2 if (x // 3) % 2 else 0)
            self.px[top:y, x] = brick
            self.px[top, x] = np.array([184, 158, 122])
            for yy in range(y - tall + 3, y, 3):
                self.px[yy, x] = dark
            if (x // 5) % 2:
                self.px[y - tall + 4:y:6, x] = dark
            self.px[y - 1, x] = INK

    def draw_things(self):
        for y, x, px, mask in sorted(self.things, key=lambda t: t[0]):
            h, w = mask.shape
            x0, y0 = int(round(x - w / 2)), int(round(y - h))
            # A soft shadow at the foot.
            sh = ((self.xx - x) / (w * 0.5)) ** 2 + ((self.yy - y + 1) / max(2, w * 0.1)) ** 2 < 1
            self.px[sh & ~self.wet] = (self.px[sh & ~self.wet] * 0.8).astype(int)
            ys, xs = np.nonzero(mask)
            ty, tx = ys + y0, xs + x0
            ok = (ty >= 0) & (ty < self.h) & (tx >= 0) & (tx < self.w)
            self.px[ty[ok], tx[ok]] = px[ys[ok], xs[ok]]

    def save(self):
        self.draw_things()
        self.px += self.rng.integers(-2, 3, (self.h, self.w, 1))
        big = np.clip(self.px, 0, 255).repeat(2, 0).repeat(2, 1)
        for x, y, flip in sorted(self.ships, key=lambda s: s[1]):
            px, mask = ship()
            if flip:
                px, mask = px[:, ::-1], mask[:, ::-1]
            h, w = mask.shape
            x0, y0 = x - w // 2, y - h
            ys, xs = np.nonzero(mask)
            ty, tx = ys + y0, xs + x0
            ok = (ty >= 0) & (ty < big.shape[0]) & (tx >= 0) & (tx < big.shape[1])
            big[ty[ok], tx[ok]] = px[ys[ok], xs[ok]]
        out = f"{ASSETS}/images/maps/chapter-{self.chapter}.png"
        Image.fromarray(big.astype("uint8")).quantize(128, dither=0).save(out, optimize=True)
        print(os.path.basename(out), big.shape[1], "x", big.shape[0],
              os.path.getsize(out) // 1024, "KB")


# --------------------------------------------------------------- chapters

def chapter_7():
    """Down from the border hills, over the river, round the walled city and
    through the rice fields, then from island to island out to sea."""
    c = Canvas(7, 1288)
    s = c.stages
    peak_a, peak_b = cut_peak(28, 28, 92), cut_peak(145, 32, 193)
    peak_c, small = cut_peak(368, 33, 421), cut_peak(97, 52, 120)
    c.ground()

    # Water: the river, then the sea with its islands.
    river = c.line([(254, -20), (262, 40), (268, 110), (270, 196), (288, 240), (284, 290)])
    c.water(23 - c.distance(river) + c.yy * 0.012)
    coast = np.interp(c.yy[:, 0], [0, 60, 130, 200, 270], [640, 634, 622, 600, 612])
    c.water(c.xx - coast[:, None], bank=7, sand=True)
    for (x, y), rx, ry in zip(s[15:], (40, 38, 36, 40, 46), (17, 16, 16, 17, 20)):
        c.island(x, y - 1, rx, ry)

    # The city's yard, then the road over everything.
    c.px[90:142, 376:478] = DIRT
    c.px[90:142, 376:478][c.noise(6, 4)[90:142, 376:478] > 0.66] = EARTH
    c.path([s[0], s[1], s[2], (152, 164), (118, 156), s[3], (62, 122), (96, 98),
            (164, 96), s[4], (232, 178), (272, 196), s[5], s[6], s[7], (398, 64),
            s[8], (500, 92), (486, 122), s[9], (426, 160), s[10], s[11], s[12],
            (548, 172), s[13], (556, 120), s[14], (622, 118)])
    c.sail([(622, 118), s[15], s[16], s[17], s[18], s[19]])
    c.fields(478, 176, 4, 6)
    c.fields(566, 212, 2, 6)
    c.fields(384, 226, 5, 5)
    c.fields(330, 236, 3, 3)

    # Hills: the road winds round the big one.
    c.put(peak_a, 126, 144)
    for thing, x, y in ((peak_c, 40, 86), (peak_b, 84, 62), (peak_a, 140, 58),
                        (peak_c, 196, 66), (small, 62, 98), (small, 172, 76),
                        (peak_b, 14, 150), (small, 188, 184), (small, 34, 112)):
        c.put(thing, x, y)
    c.put(peak_c, 562, 66)
    c.put(peak_b, 614, 58, flip=True)
    c.put(small, 584, 74)
    # Peaks standing in the sea.
    for thing, x, y, flip in ((peak_b, 664, 50, False), (peak_a, 728, 60, True),
                              (small, 758, 70, False), (peak_c, 846, 74, True),
                              (small, 806, 62, False), (small, 648, 226, True),
                              (peak_c, 868, 262, False)):
        c.wet[max(0, y - 6):y + 2, int(x - 26):int(x + 26)] &= True
        foot = np.s_[y - 1:y + 1, max(0, int(x) - thing[1].shape[1] // 2 + 3):
                     int(x) + thing[1].shape[1] // 2 - 3]
        c.px[foot] = FOAM
        c.put(thing, x, y, flip)

    # The invaders' camp, the city and the hill fort.
    for x, y in ((22, 198), (52, 192), (18, 246), (74, 262)):
        c.put(tent(), x, y)
    c.put(flag([150, 52, 44]), 38, 196)
    c.wall(372, 482, 94, 9)
    for x in (372, 480):
        c.px[86:146, x:x + 3] = np.array([148, 122, 94])
        c.px[86:146, x + (2 if x == 372 else 0)] = np.array([112, 90, 72])
    c.px[112:130, 480:483] = DIRT
    c.wall(372, 483, 148, 11, gap=(418, 436))
    c.put(gatehouse(), 398, 149)
    c.put(gatehouse(), 458, 149)
    for x in range(560, 622, 4):
        y = int(82 + abs(x - 590) * 0.25)
        c.px[y - 9:y, x:x + 3] = WOOD
        c.px[y - 9:y, x + 2] = WOOD_DARK
        c.px[y - 10, x + 1] = np.array([206, 150, 104])
    c.put(flag([150, 52, 44]), 612, 92)

    # Woods, thick in the hills and thin by the fields.
    c.woods(120, 210, 110, 60, 90)
    c.woods(200, 236, 46, 34, 46)
    c.woods(206, 104, 34, 22, 18)
    c.woods(320, 60, 40, 60, 42)
    c.woods(330, 180, 34, 40, 16)
    c.woods(540, 40, 90, 34, 34)
    c.woods(420, 34, 90, 24, 34)
    for x, y in s[15:19]:
        for dx, dy in ((-30, 0), (31, 2)):
            c.put(tree(c.rng, 1), x + dx, y + dy - 3)

    # The last battle: stakes round the bar, the fleet beyond them.
    x, y = s[19]
    for i in range(46):
        a = i / 46 * 2 * np.pi
        r = 1 + c.rng.random() * 0.25
        c.stakes(int(x + 62 * r * np.cos(a)), int(y + 32 * r * np.sin(a)))
    c.ships = [(520, 178, False), (562, 566, True), (1590, 196, False),
               (1716, 236, False), (1700, 520, False)]
    c.save()


chapter_7()
