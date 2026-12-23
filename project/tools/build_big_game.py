"""Moose, pronghorn and bighorn for the game, from WildMesh 3D's models on Sketchfab (CC BY 4.0, see CREDITS.md).
Keeps the skeleton, the clips and the shape. Changes: the painted cel-shading steps are smoothed away and strands of hair laid
over them along the strokes of the paint; natural coat colours; the pronghorn's horns become a part of their own, so that a doe
has small ones; a bighorn ewe gets short horns; horns and antlers turn about their base, so the game can size them.
Usage: python -I build_big_game.py <folder with the three downloaded .glb files> <project/assets/sketchfab>"""
import sys, json, struct, io, glob
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

T = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; N = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
rng = np.random.default_rng(7)

class Glb:
    def __init__(s, p):
        b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; s.j = json.loads(b[20:20 + n]); d = b[28 + n:]; s.blobs = []
        for v in s.j["bufferViews"]: o = v.get("byteOffset", 0); s.blobs.append(d[o:o + v["byteLength"]])
    def acc(s, i):
        a = s.j["accessors"][i]; v = s.j["bufferViews"][a["bufferView"]]; k = N[a["type"]]; dt = np.dtype(T[a["componentType"]]); o = a.get("byteOffset", 0); st = v.get("byteStride", 0) or dt.itemsize * k
        raw = np.frombuffer(s.blobs[a["bufferView"]], "u1"); idx = o + np.arange(a["count"])[:, None] * st + np.arange(dt.itemsize * k)[None]
        return raw[idx].copy().view(dt).reshape(a["count"], k)
    def add(s, arr, kind, comp, target):
        arr = np.ascontiguousarray(arr.astype(T[comp])); s.blobs.append(arr.tobytes()); s.j["bufferViews"].append({"buffer": 0, "byteLength": arr.nbytes, "target": target})
        a = {"bufferView": len(s.blobs) - 1, "componentType": comp, "count": len(arr), "type": kind}
        if kind == "VEC3": a["min"] = [float(x) for x in arr.min(0)]; a["max"] = [float(x) for x in arr.max(0)]
        s.j["accessors"].append(a); return len(s.j["accessors"]) - 1
    def node(s, name): return next(n for n in s.j["nodes"] if n.get("name") == name)
    def prim(s, node): return s.j["meshes"][node["mesh"]]["primitives"][0]
    def image(s, mat):
        m = s.j["materials"][mat]; t = m["extensions"]["KHR_materials_pbrSpecularGlossiness"]["diffuseTexture"]["index"]; return s.j["textures"][t]["source"]
    def get_image(s, i): return Image.open(io.BytesIO(s.blobs[s.j["images"][i]["bufferView"]])).convert("RGB")
    def set_image(s, i, im):
        b = io.BytesIO(); im.save(b, "JPEG", quality=91, subsampling=0); s.blobs[s.j["images"][i]["bufferView"]] = b.getvalue(); s.j["images"][i]["mimeType"] = "image/jpeg"
    def save(s, p):
        o = 0; out = b""; parts = []
        for v, b in zip(s.j["bufferViews"], s.blobs):
            v["byteOffset"] = o; v["byteLength"] = len(b); pad = -len(b) % 4; parts.append(b + b"\0" * pad); o += len(b) + pad
        out = b"".join(parts); s.j["buffers"] = [{"byteLength": len(out)}]; js = json.dumps(s.j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
        open(p, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(out)) + struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(out), b"BIN\0") + out)

# ------------------------------------------------------------ coats
def uv_mask(size, uv, tri):
    im = Image.new("L", (size, size)); d = ImageDraw.Draw(im); p = uv * size
    for t in tri: d.polygon([tuple(p[k]) for k in t], fill=255)
    return np.asarray(im) > 0
def blur(x, m, s):
    w = nd.gaussian_filter(m, s) + 1e-5
    return np.stack([nd.gaussian_filter(x[..., c] * m, s) / w for c in range(x.shape[-1])], -1) if x.ndim == 3 else nd.gaussian_filter(x * m, s) / w
def smooth(img, m, s, sr, bins=14):
    """Blurs across the small steps between flat patches, not across real edges (an eye, a white rump)."""
    g = blur(img.mean(-1), m, 2.0); out = np.zeros_like(img); tot = np.zeros(g.shape, "f4")
    for c in np.linspace(g[m > 0].min(), g[m > 0].max(), bins):
        w = np.exp(-((g - c) / sr) ** 2) * m; b = nd.gaussian_filter(w, s) + 1e-5; k = np.exp(-((g - c) / (sr * 0.6)) ** 2)
        for ch in range(3): out[..., ch] += k * nd.gaussian_filter(img[..., ch] * w, s) / b
        tot += k
    return out / tot[..., None]
