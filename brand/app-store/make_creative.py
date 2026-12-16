"""Finalise App Store product-page creative assets (Header 3840x1646, Search Results 3840x2560).

Usage: python3 make_creative.py header|search SRC [SRC ...]

For each SRC: scale-and-crop to the slot's exact canvas, flatten to RGB (no alpha), and write
  creative/<slot>/<name>.png        — the file to upload
  creative/<slot>/<name>-safe.png   — review copy with the safe area outlined and the rest dimmed
Then writes creative/<slot>/contact-sheet.png with every review copy stacked.
Safe areas come from Apple's templates (centred): header 1646x661, search 2168x1030.
"""
import os, sys
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "creative")
GOLD = (230, 200, 119)
SLOTS = {
    "header": {"size": (3840, 1646), "safe": (1646, 661)},
    "search": {"size": (3840, 2560), "safe": (2168, 1030)},
}

def cover(im, w, h):
    """Scale-and-crop to w x h (no distortion), centred."""
    r = max(w / im.width, h / im.height)
    im = im.resize((round(im.width * r), round(im.height * r)), Image.LANCZOS)
    l, t = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((l, t, l + w, t + h))

def safe_box(size, safe):
    (W, H), (sw, sh) = size, safe
    l, t = (W - sw) // 2, (H - sh) // 2
    return l, t, l + sw, t + sh

def review_copy(im, box):
    dim = Image.new("RGBA", im.size, (0, 0, 0, 140))
    ImageDraw.Draw(dim).rectangle(box, fill=(0, 0, 0, 0))
    out = Image.alpha_composite(im.convert("RGBA"), dim)
    ImageDraw.Draw(out).rectangle(box, outline=GOLD + (255,), width=6)
    return out.convert("RGB")

def main():
    if len(sys.argv) < 3 or sys.argv[1] not in SLOTS:
        sys.exit(__doc__)
    slot, cfg = sys.argv[1], SLOTS[sys.argv[1]]
    os.makedirs(os.path.join(OUT, slot), exist_ok=True)
    box = safe_box(cfg["size"], cfg["safe"])
    reviews = []
    for src in sys.argv[2:]:
        name = os.path.splitext(os.path.basename(src))[0]
        im = cover(Image.open(src).convert("RGB"), *cfg["size"])
        final = os.path.join(OUT, slot, f"{name}.png")
        im.save(final, optimize=True)
        rev = review_copy(im, box)
        rev.save(os.path.join(OUT, slot, f"{name}-safe.png"))
        reviews.append(rev)
        print(f"{final}  {im.size[0]}x{im.size[1]} {im.mode}")
    tw = 1600
    thumbs = [r.resize((tw, round(r.height * tw / r.width)), Image.LANCZOS) for r in reviews]
    sheet = Image.new("RGB", (tw, sum(t.height for t in thumbs) + 20 * (len(thumbs) - 1)), (20, 20, 20))
    y = 0
    for t in thumbs:
        sheet.paste(t, (0, y)); y += t.height + 20
    sheet.save(os.path.join(OUT, slot, "contact-sheet.png"))

if __name__ == "__main__":
    main()
