"""Paints the trees' textures: assets/textures/trees/trees.png and trees_n.png.

One picture of 5 x 4 squares each, which Godot imports as texture arrays (see
TreeLooks.gd for what square is which). Everything is painted here, by sums; the
leaf and bark painters began as those of the "golden frontier" look samples.

A colour square is not a colour but how much lighter or darker than the tree's
own colour each point is, so one leaf serves many trees. Light = 3 * value^2,
in linear light. Alpha cuts leaves out; on bark it says where glowing cracks are.

    python3 make_textures.py      (needs numpy and pillow)
"""
import os
import numpy as np
from concurrent.futures import ProcessPoolExecutor
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "textures", "trees")
N = 1024
SQUARE = 512
COLS, ROWS = 5, 4


def noise(beta, seed, ax=1., ay=1., lo=0, hi=1e9):
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((N, N)))
    k = np.fft.fftfreq(N) * N
    kx, ky = np.meshgrid(k * ax, k * ay)
    q = np.sqrt(kx * kx + ky * ky)
    q[0, 0] = 1
    g = np.where((q >= lo) & (q <= hi), q ** (-beta / 2), 0)
    g[0, 0] = 0
    v = np.real(np.fft.ifft2(f * g))
    return v / v.std()


def S(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def warp(a, dx, dy):
    y, x = np.mgrid[0:N, 0:N]
    return a[(y + dy).astype(int) % N, (x + dx).astype(int) % N]


def cells(pts, seed, sx=1., sy=1.):
    r = np.random.default_rng(seed)
    p = r.random((pts, 2))
    y, x = np.mgrid[0:N, 0:N] / N
    d1 = np.full((N, N), 9.)
    d2 = d1.copy()
    idx = np.zeros((N, N), int)
    for i, (a, b) in enumerate(p):
        dx = np.abs(x - a); dx = np.minimum(dx, 1 - dx) * sx
        dy = np.abs(y - b); dy = np.minimum(dy, 1 - dy) * sy
        d = np.sqrt(dx * dx + dy * dy)
        c = d < d1
        d2 = np.where(c, d1, np.minimum(d2, d))
        d1 = np.where(c, d, d1)
        idx = np.where(c, i, idx)
    return d1, d2, idx, r.random(pts)


# --- Bark: returns (light 0.., height, glow mask) ------------------------------

def plates(seed, sx, sy, pts, dark=.30, wide=.055):
    d1, d2, i, r = cells(pts, seed, sx, sy)
    w = noise(2.2, seed + 1) * 9
    e = warp(d2 - d1, w, w * .6)
    i = warp(i, w, w * .6)
    m = S(.004, wide, e)
    g = noise(1.6, seed + 2, .22, 1., 3)
    f = noise(.9, seed + 3, 1, 1, 20)
    light = dark + m * (.72 + r[i] * .34) + g * .10 + f * .07
    return light, m * 1.6 + g * .2 + f * .12, None


def fibre(seed):
    # Long ropy strands: redwood, cypress, willow.
    a = noise(1.5, seed, 1., .07, 3, 90)
    b = noise(1.0, seed + 1, 1., .05, 30)
    w = noise(2.6, seed + 2) * 14
    ridge = warp(1 - np.abs(a) * .9, w, 0 * w)
    furrow = S(-.35, .55, ridge)
    return .34 + furrow * .72 + b * .09 + noise(2.6, seed + 4) * .06, furrow * 1.5 + b * .2, None


def birch(seed):
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:N, 0:N]
    light = 1.04 + noise(1.8, seed + 1, .3, 1.) * .05
    h = noise(1.6, seed + 2, .25, 1., 3) * .15
    dark = np.zeros((N, N))
    for k in range(150):
        cx, cy = r.uniform(0, N, 2)
        L = r.uniform(18, 95) * (1.6 if k < 14 else 1.)
        T = r.uniform(2, 6) * (2.6 if k < 14 else 1.)
        dx = np.abs(x - cx); dx = np.minimum(dx, N - dx)
        dy = y - cy; dy = (dy + N / 2) % N - N / 2
        dy = dy + np.sin(x * .05 + k) * 1.8
        dark = np.maximum(dark, S(1.05, .7, (dx / L) ** 2 + (dy / T) ** 2))
    for k in range(5):   # the eyes where branches fell off
        cx, cy = r.uniform(0, N, 2)
        dx = np.abs(x - cx); dx = np.minimum(dx, N - dx)
        dy = (y - cy + N / 2) % N - N / 2
        arch = dy + (dx / 46.) ** 2 * 26
        dark = np.maximum(dark, S(13, 4, np.abs(arch)) * S(78, 50, dx))
        dark = np.maximum(dark, S(1.1, .7, (dx / 30.) ** 2 + ((dy - 14) / 17.) ** 2))
    return light * (1 - dark * .93) + dark * .06, h - dark * .8, None


