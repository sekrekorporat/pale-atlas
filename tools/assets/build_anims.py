#!/usr/bin/env python3
"""Retarget a subset of Quaternius' Universal Animation Library clips (CC0) onto a Universal Base Character rig.

Both rigs share the 65 joint names but their rest orientations differ by up to ~17 degrees (neck, spine, clavicles),
so copying local rotations bends the neck. This does a world-space retarget instead: every bone keeps the same
world-space rotation away from its rest pose as on the source rig. Only rotations are kept, plus the pelvis position
(scaled by the pelvis-height ratio). Output: one small .gltf/.bin with the skeleton and the clips, which Godot
imports as an AnimationPlayer (game/scripts/actors/humanoid.gd re-binds the tracks to the character's skeleton).

Usage: build_anims.py <target_body.gltf> <out_path_no_ext> <lib.glb>:<Clip,Clip,...> [<lib2.glb>:<...>]
A clip may be written `Clip=NewName` (rename) or `Clip^Other@time@weight` (blend the arm chains towards Other's
pose at <time> s by <weight>, e.g. the jump loop with running arms instead of arms spread wide).

Env ADDUCT=<0..1> (default 0): pull hanging upper arms in towards the body by that share of their sideways angle,
for clips whose name starts with one of ADDUCT_CLIPS. The library was animated on a mannequin with narrower
shoulders and a wider chest than our slimmed characters, so its arms hang 16-29 degrees out on Teo."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gltfio import Gltf, Writer

FPS = 30.0
ADDUCT = float(os.environ.get("ADDUCT", "0"))
ADDUCT_CLIPS = tuple(os.environ.get("ADDUCT_CLIPS", "Idle,Walk,Jog,Sprint,Jump,Sword_Idle,Hit_").split(","))
ARM_PARTS = ("upperarm", "lowerarm", "hand", "index", "middle", "pinky", "ring", "thumb")


def qrot(q, v):
    """rotate vector(s) v by quaternion(s) q (xyzw)."""
    u, w = q[..., :3], q[..., 3:4]
    return v + 2 * np.cross(u, np.cross(u, v) + w * v)


def adduct(tw, tw_rest, k):
    """Rotate each arm chain about the forward (Z) axis so a hanging upper arm sits closer to the body.
    The angle is k x the arm's sideways angle, faded out as the arm rises (raised arms, T-poses are left alone)."""
    for side, rest_dir in (("l", np.array([1.0, 0, 0])), ("r", np.array([-1.0, 0, 0]))):
        ua = "upperarm_" + side
        if ua not in tw:
            continue
        d = qrot(qmul(tw[ua], qinv(tw_rest[ua])[None]), rest_dir[None])        # (F,3) world direction of the upper arm
        down = np.clip(-d[:, 1], 0, 1)
        out = np.arcsin(np.clip(np.abs(d[:, 0]), 0, 1))
        phi = k * out * np.clip((down - 0.1) / 0.3, 0, 1) * np.sign(d[:, 0]) * -1.0   # bring x towards 0 when y < 0
        qz = np.stack([np.zeros_like(phi), np.zeros_like(phi), np.sin(phi / 2), np.cos(phi / 2)], axis=1)
        for n in tw:
            if n.endswith("_" + side) and n.split("_")[0] in ARM_PARTS:
                tw[n] = qmul(qz, tw[n])
    return tw



def qmul(a, b):
    ax, ay, az, aw = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    bx, by, bz, bw = b[..., 0], b[..., 1], b[..., 2], b[..., 3]
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], axis=-1)


def qinv(a):
    return a * np.array([-1, -1, -1, 1.0])


def rig(g):
    """joint names (skin order), parent name per joint, rest local rotation per joint."""
    nodes = g.j["nodes"]
    parent = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent[c] = i
    joints = g.j["skins"][0]["joints"]
    names = [nodes[i]["name"] for i in joints]
    par = {nodes[i]["name"]: (nodes[parent[i]]["name"] if parent.get(i) in joints else None) for i in joints}
    rest = {nodes[i]["name"]: np.array(nodes[i].get("rotation", [0, 0, 0, 1]), float) for i in joints}
    return names, par, rest


