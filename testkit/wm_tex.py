import sys, json, struct, io
from PIL import Image
for p in sys.argv[2:]:
    b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); o = 28 + n
    name = p.replace("\\", "/").split("/")[-1].split("_")[0].split(".")[0]
    for m in j["materials"]: print(name, m["name"], json.dumps(m)[:420])
    for i, im in enumerate(j["images"]):
        v = j["bufferViews"][im["bufferView"]]; a = v.get("byteOffset", 0)
        x = Image.open(io.BytesIO(b[o + a:o + a + v["byteLength"]])); print(name, i, x.size, x.mode); x.convert("RGB").save("%s/tex_%s_%d.png" % (sys.argv[1], name, i))
