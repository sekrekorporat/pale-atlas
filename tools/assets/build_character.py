#!/usr/bin/env python3
"""Build a dressed, game-ready character .gltf from a Quaternius Universal Base Character (CC0).

The free base bodies come in underwear. With no Blender on the build box, clothes are generated here as skinned
"shell" meshes: pick body vertices by bone weights + height, weld, smooth (which also flattens the superhero muscle
definition), push out along the normal, close the open edge with a lip, and delete the skin that is fully covered.
Hair (rigged to the head bone) is merged in. Everything stays on the original 65-bone rig, so the Universal
Animation Library clips play on it.

Usage: build_character.py <recipe.json> <out_dir>      (see tools/assets/recipes/teo.json)
Raw source files live outside git in /work/pale-atlas-assets-src (tools/assets/README.md)."""
import json, os, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gltfio import Gltf, Writer

REGIONS = {
    "torso": ["pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"],
    "neck": ["neck_01"], "head": ["Head"],
    "uarm": ["upperarm_l", "upperarm_r"], "larm": ["lowerarm_l", "lowerarm_r"],
    "thigh": ["thigh_l", "thigh_r"], "calf": ["calf_l", "calf_r"],
    "foot": ["foot_l", "foot_r", "ball_l", "ball_r", "ball_leaf_l", "ball_leaf_r"],
}


def quat_mat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def global_positions(g):
    """name -> world position of every node in the bind pose."""
    nodes = g.j["nodes"]
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i
    cache = {}

    def mat(i):
        if i in cache:
            return cache[i]
        n = nodes[i]
        m = np.eye(4)
        m[:3, :3] = quat_mat(n.get("rotation", [0, 0, 0, 1])) * np.array(n.get("scale", [1, 1, 1]))[None, :]
        m[:3, 3] = n.get("translation", [0, 0, 0])
        if i in parent:
            m = mat(parent[i]) @ m
        cache[i] = m
        return m
    return {n.get("name", str(i)): mat(i)[:3, 3] for i, n in enumerate(nodes)}


def vertex_normals(P, tris):
    n = np.zeros_like(P)
    fn = np.cross(P[tris[:, 1]] - P[tris[:, 0]], P[tris[:, 2]] - P[tris[:, 0]])
    for k in range(3):
        np.add.at(n, tris[:, k], fn)
    l = np.linalg.norm(n, axis=1, keepdims=True)
    return n / np.maximum(l, 1e-12)


