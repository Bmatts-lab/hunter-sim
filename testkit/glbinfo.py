import sys, json, struct
for p in sys.argv[1:]:
    b = open(p, "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n])
    print("==", p.split("/")[-1], len(b), j["asset"].get("extras", {}))
    print(" nodes", len(j["nodes"]), [x.get("name") for x in j["nodes"]][:12])
    print(" meshes", [(m.get("name"), [pr.get("material") for pr in m["primitives"]], [j["accessors"][pr["attributes"]["POSITION"]]["count"] for pr in m["primitives"]]) for m in j["meshes"]])
    print(" mats", [(m.get("name"), list(m.get("pbrMetallicRoughness", {}).keys()), list(m.keys())) for m in j["materials"]])
    print(" imgs", [(i.get("name"), i.get("mimeType"), j["bufferViews"][i["bufferView"]]["byteLength"]) for i in j.get("images", [])])
    print(" joints", [j["nodes"][k].get("name") for k in j["skins"][0]["joints"]])
    print(" anims", len(j.get("animations", [])), [a.get("name") for a in j.get("animations", [])])
