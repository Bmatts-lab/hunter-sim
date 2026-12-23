import sys, json, struct, numpy as np
T = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; N = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
def load(p):
    b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); return j, b[28 + n:]
def acc(j, d, i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; k = N[a["type"]]; dt = np.dtype(T[a["componentType"]]); o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0)
    if st and st != dt.itemsize * k: return np.stack([np.frombuffer(d, dt, k, o + r * st) for r in range(a["count"])])
    return np.frombuffer(d, dt, a["count"] * k, o).reshape(a["count"], k)
if __name__ == "__main__":
    for p in sys.argv[1:]:
        j, d = load(p); print("==", p.split("/")[-1])
        for nd in j["nodes"]:
            if "mesh" not in nd: continue
            for pr in j["meshes"][nd["mesh"]]["primitives"]:
                P = acc(j, d, pr["attributes"]["POSITION"]); I = acc(j, d, pr["indices"]).ravel(); print(nd["name"], list(pr["attributes"]), "skin", nd.get("skin"), "min", P.min(0).round(2), "max", P.max(0).round(2))
                _, w = np.unique(P.round(4), axis=0, return_inverse=True); w = w.ravel(); par = np.arange(w.max() + 1)
                def f(x):
                    while par[x] != x: par[x] = par[par[x]]; x = par[x]
                    return x
                for t in w[I].reshape(-1, 3):
                    a, b, c = f(t[0]), f(t[1]), f(t[2]); par[b] = a; par[f(c)] = f(a)
                r = np.array([f(x) for x in w]); 
                for c in np.unique(r):
                    q = P[r == c]; print("   part", len(q), q.min(0).round(1), q.max(0).round(1))
