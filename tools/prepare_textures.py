"""Resize source PBR sets to 1K and report mean linear colour per set.
Usage: python3 -I prepare_textures.py <src_dir> <out_dir>"""
import json, os, sys
from PIL import Image
src, out = sys.argv[1:3]
names = sorted(f[:-9] for f in os.listdir(src) if f.endswith("_diff.jpg"))
means = {}
for n in names:
    for k in ("diff", "nor", "arm"):
        im = Image.open(f"{src}/{n}_{k}.jpg").convert("RGB")
        im = im.resize((1024, 1024), Image.LANCZOS)
        im.save(f"{out}/{n}_{k}.jpg", quality=90 if k == "nor" else 86)
        if k == "diff":
            px = im.resize((64, 64), Image.BOX).tobytes()
            lin = [(v / 255) ** 2.2 for v in px]
            means[n] = [round(sum(lin[c::3]) / 4096, 4) for c in range(3)]
json.dump(means, open(f"{out}/means.json", "w"), indent=1)
print(json.dumps(means))
