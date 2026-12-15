# usage: python3 pack.py <inDir> <outDir> name...   -> <name>.png strip + <name>.json {fw, fh, n, ax, ay, fps}
import json, sys
from PIL import Image
src, dst, names = sys.argv[1], sys.argv[2], sys.argv[3:]
for nm in names:
    m = json.load(open(f'{src}/{nm}.json')); w, h, n = m['w'], m['h'], m['n']
    raw = open(f'{src}/{nm}.rgba', 'rb').read()
    frames = [Image.frombytes('RGBA', (w, h), raw[k*w*h*4:(k+1)*w*h*4]) for k in range(n)]
    boxes = [f.getbbox() for f in frames if f.getbbox()]
    x0 = min(b[0] for b in boxes); y0 = min(b[1] for b in boxes); x1 = max(b[2] for b in boxes); y1 = max(b[3] for b in boxes)
    fw, fh = x1 - x0, y1 - y0
    strip = Image.new('RGBA', (fw * n, fh))
    for k, f in enumerate(frames): strip.paste(f.crop((x0, y0, x1, y1)), (k * fw, 0))
    strip.save(f'{dst}/{nm}.png')
    meta = {'fw': fw, 'fh': fh, 'n': n, 'ax': round(m['ox'] - x0, 1), 'ay': round(m['oy'] - y0, 1), 'fps': m['fps']}
    json.dump(meta, open(f'{dst}/{nm}.json', 'w')); print(nm, meta)
