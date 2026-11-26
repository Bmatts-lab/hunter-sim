"""Pack terrain textures for Terrain3D: albedo+height and normal+roughness, saved as lossy WebP (small download)."""
import os, sys
import numpy as np
from PIL import Image

ROOT = sys.argv[1]
OUT = os.path.join(ROOT, "project", "assets", "terrain", "tex")
OLD = os.path.join(ROOT, "src_textures", "old_packed_sources")
if not os.path.isdir(OLD): OLD = os.path.join(ROOT, "src_textures")
NEW = os.path.join(ROOT, "src_textures")
S = 2048
# slot -> (folder, name, brightness)
SLOTS = [(OLD, "forest_ground_04", 1.0), (OLD, "rock_face", 1.0), (OLD, "forest_leaves_02", 1.0), (NEW, "forrest_ground_01", 1.0), (NEW, "coast_sand_01", 1.15),
         (NEW, "ganges_river_pebbles", 1.0), (NEW, "rocky_trail", 1.0), (NEW, "snow_02", 1.0), (NEW, "brown_mud_leaves_01", 0.9), (NEW, "leafy_grass", 1.0)]

def load(folder, name, kind, mode):
    for ext in ("jpg", "png"):
        p = os.path.join(folder, name, f"{name}_{kind}.{ext}")
        if os.path.exists(p):
            im = Image.open(p)
            if im.mode in ("I;16", "I"):
                a = np.asarray(im).astype(np.float32); a = a / max(a.max(), 1.0) * 255.0
                im = Image.fromarray(a.astype(np.uint8))
            im = im.convert(mode)
            if im.size != (S, S): im = im.resize((S, S), Image.LANCZOS)
            return im
    return None

os.makedirs(OUT, exist_ok=True)
for i, (folder, name, gain) in enumerate(SLOTS):
    alb = load(folder, name, "albedo", "RGB"); nrm = load(folder, name, "normal", "RGB")
    rgh = load(folder, name, "rough", "L"); hgt = load(folder, name, "height", "L")
    if hgt is None: hgt = Image.new("L", (S, S), 128)
    al = np.asarray(alb).astype(np.float32)
    if name == "rock_face":      # brown cliff rock -> neutral grey granite
        g = al.mean(2, keepdims=True); al = g * 0.7 + al * 0.3; al *= 1.12
    if name == "brown_mud_leaves_01":
        g = al.mean(2, keepdims=True); al = g * 0.45 + al * 0.55
    al = np.clip(al * gain, 0, 255).astype(np.uint8)
    a = np.dstack([al, np.asarray(hgt)])
    n = np.dstack([np.asarray(nrm), np.asarray(rgh)])
    for arr, suffix in ((a, "albedo_height"), (n, "normal_rough")):
        path = os.path.join(OUT, f"t{i}_{suffix}.webp")
        Image.fromarray(arr, "RGBA").save(path, "WEBP", quality=90, method=4, exact=True)
        with open(path + ".import", "w") as f: f.write('[remap]\n\nimporter="keep"\n')
    print(i, name, "mean albedo", np.asarray(alb).reshape(-1, 3).mean(0).round(0), flush=True)
print("total MB", round(sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) / 1e6, 1))