def strands(lum, m, length, grain):
    """Noise drawn out along the strokes of the paint."""
    gy, gx = np.gradient(blur(lum, m, 3.0)); inner = nd.binary_erosion(m > 0, iterations=9)
    xx, yy, xy = [nd.gaussian_filter(np.where(inner, a, 0.0), 26) for a in (gx * gx, gy * gy, gx * gy)]
    th = 0.5 * np.arctan2(2 * xy, xx - yy) + np.pi / 2; vx, vy = np.cos(th).astype("f4"), np.sin(th).astype("f4")
    h, w = lum.shape; noise = nd.gaussian_filter(rng.standard_normal((h, w)).astype("f4"), grain); acc = noise.copy(); Y, X = np.mgrid[0:h, 0:w].astype("f4")
    for sg in (1.0, -1.0):
        x, y, px, py = X.copy(), Y.copy(), vx * sg, vy * sg
        for i in range(length):
            x += px; y += py; ix, iy = np.clip(x, 0, w - 1).astype("i4"), np.clip(y, 0, h - 1).astype("i4"); acc += noise[iy, ix] * (1 - i / length)
            nx, ny = vx[iy, ix], vy[iy, ix]; f = np.where(nx * px + ny * py < 0, -1.0, 1.0).astype("f4"); px, py = nx * f, ny * f
    acc -= nd.gaussian_filter(acc, 12); return np.clip(acc / acc[m > 0].std(), -2.6, 2.6)
def ramp(l, stops):
    x = [s[0] for s in stops]; return np.stack([np.interp(l, x, [s[1][c] for s in stops]) for c in range(3)], -1).astype("f4")
def coat(im, uv, tri, stops, keep, hair=0.12, s=14, size=2048):
    im = im.resize((size, size), Image.LANCZOS); a = np.asarray(im).astype("f4") / 255; m = uv_mask(size, uv, tri).astype("f4")
    flat = smooth(a, m, s, 0.12); flat = flat * 0.8 + blur(a, m, 1.6) * 0.2; l = flat.mean(-1)
    sat = (flat.max(-1) - flat.min(-1)) / (flat.max(-1) + 1e-3); red = np.clip((flat[..., 0] - 2.0 * flat[..., 1]) * 8, 0, 1) * np.clip((flat[..., 2] - 0.85 * flat[..., 1]) * 20, 0, 1)          # the inside of the mouth
    out = ramp(l, stops) if stops else flat
    k = np.clip(keep(l, sat, red), 0, 1)[..., None]; k = blur(k, m, 2.0); out = out * (1 - k) + flat * k
    n = strands(a.mean(-1), m, 13, 0.8) * 0.7 + strands(a.mean(-1), m, 26, 1.9) * 0.5
    out = np.clip(out * (1 + hair * n[..., None] * (1.0 - 0.65 * np.clip(out.mean(-1) / 0.8, 0, 1))[..., None]), 0, 1)
    near = nd.distance_transform_edt(m < 0.5, return_distances=False, return_indices=True); out = out[near[0], near[1]]          # no dark seams
    return Image.fromarray((out * 255 + 0.5).astype("u1"))

# ------------------------------------------------------------ horns
def new_mesh(g, like, name, P, NRM, UV, tri, extra, parent, matrix=None, skin=None):
    at = {"POSITION": g.add(P, "VEC3", 5126, 34962), "NORMAL": g.add(NRM, "VEC3", 5126, 34962), "TEXCOORD_0": g.add(UV, "VEC2", 5126, 34962)}
    if extra: at["JOINTS_0"] = g.add(extra[0], "VEC4", 5123, 34962); at["WEIGHTS_0"] = g.add(extra[1], "VEC4", 5126, 34962)
    g.j["meshes"].append({"name": name, "primitives": [{"attributes": at, "indices": g.add(tri.reshape(-1, 1), "SCALAR", 5125, 34963), "material": g.prim(like)["material"], "mode": 4}]})
    n = {"name": name, "mesh": len(g.j["meshes"]) - 1}
    if matrix is not None: n["matrix"] = matrix
    if skin is not None: n["skin"] = skin
    g.j["nodes"].append(n); parent["children"].append(len(g.j["nodes"]) - 1)
def parent_of(g, node):
    i = g.j["nodes"].index(node); return next(n for n in g.j["nodes"] if i in n.get("children", []))
def normals(P, tri):
    n = np.zeros_like(P); f = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
    for k in range(3): np.add.at(n, tri[:, k], f)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)