def rings(seed):
    # A palm's: leaf scars round and round, split by short cracks.
    y, x = np.mgrid[0:N, 0:N] / N
    w = noise(2.4, seed, 1., .5) * .010
    t = ((y + w) * 9) % 1.
    lip = S(0, .10, t) * S(1., .55, t)
    crack = S(1.0, 2.2, noise(1.2, seed + 2, 1., .12, 6))
    f = noise(1.1, seed + 3, 1., .3, 12)
    return .36 + lip * .75 - crack * .28 * lip + f * .07, lip * 1.7 - crack * .5 + f * .15, None


def smooth(seed):
    a = noise(3.0, seed, .55, 1.)
    fold = 1 - np.abs(noise(2.4, seed + 1, .35, 1., 2, 40))
    f = noise(1.0, seed + 2, .6, 1., 16)
    pore = S(1.9, 2.8, noise(.8, seed + 3, .3, 1., 14))
    return .95 + a * .10 + fold * .08 + f * .05 - pore * .35, fold * .5 + f * .12 - pore * .5, None


def dead(seed):
    g = noise(1.5, seed, 1., .09, 2)
    fine = noise(.7, seed + 1, 1., .03, 30)
    w = noise(3, seed + 2, 1., .4) * 9
    g = warp(g, w, 0 * w)
    d1, _, _, _ = cells(5, seed + 3, 2.6, 1.)
    knot = np.exp(-(d1 / .05) ** 2)
    ring = np.sin(d1 * 300 + g * .6) * np.exp(-(d1 / .14) ** 2)
    crack = S(1.35, 2.1, noise(1.1, seed + 4, 1., .035, 5))
    return (.92 + g * .13 + fine * .07 + ring * .12 - knot * .5) * (1 - crack * .75), \
        g * .16 + fine * .12 - crack * 1.6 - knot * .3 + ring * .1, None


def char(seed):
    # Alligatored charcoal; the cracks are what glows.
    d1, d2, i, r = cells(120, seed, 1.9, 1.)
    w = noise(2.2, seed + 1) * 7
    e = warp(d2 - d1, w, w)
    i = warp(i, w, w)
    m = S(.003, .034, e)
    f = noise(1.1, seed + 3, 1, 1, 14)
    glow = S(.022, .002, e) * S(-.5, .9, noise(2.6, seed + 5))
    return .42 + m * (.55 + r[i] * .4) + f * .10, m * 1.6 + f * .18, glow


def cap(seed):
    # A mushroom's skin: pale spots, thicker toward the rim (the bottom).
    light = .92 + noise(2.6, seed) * .07 + noise(1.2, seed + 1, 1., .2, 8) * .04
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:N, 0:N]
    spot = np.zeros((N, N))
    for k in range(46):
        cx, cy, R = r.uniform(0, N), r.uniform(.06, .94) * N, r.uniform(16, 52)
        dx = np.abs(x - cx); dx = np.minimum(dx, N - dx)
        spot = np.maximum(spot, S(1.05, .75, np.sqrt(dx * dx + (y - cy) ** 2) / R + noise(2., seed + 9) * .05))
    return light + spot * .85, spot * 1.2 + noise(2., seed + 2) * .1, np.clip(.25 + spot * .75, 0, 1)


def gills(seed):
    x = np.mgrid[0:N, 0:N][1] / N
    t = np.abs(((x * 26 + noise(3, seed, 1., .1) * .05) % 1.) - .5) * 2
    b = S(.05, .8, t)
    return .45 + b * .75, b * 1.4, .35 + b * .65


# --- Leaves ---------------------------------------------------------------------

class Card:
    def __init__(self, seed):
        self.col = np.zeros((N, N, 3))
        self.al = np.zeros((N, N))
        self.r = np.random.default_rng(seed)

    def leaf(self, x, y, ang, L, W, c, tip=1., vein=.10):
        R = int(L * 1.1) + 2
        x0, x1 = max(int(x - R), 0), min(int(x + R), N)
        y0, y1 = max(int(y - R), 0), min(int(y + R), N)
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1]
        dx, dy = xx - x, yy - y
        u = (dx * np.cos(ang) + dy * np.sin(ang)) / L
        v = (-dx * np.sin(ang) + dy * np.cos(ang)) / W
        prof = np.where((u > 0) & (u < 1), np.sin(np.pi * np.clip(u, 0, 1) ** tip), 0)
        m = np.abs(v) < prof
        sh = (1. + .22 * np.sign(v) * (np.abs(v) > vein + .02) - .25 * (np.abs(v) <= vein) + .18 * u)[..., None]
        self.col[y0:y1, x0:x1][m] = (np.array(c) * sh)[m]
        self.al[y0:y1, x0:x1][m] = 1


