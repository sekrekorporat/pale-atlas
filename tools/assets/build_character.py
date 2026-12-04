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


def skin_fx(path, ops):
    """Albedo touch-ups in UV space (0..1, origin top-left). {"op": "heal", "center": [u, v], "radius": [ru, rv],
    "ref": [u, v], "strength": 0.85, "keep": [[u, v, ru, rv], ...]} repaints a soft ellipse with the skin colour
    sampled at `ref` while keeping a little of the local shading (removes stubble / heavy shadows); `keep` ellipses
    (lips) are left alone. {"op": "tone", "center", "radius", "mul": [r, g, b]} multiplies a soft ellipse."""
    from PIL import Image, ImageFilter
    im = Image.open(path).convert("RGB")
    a = np.asarray(im).astype(np.float32) / 255.0
    h, w = a.shape[:2]
    vv, uu = np.mgrid[0:h, 0:w]
    uu = (uu + 0.5) / w; vv = (vv + 0.5) / h

    def ell(c, r, soft=1.0):
        d = ((uu - c[0]) / r[0]) ** 2 + ((vv - c[1]) / r[1]) ** 2
        return np.clip((1.0 - d) * 2.2 * soft, 0, 1)
    blur = np.asarray(im.filter(ImageFilter.GaussianBlur(w / 40))).astype(np.float32) / 255.0
    for op in ops:
        if op["op"] == "line":
            m = None
        else:
            m = ell(op["center"], op["radius"]) * op.get("strength", 0.85)
        for k in op.get("keep", []):
            m *= 1 - ell(k[:2], k[2:], 1.6)
        if op["op"] == "line":   # a soft darker crease from a to b (age lines); "mirror": u mirrors it across the face
            for mir in ([None, op["mirror"]] if "mirror" in op else [None]):
                (au, av), (bu, bv) = op["a"], op["b"]
                if mir is not None:
                    au, bu = 2 * mir - au, 2 * mir - bu
                du, dv = bu - au, bv - av
                tt = np.clip(((uu - au) * du + (vv - av) * dv) / max(du * du + dv * dv, 1e-9), 0, 1)
                dist = np.hypot(uu - (au + tt * du), vv - (av + tt * dv))
                lm = np.clip(1 - dist / op.get("width", 0.004), 0, 1) ** 1.5 * op.get("strength", 1.0)
                a = a * (1 - lm[..., None]) + a * np.array(op.get("mul", [0.8, 0.72, 0.7]), np.float32)[None, None, :] * lm[..., None]
        elif op["op"] == "heal":
            ru, rv = op["ref"]
            ref = blur[int(rv * h), int(ru * w)]
            lum = a.mean(axis=2, keepdims=True) / np.maximum(blur.mean(axis=2, keepdims=True), 1e-3)   # fine detail only
            tgt = ref[None, None, :] * (0.85 + 0.15 * np.clip(lum, 0.7, 1.3))
            a = a * (1 - m[..., None]) + tgt * m[..., None]
        elif op["op"] == "tone":
            a = a * (1 - m[..., None]) + a * np.array(op["mul"], np.float32)[None, None, :] * m[..., None]
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(path, quality=92)


