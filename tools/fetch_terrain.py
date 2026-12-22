"""Samples real elevation around the Athenian Agora into a small polar grid.

Source: Terrain Tiles on AWS (Mapzen/Tilezen), terrarium encoding.
Writes assets/terrain/attica.json: heights in metres above the Agora,
[ring][step], step 0 pointing along the game's -Z axis (true bearing 150),
steps turning clockwise.
Usage: python3 tools/fetch_terrain.py <tile_cache_dir>
"""
import io, json, math, os, sys, urllib.request
from PIL import Image

LAT, LON, BEARING, ZOOM = 37.9755, 23.7225, 150.0, 11
STEPS, R0, R1, RINGS = 540, 5000.0, 34000.0, 64
cache = sys.argv[1]
os.makedirs(cache, exist_ok=True)
tiles = {}

def tile(x, y):
    if (x, y) not in tiles:
        path = os.path.join(cache, f"{ZOOM}_{x}_{y}.png")
        if not os.path.exists(path):
            url = f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{ZOOM}/{x}/{y}.png"
            with urllib.request.urlopen(url, timeout=60) as r, open(path, "wb") as f:
                f.write(r.read())
        tiles[(x, y)] = Image.open(path).convert("RGB").load()
    return tiles[(x, y)]

def pixel(px, py):
    r, g, b = tile(px // 256, py // 256)[px % 256, py % 256]
    return r * 256 + g + b / 256 - 32768

def height(lat, lon):
    n = 256 * 2 ** ZOOM
    x = (lon + 180) / 360 * n
    y = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n
    ix, iy, fx, fy = int(x), int(y), x % 1, y % 1
    a = pixel(ix, iy) * (1 - fx) + pixel(ix + 1, iy) * fx
    b = pixel(ix, iy + 1) * (1 - fx) + pixel(ix + 1, iy + 1) * fx
    return a * (1 - fy) + b * fy

base = height(LAT, LON)
radii = [R0 * (R1 / R0) ** (i / (RINGS - 1)) for i in range(RINGS)]
rows = []
for r in radii:
    row = []
    for s in range(STEPS):
        t = math.radians(BEARING + 360 * s / STEPS)
        lat = LAT + r * math.cos(t) / 111195
        lon = LON + r * math.sin(t) / (111195 * math.cos(math.radians(LAT)))
        row.append(round(max(height(lat, lon), 0.0) - base))
    rows.append(row)
out = os.path.join(os.path.dirname(__file__), "..", "assets", "terrain")
os.makedirs(out, exist_ok=True)
json.dump({"radii": [round(r) for r in radii], "steps": STEPS, "base": round(base, 1), "heights": rows},
          open(os.path.join(out, "attica.json"), "w"), separators=(",", ":"))
hi = max((h, i, s) for i, row in enumerate(rows) for s, h in enumerate(row))
print("base", base, "highest", hi, "at", radii[hi[1]], "bearing", (BEARING + hi[2] * 360 / STEPS) % 360, "tiles", len(tiles))
near = [(h, i, s) for i, row in enumerate(rows) if radii[i] < 12000 for s, h in enumerate(row)]
hi = max(near); print("within 12 km", hi, radii[hi[1]], (BEARING + hi[2] * 360 / STEPS) % 360)