def world(names, par, local):
    """local: name -> (F,4) or (4,). Parents come before children in skin order for these rigs; recurse to be safe."""
    out = {}

    def get(n):
        if n not in out:
            out[n] = local[n] if par[n] is None else qmul(get(par[n]), local[n])
        return out[n]
    for n in names:
        get(n)
    return out


def sample_rot(t_in, q, t):
    """nlerp-resample quaternion keys at times t."""
    q = q.copy()
    for i in range(1, len(q)):
        if (q[i] * q[i - 1]).sum() < 0:
            q[i] = -q[i]
    idx = np.clip(np.searchsorted(t_in, t, side="right") - 1, 0, max(len(t_in) - 2, 0))
    if len(t_in) == 1:
        return np.repeat(q[:1], len(t), axis=0)
    t0, t1 = t_in[idx], t_in[idx + 1]
    f = np.clip((t - t0) / np.maximum(t1 - t0, 1e-9), 0, 1)[:, None]
    r = q[idx] * (1 - f) + q[idx + 1] * f
    return r / np.linalg.norm(r, axis=1, keepdims=True)


def main():
    tgt = Gltf(sys.argv[1])
    out = sys.argv[2]
    tn, tpar, trest = rig(tgt)
    tw_rest = world(tn, tpar, trest)
    tnodes = tgt.j["nodes"]
    t_pelvis = np.array(tnodes[tgt.node_index("pelvis")]["translation"], float)

    w = Writer()
    j = w.j
    # skeleton only (same node indices as the body file, meshes dropped) + one hidden triangle so a Skeleton3D is made
    import json
    nodes = json.loads(json.dumps(tnodes))
    for n in nodes:
        n.pop("mesh", None); n.pop("skin", None)
    skin = tgt.j["skins"][0]
    j["skins"] = [{"joints": skin["joints"], "inverseBindMatrices": w.add(tgt.acc(skin["inverseBindMatrices"]).astype(np.float32), "MAT4")}]
    tri = np.array([[0, 0, 0], [0.001, 0, 0], [0, 0.001, 0]], np.float32)
    j["meshes"] = [{"name": "anim_dummy", "primitives": [{"attributes": {
        "POSITION": w.add(tri, "VEC3", 34962, True),
        "JOINTS_0": w.add(np.zeros((3, 4), np.uint16), "VEC4", 34962),
        "WEIGHTS_0": w.add(np.tile(np.array([[1, 0, 0, 0]], np.float32), (3, 1)), "VEC4", 34962)},
        "indices": w.add(np.array([0, 1, 2], np.uint16), "SCALAR", 34963)}]}]
    nodes.append({"name": "anim_dummy", "mesh": 0, "skin": 0})
    root = tgt.j["scenes"][0]["nodes"][0]
    nodes[root]["children"] = [c for c in nodes[root]["children"] if c in skin["joints"]] + [len(nodes) - 1]
    j["nodes"] = nodes
    j["scenes"] = [{"nodes": [root]}]
    j["scene"] = 0
    j["animations"] = []
    name_to_node = {tnodes[i]["name"]: i for i in skin["joints"]}

    for spec in sys.argv[3:]:
        path, clips = spec.rsplit(":", 1)
        src = Gltf(path)
        sn, spar, srest = rig(src)
        sw_rest = world(sn, spar, srest)
        s_pelvis = np.array(src.j["nodes"][src.node_index("pelvis")]["translation"], float)
        ratio = float(t_pelvis[2] / s_pelvis[2]) if abs(s_pelvis[2]) > 1e-6 else 1.0
        by_name = {a["name"]: a for a in src.j["animations"]}
        for clip in clips.split(","):
            new_name = clip
            if "=" in clip:
                clip, new_name = clip.split("=")
            mix = None                 # "Clip^Other@time@weight": pull the arm chains towards Other's pose at <time>
            if "^" in clip:
                clip, m = clip.split("^")
                mo, mt, mw = m.split("@")
                mix = (mo, float(mt), float(mw))
                if new_name.startswith(clip + "^"):
                    new_name = clip
            a = by_name[clip]
            rot, pel = {}, None
            dur = 0.0
            for ch in a["channels"]:
                s = a["samplers"][ch["sampler"]]
                nm = src.j["nodes"][ch["target"]["node"]].get("name")
                tin = src.acc(s["input"]).astype(float)
                dur = max(dur, float(tin[-1]))
                if ch["target"]["path"] == "rotation" and nm in srest:
                    rot[nm] = (tin, src.acc(s["output"]).astype(float))
                elif ch["target"]["path"] == "translation" and nm == "pelvis":
                    pel = (tin, src.acc(s["output"]).astype(float))
            nf = max(int(round(dur * FPS)) + 1, 2)
            t = np.linspace(0, dur, nf)

            def target_world(rot_keys, times):
                local = {n: (sample_rot(*rot_keys[n], times) if n in rot_keys else np.repeat(srest[n][None], len(times), axis=0)) for n in sn}
                sw = world(sn, spar, local)
                # world-space delta from rest on the source, applied to the target rest
                return {n: qmul(qmul(sw[n], qinv(sw_rest[n])), tw_rest[n]) for n in tn if n in sw}
            tw = target_world(rot, t)
            if ADDUCT > 0 and new_name.startswith(ADDUCT_CLIPS):
                tw = adduct(tw, tw_rest, ADDUCT)
            mix_local = {}
            if mix:
                orot = {}
                for ch in by_name[mix[0]]["channels"]:
                    s2 = by_name[mix[0]]["samplers"][ch["sampler"]]
                    nm = src.j["nodes"][ch["target"]["node"]].get("name")
                    if ch["target"]["path"] == "rotation" and nm in srest:
                        orot[nm] = (src.acc(s2["input"]).astype(float), src.acc(s2["output"]).astype(float))
                ow = target_world(orot, np.array([mix[1], mix[1]]))
                for n in tn:
                    if n in ow and tpar[n] is not None and n.split("_")[0] in ("clavicle", "upperarm", "lowerarm"):
                        mix_local[n] = qmul(qinv(ow[tpar[n]]), ow[n])[0]
            tin_acc = w.add(t.astype(np.float32), "SCALAR", None, True)
            chans, samps = [], []
            for n in tn:
                if n not in tw:
                    continue
                q = tw[n] if tpar[n] is None else qmul(qinv(tw[tpar[n]]), tw[n])
                q = q / np.linalg.norm(q, axis=1, keepdims=True)
                if n in mix_local:
                    m = mix_local[n][None].repeat(nf, 0)
                    m = np.where((m * q).sum(1, keepdims=True) < 0, -m, m)
                    q = q * (1 - mix[2]) + m * mix[2]
                    q = q / np.linalg.norm(q, axis=1, keepdims=True)
                for i in range(1, nf):
                    if (q[i] * q[i - 1]).sum() < 0:
                        q[i] = -q[i]
                samps.append({"input": tin_acc, "output": w.add(q.astype(np.float32), "VEC4"), "interpolation": "LINEAR"})
                chans.append({"sampler": len(samps) - 1, "target": {"node": name_to_node[n], "path": "rotation"}})
            if pel is not None:
                p = np.stack([np.interp(t, pel[0], pel[1][:, k]) for k in range(3)], axis=1)
                p = (p - s_pelvis) * ratio + t_pelvis
                samps.append({"input": tin_acc, "output": w.add(p.astype(np.float32), "VEC3"), "interpolation": "LINEAR"})
                chans.append({"sampler": len(samps) - 1, "target": {"node": name_to_node["pelvis"], "path": "translation"}})
            j["animations"].append({"name": new_name, "channels": chans, "samplers": samps})
            print(f"{new_name:24s} {dur:5.2f}s {nf} frames")
    w.save(out)
    print("wrote", out + ".gltf", len(w.blob) // 1024, "KB,", len(j["animations"]), "clips")


if __name__ == "__main__":
    main()