def tube(gd, env, wP, reg, gp, jn):
    """A skirt / long coat skirt: rings lofted from `top` down to `bottom` (expressions, metres), each an ellipse
    fitted round the body's cross-section there (+ `margin`), never narrower than the ring above + `flare` per metre
    of drop. Skinned to the pelvis, sharing weight with the thighs lower down (`follow`), so it moves with a step
    without a cloth solver. `open` (radians) leaves a front slit of that angle (a coat)."""
    ev = lambda e: float(eval(str(e), {"__builtins__": {}}, env))
    top, bottom = ev(gd["top"]), ev(gd["bottom"])
    rings, segs = gd.get("rings", 10), gd.get("segs", 28)
    margin, flare, follow = gd.get("margin", 0.02), gd.get("flare", 0.2), gd.get("follow", 0.7)
    gap = gd.get("open", 0.0)
    legs = (reg["torso"] + reg["thigh"] + reg["calf"] + reg["foot"]) > 0.5
    y_hip, y_knee = gp["thigh_l"][1], gp["calf_l"][1]
    ids = [jn.index("pelvis"), jn.index("thigh_l"), jn.index("thigh_r")]
    left_sign = 1.0 if gp["thigh_l"][0] > 0 else -1.0
    GP, GUV, GJ, GW = [], [], [], []
    prx = prz = 0.0
    arc = 0.0
    for k in range(rings):
        yk = top + (bottom - top) * k / (rings - 1)
        m = legs & (np.abs(wP[:, 1] - yk) < 0.035)
        if m.sum() < 6:
            m = legs & (np.abs(wP[:, 1] - yk) < 0.08)
        zc = (wP[m, 2].max() + wP[m, 2].min()) / 2 if m.any() else 0.0
        rx = (np.abs(wP[m, 0]).max() if m.any() else prx) + margin
        rz = ((wP[m, 2].max() - wP[m, 2].min()) / 2 if m.any() else prz) + margin
        dy = abs(bottom - top) / (rings - 1)
        if k == 0:
            rx, rz = rx - margin + gd.get("top_margin", margin), rz - margin + gd.get("top_margin", margin)
        else:
            rx, rz = max(rx, prx + flare * dy), max(rz, prz + flare * dy)
        prx, prz = rx, rz
        a = np.clip((y_hip - yk) / (y_hip - y_knee), 0, 1)
        wl = follow * a * a * (3 - 2 * a)
        for s_ in range(segs + 1):
            th = gap / 2 + (2 * np.pi - gap) * s_ / segs + (np.pi / 2 if gd.get("gap_at", "front") == "front" else -np.pi / 2)   # the seam / slit sits in front (+z), or at the back for an apron
            px, pz = rx * np.cos(th), zc + rz * np.sin(th)
            GP.append((px, yk, pz))
            GUV.append((0.5 * (2 * np.pi - gap) * (rx + rz) / 2 * s_ / segs, 0.5 * (top - yk)))
            sl = 0.5 + 0.5 * np.clip(left_sign * px / (0.5 * rx), -1, 1)
            GJ.append(ids + [0]); GW.append((1 - wl, wl * sl, wl * (1 - sl), 0.0))
    GP = np.array(GP, np.float32)
    tris = []
    for k in range(rings - 1):
        for s_ in range(segs):
            a0, a1 = k * (segs + 1) + s_, k * (segs + 1) + s_ + 1
            b0, b1 = a0 + segs + 1, a1 + segs + 1
            tris += [(a0, b0, a1), (a1, b0, b1)]
    tris = np.array(tris, np.uint32)
    GN = vertex_normals(GP, tris)
    out = GP - np.array([0, 0, 0], np.float32); out[:, 1] = 0
    if (GN * out).sum() < 0:
        GN = -GN; tris = tris[:, ::-1].copy()
    if not gap:   # closed tube: average the normals across the front seam
        for k in range(rings):
            i0, i1 = k * (segs + 1), k * (segs + 1) + segs
            n = GN[i0] + GN[i1]; n /= max(np.linalg.norm(n), 1e-9); GN[i0] = GN[i1] = n
    print("garment", gd["name"], "tube tris", len(tris), "top r", round(float(np.abs(GP[:segs + 1, 0]).max()), 3),
          "hem r", round(float(np.abs(GP[-segs - 1:, 0]).max()), 3))
    return GP, GN.astype(np.float32), np.array(GUV, np.float32), np.array(GJ, np.uint16), np.array(GW, np.float32), tris


EYE_R_UV = 0.187   # the eyeball's radius in the eye mesh's UV units (game/scripts/actors/face_life.gd EYE_R_UV)


def eye_front(bp, bn, tris):
    """The eye mesh for game/shaders/eye.gdshader: only the front of each eyeball (the back half is never seen), with
    UVs projected from the front: (0.5, 0.5) = straight ahead, +u = +X, +v = down, radius = EYE_R_UV.
    Returns (kept vertex ids, new tris, uv)."""
    uv = np.zeros((len(bp), 2), np.float32)
    keep_t = np.zeros(len(tris), bool)
    for sgn in (1, -1):
        m = bp[:, 0] * sgn > 0
        if not m.any():
            continue
        c = (bp[m].min(axis=0) + bp[m].max(axis=0)) / 2
        r = float((bp[m].max(axis=0) - bp[m].min(axis=0)).max()) / 2
        k = EYE_R_UV / r
        uv[m, 0] = 0.5 + k * (bp[m, 0] - c[0])
        uv[m, 1] = 0.5 - k * (bp[m, 1] - c[1])
        front = m & (bp[:, 2] > c[2] - 0.12 * r)
        keep_t |= front[tris].any(axis=1) & m[tris].all(axis=1)
    t2 = tris[keep_t]
    used = np.unique(t2)
    rm = -np.ones(len(bp), np.int64); rm[used] = np.arange(len(used))
    return used, rm[t2].astype(np.uint32), uv[used]


