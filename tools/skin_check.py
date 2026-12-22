import json, struct, sys

path = sys.argv[1]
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
bin_chunk = chunks[1][1] if len(chunks) > 1 else b""

print("skins:", json.dumps(j.get("skins", []))[:400])
print("scene nodes:", j.get("scenes"))
for i, n in enumerate(j["nodes"]):
    print(i, n.get("name"), "mesh" if "mesh" in n else "", "skin" if "skin" in n else "",
          n.get("translation"), n.get("rotation"), n.get("scale"), "children", n.get("children"))

def read_accessor(idx):
    acc = j["accessors"][idx]
    bv = j["bufferViews"][acc["bufferView"]]
    start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    count = acc["count"]
    ctype = acc["componentType"]
    typ = acc["type"]
    comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[typ]
    fmt = {5121: "B", 5123: "H", 5125: "I", 5126: "f"}[ctype]
    size = struct.calcsize("<" + fmt)
    stride = bv.get("byteStride", size * comps)
    out = []
    for k in range(count):
        base = start + k * stride
        out.append(struct.unpack_from("<" + fmt * comps, bin_chunk, base))
    return out, ctype

for mi, m in enumerate(j["meshes"]):
    for pi, p in enumerate(m["primitives"]):
        attrs = p["attributes"]
        print("mesh", mi, "prim", pi, "attrs", attrs)
        if "JOINTS_0" in attrs:
            vals, ct = read_accessor(attrs["JOINTS_0"])
            mx = max(max(v) for v in vals)
            print("  JOINTS_0 count", len(vals), "componentType", ct, "max joint", mx, "sample", vals[:3])
        if "WEIGHTS_0" in attrs:
            vals, ct = read_accessor(attrs["WEIGHTS_0"])
            sums = [sum(v) for v in vals[:200]]
            print("  WEIGHTS_0 componentType", ct, "sum range", min(sums), max(sums), "sample", vals[:2])
