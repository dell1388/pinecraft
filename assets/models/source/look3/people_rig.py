#!/usr/bin/env python3
"""The people: the player and the four traders, in natural proportions.

    python3 people_rig.py        (needs numpy; run from anywhere)

Writes assets/models/player.glb and npc_*.glb. Each moving part is one mesh on
a pivot with the name PlayerAvatar and NpcFigure turn it by (Torso, Head,
Arm_L, Elbow_L, Hand_L, Finger_L0 ...). Metres, Y up, facing -Z; _L is -X.
Materials carry a name and a colour; AssetLook.dress() gives each its cloth,
denim, leather or hair by that name.
"""
import json, math, os, struct
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
V = lambda *a: np.array(a, float)

# Joint heights above the feet. PlayerAvatar.HIP_HEIGHT is HIP.
HIP, KNEE, ANKLE, SHOULDER, NECK = 0.92, 0.50, 0.10, 1.40, 1.46
HIP_X, SHOULDER_X = 0.092, 0.205
UPPER, FORE = 0.285, 0.255


class Mesh:
    def __init__(self):
        self.parts = {}

    def add(self, mat, P, N, I):
        self.parts.setdefault(mat, []).append((np.array(P, float), np.array(N, float), np.array(I, int)))

    def grid(self, mat, R, cap=(True, True), closed=True):
        """Rings of points, smooth; the ends closed flat."""
        R = np.array(R, float)
        n, m = R.shape[:2]
        mid = R.mean(1)
        N = np.zeros_like(R)
        I = []
        for i in range(n - 1):
            for j in range(m if closed else m - 1):
                k = (j + 1) % m
                a, b, c, d = (i, j), (i, k), (i + 1, k), (i + 1, j)
                f = np.cross(R[b] - R[a], R[d] - R[a]) + np.cross(R[d] - R[c], R[b] - R[c])
                out = (R[a] + R[b] + R[c] + R[d]) / 4 - (mid[i] + mid[i + 1]) / 2
                flip = f @ out < 0 if closed else f[2] > 0
                if flip:
                    f = -f
                for v in (a, b, c, d):
                    N[v] += f
                q = [x[0] * m + x[1] for x in (a, b, c, d)]
                I += [(q[0], q[2], q[1]), (q[0], q[3], q[2])] if flip else [(q[0], q[1], q[2]), (q[0], q[2], q[3])]
        N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        self.add(mat, R.reshape(-1, 3), N.reshape(-1, 3), I)
        if not closed:
            return
        for want, i, o in ((cap[0], 0, 1), (cap[1], n - 1, n - 2)):
            if not want:
                continue
            P = np.vstack([mid[i], R[i]])
            out = mid[i] - mid[o]
            out = out / max(np.linalg.norm(out), 1e-9)
            T = []
            for j in range(m):
                a, b = 1 + j, 1 + (j + 1) % m
                T.append((0, a, b) if np.cross(P[a] - P[0], P[b] - P[0]) @ out > 0 else (0, b, a))
            self.add(mat, P, np.tile(out, (m + 1, 1)), T)

    def loft(self, mat, rings, seg=18, cap=(True, True), power=2.0):
        """Upright body: rings of (y, half x, half z[, centre z[, centre x]])."""
        a = np.arange(seg) / seg * 2 * np.pi
        cs = lambda t: np.sign(t) * np.abs(t) ** (2.0 / power)
        R = []
        for r in rings:
            y, rx, rz = r[:3]
            cz = r[3] if len(r) > 3 else 0.0
            cx = r[4] if len(r) > 4 else 0.0
            R.append(np.stack([cx + cs(np.cos(a)) * rx, np.full(seg, y), cz + cs(np.sin(a)) * rz], 1))
        self.grid(mat, R, cap)

    def tube(self, mat, pts, rad, seg=10, flat=1.0, side=None, round_end=False):
        """A tube along points; `flat` thins it across `side`."""
        pts = [np.array(p, float) for p in pts]
        rad = list(rad) if np.ndim(rad) else [rad] * len(pts)
        if round_end:
            d = pts[-1] - pts[-2]
            d /= np.linalg.norm(d)
            r = rad[-1]
            pts += [pts[-1] + d * r * 0.55, pts[-1] + d * r * 0.95]
            rad += [r * 0.84, r * 0.32]
        D = np.gradient(np.array(pts), axis=0)
        a = np.arange(seg) / seg * 2 * np.pi
        x = np.array(side, float) if side is not None else None
        R = []
        for p, d, r in zip(pts, D, rad):
            d = d / np.linalg.norm(d)
            if x is None:
                x = np.cross(d, V(0, 0, 1) if abs(d[2]) < 0.9 else V(1, 0, 0))
            x = x - d * (x @ d)
            x = x / np.linalg.norm(x)
            y = np.cross(d, x)
            R.append(p + np.outer(np.cos(a) * r * flat, x) + np.outer(np.sin(a) * r, y))
        self.grid(mat, R)

    def ball(self, mat, c, r, seg=12):
        r = np.broadcast_to(np.array(r, float), (3,))
        t = np.linspace(0.12, math.pi - 0.12, max(5, seg // 2 + 1))
        self.loft(mat, [(c[1] - math.cos(u) * r[1], math.sin(u) * r[0], math.sin(u) * r[2], c[2], c[0]) for u in t], seg)

    def box(self, mat, size, at, rot=None):
        h = np.array(size, float) / 2
        rot = np.eye(3) if rot is None else rot
        for ax in range(3):
            b, c = (ax + 1) % 3, (ax + 2) % 3
            for s in (-1, 1):
                P = []
                for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = np.zeros(3)
                    p[ax], p[b], p[c] = s * h[ax], i * h[b], j * h[c]
                    P.append(rot @ p + np.array(at, float))
                n = np.zeros(3)
                n[ax] = s
                self.add(mat, P, np.tile(rot @ n, (4, 1)), [(0, 1, 2), (0, 2, 3)] if s > 0 else [(0, 2, 1), (0, 3, 2)])

    def ring(self, mat, y, rx, rz, r, cz=0.0, tilt=0.0, seg=20, flat=1.0):
        a = np.linspace(0, 2 * np.pi, seg + 1)
        self.tube(mat, [V(math.cos(t) * rx, y + math.sin(t) * tilt, cz + math.sin(t) * rz) for t in a], r, 8, flat)


def Rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def Ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def Rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def quat(R):
    w = math.sqrt(max(0, 1 + R[0, 0] + R[1, 1] + R[2, 2])) / 2
    return [(R[2, 1] - R[1, 2]) / (4 * w), (R[0, 2] - R[2, 0]) / (4 * w), (R[1, 0] - R[0, 1]) / (4 * w), w]


class Node:
    def __init__(self, name, at=(0, 0, 0), rot=None, scale=1.0, mesh=None):
        self.name, self.at, self.rot, self.scale, self.mesh, self.kids = name, at, rot, scale, mesh, []

    def add(self, *kids):
        self.kids += kids
        return kids[0]


def save(name, roots, colours):
    blob, views, acc, meshes, nodes, mats, index = b"", [], [], [], [], [], {}
    tris = 0

    def put(data, kind, comp, target, box=False):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": data.nbytes, "target": target})
        blob += data.tobytes()
        a = {"bufferView": len(views) - 1, "componentType": comp, "count": len(data), "type": kind}
        if box:
            a["min"], a["max"] = [float(x) for x in data.min(0)], [float(x) for x in data.max(0)]
        acc.append(a)
        return len(acc) - 1

    def material(m):
        if m not in index:
            c = colours[m]
            lin = [float(x) ** 2.2 for x in c[:3]]
            d = {"name": m, "pbrMetallicRoughness": {"baseColorFactor": lin + [1.0], "metallicFactor": 0.0,
                 "roughnessFactor": c[3] if len(c) > 3 else 0.85}}
            if len(c) > 4:
                d["emissiveFactor"] = lin
            index[m] = len(mats)
            mats.append(d)
        return index[m]

    def walk(n):
        nonlocal tris
        d = {"name": n.name, "translation": [float(x) for x in n.at]}
        if n.rot is not None:
            d["rotation"] = [float(x) for x in quat(n.rot)]
        if n.scale != 1.0:
            d["scale"] = [n.scale] * 3
        if n.mesh is not None and n.mesh.parts:
            prims = []
            for m, l in n.mesh.parts.items():
                b, I = 0, []
                for P, _, T in l:
                    I.append(T + b)
                    b += len(P)
                I = np.concatenate(I)
                tris += len(I)
                prims.append({"attributes": {
                    "POSITION": put(np.concatenate([x[0] for x in l]).astype("<f4"), "VEC3", 5126, 34962, True),
                    "NORMAL": put(np.concatenate([x[1] for x in l]).astype("<f4"), "VEC3", 5126, 34962)},
                    "indices": put(I.reshape(-1, 1).astype("<u4"), "SCALAR", 5125, 34963), "material": material(m)})
            meshes.append({"name": n.name, "primitives": prims})
            d["mesh"] = len(meshes) - 1
        i = len(nodes)
        nodes.append(d)
        kids = [walk(k) for k in n.kids]
        if kids:
            d["children"] = kids
        return i

    top = [walk(r) for r in roots]
    blob += b"\0" * (-len(blob) % 4)
    g = json.dumps({"asset": {"version": "2.0", "generator": "people_rig.py"}, "scene": 0, "scenes": [{"nodes": top}],
        "nodes": nodes, "meshes": meshes, "materials": mats, "accessors": acc, "bufferViews": views,
        "buffers": [{"byteLength": len(blob)}]}).encode()
    g += b" " * (-len(g) % 4)
    with open(os.path.join(OUT, name + ".glb"), "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(g) + len(blob)))
        f.write(struct.pack("<II", len(g), 0x4E4F534A) + g + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print("%s: %d triangles" % (name, tris))


# --- The body ----------------------------------------------------------------

def body(o):
    """A person. `o`: materials (shirt, sleeve, cuff, pants, boot, glove, skin,
    hair...), `belly` (0 lean, 1 stout), and which extras to wear."""
    g = o.get
    fat = g("belly", 0.0)
    root = Node(g("name"), scale=g("scale", 1.0))
    shirt, pants, skin = o["shirt"], o["pants"], o["skin"]

    # Torso, from the hips.
    t = Mesh()
    shape = [(0.00, 0.163, 0.118, 0.0), (0.08, 0.160 + 0.045 * fat, 0.116 + 0.06 * fat, -0.03 * fat),
        (0.18, 0.163 + 0.05 * fat, 0.118 + 0.075 * fat, -0.045 * fat), (0.28, 0.180 + 0.03 * fat, 0.124 + 0.045 * fat, -0.03 * fat),
        (0.37, 0.195 + 0.01 * fat, 0.126 + 0.015 * fat, -0.008), (0.44, 0.192, 0.116, 0.0), (0.49, 0.160, 0.098, 0.004),
        (0.525, 0.105, 0.080, 0.008), (0.55, 0.066, 0.064, 0.008)]

    def half(y, grow=0.0):
        ys = [s[0] for s in shape]
        return [float(np.interp(y, ys, [s[k] for s in shape])) + (grow if k < 3 else 0.0) for k in (1, 2, 3)]

    def front(x, y, side=-1, grow=0.0):
        rx, rz, cz = half(y, grow)
        u = min(abs(x) / rx, 0.999)
        return V(x, y, cz + side * rz * (1 - u ** 2.4) ** (1 / 2.4))

    t.loft(shirt, shape, 24, power=2.4)
    t.loft(pants, [(-0.115, 0.070, 0.075), (-0.085, 0.140, 0.108), (-0.03, 0.166 + 0.02 * fat, 0.124 + 0.02 * fat),
        (0.045, 0.168 + 0.035 * fat, 0.124 + 0.045 * fat, -0.02 * fat)], 24, power=2.3)
    if g("belt"):
        rx, rz, cz = half(0.045, 0.012)
        t.loft(o["belt"], [(0.022, rx, rz, cz), (0.066, rx, rz, cz)], 24, power=2.4)
        t.box("Brass", (0.052, 0.046, 0.012), front(0, 0.044, -1, 0.016))
    if g("collar"):
        t.ring(o["collar"], 0.545, 0.074, 0.070, 0.017, 0.006, -0.012, flat=0.7)
        for s in (-1, 1):
            t.box(o["collar"], (0.062, 0.050, 0.012), V(s * 0.043, 0.512, -0.083), Rz(s * 0.45) @ Rx(-0.55))
    if g("placket"):
        t.tube(shirt, [front(0, y, -1, 0.002) for y in np.linspace(0.07, 0.50, 9)], 0.016, 6, 0.35, V(0, 0, 1))
        for y in np.linspace(0.12, 0.46, 5):
            t.ball("Button", front(0, y, -1, 0.008), (0.009, 0.009, 0.005), 8)
        for s in (-1, 1):
            t.box(shirt, (0.082, 0.088, 0.010), front(s * 0.095, 0.345, -1, 0.004), Ry(s * -0.34))
            t.box(g("collar", shirt), (0.086, 0.026, 0.014), front(s * 0.095, 0.385, -1, 0.006), Ry(s * -0.34))
    if g("braces"):
        for s in (-1, 1):
            f = [front(s * (0.088 + 0.012 * k), y, -1, 0.006) for k, y in enumerate(np.linspace(0.07, 0.47, 9) )]
            f = [front(s * (0.098 - 0.0 * k), y, -1, 0.006) for k, y in enumerate(np.linspace(0.07, 0.47, 9))]
            b = [front(s * float(np.interp(y, [0.07, 0.47], [0.05, 0.098])), y, 1, 0.006) for y in np.linspace(0.47, 0.07, 9)]
            t.tube(o["braces"], f + [V(s * 0.099, 0.512, -0.03), V(s * 0.099, 0.514, 0.03)] + b, 0.019, 8, 0.28, V(0, 0, 1))
            for p in (front(s * 0.098, 0.085, -1, 0.012), front(s * 0.05, 0.085, 1, 0.012)):
                t.box("Brass", (0.034, 0.030, 0.010), p)
    if g("bib"):
        ys = np.linspace(0.03, 0.36, 8)
        P = [[front(x, y, -1, 0.012) for x in np.linspace(-0.115, 0.115, 9)] for y in ys]
        t.grid(pants, P, closed=False)
        t.tube(pants, [front(x, 0.36, -1, 0.012) for x in np.linspace(-0.115, 0.115, 9)], 0.007, 6)
        for s in (-1, 1):
            t.tube(pants, [front(s * 0.115, y, -1, 0.012) for y in ys], 0.006, 6)
        t.box(g("bib"), (0.11, 0.095, 0.010), front(0, 0.265, -1, 0.016))
    if g("vest"):
        rows = [y for y in np.linspace(0.06, 0.47, 9)]
        t.loft(o["vest"], [(y, *half(y, 0.012)) for y in rows] + [(0.505, 0.128, 0.092, 0.004)], 24, (False, True), 2.4)
        for y in (0.13, 0.30):
            t.loft("N_Reflect", [(y - 0.022, *half(y, 0.0145)), (y + 0.022, *half(y, 0.0145))], 24, (False, False), 2.4)
        for s in (-1, 1):
            t.tube("N_Reflect", [front(s * 0.10, y, -1, 0.0145) for y in np.linspace(0.30, 0.47, 6)], 0.022, 8, 0.12, V(0, 0, 1))
        t.tube("N_Black", [front(0, y, -1, 0.013) for y in np.linspace(0.06, 0.50, 9)], 0.006, 6)
    if g("shawl"):
        t.loft(o["shawl"], [(0.30, 0.250, 0.160), (0.36, 0.245, 0.158), (0.44, 0.222, 0.138), (0.50, 0.170, 0.108), (0.54, 0.095, 0.080), (0.56, 0.072, 0.068)], 24, (False, True), 2.3)
        for k in range(26):
            a = k / 26 * 2 * math.pi
            p = V(math.cos(a) * 0.246, 0.30, math.sin(a) * 0.158)
            t.tube("N_ShawlDark", [p, p + V(0, -0.045, 0)], [0.006, 0.004], 5)
        t.ring("N_ShawlDark", 0.305, 0.249, 0.160, 0.008)
        t.ball("Brass", V(0, 0.47, -0.128), (0.02, 0.02, 0.012), 10)
    if g("skirt"):
        t.loft(pants, [(-0.13, 0.215, 0.165), (-0.06, 0.205, 0.160), (0.03, 0.185, 0.135), (0.06, 0.172, 0.126)], 24, power=2.3)
        t.loft("N_Apron", [(0.03, 0.172, 0.128), (0.055, 0.170, 0.126)], 24, power=2.4)
    if g("coat"):   # a sheepskin waistcoat, open at the front
        t.loft(o["coat"], [(0.02, *half(0.02, 0.026)), (0.12, *half(0.12, 0.026)), (0.28, *half(0.28, 0.024)), (0.40, *half(0.40, 0.022)), (0.47, 0.186, 0.118, 0.0), (0.515, 0.125, 0.094, 0.004)], 24, (False, True), 2.4)
        for s in (-1, 1):
            t.tube("N_Fur", [front(s * 0.045, y, -1, 0.026) for y in np.linspace(0.02, 0.44, 8)] + [V(s * 0.07, 0.51, -0.075)], 0.020, 9, 0.8)
        t.ring("N_Fur", 0.535, 0.088, 0.082, 0.026, 0.008, -0.01)
        for k in range(3):
            t.tube("N_WoodDark", [front(-0.03, 0.12 + 0.11 * k, -1, 0.05), front(0.03, 0.12 + 0.11 * k, -1, 0.05)], 0.008, 6)
    torso = root.add(Node("Torso", (0, HIP, 0), mesh=t))

    root.add(head(o))
    for s, side in ((-1, "L"), (1, "R")):
        root.add(arm(o, s, side))
        root.add(leg(o, s, side))
    return root


def head(o):
    g = o.get
    skin, hair = o["skin"], o["hair"]
    k = 1.12
    h = Mesh()
    L = lambda rows: [tuple([r[0] * k] + [x * k for x in r[1:]]) for r in rows]
    h.loft(skin, [(-0.02, 0.066, 0.064, 0.012), (0.05, 0.058, 0.060, 0.012), (0.115, 0.058, 0.060, 0.014)], 14)
    h.loft(skin, L([(0.040, 0.022, 0.022, -0.052), (0.050, 0.040, 0.042, -0.044), (0.075, 0.055, 0.066, -0.028), (0.11, 0.064, 0.083, -0.014),
        (0.15, 0.071, 0.093, -0.004), (0.19, 0.0745, 0.098, 0.002), (0.23, 0.073, 0.096, 0.005), (0.262, 0.062, 0.082, 0.007), (0.285, 0.040, 0.053, 0.007), (0.293, 0.014, 0.02, 0.007)]), 20, power=2.15)
    # Brow, nose, mouth, ears.
    p = lambda x, y, z: V(x, y, z) * k
    h.tube(skin, [p(-0.050, 0.197, -0.072), p(-0.024, 0.204, -0.092), p(0, 0.200, -0.096), p(0.024, 0.204, -0.092), p(0.050, 0.197, -0.072)], [0.010, 0.013, 0.012, 0.013, 0.010], 8)
    h.tube(skin, [p(0, 0.198, -0.092), p(0, 0.170, -0.104), p(0, 0.146, -0.116), p(0, 0.134, -0.112)], [0.010, 0.013, 0.0185, 0.012], 10)
    for s in (-1, 1):
        h.ball(skin, p(s * 0.013, 0.140, -0.102), 0.0125 * k, 8)
        h.ball(skin, p(s * 0.038, 0.152, -0.066), V(0.027, 0.019, 0.016) * k, 10)
        h.ball(skin, p(s * 0.0745, 0.168, 0.006), V(0.012, 0.030, 0.019) * k, 10)
        h.ball("Eye_W", p(s * 0.029, 0.181, -0.0805), 0.0125 * k, 10)
        h.ball("Eye", p(s * 0.0285, 0.1805, -0.0895), V(0.0062, 0.0068, 0.0045) * k, 8)
        h.tube(skin, [p(s * 0.014, 0.186, -0.089), p(s * 0.029, 0.1925, -0.0925), p(s * 0.044, 0.186, -0.082)], [0.005, 0.0062, 0.005], 7)
        h.tube(g("brows", hair), [p(s * 0.012, 0.205, -0.104), p(s * 0.032, 0.212, -0.100), p(s * 0.054, 0.203, -0.078)], [0.007, 0.0085, 0.004], 7)
    h.tube("Lip", [p(-0.024, 0.106, -0.083), p(0, 0.104, -0.095), p(0.024, 0.106, -0.083)], [0.004, 0.0075, 0.004], 7)

    # Hair: over the top and back, down the sides to the ears.
    bald = g("thin", False)
    if not bald:
        h.loft(hair, L([(0.215, 0.082, 0.082, 0.024), (0.245, 0.080, 0.096, 0.010), (0.275, 0.064, 0.080, 0.010), (0.298, 0.040, 0.050, 0.010), (0.306, 0.012, 0.016, 0.01)]), 18)
    h.loft(hair, L([(0.075, 0.040, 0.020, 0.062), (0.10, 0.064, 0.034, 0.056), (0.15, 0.079, 0.052, 0.050), (0.20, 0.083, 0.068, 0.038), (0.235, 0.080, 0.080, 0.026)]), 18)
    if g("beard"):
        b, long = o["beard"], g("beard_long", 0.12)
        rows = [(0.128, 0.070, 0.050, -0.022), (0.105, 0.072, 0.066, -0.036), (0.075, 0.068, 0.066, -0.048), (0.045, 0.058, 0.056, -0.060)]
        for q in np.linspace(0.25, 1.0, 5):
            rows.append((0.045 - long * q, 0.058 * (1 - 0.72 * q ** 1.6), 0.050 * (1 - 0.62 * q ** 1.5), -0.064 - 0.012 * q))
        h.loft(b, L(rows[::-1]), 18, power=2.2)
        for s in (-1, 1):       # sideburns, and locks so it is not one lump
            h.tube(b, [p(s * 0.074, 0.200, -0.012), p(s * 0.072, 0.150, -0.030), p(s * 0.062, 0.105, -0.050)], [0.010, 0.016, 0.020], 8)
        for i, x in enumerate((-0.040, -0.020, 0.0, 0.021, 0.041)):
            e = 0.045 - long * (0.98 - abs(x) * 8)
            h.tube(b, [p(x, 0.092, -0.098), p(x * 1.02, 0.045 - long * 0.3, -0.112), p(x * 0.75, e, -0.092 - 0.01 * (i % 2))], [0.011, 0.016, 0.005], 7)
    if g("moustache"):
        for s in (-1, 1):
            d = g("droop", 0.0)
            h.tube(o["moustache"], [p(s * 0.002, 0.122, -0.108), p(s * 0.022, 0.120, -0.107), p(s * 0.044, 0.108 - d * 0.4, -0.092), p(s * 0.058, 0.098 - d, -0.074)], [0.011, 0.0135, 0.010, 0.003], 8)
    if g("glasses"):
        for s in (-1, 1):
            a = np.linspace(0, 2 * math.pi, 17)
            h.tube("N_Glasses", [p(s * 0.030 + math.cos(t) * 0.021, 0.178 + math.sin(t) * 0.018, -0.106) for t in a], 0.0026, 6)
            h.tube("N_Glasses", [p(s * 0.051, 0.182, -0.105), p(s * 0.079, 0.180, -0.05), p(s * 0.080, 0.172, 0.010)], 0.0024, 6)
        h.tube("N_Glasses", [p(-0.010, 0.182, -0.107), p(0, 0.185, -0.110), p(0.010, 0.182, -0.107)], 0.0024, 6)
    if g("bun"):
        h.loft(hair, L([(0.180, 0.084, 0.080, 0.022), (0.225, 0.087, 0.094, 0.012), (0.265, 0.074, 0.088, 0.010), (0.298, 0.046, 0.058, 0.012), (0.310, 0.014, 0.018, 0.012)]), 18)
        h.ball(hair, p(0, 0.285, 0.078), V(0.048, 0.044, 0.044) * k, 14)
        h.ring(hair, 0.270 * k, 0.034 * k, 0.034 * k, 0.012, 0.066 * k)
        h.tube("N_WoodDark", [p(-0.066, 0.300, 0.080), p(0.066, 0.272, 0.080)], 0.0035, 6)

    n = Node("Head", (0, NECK, 0), mesh=h)
    hat = g("hat")
    if hat:
        m = Mesh()
        # From here heights are above the brim line.
        if hat == "beanie":
            m.loft(o["hat_mat"], L([(0.0, 0.086, 0.108, 0.004), (0.035, 0.087, 0.108, 0.005), (0.070, 0.078, 0.098, 0.008), (0.096, 0.055, 0.072, 0.012), (0.110, 0.028, 0.036, 0.014), (0.114, 0.008, 0.01, 0.014)]), 22)
            a = np.arange(44) / 44 * 2 * np.pi      # the turned-up cuff, ribbed
            m.grid(o["hat_mat"], [[V(math.cos(t) * (0.086 + w + 0.0022 * (i % 2)), y, 0.004 + math.sin(t) * (0.108 + w + 0.0022 * (i % 2))) * k for i, t in enumerate(a)]
                for y, w in ((-0.014, 0.000), (-0.012, 0.009), (0.024, 0.010), (0.028, 0.001))], (False, False))
        if hat == "cap":
            m.loft(o["hat_mat"], L([(-0.004, 0.083, 0.105, 0.004), (0.030, 0.083, 0.104, 0.004), (0.062, 0.071, 0.088, 0.006), (0.082, 0.045, 0.056, 0.008), (0.089, 0.012, 0.015, 0.008)]), 22)
            rows = []
            for q in np.linspace(0, 1, 6):
                w = 0.076 * math.sqrt(max(0.0, 1 - (q * 0.86) ** 2.6))
                rows.append([V(x * w, 0.004 - 0.016 * q - 0.012 * x * x, -0.088 - 0.082 * q + 0.030 * x * x) * k for x in np.linspace(-1, 1, 11)])
            for dy in (0.0, -0.005):
                m.grid(o["hat_mat"], [[v + V(0, dy, 0) for v in r] for r in rows], closed=False)
            R = rows[-1]
            m.tube(o["hat_mat"], [r[0] for r in rows] + R[1:-1] + [r[-1] for r in rows[::-1]], 0.0045, 6)
            m.ball(o["hat_mat"], V(0, 0.091, 0.008) * k, 0.007, 8)
            m.box("N_Apron", V(0.062, 0.036, 0.006) * k, V(0, 0.034, -0.1025) * k, Rx(-0.14))
        if hat == "helmet":
            m.loft(o["hat_mat"], L([(-0.012, 0.098, 0.128, -0.002), (-0.006, 0.112, 0.146, -0.006), (0.004, 0.098, 0.122, 0.0), (0.040, 0.094, 0.115, 0.004), (0.072, 0.076, 0.094, 0.006), (0.092, 0.046, 0.058, 0.008), (0.100, 0.012, 0.015, 0.008)]), 24)
            m.tube(o["hat_mat"], [V(0, y, z) * k for y, z in ((0.030, -0.114), (0.072, -0.086), (0.098, -0.03), (0.101, 0.03), (0.080, 0.088), (0.030, 0.118))], 0.010, 8)
            m.tube("N_Iron", [V(0, 0.034, -0.108) * k, V(0, 0.034, -0.145) * k], [0.026, 0.030], 14)
            m.tube("N_Lamp", [V(0, 0.034, -0.140) * k, V(0, 0.034, -0.149) * k], [0.025, 0.022], 14)
            m.tube("N_Black", [V(s, y, z) * k for s, y, z in ((0.02, 0.034, -0.12), (0.075, 0.022, -0.085), (0.099, 0.012, 0.0), (0.075, 0.008, 0.09))], 0.004, 6)
        if hat == "trapper":
            m.loft(o["hat_mat"], L([(0.0, 0.086, 0.108, 0.004), (0.040, 0.086, 0.106, 0.004), (0.075, 0.072, 0.090, 0.006), (0.094, 0.040, 0.052, 0.008), (0.099, 0.010, 0.012, 0.008)]), 22)
            m.ring("N_Fur", 0.006 * k, 0.092 * k, 0.112 * k, 0.027, 0.004 * k)
            m.ball("N_Fur", V(0, 0.042, -0.102) * k, V(0.062, 0.036, 0.020) * k, 14)
            for s in (-1, 1):
                m.loft("N_Fur", L([(-0.115, 0.010, 0.022, -0.006, s * 0.088), (-0.095, 0.019, 0.036, -0.004, s * 0.089), (-0.045, 0.021, 0.043, 0.0, s * 0.090), (0.005, 0.018, 0.042, 0.002, s * 0.088)]), 12)
        n.add(Node("Beanie" if hat == "beanie" else "Hat", (0, 0.232 * k, 0), mesh=m))
    return n


def arm(o, s, side):
    """s: -1 left, 1 right. `inn` points at the body: the way fingers close."""
    inn = -s
    sleeve, cuff, glove = o["sleeve"], o.get("cuff"), o["glove"]
    fat = 1.0 + 0.12 * o.get("belly", 0.0) + o.get("arms", 0.0)
    bare = o.get("bare", False)
    m = Mesh()
    m.loft(sleeve, [(-UPPER - 0.01, 0.050 * fat, 0.052 * fat), (-0.20, 0.054 * fat, 0.057 * fat), (-0.10, 0.060 * fat, 0.066 * fat), (-0.03, 0.064 * fat, 0.072 * fat),
        (0.02, 0.060, 0.070, 0, inn * 0.006), (0.055, 0.042, 0.052, 0, inn * 0.014), (0.068, 0.012, 0.018, 0, inn * 0.02)], 16)
    if bare:
        m.ring(sleeve, -UPPER + 0.045, 0.056 * fat, 0.058 * fat, 0.011)
    a = Node("Arm_" + side, (s * SHOULDER_X, SHOULDER, 0), Rz(s * 0.13), mesh=m)
    m = Mesh()
    low = o["skin"] if bare else sleeve
    m.ball(low, V(0, 0, 0), (0.050 * fat, 0.050, 0.052 * fat), 14)
    m.loft(low, [(-FORE + 0.012, 0.034, 0.038), (-0.17, 0.041 * fat, 0.044 * fat), (-0.08, 0.049 * fat, 0.051 * fat), (0.0, 0.049 * fat, 0.051 * fat)], 16)
    if cuff:
        m.loft(cuff, [(-FORE + 0.008, 0.041, 0.045), (-FORE + 0.014, 0.043, 0.047), (-FORE + 0.056, 0.045, 0.049), (-FORE + 0.062, 0.042, 0.046)], 16)
    if o.get("gauntlet"):
        m.loft(glove, [(-FORE - 0.005, 0.038, 0.043), (-FORE + 0.09, 0.056, 0.061), (-FORE + 0.095, 0.052, 0.057)], 16)
    e = a.add(Node("Elbow_" + side, (0, -UPPER, 0), mesh=m))
    # The hand: the palm on the outside, so a handle lies in it.
    out = -inn * 0.024
    m = Mesh()
    m.loft(glove, [(-0.106, 0.012, 0.040, -0.001, out), (-0.092, 0.016, 0.046, -0.001, out), (-0.055, 0.019, 0.045, -0.003, out), (-0.02, 0.022, 0.036, 0, out * 0.5), (0.015, 0.030, 0.034)], 14, power=2.4)
    m.ball(glove, V(out + inn * 0.008, -0.045, -0.028), (0.017, 0.032, 0.021), 10)
    h = e.add(Node("Hand_" + side, (0, -FORE, 0), mesh=m))
    for i in range(4):
        z = (-0.034, -0.0115, 0.0115, 0.033)[i]
        q = (0.92, 1.0, 0.96, 0.80)[i]
        r = 0.0128 if i < 3 else 0.0112
        m = Mesh()
        m.ball(glove, V(0, 0, 0), r * 1.03, 8)
        m.tube(glove, [V(0, 0.004, 0), V(0, -0.024 * q, 0), V(0, -0.046 * q, 0)], [r, r * 0.98, r * 0.94], 9)
        f = h.add(Node("Finger_%s%d" % (side, i), (out, -0.100 + abs(z) * 0.12, z), Rz(inn * 0.32) @ Rx(-z * 1.6), mesh=m))
        m = Mesh()
        m.ball(glove, V(0, 0, 0), r * 0.97, 8)
        m.tube(glove, [V(0, 0, 0), V(0, -0.022 * q, 0), V(0, -0.036 * q, 0)], [r * 0.94, r * 0.88, r * 0.78], 9, round_end=True)
        f.add(Node("FingerTip_%s%d" % (side, i), (0, -0.046 * q, 0), Rz(inn * 0.42), mesh=m))
    m = Mesh()
    m.tube(glove, [V(0, 0.008, 0), V(0, -0.020, 0), V(0, -0.040, 0)], [0.016, 0.0155, 0.0138], 9)
    th = h.add(Node("Thumb_" + side, (out + inn * 0.014, -0.036, -0.036), Ry(inn * 0.4) @ Rx(0.62), mesh=m))
    m = Mesh()
    m.ball(glove, V(0, 0, 0), 0.0138, 8)
    m.tube(glove, [V(0, 0, 0), V(0, -0.018, 0), V(0, -0.028, 0)], [0.0136, 0.0128, 0.0112], 9, round_end=True)
    th.add(Node("ThumbTip_" + side, (0, -0.040, 0), Rx(0.25), mesh=m))
    return a


def leg(o, s, side):
    pants, boot = o["pants"], o["boot"]
    skirt = o.get("skirt")
    T = HIP - KNEE
    S = KNEE - ANKLE
    m = Mesh()
    if skirt:
        m.loft(pants, [(-T - 0.03, 0.118, 0.110), (-0.25, 0.122, 0.112), (-0.10, 0.120, 0.112), (0.02, 0.100, 0.100), (0.05, 0.05, 0.05)], 16)
    else:
        m.loft(pants, [(-T, 0.064, 0.066), (-0.30, 0.070, 0.074), (-0.16, 0.081, 0.088), (-0.05, 0.086, 0.098), (0.02, 0.080, 0.096), (0.05, 0.050, 0.06)], 16)
    l = Node("Leg_" + side, (s * HIP_X, HIP, 0), mesh=m)
    m = Mesh()
    if skirt:
        m.ball(pants, V(0, 0, 0), (0.116, 0.108, 0.108), 14)
        m.loft(pants, [(-0.25, 0.128, 0.122), (-0.12, 0.122, 0.114), (0.0, 0.116, 0.108)], 16)
        m.ring("N_DressDark", -0.245, 0.127, 0.121, 0.010)
        m.loft("N_Stocking", [(-S - 0.01, 0.036, 0.042), (-0.30, 0.044, 0.050), (-0.20, 0.052, 0.058)], 12)
    else:
        m.ball(pants, V(0, 0, 0.0), (0.064, 0.064, 0.066), 14)
        m.loft(pants, [(-S + 0.045, 0.068, 0.072), (-S + 0.10, 0.062, 0.067), (-0.14, 0.064, 0.071, 0.006), (0.0, 0.063, 0.065)], 16)
        m.loft(pants, [(-S + 0.030, 0.066, 0.070), (-S + 0.034, 0.073, 0.077), (-S + 0.078, 0.073, 0.077), (-S + 0.082, 0.064, 0.068)], 16, (False, False))
    k = l.add(Node("Knee_" + side, (0, -T, 0), mesh=m))
    m = Mesh()
    G = -ANKLE
    if skirt:
        m.tube(boot, [V(0, G + 0.045, 0.060), V(0, G + 0.040, -0.02), V(0, G + 0.034, -0.10), V(0, G + 0.028, -0.150)], [0.044, 0.048, 0.050, 0.036], 14, round_end=True)
        m.ring("N_Fur", G + 0.078, 0.042, 0.050, 0.015, 0.020)
        m.box("Sole", (0.088, 0.016, 0.24), V(0, G + 0.008, -0.045))
    else:
        m.loft(boot, [(G + 0.035, 0.044, 0.056, 0.022), (G + 0.075, 0.046, 0.060, 0.012), (0.02, 0.050, 0.058, 0.004), (0.095, 0.059, 0.064, 0.002), (0.105, 0.050, 0.055, 0.002)], 16)
        a = np.arange(16) / 16 * 2 * np.pi
        rows = []                # the foot, heel to toe
        for z, w, hh in ((0.080, 0.020, 0.030), (0.072, 0.040, 0.056), (0.035, 0.047, 0.076), (-0.02, 0.047, 0.084), (-0.075, 0.051, 0.066), (-0.125, 0.054, 0.052), (-0.165, 0.047, 0.047), (-0.190, 0.030, 0.034), (-0.198, 0.012, 0.018)):
            rows.append([V(math.copysign(abs(math.cos(t)) ** 0.8, math.cos(t)) * w, G + 0.022 + max(0.0, math.sin(t)) ** 0.85 * hh - max(0.0, -math.sin(t)) * 0.004, z) for t in a])
        m.grid(boot, rows)
        out = []                 # the sole's edge
        for z, w in ((0.086, 0.030), (0.074, 0.046), (0.030, 0.049), (-0.03, 0.047), (-0.08, 0.055), (-0.13, 0.059), (-0.172, 0.050), (-0.204, 0.026)):
            out.append((z, w))
        edge = [V(w, 0, z) for z, w in out] + [V(-w, 0, z) for z, w in out[::-1]]
        m.grid("Sole", [[q + V(0, G + y, 0) for q in edge] for y in (0.0, 0.024)])
        m.box("Sole", (0.088, 0.012, 0.075), V(0, G + 0.004, 0.044))
        for i in range(4):       # laces up the tongue
            y, z = G + 0.080 + 0.024 * i, -0.078 + 0.012 * i
            m.tube("Lace", [V(-0.026, y, z + 0.010), V(0, y + 0.006, z - 0.006), V(0.026, y + 0.012, z + 0.010)], 0.0036, 5)
    k.add(Node("Foot_" + side, (0, -S, 0), mesh=m))
    return l


# --- Things they have ------------------------------------------------------------

def handle(m, top):
    m.tube("N_Wood", [V(-0.012, -0.12, 0), V(0.0, -0.05, 0), V(0.004, 0.1, 0), V(-0.008, 0.45, 0), V(0, top, 0)], [0.026, 0.021, 0.019, 0.019, 0.022], 12, 1.3, V(1, 0, 0))


def axe():
    m = Mesh()
    handle(m, 0.86)
    R = []
    for x, y, z in ((-0.055, 0.036, 0.022), (-0.030, 0.038, 0.026), (0.030, 0.036, 0.024), (0.070, 0.050, 0.013), (0.120, 0.076, 0.006), (0.150, 0.092, 0.002)):
        R.append([V(x, 0.80 + a * y - 0.10 * max(0.0, x) * (a < 0), b * z) for a, b in ((-1, -1), (0, -1), (1, -1), (1, 1), (0, 1), (-1, 1))])
    m.grid("N_AxeRed", R[:4])
    m.grid("N_Steel", R[3:])
    return Node("Axe", (0.7, 0, 0), mesh=m)


def pickaxe():
    m = Mesh()
    handle(m, 0.86)
    m.tube("N_Iron", [V(0, 0.78, 0), V(0, 0.86, 0)], [0.036, 0.036], 12, 1.2, V(1, 0, 0))
    for s in (-1, 1):
        m.tube("N_Iron", [V(s * x, 0.832 - 0.75 * x * x, 0) for x in np.linspace(0, 0.34, 9)], [0.027, 0.026, 0.024, 0.022, 0.020, 0.017, 0.014, 0.010, 0.003], 8, 0.8, V(0, 1, 0))
    return Node("Pickaxe", (0.7, 0, 0), mesh=m)


def chair():
    m = Mesh()
    W, D = "N_Wood", "N_WoodDark"
    lean = lambda y: 0.19 + 0.16 * max(0.0, y - 0.36)
    for s in (-1, 1):
        x = s * 0.255
        m.tube(D, [V(x, 0.028 + 0.30 * z * z, z) for z in np.linspace(-0.52, 0.62, 15)], 0.022, 8, 0.8)
        m.tube(W, [V(x, 0.07, -0.21), V(x, 0.25, -0.21), V(x, 0.40, -0.21), V(x, 0.62, -0.21)], [0.017, 0.024, 0.018, 0.017], 10)
        m.tube(W, [V(x, y, lean(y)) for y in (0.06, 0.30, 0.60, 0.90, 1.12)], [0.018, 0.024, 0.019, 0.021, 0.016], 10)
        m.ball(D, V(x, 1.14, lean(1.14)), 0.026, 10)
        m.tube(W, [V(x, 0.63, -0.27), V(x, 0.645, -0.05), V(x, 0.635, lean(0.63))], [0.030, 0.028, 0.022], 10, 0.5, V(0, 1, 0))
        m.tube(W, [V(x, 0.20, -0.21), V(x, 0.20, lean(0.2))], 0.012, 8)
    for z in (-0.21, 0.19):
        m.tube(W, [V(-0.255, 0.22, z), V(0.255, 0.22, z)], 0.013, 8)
    for i in range(5):
        m.box(W, (0.55, 0.028, 0.086), V(0, 0.365, -0.19 + i * 0.092))
    for y, h in ((0.52, 0.04), (1.06, 0.085)):
        m.box(D, (0.50, h, 0.022), V(0, y, lean(y)), Rx(0.16))
    for i in range(6):
        x = -0.19 + i * 0.076
        m.tube(W, [V(x, 0.52, lean(0.52)), V(x, 0.78, lean(0.78) + 0.012), V(x, 1.04, lean(1.04))], [0.012, 0.017, 0.012], 8, 0.7, V(0, 0, 1))
    m.loft("N_Cushion", [(0.380, 0.225, 0.190, -0.01), (0.392, 0.240, 0.205, -0.01), (0.425, 0.240, 0.205, -0.01), (0.445, 0.205, 0.170, -0.01), (0.450, 0.10, 0.09, -0.01)], 24, power=5.0)
    for r, c in ((0.062, (0.0, 0.0, 0.0)),):
        m.ball("N_Yarn", V(0.255, 0.655 + r * 0.9, -0.10), r, 14)
        for i in range(5):
            a = np.linspace(0, 2 * math.pi, 17)
            q = Ry(i * 1.3) @ Rx(i * 0.8 + 0.4)
            m.tube("N_Yarn", [V(0.255, 0.655 + r * 0.9, -0.10) + q @ V(math.cos(t) * r, 0.0, math.sin(t) * r) for t in a], 0.005, 5)
    return Node("RockingChair", (0, 0, 0.03), mesh=m)


C = {
    "Plaid": (0.66, 0.16, 0.12), "PlaidDark": (0.30, 0.09, 0.08), "Mitten": (0.66, 0.50, 0.29), "Beanie": (0.78, 0.53, 0.14), "Beard": (0.60, 0.33, 0.14),
    "Skin": (0.82, 0.61, 0.48), "SkinOld": (0.85, 0.67, 0.57), "Lip": (0.70, 0.42, 0.36), "Eye_W": (0.90, 0.88, 0.84, 0.3), "Eye": (0.13, 0.10, 0.08, 0.15),
    "Denim": (0.25, 0.34, 0.47), "Boot": (0.38, 0.23, 0.12), "Brass": (0.76, 0.62, 0.30), "Sole": (0.15, 0.13, 0.12), "Lace": (0.72, 0.60, 0.40), "Belt": (0.30, 0.18, 0.10), "Button": (0.88, 0.84, 0.74),
    "N_Dress": (0.52, 0.42, 0.62), "N_DressDark": (0.38, 0.29, 0.47), "N_Glasses": (0.34, 0.27, 0.18, 0.4), "N_Hair": (0.82, 0.81, 0.80), "N_Slipper": (0.68, 0.36, 0.38), "N_Apron": (0.88, 0.85, 0.77), "N_Stocking": (0.72, 0.64, 0.54),
    "N_Shawl": (0.72, 0.38, 0.36), "N_ShawlDark": (0.52, 0.25, 0.26), "N_Wood": (0.62, 0.43, 0.25), "N_WoodDark": (0.38, 0.24, 0.13), "N_Cushion": (0.62, 0.20, 0.17), "N_Yarn": (0.34, 0.54, 0.68),
    "N_Tee": (0.30, 0.37, 0.49), "N_Work": (0.40, 0.37, 0.31), "N_Canvas": (0.56, 0.45, 0.30), "N_Yellow": (0.80, 0.62, 0.26), "N_Ginger": (0.62, 0.32, 0.15), "N_Cap": (0.24, 0.40, 0.33), "N_BootBlack": (0.20, 0.18, 0.17), "N_Vis": (0.93, 0.43, 0.10), "N_Reflect": (0.86, 0.87, 0.82, 0.35), "N_Black": (0.13, 0.12, 0.12),
    "N_Steel": (0.74, 0.75, 0.76), "N_Iron": (0.42, 0.42, 0.43), "N_AxeRed": (0.62, 0.15, 0.11, 0.5), "N_GreenPlaid": (0.24, 0.42, 0.25), "N_GreenDark": (0.12, 0.20, 0.13), "N_GreyBeard": (0.80, 0.78, 0.74), "N_Tan": (0.66, 0.50, 0.31), "N_Fur": (0.86, 0.79, 0.66), "N_Leather": (0.46, 0.29, 0.16), "N_BootBrown": (0.33, 0.20, 0.11),
    "N_Shirt": (0.76, 0.71, 0.60), "N_Overall": (0.30, 0.37, 0.46), "N_OverallDark": (0.22, 0.27, 0.35), "N_Helmet": (0.90, 0.66, 0.13, 0.45), "N_Lamp": (1.0, 0.94, 0.72, 0.2, 1), "N_Gauntlet": (0.50, 0.36, 0.23), "N_DarkHair": (0.17, 0.13, 0.11),
}

if __name__ == "__main__":
    save("player", [body(dict(name="Player", shirt="Plaid", sleeve="Plaid", cuff="PlaidDark", collar="PlaidDark", pants="Denim", boot="Boot", glove="Mitten", skin="Skin", hair="Beard",
        beard="Beard", beard_long=0.13, moustache="Beard", hat="beanie", hat_mat="Beanie", belt="Belt", placket=True, braces="Belt", belly=0.12, arms=0.06))], C)
    save("npc_lumberman", [axe(), body(dict(name="NPC_Lumberman", scale=1.08, shirt="N_GreenPlaid", sleeve="N_GreenPlaid", cuff="N_GreenDark", pants="N_Canvas", boot="N_BootBrown", glove="N_Tan", skin="Skin", hair="N_GreyBeard",
        beard="N_GreyBeard", beard_long=0.21, moustache="N_GreyBeard", hat="trapper", hat_mat="N_Leather", belt="Belt", coat="N_Leather", belly=0.35, arms=0.14))], C)
    save("npc_miner", [pickaxe(), body(dict(name="NPC_Miner", scale=1.0, shirt="N_Shirt", sleeve="N_Shirt", bare=True, collar="N_Shirt", pants="N_Overall", bib="N_OverallDark", braces="N_Overall", boot="N_BootBlack", glove="N_Gauntlet", gauntlet=True, skin="Skin", hair="N_DarkHair",
        moustache="N_DarkHair", droop=0.035, hat="helmet", hat_mat="N_Helmet", belly=0.25, arms=0.12))], C)
    save("npc_helper", [body(dict(name="NPC_Helper", scale=0.94, shirt="N_Tee", sleeve="N_Tee", bare=True, pants="N_Work", boot="N_BootBrown", glove="N_Yellow", skin="Skin", hair="N_Ginger",
        moustache="N_Ginger", hat="cap", hat_mat="N_Cap", belt="Belt", vest="N_Vis", belly=0.9))], C)
    save("npc_granny", [body(dict(name="NPC_Granny", scale=0.90, shirt="N_Dress", sleeve="N_Dress", cuff="N_DressDark", pants="N_Dress", skirt=True, boot="N_Slipper", glove="SkinOld", skin="SkinOld", hair="N_Hair",
        glasses=True, bun=True, shawl="N_Shawl", belly=0.45)), chair()], C)
