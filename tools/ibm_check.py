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

acc = j["accessors"][j["skins"][0]["inverseBindMatrices"]]
bv = j["bufferViews"][acc["bufferView"]]
start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
count = acc["count"]
print("IBM accessor: count", count, "type", acc["type"], "componentType", acc["componentType"])
for i in range(min(count, 6)):
    m = struct.unpack_from("<16f", bin_chunk, start + i * 64)
    # glTF matrices are column-major: translation is m[12], m[13], m[14]
    print(i, ["%.4f" % v for v in m])
print("...")
for i in range(count - 2, count):
    m = struct.unpack_from("<16f", bin_chunk, start + i * 64)
    print(i, ["%.4f" % v for v in m])