def weld(P): return np.unique(P.round(5), axis=0, return_inverse=True)[1].ravel()
def rim(P, tri):
    """The open edge of each side's horn: where it sits on the skull."""
    w = weld(P); e = np.sort(np.concatenate([w[tri[:, [0, 1]]], w[tri[:, [1, 2]]], w[tri[:, [2, 0]]]]), 1); u, c = np.unique(e, axis=0, return_counts=True)
    return np.isin(w, np.unique(u[c == 1]))
def mat_of(n): return np.array(n.get("matrix", np.eye(4).ravel().tolist()), "f8").reshape(4, 4).T
def recentre(g, node):
    """Its origin goes to the middle between the two bases."""
    p = g.prim(node); P = g.acc(p["attributes"]["POSITION"]); tri = g.acc(p["indices"]).reshape(-1, 3); r = rim(P, tri)
    if not r.any(): r = np.abs(P[:, 0]) < np.sort(np.abs(P[:, 0]))[24]          # a closed one: the end nearest the middle of the head
    base = [P[r & (P[:, 0] * sx > 0)] for sx in (1, -1)]; print("  base verts", [len(b) for b in base], [b.mean(0).round(3).tolist() if len(b) else None for b in base], "box", P.min(0).round(3), P.max(0).round(3))
    piv = (base[0].mean(0) + base[1].mean(0)) / 2; p["attributes"]["POSITION"] = g.add(P - piv, "VEC3", 5126, 34962)
    M = mat_of(node); M[:3, 3] += M[:3, :3] @ piv; node["matrix"] = M.T.ravel().tolist(); return P - piv, tri, [b - piv for b in base]

def uvtri(g, node): p = g.prim(node); return g.acc(p["attributes"]["TEXCOORD_0"]).astype("f4"), g.acc(p["indices"]).reshape(-1, 3).astype("i8")
def recoat(g, node, stops, keep, **kw):
    uv, tri = uvtri(g, node); i = g.image(g.prim(node)["material"]); g.set_image(i, coat(g.get_image(i), uv % 1.0, tri, stops, keep, **kw))

def moose(src, dst):
    g = Glb(src); print("moose")
    brown = [(0.0, (0.05, 0.04, 0.034)), (0.1, (0.125, 0.1, 0.082)), (0.2, (0.17, 0.13, 0.1)), (0.32, (0.21, 0.155, 0.115)), (0.47, (0.31, 0.232, 0.17)), (0.65, (0.44, 0.355, 0.28))]
    recoat(g, g.node("Object_8"), brown, lambda l, s, r: r); recoat(g, g.node("Object_9"), brown, lambda l, s, r: r)
    h = g.node("Chifre_Moose_Moose_Chifre_0")
    recoat(g, h, [(0.2, (0.2, 0.145, 0.095)), (0.36, (0.4, 0.31, 0.21)), (0.5, (0.6, 0.49, 0.36)), (0.7, (0.78, 0.69, 0.55))], lambda l, s, r: 0 * l, hair=0.07, size=1024, s=5)
    recentre(g, h); h["name"] = "HornM"; g.save(dst)

def bighorn(src, dst):
    g = Glb(src); print("bighorn")
    fur = [(0.0, (0.03, 0.025, 0.02)), (0.16, (0.13, 0.095, 0.07)), (0.3, (0.27, 0.205, 0.15)), (0.45, (0.44, 0.355, 0.27)), (0.62, (0.6, 0.52, 0.43)), (0.75, (0.8, 0.76, 0.7)), (1.0, (0.95, 0.93, 0.9))]
    recoat(g, g.node("Object_8"), fur, lambda l, s, r: r); recoat(g, g.node("Object_9"), fur, lambda l, s, r: r)
    h = g.node("Horn_Material_1_0"); recoat(g, h, None, lambda l, s, r: 0 * l, hair=0.12, size=1024, s=4)
    P, tri, base = recentre(g, h); h["name"] = "HornM"; par = parent_of(g, h)
    up, fwd = np.array([0, 0, 1.0]), np.array([0, -1.0, 0])          # in the horn's own space
    V, F, U = [], [], []; UV = uvtri(g, h)[0]; mid = UV[np.linalg.norm(UV - np.array([0.35, 0.75]), axis=1).argmin()]
    for sx, b in zip((1, -1), base):
        c = b.mean(0); side = np.array([1.0, 0, 0]) * np.sign(c[0]); size = np.linalg.norm(P.max(0) - P.min(0)); o = len(V); K, S = 14, 10
        path = [c - up * size * 0.02 + (up * np.sin(t * 1.25) * 0.34 - fwd * (1 - np.cos(t * 1.25)) * 0.36 + side * t * 0.13) * size * 0.8 for t in np.linspace(0, 1, K)]
        for k in range(K):
            d = path[min(k + 1, K - 1)] - path[max(k - 1, 0)]; d /= np.linalg.norm(d); a1 = np.cross(d, side); a1 /= np.linalg.norm(a1); a2 = np.cross(d, a1); r = size * (0.052 * (1 - k / (K - 1)) ** 0.7 + 0.004) * (1 + 0.05 * (k % 2))
            for q in range(S): V.append(path[k] + (a1 * np.cos(q * 2 * np.pi / S) * 1.15 + a2 * np.sin(q * 2 * np.pi / S) * 0.8) * r); U.append(mid + np.array([(q % 5) * 0.012, k * 0.012]))
        for k in range(K - 1):
            for q in range(S): i0, i1, i2, i3 = o + k * S + q, o + k * S + (q + 1) % S, o + (k + 1) * S + q, o + (k + 1) * S + (q + 1) % S; F += [[i0, i1, i2], [i1, i3, i2]]
    V, F = np.array(V, "f4"), np.array(F, "i8"); nr = normals(V, F)
    ctr = np.concatenate([np.repeat(V[o:o + 140].reshape(14, 10, 3).mean(1), 10, 0) for o in (0, 140)])
    if ((V - ctr) * nr).sum() < 0: F = F[:, ::-1]; nr = -nr
    new_mesh(g, h, "HornF", V, nr, np.array(U, "f4"), F, None, par, h["matrix"]); g.save(dst)

