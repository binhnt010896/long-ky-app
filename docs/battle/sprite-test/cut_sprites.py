"""Cut a generated 4x2 sprite sheet into game-size sprites and measure them.

Usage: python3 process.py <sheet.png> <out_dir> <canvas_w> <canvas_h> <target_h> [feet_x_frac] [colours]

- Keys out the magenta background (and its anti-aliased mixes).
- Removes drawn grid lines and ground lines.
- Assigns each connected shape to the frame whose cell holds its centre, so a
  sword or spear drawn past its cell stays with its own frame.
- Scales every frame by one factor (set by the idle height), anchors the feet,
  quantizes all frames to one shared 32-colour palette (more
  if a small bright part, such as a steel tip, takes on the skin colour).
- Writes frames, a 1x sheet, a 4x preview, idle/attack GIFs, and a report.
- Also builds an "idle-from-one-frame" loop: frame 0 with the upper body
  bobbing 1 px, to compare against the model's own idle frames.
"""
import sys, os, json
from PIL import Image
import numpy as np
from scipy import ndimage

src, out = sys.argv[1], sys.argv[2]
CW, CH, TARGET_H = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
FEET_X = float(sys.argv[6]) if len(sys.argv) > 6 else 0.4
COLOURS = int(sys.argv[7]) if len(sys.argv) > 7 else 32
os.makedirs(out, exist_ok=True)

im = Image.open(src).convert("RGB")
A = np.asarray(im).astype(int)
H, W = A.shape[:2]
cols, rows = 4, 2
cw, ch = W / cols, H / rows

r, g, b = A[..., 0], A[..., 1], A[..., 2]
opaque = ~(((r - g) > 45) & ((b - g) > 45) & (np.abs(r - b) < 90))
# grid lines: near-solid rows across the sheet, near-solid columns within a row band
dark = (r + g + b) < 120
opaque[dark.mean(1) > 0.85, :] = False
for rr in range(rows):
    y0, y1 = int(rr * ch), int((rr + 1) * ch)
    band = opaque[y0:y1]
    band[:, dark[y0:y1].mean(0) > 0.85] = False
# ground lines: rows that are thin (little above or below them) but long
cnt = opaque.sum(1)
for y in range(4, H - 4):
    if cnt[y] > 0.15 * W and cnt[y - 4] < 0.4 * cnt[y] and cnt[y + 4] < 0.4 * cnt[y]:
        opaque[y - 1:y + 2] = False

