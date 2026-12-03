#!/usr/bin/env python3
"""Natural ground speed of in-place locomotion clips (so the game can play them without foot sliding).
usage: stride_speed.py <humanoid_anims.gltf> Clip [Clip...]   -> m/s per clip at 1.0 model scale, 1.0 playback speed
Method: forward kinematics of both feet; while a foot is planted (lowest 25 % of its height range) its backward
speed relative to the root is the speed the body would travel."""
import sys
import numpy as np
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from gltfio import Gltf


def qmat(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def main():
    g = Gltf(sys.argv[1]); N = g.j["nodes"]
    par = {}
    for i, n in enumerate(N):
        for c in n.get("children", []):
            par[c] = i
    for a in g.j["animations"]:
        if a["name"] not in sys.argv[2:]:
            continue
        rot, tr, times = {}, {}, None
        for ch in a["channels"]:
            s = a["samplers"][ch["sampler"]]
            arr = g.acc(s["output"]); times = g.acc(s["input"])
            (rot if ch["target"]["path"] == "rotation" else tr)[ch["target"]["node"]] = arr
        F = len(times)

        def wpos(node, f):
            chain = []
            while node is not None:
                chain.append(node); node = par.get(node)
            R, p = np.eye(3), np.zeros(3)
            for n in reversed(chain):
                t = tr[n][f] if n in tr else np.array(N[n].get("translation", [0, 0, 0]))
                q = rot[n][f] if n in rot else np.array(N[n].get("rotation", [0, 0, 0, 1]))
                p = p + R @ t; R = R @ qmat(q)
            return p
        res = []
        names = [n.get("name") for n in N]
        for foot in ("ball_l", "ball_r") if "ball_l" in names else ("foot_l", "foot_r"):
            idx = names.index(foot)
            P = np.array([wpos(idx, f) for f in range(F)])
            dt = float(times[1] - times[0])
            v = (np.roll(P, -1, 0) - P)[:-1] / dt
            y = P[:-1, 1]; planted = (y < y.min() + 0.2 * (y.max() - y.min())) & (v[:, 2] < 0)   # low and moving back (-Z; model faces +Z)
            res.append(float(np.median(-v[planted][:, 2])) if planted.any() else 0.0)
            rng = P[:, 2].max() - P[:, 2].min()
            res.append(rng)
        T = float(times[-1])
        print("%-16s %.2f s  planted speed L %.2f R %.2f  z-range L %.2f R %.2f (range/T*2 = %.2f)" % (a["name"], T, res[0], res[2], res[1], res[3], (res[1] + res[3]) / T))

main()