def child_face(P, wgt, c, eye_c, eye_front_z):
    """A child's face on the adult head ("child" recipe key): a softer brow ridge, a smaller nose and smaller ears.
    P = positions (changed in place), wgt = how much each vertex follows the head (0..1), eye_c = mean eye centre
    (x is 0), eye_front_z = the front of the eyeballs (nothing is pushed behind it)."""
    def band(v, a, b, c_, d):   # 0 below a, 1 between b and c_, 0 above d
        return np.clip((v - a) / (b - a), 0, 1) * np.clip((d - v) / (d - c_), 0, 1)
    dy = P[:, 1] - eye_c[1]
    ax = np.abs(P[:, 0])
    z0 = eye_front_z + 0.002
    over = np.clip(P[:, 2] - z0, 0, None)
    # brow ridge: the shelf over the eyes
    kb = c.get("brow", 0) * band(dy, 0.006, 0.018, 0.034, 0.06) * np.clip((0.075 - ax) / 0.02, 0, 1) * wgt
    P[:, 2] -= over * kb
    # nose: everything that sticks out in the middle of the face, from between the eyes to above the lip
    over = np.clip(P[:, 2] - z0, 0, None)
    kn = c.get("nose", 0) * band(dy, -0.062, -0.045, -0.004, 0.012) * np.clip((0.026 - ax) / 0.012, 0, 1) * wgt
    P[:, 2] -= over * kn
    P[:, 0] *= 1 - 0.5 * kn
    # ears: pulled toward the side of the head
    xe = c.get("ear_x", 0.068)
    ke = c.get("ears", 0) * np.clip((ax - xe) / 0.008, 0, 1) * band(dy, -0.07, -0.05, 0.03, 0.05) * (P[:, 2] < eye_c[2] - 0.03) * wgt
    P[:, 0] -= np.sign(P[:, 0]) * (ax - xe) * ke
    P[:, 1] -= dy * ke * 0.3
    return P


