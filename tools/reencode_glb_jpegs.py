"""Re-encodes the JPEGs embedded in GLB files, in place.

Blender passes some source JPEGs through untouched, and Godot's decoder
rejects those with harmless stream warnings. A clean re-encode loads.
Usage: python3 reencode_glb_jpegs.py file.glb ...
"""
import io, json, struct, sys
from PIL import Image

for path in sys.argv[1:]:
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + n])
    blob = data[28 + n:]
    images = {im["bufferView"]: im for im in doc.get("images", [])}
    out = bytearray()
    for i, view in enumerate(doc["bufferViews"]):
        start = view.get("byteOffset", 0)
        chunk = blob[start:start + view["byteLength"]]
        if i in images and images[i]["mimeType"] == "image/jpeg":
            buf = io.BytesIO()
            Image.open(io.BytesIO(chunk)).convert("RGB").save(buf, "JPEG", quality=92, subsampling=0)
            chunk = buf.getvalue()
        out += b"\0" * (-len(out) % 4)
        view["byteOffset"], view["byteLength"] = len(out), len(chunk)
        out += chunk
    out += b"\0" * (-len(out) % 4)
    doc["buffers"][0]["byteLength"] = len(out)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text)
        f.write(struct.pack("<I4s", len(out), b"BIN\0") + out)
    print(path, len(data), "->", 28 + len(text) + len(out))