def main():
    recipe = json.load(open(sys.argv[1]))
    out_dir = sys.argv[2]
    name = recipe["name"]
    src_root = recipe.get("src_root", "/work/pale-atlas-assets-src")
    g = Gltf(os.path.join(src_root, recipe["body"]))
    skin = g.j["skins"][0]
    jn = [g.j["nodes"][i]["name"] for i in skin["joints"]]
    gp = global_positions(g)

    # --- body primitives by material name
    prims = {}
    for m in g.j["meshes"]:
        for p in m["primitives"]:
            prims[g.j["materials"][p["material"]]["name"]] = p
    body_mat = [k for k in prims if "Superhero" in k or "Regular" in k or "Teen" in k][0]
    bp = prims[body_mat]
    A = bp["attributes"]
    P, N, UV = g.acc(A["POSITION"]).astype(np.float32), g.acc(A["NORMAL"]).astype(np.float32), g.acc(A["TEXCOORD_0"]).astype(np.float32)
    J, W = g.acc(A["JOINTS_0"]).astype(np.uint16), g.acc(A["WEIGHTS_0"]).astype(np.float32)
    T = g.acc(bp["indices"]).astype(np.uint32).reshape(-1, 3)
    W = W / np.maximum(W.sum(axis=1, keepdims=True), 1e-9)

    # --- optional slimming of the hero body (T-pose: arms along X, legs along Y), weighted by bone weights
    sl = recipe.get("slim")
    if sl:
        def wsum(names):
            ids = [jn.index(n) for n in names]
            return sum(np.where(np.isin(J[:, k], ids), W[:, k], 0) for k in range(4))
        wa = wsum(REGIONS["uarm"] + REGIONS["larm"]); wt = wsum(REGIONS["torso"]); wl = wsum(REGIONS["thigh"] + REGIONS["calf"])
        ay, az = gp["upperarm_l"][1], gp["upperarm_l"][2]
        P[:, 1] = ay + (P[:, 1] - ay) * (1 - (1 - sl.get("arm", 1)) * wa)
        P[:, 2] = az + (P[:, 2] - az) * (1 - (1 - sl.get("arm", 1)) * wa)
        P[:, 0] = P[:, 0] * (1 - (1 - sl.get("torso", 1)) * wt)
        tz = gp["spine_02"][2]
        P[:, 2] = tz + (P[:, 2] - tz) * (1 - (1 - sl.get("torso_depth", sl.get("torso", 1))) * wt)
        lx = np.sign(P[:, 0]) * abs(gp["thigh_l"][0]); lz = gp["thigh_l"][2]
        P[:, 0] = lx + (P[:, 0] - lx) * (1 - (1 - sl.get("leg", 1)) * wl)
        P[:, 2] = lz + (P[:, 2] - lz) * (1 - (1 - sl.get("leg", 1)) * wl)

    # --- weld coincident vertices (UV seams) so shells don't crack
    key = np.round(P * 20000).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    wP, wJ, wW, wUV = P[first], J[first], W[first], UV[first]
    wT = inv[T]
    wT = wT[(wT[:, 0] != wT[:, 1]) & (wT[:, 1] != wT[:, 2]) & (wT[:, 0] != wT[:, 2])]
    wN = vertex_normals(wP, wT)
    # make sure normals point outwards (same side as the source normals)
    if (wN * N[first]).sum() < 0:
        wN = -wN
    nv = len(wP)
    reg = {}
    for r, names in REGIONS.items():
        ids = [jn.index(n) for n in names]
        reg[r] = np.zeros(nv, np.float32)
        for k in range(4):
            reg[r] += np.where(np.isin(wJ[:, k], ids), wW[:, k], 0)
    hand_ids = [i for i, n in enumerate(jn) if n.startswith(("hand", "index", "middle", "ring", "pinky", "thumb"))]
    reg["hand"] = np.zeros(nv, np.float32)
    for k in range(4):
        reg["hand"] += np.where(np.isin(wJ[:, k], hand_ids), wW[:, k], 0)
    x, y, z = wP[:, 0], wP[:, 1], wP[:, 2]
    L = {"y_pelvis": gp["pelvis"][1], "y_waist": gp["spine_02"][1], "y_chest": gp["spine_03"][1], "y_neck": gp["neck_01"][1],
         "y_head": gp["Head"][1], "y_knee": gp["calf_l"][1], "y_ankle": gp["foot_l"][1], "x_wrist": abs(gp["hand_l"][0]),
         "x_elbow": abs(gp["lowerarm_l"][0]), "x_shoulder": abs(gp["upperarm_l"][0])}
    print("landmarks", {k: round(float(v), 3) for k, v in L.items()})
    env = dict(reg, x=x, y=y, z=z, ax=np.abs(x), np=np, **L)

    # adjacency (welded)
    nbr = [set() for _ in range(nv)]
    for a, b, c in wT:
        nbr[a].update((b, c)); nbr[b].update((a, c)); nbr[c].update((a, b))

    covered = np.zeros(nv, bool)
    garments = []
    for gd in recipe["garments"]:
        sel = eval(gd["select"], {"__builtins__": {}}, env)
        tri_in = sel[wT].all(axis=1)
        gt = wT[tri_in]
        if len(gt) == 0:
            print("garment", gd["name"], "EMPTY"); continue
        used = np.unique(gt)
        # boundary = vertices on edges that have only one garment triangle
        ecount = {}
        for a, b, c in gt:
            for e in ((a, b), (b, c), (c, a)):
                k2 = (min(e), max(e))
                ecount[k2] = ecount.get(k2, 0) + 1
        bedges = [e for e, n_ in ecount.items() if n_ == 1]
        bverts = np.zeros(nv, bool)
        for a, b in bedges:
            bverts[a] = bverts[b] = True
        inside = np.zeros(nv, bool); inside[used] = True
        # straight hems: boundary vertices near a cut plane are moved onto it
        base = wP.copy()
        best = np.full(nv, 0.07)  # each boundary vertex goes to its nearest cut plane, if within 7 cm
        for axis, expr in gd.get("snap", []):
            val = float(eval(expr, {"__builtins__": {}}, env))
            dist = np.abs(y - val) if axis == "y" else np.abs(np.abs(x) - val)
            m = bverts & (dist < best)
            best[m] = dist[m]
            if axis == "y":
                base[m, 1] = val; base[m, 0] = wP[m, 0]
            else:
                base[m, 0] = np.sign(x[m]) * val; base[m, 1] = wP[m, 1]
        # smooth (boundary fixed)
        Q = base.copy()
        lam = gd.get("lambda", 0.5)
        mov = [v for v in used if not bverts[v]]
        nb_in = {v: [u for u in nbr[v] if inside[u]] for v in mov}
        for _ in range(gd.get("smooth", 4)):
            Q2 = Q.copy()
            for v in mov:
                ns = nb_in[v]
                if ns:
                    Q2[v] = Q[v] + lam * (Q[ns].mean(axis=0) - Q[v])
            Q = Q2
        gN = vertex_normals(Q, gt)
        if (gN[used] * wN[used]).sum() < 0:
            gN = -gN
        off = gd.get("offset", 0.01)
        offs = np.full(nv, off, np.float32)
        if "offset_expr" in gd:
            offs = eval(gd["offset_expr"], {"__builtins__": {}}, env).astype(np.float32)
        Q = Q + gN * offs[:, None]
        # keep a minimum clearance over the original skin near the open edges (ring 0-2); inside, slimming is allowed
        ring = np.full(nv, 99); ring[bverts] = 0
        frontier = [v for v in used if bverts[v]]
        for r_ in (1, 2, 3):
            nxt = []
            for v in frontier:
                for u in nbr[v]:
                    if inside[u] and ring[u] > r_:
                        ring[u] = r_; nxt.append(u)
            frontier = nxt
        clear = np.where(ring <= 3, gd.get("clear", off * 0.8), -gd.get("slim", 0.012))
        d = ((Q - base) * wN).sum(axis=1)
        push = np.maximum(clear - d, 0)
        Q = Q + wN * push[:, None]
        for _ in range(gd.get("post_smooth", 2)):
            Q2 = Q.copy()
            for v in mov:
                ns = nb_in[v]
                if ns:
                    Q2[v] = Q[v] + 0.5 * (Q[ns].mean(axis=0) - Q[v])
            Q = Q2
        gN = vertex_normals(Q, gt)
        if (gN[used] * wN[used]).sum() < 0:
            gN = -gN
        bidx = np.where(bverts & inside)[0]
        Q[bidx] = base[bidx] + wN[bidx] * gd.get("clear", off * 0.8)
        # lip: close the open edge down to the skin
        remap = -np.ones(nv, np.int64); remap[used] = np.arange(len(used))
        GP, GN, GJ, GW, GUV = Q[used], gN[used], wJ[used], wW[used], wUV[used]
        tris = remap[gt]
        bl = np.unique(np.array(bedges).ravel()) if bedges else np.array([], np.int64)
        lip = -np.ones(nv, np.int64); lip[bl] = len(used) + np.arange(len(bl))
        if len(bl):
            GP = np.vstack([GP, base[bl] - wN[bl] * 0.004]); GN = np.vstack([GN, gN[bl]])
            GJ = np.vstack([GJ, wJ[bl]]); GW = np.vstack([GW, wW[bl]]); GUV = np.vstack([GUV, wUV[bl]])
            lt = []
            for a, b in bedges:
                lt.append((remap[a], remap[b], lip[b])); lt.append((remap[a], lip[b], lip[a]))
            tris = np.vstack([tris, np.array(lt)])
        garments.append((gd, GP.astype(np.float32), GN.astype(np.float32), GUV.astype(np.float32), GJ.astype(np.uint16),
                         GW.astype(np.float32), tris.astype(np.uint32)))
        if gd.get("hide_skin", True):
            covered |= inside & ~bverts
        print("garment", gd["name"], "tris", len(tris), "verts", len(GP))

    # --- skin with covered triangles removed
    keep = ~covered[inv[T]].all(axis=1)
    always = recipe.get("keep_skin_expr")
    Tk = T[keep]
    usedb = np.unique(Tk)
    rb = -np.ones(len(P), np.int64); rb[usedb] = np.arange(len(usedb))
    print("skin tris", len(T), "->", len(Tk))

    w = Writer()
    j = w.j
    # nodes: copy the skeleton, drop the mesh nodes, add ours
    nodes = json.loads(json.dumps(g.j["nodes"]))
    for n in nodes:
        n.pop("mesh", None); n.pop("skin", None)
    ibm = g.acc(skin["inverseBindMatrices"]).astype(np.float32)
    j["skins"] = [{"joints": skin["joints"], "inverseBindMatrices": w.add(ibm, "MAT4"), "name": "Armature"}]
    j["materials"], j["textures"], j["images"], j["samplers"] = [], [], [], [{"magFilter": 9729, "minFilter": 9987}]

    def tex(src, out, size):
        dst = os.path.join(out_dir, out)
        os.makedirs(out_dir, exist_ok=True)
        subprocess.run(["convert", os.path.join(src_root, src), "-resize", f"{size}x{size}", "-quality", "90", dst], check=True)
        j["images"].append({"uri": out}); j["textures"].append({"sampler": 0, "source": len(j["images"]) - 1})
        return {"index": len(j["textures"]) - 1}

    shared_tex = {}

    def shared(uri):
        if uri not in shared_tex:
            j["images"].append({"uri": uri}); j["textures"].append({"sampler": 0, "source": len(j["images"]) - 1})
            shared_tex[uri] = len(j["textures"]) - 1
        return {"index": shared_tex[uri]}

    def material(md):
        m = {"name": md["name"], "doubleSided": md.get("double", False),
             "pbrMetallicRoughness": {"metallicFactor": md.get("metallic", 0.0), "roughnessFactor": md.get("roughness", 0.8)}}
        if "color" in md:
            m["pbrMetallicRoughness"]["baseColorFactor"] = [round(((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92, 5) for c in md["color"]] + [1.0]  # recipe colours are sRGB
        if "albedo" in md:
            m["pbrMetallicRoughness"]["baseColorTexture"] = tex(md["albedo"], md["name"] + "_albedo.jpg", md.get("size", 1024))
        if "normal" in md:
            m["normalTexture"] = tex(md["normal"], md["name"] + "_normal.jpg", md.get("size", 1024))
        if "detail" in md:   # own tileable detail (tools/assets/make_details.py), tiled over the body UVs
            d = md["detail"]; ext = {"KHR_texture_transform": {"scale": [d.get("scale", 10), d.get("scale", 10)]}}
            m["pbrMetallicRoughness"]["baseColorTexture"] = dict(shared(f"../shared/detail_{d['name']}_albedo.png"), extensions=ext)
            m["normalTexture"] = dict(shared(f"../shared/detail_{d['name']}_normal.png"), scale=d.get("strength", 1.0), extensions=ext)
            j["extensionsUsed"] = ["KHR_texture_transform"]
        if "orm" in md:
            m["pbrMetallicRoughness"]["metallicRoughnessTexture"] = tex(md["orm"], md["name"] + "_rough.jpg", md.get("size", 1024))
            m["pbrMetallicRoughness"]["roughnessFactor"] = 1.0
        j["materials"].append(m)
        return len(j["materials"]) - 1

    primsout = []

    def prim(Pp, Nn, UVv, Jj, Ww, Tt, mat):
        primsout.append({"attributes": {"POSITION": w.add(Pp, "VEC3", 34962, True), "NORMAL": w.add(Nn, "VEC3", 34962),
                                        "TEXCOORD_0": w.add(UVv, "VEC2", 34962), "JOINTS_0": w.add(Jj, "VEC4", 34962),
                                        "WEIGHTS_0": w.add(Ww, "VEC4", 34962)},
                         "indices": w.add(Tt.reshape(-1), "SCALAR", 34963), "material": mat})

    M = recipe["materials"]
    prim(P[usedb], N[usedb], UV[usedb], J[usedb], W[usedb], rb[Tk].astype(np.uint32), material(M["skin"]))
    for mname, key2 in (("MI_Eyes", "eyes"), ("MI_Hair_1", "brows"), ("MI_Hair_2", "brows")):
        if mname in prims and key2 in M:
            p = prims[mname]; a = p["attributes"]
            prim(g.acc(a["POSITION"]).astype(np.float32), g.acc(a["NORMAL"]).astype(np.float32), g.acc(a["TEXCOORD_0"]).astype(np.float32),
                 g.acc(a["JOINTS_0"]).astype(np.uint16), g.acc(a["WEIGHTS_0"]).astype(np.float32),
                 g.acc(p["indices"]).astype(np.uint32), material(dict(M[key2], name=M[key2]["name"])))
    for hd in recipe.get("hair", []):
        h = Gltf(os.path.join(src_root, hd["file"]))
        hjn = [h.j["nodes"][i]["name"] for i in h.j["skins"][0]["joints"]]
        mp = np.array([jn.index(n) for n in hjn], np.uint16)
        p = h.j["meshes"][0]["primitives"][0]; a = p["attributes"]
        prim(h.acc(a["POSITION"]).astype(np.float32), h.acc(a["NORMAL"]).astype(np.float32), h.acc(a["TEXCOORD_0"]).astype(np.float32),
             mp[h.acc(a["JOINTS_0"]).astype(np.int64)], h.acc(a["WEIGHTS_0"]).astype(np.float32),
             h.acc(p["indices"]).astype(np.uint32), material(M[hd["material"]]))
    for gd, GP, GN, GUV, GJ, GW, tris in garments:
        prim(GP, GN, GUV, GJ, GW, tris, material(dict(gd.get("material", {}), name=name + "_" + gd["name"], double=True)))

    j["meshes"] = [{"name": name, "primitives": primsout}]
    nodes.append({"name": name, "mesh": 0, "skin": 0})
    root = g.j["scenes"][0]["nodes"][0]
    nodes[root]["children"] = [c for c in nodes[root]["children"] if c in skin["joints"]] + [len(nodes) - 1]
    j["nodes"] = nodes
    j["scenes"] = [{"name": "Scene", "nodes": [root]}]
    j["scene"] = 0
    w.save(os.path.join(out_dir, name))
    total = sum(len(g_[6]) for g_ in garments) + len(Tk)
    print("wrote", os.path.join(out_dir, name + ".gltf"), "approx tris", total, "bin", len(w.blob) // 1024, "KB")


if __name__ == "__main__":
    main()