TWIG = (.30, .20, .12)


def bough(c):
    # One bough, stem at left middle, sprays of needles both sides.
    r = c.r
    c.leaf(0, N / 2, 0, N * .97, N * .013, TWIG, .5)
    for i in range(34):
        t = i / 34
        x = N * (.02 + .90 * t)
        for s in (-1, 1):
            a = s * (1.02 - .45 * t) + r.normal(0, .08)
            L = N * (.44 * (1 - t) ** .75 + .07) * r.uniform(.74, 1.08)
            for k in range(int(L / 4.6)):
                u = k * 4.6
                px, py = x + np.cos(a) * u, N / 2 + np.sin(a) * u
                g = r.uniform(.70, 1.2) * (.62 + .75 * u / L)
                for q in (-1, 1):
                    c.leaf(px, py, a + q * r.uniform(.45, .75), N * .046, N * .0046, (.155 * g, .27 * g, .125 * g))


def snow(c):
    # What lies on a bough: the same shape, in clots along the sprays.
    r = c.r
    for i in range(30):
        t = i / 30
        x = N * (.05 + .86 * t)
        for s in (-1, 1):
            a = s * (1.02 - .45 * t) + r.normal(0, .06)
            L = N * (.36 * (1 - t) ** .75 + .05) * r.uniform(.6, 1.)
            for k in range(int(L / 20)):
                if r.random() < .62:
                    u = k * 20
                    g = r.uniform(.9, 1.05)
                    c.leaf(x + np.cos(a) * u, N / 2 + np.sin(a) * u, a, N * r.uniform(.05, .09), N * r.uniform(.010, .017), (g, g, g * 1.03), .8, 0)


def broad(c0, L, W, cnt, spread=.42, shape=None):
    def f(c):
        r = c.r
        for i in range(9):
            c.leaf(N / 2, N / 2, r.uniform(0, 6.28), N * spread, N * .007, TWIG, .4)
        for i in range(cnt):
            q = i / cnt
            rad = N * spread * np.sqrt(r.random())
            a = r.uniform(0, 6.28)
            g = r.uniform(.62, 1.) + .42 * q
            h = r.normal(0, .06)
            col = (c0[0] * g * (1 + h), c0[1] * g, c0[2] * g * (1 - h))
            x, y = N / 2 + np.cos(a) * rad, N / 2 + np.sin(a) * rad
            ang = a + r.normal(0, .9)
            l = N * L * r.uniform(.7, 1.2)
            if shape == "maple":
                for k, m in ((-1.9, .55), (1.9, .55), (-.95, .85), (.95, .85), (0, 1.)):
                    c.leaf(x, y, ang + k, l * m, N * W, col, .75)
            elif shape == "flower":
                l *= .55
                for k in range(5):
                    c.leaf(x, y, ang + k * 1.2566, l, l * .42, col, .62, .04)
                c.leaf(x - l * .16, y, 0, l * .32, l * .16, (c0[0] * .7, c0[1] * .32, c0[2] * .36))
            else:
                c.leaf(x, y, ang, l, N * W, col, .8)
    return f


def frond(c):
    r = c.r
    c.leaf(0, N / 2, 0, N * .99, N * .014, (.52, .50, .24), .5)
    for i in range(60):
        t = i / 60
        x = N * (.05 + .90 * t)
        for s in (-1, 1):
            g = r.uniform(.72, 1.2)
            c.leaf(x, N / 2, s * (1. - .55 * t) + r.normal(0, .06), N * .47 * np.sin(np.pi * (.12 + .80 * t)) ** .7,
                N * .0105, (.33 * g, .45 * g, .17 * g), .6)


def strands(c):
    # Long hanging whips of narrow leaves, from the top edge down.
    r = c.r
    for i in range(26):
        x = N * r.uniform(.06, .94)
        L = N * r.uniform(.55, .97)
        bend = r.normal(0, .035)
        for k in range(int(L / 13)):
            u = k * 13
            px = x + np.sin(u / N * 2.4 + i) * N * .018 + bend * u
            g = r.uniform(.66, 1.15) * (.72 + .5 * u / N)
            for q in (-1, 1):
                c.leaf(px, u, np.pi / 2 + q * r.uniform(.25, .6), N * r.uniform(.040, .058), N * .0072, (.36 * g, .42 * g, .15 * g), .8)


