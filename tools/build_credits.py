"""Writes ASSET_MANIFEST.json, ASSET_CATALOG.csv and ATTRIBUTIONS.md.

Usage: python3 -I tools/build_credits.py <folder with Poly Haven's ph_{models,textures,hdris}.json>
Run from the project root. "integrated" means a script or shader names the asset.
"""
import csv, glob, json, os, struct, sys

PH = {k: json.load(open(f"{sys.argv[1]}/ph_{k}.json")) for k in ("models", "textures", "hdris")}
CODE = "".join(open(f, encoding="utf8").read() for f in glob.glob("scripts/**/*.gd", recursive=True) + glob.glob("shaders/*"))
CC0 = ("CC0-1.0", "https://creativecommons.org/publicdomain/zero/1.0/")
CLASSICAL = {"helmet", "amphora", "kore", "athena", "parthenos"}
rows = []


def triangles(path):
    with open(path, "rb") as f:
        f.read(12)
        n = struct.unpack("<II", f.read(8))[0]
        j = json.loads(f.read(n))
    return sum(j["accessors"][p["indices"]]["count"] // 3 for m in j["meshes"] for p in m["primitives"] if "indices" in p)


def add(id, name, category, creator, source, path, lic=CC0, download="", note="", period="", confidence="", tris=None, res="", rigged=False, code=None, status=None, attribution=False):
    rows.append(dict(
        id=id, name=name, category=category, creator=creator, source_url=source, download_url=download or source,
        license=lic[0], license_url=lic[1], commercial_use=True, redistribution=True,
        attribution_required=attribution, attribution_text=f"{name} by {creator}, {lic[0]}",
        historical_period=period, historical_confidence=confidence, triangles=tris, texture_resolution=res,
        rigged=rigged, animated=rigged, lod_available=bool(path and path.endswith(".glb")), optimized=bool(path),
        local_path=path, notes=note, status=status or ("integrated" if (code or id) in CODE else "optimized")))  # "optimized": converted but not placed, kept out of git


def haven(kind, id):
    m = PH[kind][id]
    return m["name"], ", ".join(m["authors"]), f"https://polyhaven.com/a/{id}"


MUSEUM = {
    "helmet": ("Corinthian Helm, 2024.63", "Cleveland Museum of Art", "https://www.clevelandart.org/art/2024.63", "https://3d.clevelandart.org/2024.63/mobile/2024.63.glb", "c. 625-550 BCE", "Real object, but older than 430 BCE; stands in for a later helmet"),
    "amphora": ("Neck Amphora, 1970.16", "Cleveland Museum of Art", "https://www.clevelandart.org/art/1970.16", "https://3d.clevelandart.org/1970.16/mobile/1970.16.glb", "515-510 BCE", "Real Attic object, about 80 years older than the scene"),
    "kore": ("Kore dressed in chiton and cape, KAS1800", "SMK - National Gallery of Denmark", "https://open.smk.dk/en/artwork/image/KAS1800", "", "ancient statue type, scanned cast", "Placement in the scene is invented"),
    "athena": ("Athena Giustiniani, KAS255", "SMK - National Gallery of Denmark", "https://open.smk.dk/en/artwork/image/KAS255", "", "ancient statue type, scanned cast", "Placement in the scene is invented"),
    "parthenos": ("From the statue of Athena Parthenos, KAS2272", "SMK - National Gallery of Denmark", "https://open.smk.dk/en/artwork/image/KAS2272", "", "ancient statue type, scanned cast", "Placement in the scene is invented"),
}
for path in sorted(glob.glob("assets/models/*.glb")):
    id = os.path.basename(path)[:-4]
    if id in MUSEUM:
        name, who, src, dl, period, conf = MUSEUM[id]
        add(id, name, "museum scan", who, src, path, download=dl, tris=triangles(path), period=period, confidence=conf)
    else:
        name, who, src = haven("models", id)
        add(id, name, "model", who, src, path, tris=triangles(path), res="1K")
for path in sorted(glob.glob("assets/textures/*_diff.jpg")):
    id = os.path.basename(path)[:-9]
    name, who, src = haven("textures", id)
    add(id, name, "surface", who, src, path.replace("_diff", "_{diff,nor,arm}"), res="1K")
for path in sorted(glob.glob("assets/sky/*.hdr")):
    id = os.path.basename(path)[:-4]
    name, who, src = haven("hdris", id)
    add(id, name, "sky", who, src, path)

MIT = ("MIT", "https://github.com/microsoft/Microsoft-Rocketbox/blob/master/LICENSE.md")
for path in sorted(glob.glob("assets/people/*.glb")):
    id = os.path.basename(path)[:-4]
    ancient = id.startswith("c_")
    add(id, f"Rocketbox avatar ({id})", "character", "Microsoft Rocketbox", "https://github.com/microsoft/Microsoft-Rocketbox", path, lic=MIT,
        tris=triangles(path), rigged=True, attribution=True, period="430 BCE" if ancient else "present day",
        confidence="Reconstruction: original garments over a modern body scan" if ancient else "",
        note="Source avatars and clips: PEOPLE in tools/build_people.py" + ("; helmet from Cleveland 2024.63" if id == "c_hoplite" else ""))

SOUND = [
    ("market_athens", 514624, "Athens market", "AlbertinaVonStade"), ("swifts", 824579, "Swifts, Corfu", "TicAshfield"),
    ("cicadas", 536656, "Cicadas", "ninzel"), ("doves", 271038, "Cooing doves", "FairhavenCollection"),
    ("pigeons", 466480, "Pigeons", "himura.kazuto"), ("torch", 848457, "Torch", "lfyaudio"), ("lyre", 191883, "Lyre", "Hedmarking"),
    ("stonemason", 812116, "Stonemason", "achats57"), ("church_bells", 802078, "Distant church bells", "TuneSeeker"),
    ("wings", 689998, "Pigeon flies away", "Kinoton"), ("cat", 756236, "Cat meow", "Vrymaa"),
    ("step_stone", 784301, "Footsteps on stone", "SecureSubset"), ("step_earth", 836025, "Steps on dirt", "HarmonicMess"),
]
for id, num, name, who in SOUND:
    path = sorted(p for p in glob.glob(f"assets/audio/{id}*") if not p.endswith(".import"))[0].replace("_0.", "_*.")
    add(id, name, "sound", who, f"https://freesound.org/s/{num}/", path, note="Cut from Freesound's public high-quality MP3 preview; the original file needs a login")

add("attica", "Terrain around Athens", "terrain", "Terrain Tiles on AWS (Mapzen / Tilezen)", "https://registry.opendata.aws/terrain-tiles/", "assets/terrain/attica.json",
    lic=("Open data, attribution required", "https://github.com/tilezen/joerd/blob/master/docs/attribution.md"),
    download="https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png", attribution=True, period="present-day relief, used for both eras")

BY = ("CC-BY-4.0", "https://creativecommons.org/licenses/by/4.0/")
SKETCHFAB = [
    ("Parthenon", "Ferrasary", 60032, "e27dad7b10974f67b21a73d22d4b759e"), ("Parthenon", "Nick G. Gizelis", 450305, "d5cc54ccd57a4bdeb3c164a96c677b59"),
    ("Agora", "ggblockster", 5352, "faf5153bf603419db132818745384177"), ("Kleroterion", "Arqueomodel3D", 1650000, "824d7613deac42e48a79b75f4dd7f3e1"),
    ("Ancient Ruins Diorama", "gab.mdx", 2053395, "822918c9a5ca4844b85988b120798007"), ("Hoplite", "Casey DeDore", 59194, "62d5291dd0454cb28a29a37056a59013"),
    ("Hoplite", "Ded Makar", 680556, "66c1b2396cc646ec9d0caa7ba4691b56"), ("Hoplite", "tolnaydavid", 404122, "bccbd407bf0e4b0495b352124e222300"),
    ("Spartan shield", "Ferocious Industries", 1102, "03b51fb57d4747deb71ca22f14971dfb"), ("Olive tree", "Apostolos Vainopoulos", 1063243, "692084cb940c43f699e19f057ca0d359"),
]
for name, who, tris, uid in SKETCHFAB:
    add("sketchfab_" + uid[:8], name, "model", who, f"https://sketchfab.com/3d-models/{uid}", "", lic=BY, tris=tris, attribution=True, status="verified",
        note="Not downloaded: Sketchfab requires a login")

json.dump(rows, open("ASSET_MANIFEST.json", "w", encoding="utf8"), indent=1, ensure_ascii=False)
with open("ASSET_CATALOG.csv", "w", newline="", encoding="utf8") as f:
    w = csv.DictWriter(f, rows[0])
    w.writeheader()
    w.writerows(rows)

out = ["# Attributions", "", "Generated by `tools/build_credits.py`; the full record is `ASSET_MANIFEST.json`.",
       "Everything here was resized, simplified, cut or re-dressed for this project.", "",
       "## Notices that must stay with the project", "",
       "- **Characters and motion clips:** Microsoft Rocketbox, Copyright (c) 2020 Microsoft, MIT. Full text in `licenses/ROCKETBOX_MIT.txt`.",
       "- **Terrain:** Terrain Tiles by Mapzen / Tilezen, hosted on AWS. Europe terrain data produced using",
       "  Copernicus data and information funded by the European Union - EU-DEM layers; global ETOPO1 terrain data U.S. National",
       "  Oceanic and Atmospheric Administration; global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey.",
       "  Full source list: https://github.com/tilezen/joerd/blob/master/docs/attribution.md", "",
       "Everything below is CC0. Credit is not required; it is given with thanks."]
for title, cats in [("Museum scans", ["museum scan"]), ("Models (Poly Haven)", ["model"]), ("Surfaces (Poly Haven)", ["surface"]), ("Skies (Poly Haven)", ["sky"]), ("Field recordings (Freesound)", ["sound"])]:
    out += ["", f"## {title}", ""]
    if cats == ["sound"]:
        out += ["Cut from Freesound's public MP3 previews, because the original files need a login.", ""]
    out += [f"- [{r['name']}]({r['source_url']}), {r['creator']}" for r in rows if r["category"] in cats and r["local_path"]]
open("ATTRIBUTIONS.md", "w", encoding="utf8").write("\n".join(out) + "\n")

for s in ("integrated", "optimized", "verified"):
    print(s, [r["id"] for r in rows if r["status"] == s] if s != "integrated" else sum(r["status"] == s for r in rows))
big = [(r["id"], r["triangles"]) for r in rows if r["local_path"] and (r["triangles"] or 0) > 30000]
print("over 30k tris", big)
