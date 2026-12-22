import json, struct, sys

path = sys.argv[1] if len(sys.argv) > 1 else "assets/characters/raad_rigged_v1.glb"
b = open(path, "rb").read()
_, _, length = struct.unpack("<III", b[:12])
off = 12
chunks = []
while off < length:
    clen, ctype = struct.unpack("<II", b[off:off + 8])
    off += 8
    chunks.append((ctype, b[off:off + clen]))
    off += clen
j = json.loads(chunks[0][1].decode("utf-8"))

print("images", [(i.get("name"), i.get("mimeType")) for i in j.get("images", [])])
print("textures", len(j.get("textures", [])))
for mi, m in enumerate(j["meshes"]):
    print("mesh", mi, m.get("name"))
    for pi, p in enumerate(m["primitives"]):
        mat = p.get("material")
        matname = j["materials"][mat].get("name") if mat is not None else None
        print("   prim", pi, "mat", matname, "attrs", list(p["attributes"].keys()))
for m in j["materials"]:
    pbr = m.get("pbrMetallicRoughness", {})
    print("MAT", m.get("name"), "baseColor", pbr.get("baseColorFactor"), "tex", pbr.get("baseColorTexture"))