def decimate(Pp, Nn, UVv, Jj, Ww, tris, ratio):
    """Fewer triangles for a part that is over budget ("decimate" recipe key). Quadric simplification (pyfqmr) with
    open borders kept; every new vertex takes normal, UV, joints and weights from the nearest old vertex. At a UV
    seam two old vertices share one position: each triangle corner then takes the one whose UV is nearest to the
    rest of its triangle, so seams stay seams."""
    if ratio >= 0.999 or len(tris) < 200:
        return Pp, Nn, UVv, Jj, Ww, tris
    import pyfqmr
    from scipy.spatial import cKDTree
    tris = tris.reshape(-1, 3)
    sm = pyfqmr.Simplify()
    sm.setMesh(Pp.astype(np.float64), tris.astype(np.int32))
    sm.simplify_mesh(target_count=int(len(tris) * ratio), aggressiveness=4, preserve_border=True, verbose=False)
    V, F, _ = sm.getMesh()
    F = np.asarray(F, np.int64)
    tree = cKDTree(Pp)
    d, near = tree.query(V, k=1)
    # corners first take the nearest old vertex; ambiguous ones (several old vertices at that spot) are fixed per face
    groups = tree.query_ball_point(Pp[near], 2e-5)
    corner = near[F]                                   # (nf, 3) old vertex per corner
    amb = np.array([len(gq) > 1 for gq in groups])
    for fi in np.nonzero(amb[F].any(axis=1))[0]:
        f = F[fi]
        sure = [k for k in range(3) if not amb[f[k]]]
        ref = UVv[corner[fi, sure]].mean(axis=0) if sure else UVv[corner[fi, 0]]
        for k in range(3):
            if amb[f[k]]:
                cand = groups[f[k]]
                corner[fi, k] = cand[int(np.argmin(((UVv[cand] - ref) ** 2).sum(axis=1)))]
                if not sure:
                    ref = UVv[corner[fi, k]]
    pair = np.stack([F.reshape(-1), corner.reshape(-1)], axis=1)
    uq, inv_ = np.unique(pair, axis=0, return_inverse=True)
    src = uq[:, 1]
    return (V[uq[:, 0]].astype(np.float32), Nn[src], UVv[src], Jj[src], Ww[src], inv_.reshape(-1, 3).astype(np.uint32))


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
        if "chest" in sl:   # flatten the chest (children): front of the upper torso pulled back toward the ribcage
            fr = np.clip((P[:, 2] - (tz + 0.045)) / 0.05, 0, 1) * np.clip((P[:, 1] - gp["spine_02"][1]) / 0.06, 0, 1) * np.clip((gp["neck_01"][1] - 0.05 - P[:, 1]) / 0.06, 0, 1) * wt
            P[:, 2] -= fr * (P[:, 2] - (tz + 0.045)) * (1 - sl["chest"])
        lx = np.sign(P[:, 0]) * abs(gp["thigh_l"][0]); lz = gp["thigh_l"][2]
        P[:, 0] = lx + (P[:, 0] - lx) * (1 - (1 - sl.get("leg", 1)) * wl)
        P[:, 2] = lz + (P[:, 2] - lz) * (1 - (1 - sl.get("leg", 1)) * wl)

    # --- optional face shape (age reads in the mesh): only the lower face of head-weighted vertices moves, so eyes,
    # brows and hair (separate meshes above it) still fit. jaw = narrower lower face, chin = shorter chin (fraction of
    # the eye-to-chin height), cheek = fuller cheeks (m).
    fc = recipe.get("face")
    if fc:
        hid = jn.index("Head")
        wh = sum(np.where(J[:, k] == hid, W[:, k], 0) for k in range(4))
        ep = prims["MI_Eyes"]["attributes"]["POSITION"]
        y_eye = float(g.acc(ep)[:, 1].mean()) - 0.012
        front = (wh > 0.6) & (P[:, 2] > float(g.acc(ep)[:, 2].min()) - 0.02)   # the chin: lowest head vertex about as far forward as the eyes
        y_chin = float(P[front, 1].min())
        t = np.clip((y_eye - P[:, 1]) / (y_eye - y_chin), 0, 1.3)
        P[:, 0] *= 1 - fc.get("jaw", 0) * np.clip(t, 0, 1) ** 1.3 * wh
        P[:, 1] += fc.get("chin", 0) * (y_eye - y_chin) * np.clip(t, 0, 1.3) ** 2 * wh
        bump = np.exp(-((t - 0.38) / 0.22) ** 2) * np.clip(np.abs(P[:, 0]) / 0.045, 0, 1) * wh
        P += N * (fc.get("cheek", 0) * bump)[:, None]
        print("face", fc, "y_eye", round(y_eye, 3), "y_chin", round(y_chin, 3))
    ch = recipe.get("child")
    eye_ref = None
    if ch and "MI_Eyes" in prims:
        hid = jn.index("Head")
        wh = sum(np.where(J[:, k] == hid, W[:, k], 0) for k in range(4))
        ep = g.acc(prims["MI_Eyes"]["attributes"]["POSITION"])
        eye_ref = (np.array([0.0, float((ep[:, 1].min() + ep[:, 1].max()) / 2), float((ep[:, 2].min() + ep[:, 2].max()) / 2)]), float(ep[:, 2].max()))
        child_face(P, wh, ch, *eye_ref)
        print("child face", ch)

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
        if gd.get("kind") == "tube":
            garments.append((gd,) + tube(gd, env, wP, reg, gp, jn))
            if "hide" in gd:   # skin that can never be seen under a long skirt
                covered |= eval(gd["hide"], {"__builtins__": {}}, env)
            continue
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
        if gd.get("toe_cap"):
            # A shell over a bare foot shows five toes. Push the toe region out onto one rounded cap per foot
            # (a superellipsoid over the toes' bounding box, centred on the ball line), blended in by ball weight.
            tc = gd["toe_cap"] if isinstance(gd["toe_cap"], dict) else {}
            pw = tc.get("p", 2.6)
            ball_ids = [jn.index(n) for n in ("ball_l", "ball_r", "ball_leaf_l", "ball_leaf_r") if n in jn]
            wb = sum(np.where(np.isin(wJ[:, k], ball_ids), wW[:, k], 0) for k in range(4))
            for sgn in (1, -1):
                m = inside & (wb > 0.02) & (x * sgn > 0)
                core = m & (wb > 0.5)
                if core.sum() < 8:
                    continue
                C = Q[core]
                x0, x1, z0, z1 = C[:, 0].min(), C[:, 0].max(), np.percentile(C[:, 2], 4), C[:, 2].max()
                y0, y1 = C[:, 1].min(), np.percentile(C[:, 1], 97)
                c = np.array([(x0 + x1) / 2, y0, z0])
                ext = np.array([(x1 - x0) / 2 * tc.get("width", 1.0), (y1 - y0) * tc.get("height", 1.0), (z1 - z0) * tc.get("length", 1.0)])
                idx = np.where(m)[0]
                d = (Q[idx] - c) / ext
                sole = (d[:, 1] < 0.16) & (wN[idx, 1] < -0.3)
                d[:, 1] = np.maximum(d[:, 1], 0.0)
                dz = np.maximum(d[:, 2], 0.0)
                rr = (np.abs(d[:, 0]) ** pw + d[:, 1] ** pw + dz ** pw) ** (1.0 / pw)
                tgt = Q[idx].copy()
                ok = (rr > 1e-4) & (rr < 1.0) & ~sole & (d[:, 2] > -0.25)   # only ever pushed out, never pulled in
                dd = d.copy(); dd[:, 2] = dz
                tgt[ok] = c + ext * dd[ok] / rr[ok, None]
                tgt[ok, 2] = np.where(d[ok, 2] < 0, Q[idx][ok, 2], tgt[ok, 2])   # behind the ball line: only x and y move
                k = np.clip((wb[idx] - 0.05) / 0.45, 0, 1); k = k * k * (3 - 2 * k)
                Q[idx] = Q[idx] + (tgt - Q[idx]) * k[:, None]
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

    def tex(src, out, size, fx=None, share=False):
        """Resize a source texture into the character folder, or once into ../shared/ (`"shared": true`: several
        characters use the same file, tinted per character with the material colour). `fx` = albedo touch-ups."""
        uri = "../shared/" + out if share else out
        dst = os.path.normpath(os.path.join(out_dir, uri))
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        subprocess.run(["convert", os.path.join(src_root, src), "-resize", f"{size}x{size}", "-quality", "90", dst], check=True)
        if fx:
            skin_fx(dst, fx)
        j["images"].append({"uri": uri}); j["textures"].append({"sampler": 0, "source": len(j["images"]) - 1})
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
        tn, sh = md.get("tex", md["name"]), md.get("shared", False)
        if "albedo" in md:
            m["pbrMetallicRoughness"]["baseColorTexture"] = tex(md["albedo"], (md["name"] if md.get("fx") else tn) + "_albedo.jpg", md.get("size", 1024), md.get("fx"), sh and not md.get("fx"))
        if "normal" in md:
            m["normalTexture"] = dict(tex(md["normal"], tn + "_normal.jpg", md.get("size", 1024), None, sh), scale=md.get("normal_scale", 1.0))
        if "detail" in md:   # own tileable detail (tools/assets/make_details.py), tiled over the body UVs
            d = md["detail"]; ext = {"KHR_texture_transform": {"scale": [d.get("scale", 10), d.get("scale", 10)]}}
            m["pbrMetallicRoughness"]["baseColorTexture"] = dict(shared(f"../shared/detail_{d['name']}_albedo.png"), extensions=ext)
            m["normalTexture"] = dict(shared(f"../shared/detail_{d['name']}_normal.png"), scale=d.get("strength", 1.0), extensions=ext)
            j["extensionsUsed"] = ["KHR_texture_transform"]
        if "orm" in md:
            m["pbrMetallicRoughness"]["metallicRoughnessTexture"] = tex(md["orm"], tn + "_rough.jpg", md.get("size", 1024), None, sh)
            m["pbrMetallicRoughness"]["roughnessFactor"] = 1.0
        j["materials"].append(m)
        return len(j["materials"]) - 1

    primsout = []

    tri_report = {}

    def prim(Pp, Nn, UVv, Jj, Ww, Tt, mat, col=None):
        at = {"POSITION": w.add(Pp, "VEC3", 34962, True), "NORMAL": w.add(Nn, "VEC3", 34962),
              "TEXCOORD_0": w.add(UVv, "VEC2", 34962), "JOINTS_0": w.add(Jj, "VEC4", 34962),
              "WEIGHTS_0": w.add(Ww, "VEC4", 34962)}
        if col is not None:
            at["COLOR_0"] = w.add(np.ascontiguousarray(col, np.float32), "VEC3", 34962)
        tri_report[j["materials"][mat]["name"]] = Tt.size // 3
        primsout.append({"attributes": at, "indices": w.add(Tt.reshape(-1), "SCALAR", 34963), "material": mat})

    dec = recipe.get("decimate", {})

    M = recipe["materials"]
    sP, sN, sUV, sJ, sW, sT = P[usedb], N[usedb], UV[usedb], J[usedb], W[usedb], rb[Tk].astype(np.uint32)
    if dec.get("skin", 1.0) < 0.999:
        # only the limbs and trunk: head, neck, hands and feet keep every vertex (faces and fingers do not survive it)
        fine = np.array([any(k in n.lower() for k in ("head", "neck", "hand", "thumb", "index", "middle", "ring", "pinky", "ball", "toe")) for n in jn])
        wf = sum(np.where(fine[sJ[:, k].astype(np.int64)], sW[:, k], 0) for k in range(4))
        body_t = (wf[sT] < 0.02).all(axis=1)
        bt = sT[body_t]; bu = np.unique(bt)
        rm2 = -np.ones(len(sP), np.int64); rm2[bu] = np.arange(len(bu))
        dP, dN, dUV, dJ, dW, dT = decimate(sP[bu], sN[bu], sUV[bu], sJ[bu], sW[bu], rm2[bt].astype(np.uint32), dec["skin"])
        print("skin body tris", int(body_t.sum()), "->", len(dT))
        sT = np.vstack([sT[~body_t], dT.astype(np.int64) + len(sP)]).astype(np.uint32)
        sP, sN, sUV, sJ, sW = np.vstack([sP, dP]), np.vstack([sN, dN]), np.vstack([sUV, dUV]), np.vstack([sJ, dJ]), np.vstack([sW, dW])
        us = np.unique(sT); rm3 = -np.ones(len(sP), np.int64); rm3[us] = np.arange(len(us))
        sP, sN, sUV, sJ, sW, sT = sP[us], sN[us], sUV[us], sJ[us], sW[us], rm3[sT].astype(np.uint32)
    prim(sP, sN, sUV, sJ, sW, sT, material(M["skin"]))
    for mname, key2 in (("MI_Eyes", "eyes"), ("MI_Hair_1", "brows"), ("MI_Hair_2", "brows")):
        if mname in prims and key2 in M:
            p = prims[mname]; a = p["attributes"]
            bpz = g.acc(a["POSITION"]).astype(np.float32).copy()
            bw = recipe.get("brows") if key2 == "brows" else None
            if bw:   # {"thin": 0.7, "level": 0.5}: thinner brows, and less of the inward-down slope that reads as a frown
                for sgn in (1, -1):
                    mm = bpz[:, 0] * sgn > 0
                    if mm.sum() > 3:
                        ax_, yy = np.abs(bpz[mm, 0]), bpz[mm, 1]
                        b_, a_ = np.polyfit(ax_, yy, 1)
                        line = a_ + b_ * ax_
                        bpz[mm, 1] = line + (yy - line) * bw.get("thin", 1.0) - bw.get("level", 0.0) * b_ * (ax_ - ax_.mean()) + bw.get("lift", 0.0)
            bn_ = g.acc(a["NORMAL"]).astype(np.float32); buv = g.acc(a["TEXCOORD_0"]).astype(np.float32)
            bj_ = g.acc(a["JOINTS_0"]).astype(np.uint16); bw_ = g.acc(a["WEIGHTS_0"]).astype(np.float32)
            bt_ = g.acc(p["indices"]).astype(np.uint32).reshape(-1, 3)
            if key2 == "brows" and ch and eye_ref:
                child_face(bpz, np.ones(len(bpz), np.float32), ch, *eye_ref)
            if key2 == "eyes":
                # front half only, UVs for the eye shader, and the lid's skin colour (linear) in the vertex colour:
                # the skin albedo around the eye, times the skin's colour factor
                used_e, bt_, buv = eye_front(bpz, bn_, bt_)
                bpz, bn_, bj_, bw_ = bpz[used_e], bn_[used_e], bj_[used_e], bw_[used_e]
                from PIL import Image
                sm_ = j["materials"][0]["pbrMetallicRoughness"]
                im = np.asarray(Image.open(os.path.normpath(os.path.join(out_dir, j["images"][j["textures"][sm_["baseColorTexture"]["index"]]["source"]]["uri"]))).convert("RGB"), np.float32) / 255.0
                ec = (bpz.min(axis=0) + bpz.max(axis=0)) / 2
                nearlid = (np.abs(np.abs(P[usedb, 0]) - np.abs(bpz[:, 0]).mean()) < 0.014) & (np.abs(P[usedb, 1] - (ec[1] - 0.026)) < 0.007) & (P[usedb, 2] > ec[2] - 0.012)   # the cheek under the eye: the lid itself is painted darker (lashes, liner)
                luv = UV[usedb][nearlid]
                px = im[np.clip((luv[:, 1] % 1.0 * im.shape[0]).astype(int), 0, im.shape[0] - 1), np.clip((luv[:, 0] % 1.0 * im.shape[1]).astype(int), 0, im.shape[1] - 1)]
                lidc = np.median(np.where(px > 0.04045, ((px + 0.055) / 1.055) ** 2.4, px / 12.92), axis=0) if len(px) else np.array([0.5, 0.33, 0.26])
                lidc = lidc * np.array(sm_.get("baseColorFactor", [1, 1, 1, 1])[:3])
                print("eyes: front tris", len(bt_), "lid colour (linear)", np.round(lidc, 3), "from", int(nearlid.sum()), "skin verts")
                prim(bpz, bn_, buv, bj_, bw_, bt_, material(dict(M[key2], name=M[key2]["name"])), np.tile(lidc, (len(bpz), 1)))
                continue
            prim(bpz, bn_, buv, bj_, bw_, bt_, material(dict(M[key2], name=M[key2]["name"])))
    for hd in recipe.get("hair", []):
        h = Gltf(os.path.join(src_root, hd["file"]))
        hjn = [h.j["nodes"][i]["name"] for i in h.j["skins"][0]["joints"]]
        mp = np.array([jn.index(n) for n in hjn], np.uint16)
        p = h.j["meshes"][0]["primitives"][0]; a = p["attributes"]
        hp = h.acc(a["POSITION"]).astype(np.float32)
        hgp = global_positions(h)   # hair files are modelled on the male head; move/scale them onto this body's head
        if "Head" in hgp and hd.get("fit", True):
            hp = gp["Head"] + (hp - hgp["Head"]) * np.array(hd.get("scale", [1, 1, 1]), np.float32) + np.array(hd.get("offset", [0, 0, 0]), np.float32)
        prim(*decimate(hp.astype(np.float32), h.acc(a["NORMAL"]).astype(np.float32), h.acc(a["TEXCOORD_0"]).astype(np.float32),
                       mp[h.acc(a["JOINTS_0"]).astype(np.int64)], h.acc(a["WEIGHTS_0"]).astype(np.float32),
                       h.acc(p["indices"]).astype(np.uint32), dec.get("hair", 1.0)), material(M[hd["material"]]))
    for gd, GP, GN, GUV, GJ, GW, tris in garments:
        prim(*decimate(GP, GN, GUV, GJ, GW, tris, dec.get(gd["name"], dec.get("garments", 1.0))),
             material(dict(gd.get("material", {}), name=name + "_" + gd["name"], double=True)))

    j["meshes"] = [{"name": name, "primitives": primsout}]
    nodes.append({"name": name, "mesh": 0, "skin": 0})
    root = g.j["scenes"][0]["nodes"][0]
    nodes[root]["children"] = [c for c in nodes[root]["children"] if c in skin["joints"]] + [len(nodes) - 1]
    j["nodes"] = nodes
    j["scenes"] = [{"name": "Scene", "nodes": [root]}]
    j["scene"] = 0
    w.save(os.path.join(out_dir, name))
    total = sum(tri_report.values())
    print("tris", tri_report)
    print("wrote", os.path.join(out_dir, name + ".gltf"), "tris", total, "bin", len(w.blob) // 1024, "KB")


if __name__ == "__main__":
    main()