def finish_leaf(seed, paint):
    c = Card(seed)
    paint(c)
    lin = np.clip(c.col, 0, None) ** 2.2
    on = c.al > 0
    # Alike in brightness and colour: only what differs from the middle stays.
    mean = np.median(lin[on], axis=0)
    f = lin / np.maximum(mean, 1e-4)
    f = f * .8 + f.mean(2, keepdims=True) * .2
    # The colour carried out past the edge, so far-off leaves do not fringe.
    a = np.asarray(Image.fromarray((c.al * 255).astype(np.uint8)).resize((SQUARE, SQUARE), Image.BOX)) / 255.
    fs = np.stack([np.asarray(Image.fromarray((f[..., k] * c.al).astype(np.float32)).resize((SQUARE, SQUARE), Image.BOX)) for k in range(3)], -1)
    ok = a > .02
    fs = np.where(ok[..., None], fs / np.maximum(a, .02)[..., None], 0)
    fill = ok.copy()
    for _ in range(40):
        acc = np.zeros_like(fs); w = np.zeros(a.shape)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            acc += np.roll(fs * fill[..., None], (dy, dx), (0, 1)); w += np.roll(fill, (dy, dx), (0, 1))
        new = (~fill) & (w > 0)
        fs[new] = acc[new] / w[new][:, None]
        fill |= new
    fs[~fill] = 1.
    return fs, a, np.dstack([np.full(a.shape, .5)] * 2 + [np.ones(a.shape)])


def finish_bark(out, depth=1.9):
    light, h, glow = out
    small = lambda v: np.asarray(Image.fromarray(v.astype(np.float32)).resize((SQUARE, SQUARE), Image.BOX))
    light = np.clip(small(light), .03, None) ** 1.35
    h = small(h)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * depth
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth
    l = np.sqrt(gx * gx + gy * gy + 1)
    n = np.dstack([-gx / l * .5 + .5, gy / l * .5 + .5, 1 / l * .5 + .5])
    g = small(glow) if glow is not None else np.zeros_like(light)
    return np.repeat(light[..., None], 3, 2), np.clip(g, 0, 1), n


JOBS = [
    ("white", None),
    ("bark", lambda: plates(10, 2.6, 1., 70)),  # 1 pine
    ("bark", lambda: plates(20, 4.4, 1., 110, .26)),  # 2 oak
    ("bark", lambda: fibre(31)),  # 3 redwood, willow, cypress
    ("bark", lambda: birch(41)),  # 4 birch
    ("bark", lambda: rings(51)),  # 5 palm
    ("bark", lambda: smooth(61)),  # 6 baobab, maple, ebony
    ("bark", lambda: dead(71)),  # 7 dead wood
    ("bark", lambda: char(81)),  # 8 charcoal
    ("leaf", (90, bough)),                                   # 9 needles
    ("leaf", (91, broad((.33, .40, .13), .070, .021, 560))),  # 10 oak
    ("leaf", (92, broad((.62, .36, .13), .062, .011, 330, .40, "maple"))),  # 11 maple
    ("leaf", (97, broad((.27, .35, .14), .046, .014, 640))),  # 12 small leaves
    ("leaf", (98, broad((.62, .50, .55), .060, .02, 520, .42, "flower"))),  # 13 blossom
    ("leaf", (93, frond)),                                   # 14 palm frond
    ("leaf", (99, strands)),                                 # 15 hanging strands
    ("leaf", (90, snow)),                                    # 16 snow on a bough
    ("bark", lambda: cap(101)),  # 17 mushroom skin
    ("bark", lambda: gills(111)),  # 18 gills
    ("white", None),
]


def make(i):
    kind, what = JOBS[i]
    if kind == "white":
        one = np.ones((SQUARE, SQUARE))
        return np.dstack([one] * 3), one, np.dstack([one * .5, one * .5, one])
    return finish_bark(what()) if kind == "bark" else finish_leaf(*what)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(6) as ex:
        done = list(ex.map(make, range(len(JOBS))))
    sheet = np.zeros((ROWS * SQUARE, COLS * SQUARE, 4))
    norm = np.zeros((ROWS * SQUARE, COLS * SQUARE, 3))
    for i, (f, a, n) in enumerate(done):
        y, x = i // COLS * SQUARE, i % COLS * SQUARE
        sheet[y:y + SQUARE, x:x + SQUARE, :3] = np.sqrt(np.clip(f, 0, 3) / 3)
        sheet[y:y + SQUARE, x:x + SQUARE, 3] = a
        norm[y:y + SQUARE, x:x + SQUARE] = n
    Image.fromarray((np.clip(sheet, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{OUT}/trees.png")
    Image.fromarray((np.clip(norm, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{OUT}/trees_n.png")
