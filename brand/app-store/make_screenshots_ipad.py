"""Compose App Store 13" iPad screenshots (2064x2752 portrait) — same cards and look as the iPhone set,
re-laid out for the wider 3:4 canvas: headline on top, an upright iPad Pro mock-up running off the bottom edge.

Usage: python3 make_screenshots_ipad.py [SRC_DIR]
SRC_DIR holds one capture per card — hong-bang / map / street-map / quang-trung / son-tinh / khang-chien
(.png or .jpg) — in SRC_DIR/vi/ and SRC_DIR/en/ (the app UI is localised), or shared in SRC_DIR/;
captured on the iPad Pro 13-inch (M4) simulator at 2064x2752; defaults to src-ipad/ next to this file.
Output: screenshots-vi/2064x2752/, screenshots-en/2064x2752/ next to this file.
"""
import importlib.util, os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("play", os.path.join(HERE, "../play-store/make_screenshots.py"))
play = importlib.util.module_from_spec(spec); spec.loader.exec_module(play)
CARDS, GOLD, CREAM, rounded_mask, spaced, spaced_width, find_src = (
    play.CARDS, play.GOLD, play.CREAM, play.rounded_mask, play.spaced, play.spaced_width, play.find_src)

W, H = 2064, 2752                      # App Store 13" iPad, portrait
K = 1.75                               # text scale from the 1080-wide Play Store layout
SS = 2
SCREEN_AR = 2064 / 2752                # iPad Pro 13" (M4) screen
PLAYFAIR = os.path.join(HERE, "../../packages/ui_kit/fonts/PlayfairDisplay-Variable.ttf")
PLAYFAIR_I = os.path.join(HERE, "../../packages/ui_kit/fonts/PlayfairDisplay-Italic-Variable.ttf")
SANS = next((p for p in ("/System/Library/Fonts/HelveticaNeue.ttc",
                         "/usr/share/fonts/opentype/inter/Inter-Regular.otf") if os.path.exists(p)), None)

def s(v): return round(v * K)

def font(path, size, wght=None):
    f = ImageFont.truetype(path, s(size))
    if wght:
        try: f.set_variation_by_axes([wght])
        except Exception: pass
    return f

def background(tint):
    base = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(base)
    top, bot = (8, 12, 11), (14, 15, 12)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    ImageDraw.Draw(glow).ellipse([-300, 1100, W + 300, H + 700], fill=tint)
    base = ImageChops.add(base, glow.filter(ImageFilter.GaussianBlur(380)))
    gold = Image.new("RGB", (W, H), (0, 0, 0))
    ImageDraw.Draw(gold).ellipse([260, 160, W - 260, 1150], fill=(60, 44, 14))
    base = ImageChops.add(base, gold.filter(ImageFilter.GaussianBlur(300)))
    import random
    rnd = random.Random(7); d = ImageDraw.Draw(base, "RGBA")
    for _ in range(160):
        x, y, r = rnd.randrange(W), rnd.randrange(H), rnd.choice([1, 2, 2, 3, 4])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(232, 193, 112, rnd.randrange(30, 110)))
    return base.convert("RGBA")

def cover(shot, w, h):
    """Scale-and-crop to w x h (no distortion)."""
    r = max(w / shot.width, h / shot.height)
    im = shot.convert("RGBA").resize((round(shot.width * r), round(shot.height * r)), Image.LANCZOS)
    l, t = (im.width - w) // 2, (im.height - h) // 2
    return im.crop((l, t, l + w, t + h))

def ipad(shot, sw):
    """iPad Pro mock-up (thin even bezels, rounded corners, landscape-edge camera). sw = screen width."""
    sh = round(sw / SCREEN_AR)
    bez = round(sw * 0.032) * SS
    rad = round(sw * 0.026) * SS            # display corner radius
    sw, sh = sw * SS, sh * SS
    pw, ph = sw + bez * 2, sh + bez * 2
    body = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    body.paste(Image.new("RGBA", (pw, ph), (92, 92, 96, 255)), (0, 0), rounded_mask((pw, ph), rad + bez))   # aluminium edge
    ins = 3 * SS
    fw, fh = pw - 2 * ins, ph - 2 * ins
    body.paste(Image.new("RGBA", (fw, fh), (8, 8, 10, 255)), (ins, ins), rounded_mask((fw, fh), rad + bez - ins))
    body.paste(cover(shot, sw, sh), (bez, bez), rounded_mask((sw, sh), rad))
    # front camera sits on the landscape (long) edge — the right bezel in portrait
    d = ImageDraw.Draw(body)
    r = round(bez * 0.16)
    cx, cy = pw - bez // 2, ph // 2
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(22, 24, 40, 255))
    return body

def build(card, lang, src, out):
    eyebrow, lines, sub = card[lang]
    img = background(card["tint"])
    d = ImageDraw.Draw(img)
    f_eye = font(SANS, 27)
    ew = spaced_width(d, eyebrow, f_eye, s(7))
    spaced(d, ((W - ew) / 2, 150), eyebrow, f_eye, GOLD + (255,), s(7))
    d.line([(W / 2 - s(40), 250), (W / 2 + s(40), 250)], fill=GOLD + (140,), width=3)
    f_h = font(PLAYFAIR, 84, 600)
    y = 300
    for text, gold in lines:
        tw = d.textlength(text, font=f_h)
        d.text(((W - tw) / 2 + 3, y + 4), text, font=f_h, fill=(0, 0, 0, 150))
        d.text(((W - tw) / 2, y), text, font=f_h, fill=(GOLD if gold else CREAM) + (255,))
        y += s(104)
    f_s = font(PLAYFAIR_I, 36, 400)
    tw = d.textlength(sub, font=f_s)
    d.text(((W - tw) / 2, y + s(22)), sub, font=f_s, fill=(214, 204, 178, 235))
    dev = ipad(Image.open(find_src(src, lang, card["img"])), round(W * 0.74))
    dev = dev.resize((dev.width // SS, dev.height // SS), Image.LANCZOS)
    px, py = (W - dev.width) // 2, 860
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 255), (px, py + 40), dev.getchannel("A").point(lambda v: int(v * 0.75)))
    img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(60)))
    img.alpha_composite(dev, (px, py))
    img = img.convert("RGB")
    img.save(out, optimize=True)
    chk = Image.open(out)
    assert chk.size == (W, H) and chk.mode == "RGB", (out, chk.size, chk.mode)

if __name__ == "__main__":
    src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "src-ipad")
    for i, c in enumerate(CARDS, 1):
        for lang in ("vi", "en"):
            d_ = os.path.join(HERE, f"screenshots-{lang}", f"{W}x{H}")
            os.makedirs(d_, exist_ok=True)
            build(c, lang, src, os.path.join(d_, f"{i:02d}-{c['img']}.png"))
    print("done")
