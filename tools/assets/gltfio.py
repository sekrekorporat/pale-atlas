"""Tiny glTF 2.0 reader/writer (numpy only) for the PALE ATLAS asset pipeline. No Blender on the build box."""
import hashlib
import json, os, struct
import numpy as np

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Gltf:
    def __init__(self, path):
        self.dir = os.path.dirname(path)
        if path.endswith(".glb"):
            f = open(path, "rb")
            f.read(12)
            n, _ = struct.unpack("<II", f.read(8))
            self.j = json.loads(f.read(n))
            n2, _ = struct.unpack("<II", f.read(8))
            self.bufs = [f.read(n2)]
        else:
            self.j = json.load(open(path))
            self.bufs = [open(os.path.join(self.dir, b["uri"]), "rb").read() for b in self.j["buffers"]]

    def acc(self, i):
        a = self.j["accessors"][i]
        bv = self.j["bufferViews"][a["bufferView"]]
        dt, nc = CT[a["componentType"]], NC[a["type"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        buf = self.bufs[bv["buffer"]]
        size = np.dtype(dt).itemsize * nc
        if stride and stride != size:
            raw = np.frombuffer(buf, np.uint8, count=stride * (a["count"] - 1) + size, offset=off)
            idx = (np.arange(a["count"])[:, None] * stride + np.arange(size)[None, :]).ravel()
            arr = raw[idx].view(dt)
        else:
            arr = np.frombuffer(buf, dt, count=a["count"] * nc, offset=off)
        arr = arr.reshape(a["count"], nc) if nc > 1 else arr.copy()
        if a.get("normalized"):
            arr = arr.astype(np.float32) / np.iinfo(dt).max
        return np.array(arr)

    def node_index(self, name):
        for i, n in enumerate(self.j["nodes"]):
            if n.get("name") == name:
                return i
        raise KeyError(name)


class Writer:
    """Collects accessors into one .bin and writes <name>.gltf + <name>.bin."""

    def __init__(self):
        self.j = {"asset": {"version": "2.0", "generator": "pale-atlas tools/assets"}, "accessors": [],
                  "bufferViews": [], "buffers": []}
        self.blob = bytearray()

    def add(self, arr, typ, target=None, minmax=False):
        arr = np.ascontiguousarray(arr)
        while len(self.blob) % 4:
            self.blob.append(0)
        bv = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": arr.nbytes}
        if target:
            bv["target"] = target
        self.blob += arr.tobytes()
        self.j["bufferViews"].append(bv)
        comp = {v: k for k, v in CT.items()}[arr.dtype.type]
        a = {"bufferView": len(self.j["bufferViews"]) - 1, "componentType": comp, "count": int(arr.shape[0]), "type": typ}
        if minmax:
            a["min"] = [float(x) for x in np.atleast_1d(arr.min(axis=0))]
            a["max"] = [float(x) for x in np.atleast_1d(arr.max(axis=0))]
        self.j["accessors"].append(a)
        return len(self.j["accessors"]) - 1

    def save(self, path_no_ext):
        name = os.path.basename(path_no_ext)
        self.j["buffers"] = [{"uri": name + ".bin", "byteLength": len(self.blob)}]
        # Godot decides whether to re-import a .gltf from the .gltf file alone. A rebuild that only changes the .bin
        # (new key values, same layout) would keep the stale imported scene, so the .bin's hash goes into the JSON.
        self.j.setdefault("asset", {"version": "2.0"}).setdefault("extras", {})["bin_sha1"] = hashlib.sha1(bytes(self.blob)).hexdigest()
        os.makedirs(os.path.dirname(path_no_ext), exist_ok=True)
        open(path_no_ext + ".bin", "wb").write(bytes(self.blob))
        json.dump(self.j, open(path_no_ext + ".gltf", "w"), separators=(",", ":"))