lab, n = ndimage.label(opaque)
sizes = ndimage.sum(opaque, lab, range(1, n + 1))
centres = ndimage.center_of_mass(opaque, lab, range(1, n + 1))
frame_masks = [np.zeros_like(opaque) for _ in range(8)]
for k, (sz, (cy, cx)) in enumerate(zip(sizes, centres), start=1):
    if sz < 25:
        continue
    rr, cc = min(rows - 1, int(cy // ch)), min(cols - 1, int(cx // cw))
    # a small piece hugging a cell edge is a weapon tip or tail spilt from the neighbour
    if sz < 0.03 * ch * cw:
        if cx - cc * cw < 90 and cc > 0:
            cc -= 1
        elif (cc + 1) * cw - cx < 90 and cc < cols - 1:
            cc += 1
    frame_masks[rr * cols + cc] |= lab == k

boxes = []
for m in frame_masks:
    ys, xs = np.nonzero(m)
    boxes.append((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
heights = [bx[3] - bx[1] for bx in boxes]
idle_h = float(np.median(heights[:4]))
scale = TARGET_H / idle_h

def feet_x(m, bx):
    band = m[bx[3] - max(4, (bx[3] - bx[1]) // 8):bx[3]]
    ys, xs = np.nonzero(band)
    return float(np.median(xs)) if len(xs) else (bx[0] + bx[2]) / 2

def to_sprite(i):
    m, bx = frame_masks[i], boxes[i]
    x0, y0, x1, y1 = bx
    crop = im.crop((x0, y0, x1, y1)).convert("RGBA")
    crop.putalpha(Image.fromarray((m[y0:y1, x0:x1] * 255).astype("uint8")))
    sw, sh = max(1, round(crop.width * scale)), max(1, round(crop.height * scale))
    small = crop.resize((sw, sh), Image.BOX)
    a = np.asarray(small).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    small = Image.fromarray(a)
    canvas = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    fx = (feet_x(m, bx) - x0) * scale
    ox = round(CW * FEET_X - fx)
    oy = (CH - 1) - sh
    canvas.alpha_composite(small, (ox, oy))
    return canvas

sprites = [to_sprite(i) for i in range(8)]

# idle built from frame 0: upper body bobs down 1 px on frames 1 and 2
def bob(frame, dy):
    if dy == 0:
        return frame.copy()
    a = np.asarray(frame).copy()
    ys = np.nonzero(a[..., 3].any(1))[0]
    top, bottom = ys.min(), ys.max()
    split = top + int((bottom - top) * 0.55)
    upper = a[:split].copy()
    a[:split] = 0
    a[dy:split + dy][upper[..., 3] > 0] = upper[upper[..., 3] > 0]
    return Image.fromarray(a)
sprites += [bob(sprites[0], d) for d in (0, 1, 1, 0)]  # frames 8..11

# shared palette over every frame
strip = Image.new("RGBA", (CW * len(sprites), CH))
for i, s in enumerate(sprites):
    strip.alpha_composite(s, (i * CW, 0))
q = strip.convert("RGB").quantize(colors=COLOURS, method=Image.Quantize.MEDIANCUT).convert("RGB")
q.putalpha(strip.getchannel("A"))
sprites = [q.crop((i * CW, 0, (i + 1) * CW, CH)) for i in range(len(sprites))]
for i, s in enumerate(sprites[:8]):
    s.save(f"{out}/frame-{i}.png")

BG = (58, 64, 78, 255)
def sheet(frames, ncols, path, zoom):
    nrows = (len(frames) + ncols - 1) // ncols
    sh = Image.new("RGBA", (CW * ncols, CH * nrows), BG)
    for i, f in enumerate(frames):
        sh.alpha_composite(f, ((i % ncols) * CW, (i // ncols) * CH))
    sh.resize((sh.width * zoom, sh.height * zoom), Image.NEAREST).save(path)
sheet(sprites[:8], 4, f"{out}/sheet-1x.png", 1)
sheet(sprites[:8], 4, f"{out}/sheet-4x.png", 4)

def gif(frames, name, ms=180):
    big = []
    for f in frames:
        bgi = Image.new("RGBA", f.size, BG); bgi.alpha_composite(f)
        big.append(bgi.convert("RGB").resize((f.width * 4, f.height * 4), Image.NEAREST))
    big[0].save(f"{out}/{name}.gif", save_all=True, append_images=big[1:], duration=ms, loop=0)
gif(sprites[0:4], "idle-model-4x")
gif(sprites[8:12], "idle-one-frame-4x")
gif(sprites[4:8], "attack-4x", 140)

def changed(a, b):
    x = np.asarray(a).astype(int); y = np.asarray(b).astype(int)
    vis = (x[..., 3] > 0) | (y[..., 3] > 0)
    return ((np.abs(x - y).sum(-1) > 30) & vis).sum() / max(1, vis.sum())

def touches_edge(s):
    a = np.asarray(s)[..., 3]
    return bool(a[:, 0].any() or a[:, -1].any() or a[0, :].any())

report = {
    "source_frame_heights_px": heights,
    "scale": round(scale, 4),
    "idle_model_changed_pct": [round(100 * changed(sprites[i], sprites[(i + 1) % 4]), 1) for i in range(4)],
    "idle_one_frame_changed_pct": [round(100 * changed(sprites[8 + i], sprites[8 + (i + 1) % 4]), 1) for i in range(4)],
    "frames_touching_canvas_edge": [i for i in range(8) if touches_edge(sprites[i])],
}
json.dump(report, open(f"{out}/report.json", "w"), indent=1, default=float)
print(json.dumps(report, default=float))