def pronghorn(src, dst):
    g = Glb(src); print("pronghorn")
    tan = [(0.0, (0.03, 0.025, 0.02)), (0.12, (0.1, 0.075, 0.055)), (0.27, (0.37, 0.255, 0.165)), (0.42, (0.55, 0.405, 0.27)), (0.6, (0.72, 0.58, 0.43)), (0.75, (0.86, 0.81, 0.74)), (1.0, (0.97, 0.95, 0.92))]
    recoat(g, g.node("Object_8"), tan, lambda l, s, r: r); h = g.node("Object_10")
    recoat(g, h, tan, lambda l, s, r: np.maximum(r, (l < 0.2) * 0.7))
    p = g.prim(h); at = p["attributes"]; P = g.acc(at["POSITION"]); uv, tri = uvtri(g, h); J, Wt = g.acc(at["JOINTS_0"]), g.acc(at["WEIGHTS_0"]).astype("f4")
    # the horns are an island of their own on the texture
    par = np.arange(len(P))
    def root(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    key = np.unique(np.concatenate([P.round(5), uv.round(5)], 1), axis=0, return_inverse=True)[1].ravel(); first = {}
    for i, k in enumerate(key): par[root(i)] = root(first.setdefault(k, i))
    for a, b, c in tri: par[root(b)] = root(a); par[root(c)] = root(a)
    r = np.array([root(i) for i in range(len(P))]); horn = np.zeros(len(P), bool)
    for c in np.unique(r):
        q = r == c; print("  island", q.sum(), "uv", uv[q].min(0).round(2), uv[q].max(0).round(2), "y", P[q][:, 1].min().round(2), P[q][:, 1].max().round(2))
        if P[q][:, 1].max() > 1.45: horn |= q
    ht = horn[tri].all(1); print("  horn faces", ht.sum(), "of", len(tri))
    p["indices"] = g.add(tri[~ht].reshape(-1, 1), "SCALAR", 5125, 34963)
    used = np.unique(tri[ht]); new = np.full(len(P), -1); new[used] = np.arange(len(used)); F = new[tri[ht]]; V = P[used]; nr = g.acc(at["NORMAL"])[used]; node = parent_of(g, h)
    new_mesh(g, h, "HornM", V, nr, uv[used], F, (J[used], Wt[used]), node, None, h["skin"])
    small = V.copy(); rimv = rim(V, F)
    for sx in (1, -1):
        q = V[:, 0] * sx > 0; c = V[q & rimv].mean(0); print("  horn base", c.round(3), "tip", V[q][:, 1].max().round(3)); small[q] = np.where(rimv[q][:, None], V[q], c + (V[q] - c) * np.array([0.45, 0.28, 0.45]))
    new_mesh(g, h, "HornF", small, normals(small, F), uv[used], F, (J[used], Wt[used]), node, None, h["skin"]); g.save(dst)

if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]; only = sys.argv[3:]
    for f in (moose, bighorn, pronghorn):
        if not only or f.__name__ in only: f(glob.glob("%s/%s_*.glb" % (src, f.__name__))[0], "%s/%s.glb" % (dst, f.__name__))
