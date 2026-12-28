"""Shared steps for turning generated art into battle scenes."""
import numpy as np
from PIL import Image

W, H = 480, 270    # a scene's size in art pixels; the game draws it at 2x
PIXEL = 5.733      # source pixels per art pixel in the 2752 px wide originals


def load(path, rows=267):
    """The scene on its own pixel grid."""
    src = np.asarray(Image.open(path).convert("RGB"))
    cx = np.clip(((np.arange(W) + 0.5) * PIXEL + 0.4).astype(int), 0, src.shape[1] - 1)
    cy = np.clip(((np.arange(rows) + 0.5) * PIXEL + 0.4).astype(int), 0, src.shape[0] - 1)
    return src[np.ix_(cy, cx)].astype(int)


def lengthen(bank, rows):
    """Makes the ground [rows] tall by doubling its quietest seams, so pixels
    stay square."""
    used = np.zeros(bank.shape[:2])
    while len(bank) < rows:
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
        idx = np.where(np.arange(n + 1)[:, None] <= seam, np.arange(n + 1)[:, None],
                       np.arange(n + 1)[:, None] - 1)
        used = np.take_along_axis(used, idx, 0)
        used[seam, np.arange(W)] += 260
        used[seam + 1, np.arange(W)] += 260
        bank = np.take_along_axis(bank, idx[..., None].repeat(3, 2), 0)
    return bank


def save(im, path):
    Image.fromarray(im.clip(0, 255).astype(np.uint8)).quantize(220, dither=0) \
        .save(path, optimize=True)
