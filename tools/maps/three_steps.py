"""Draws the land of the Three Steps map: data/maps/three_steps.bin.

    python3 tools/maps/three_steps.py [preview.png]      (needs numpy, scipy; pillow)

Everything is in metres: x east, z south, home at 0,0, the map 6 km across. The
file is zlib over 1001 x 1001 grid points, 6 m apart, row by row from the north
west corner: height (float32), standing water's level (float32, -99 where there
is none; the sea and the Low Lake are at 0 and not in it), metres to the nearest
river or lake (byte, 255 at most), biome (byte, Terrain.Biome) and region (byte,
an index into ThreeSteps.REGIONS). See scripts/world/ThreeSteps.gd, which holds
the names, the roads and what stands where; run this again after changing the
land, and copy the falls it prints into ThreeSteps.FALLS.
"""
import os, sys, zlib
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree

N, H, M = 1001, 3000.0, 6.0
HIGH, MIDDLE = 56.0, 16.0          # the lakes' levels (the Low Lake is the sea's)
TARN = 40.0                        # Frostpan's ice

def ribbon(p, w):
    """The outline of a band along `p`, `w` metres either side."""
    p = [np.array(q, float) for q in p]; n = len(p); left, right = [], []
    for i in range(n):
        t = p[min(i + 1, n - 1)] - p[max(i - 1, 0)]; t /= np.hypot(*t); s = np.array([-t[1], t[0]])
        left.append(tuple(p[i] + s * w[i])); right.append(tuple(p[i] - s * w[i]))
    t = p[-1] - p[-2]; t /= np.hypot(*t); u = p[0] - p[1]; u /= np.hypot(*u)
    return left + [tuple(p[-1] + t * w[-1] * .8)] + right[::-1] + [tuple(p[0] + u * w[0] * .8)]

def blob(c, rx, rz, m, rot=0.0):
    out = []
    for i, k in enumerate(m):
        a = 2 * np.pi * i / len(m); x, z = rx * k * np.cos(a), rz * k * np.sin(a)
        out.append((c[0] + x * np.cos(rot) - z * np.sin(rot), c[1] + x * np.sin(rot) + z * np.cos(rot)))
    return out

# The outline, clockwise from the north west cape, and the sea's arms cut into it:
# the North Fjord, the Sound (up to the harbour south of home), the West Loch and
# the bight north of the Neck.
COAST = [(-2620,-1850),(-2350,-2500),(-1750,-2380),(-1250,-2720),(-500,-2480),(-150,-2700),(700,-2620),(1150,-2350),(1650,-2680),
    (2250,-2250),(2100,-1700),(2620,-1350),(2350,-850),(2780,-350),(2560,250),(2700,700),(2250,980),(1850,1010),(1640,1240),
    (1760,1450),(2230,1440),(2420,1750),(2720,2060),(2380,2330),(2400,2640),(1900,2560),(1560,2760),(1330,2480),(980,2420),(1130,2020),(1060,1720),(1330,1330),(1120,1180),
    (820,1420),(700,2050),(760,2520),(260,2700),(-220,2380),(-700,2660),(-1250,2420),(-1700,2700),(-2350,2520),(-2650,1950),
    (-2280,1450),(-2600,1000),(-2300,520),(-2720,50),(-2480,-600),(-2180,-1150)]
SEA_ARMS = [ribbon([(480,-2800),(400,-2250),(560,-1850),(500,-1480)],[150,95,75,35]),
    ribbon([(900,2750),(960,2000),(640,1350),(330,1040)],[230,190,130,75]), ribbon([(640,1350),(980,1130)],[90,35]),
    ribbon([(-2900,300),(-2250,330),(-1900,180)],[150,85,35]), ribbon([(2900,-900),(2350,-640),(2050,-700)],[110,70,30]),
    ribbon([(-1500,2800),(-1420,2250)],[120,45])]
ISLES = [blob((2620,-1950),110,190,[1,.7,1.2,.8,1.1],.6), blob((-2750,-1250),80,170,[1,.7,1.2,.8],.2), blob((180,2860),130,60,[1,.7,1.2,.8],.1),
    blob((2760,1330),150,90,[1,.65,1.2,.8,1.1],.5), blob((960,1690),70,45,[1,.7,1.2,.8],.4), blob((-2720,2560),90,70,[1,.7,1.2,.8],0)]
HIGH_LAKE = [ribbon([(-1650,-1500),(-1250,-1720),(-820,-1620),(-640,-1850)],[60,170,140,45]), ribbon([(-1250,-1720),(-1330,-2050)],[90,40]),
    ribbon([(-1000,-1680),(-1010,-1420)],[100,55])]
MIDDLE_LAKE = [ribbon([(-1010,-830),(-820,-520),(-640,-180),(-660,230)],[55,130,185,70]),
    ribbon([(-820,-520),(-1180,-330),(-1430,-420)],[95,85,35]), ribbon([(-680,-300),(-470,-520)],[90,35])]
LOW_LAKE = [ribbon([(-900,880),(-1120,1120),(-1050,1480),(-700,1720)],[70,190,170,50]),
    ribbon([(-1120,1120),(-1560,1060),(-1800,1230)],[130,110,40]), ribbon([(-1050,1480),(-1300,1790)],[110,40])]
LAKE_ISLES = [blob((-655,-215),85,62,[1,.7,1.15,.8,1.1],.8), blob((-1130,1270),120,58,[1,.65,1.2,.8,1.1,.7],.1),
    blob((-1130,-1690),62,42,[1,.7,1.2,.8],.1)]
# Flat ice for a good 90 m all round the track on it.
FROSTPAN = blob((-1930,-1928),272,206,[1,.96,1.04,.98,1.03,.95],.35)
TOP_RIVER = [(-1010,-1440),(-1070,-1230),(-960,-1040),(-1000,-860)]
LOW_RIVER = [(-660,220),(-760,400),(-720,600),(-890,890)]
BOG_RIVER = [(-1790,1220),(-1950,1480),(-1820,1760),(-2080,2020),(-2230,2420),(-2330,2620)]
BEAVER_ARM = [(1010,-1700),(1160,-1330),(950,-960),(1060,-560),(880,-180),(960,240),(720,560),(610,830),(340,1050)]
WOOD, SWAMP, DESERT, MOUNTAIN, TAIGA, SNOW, ICE, ASH = range(8)
# The same order as ThreeSteps.REGIONS: biome, middle.
REGIONS = [(SNOW,(-800,-2250)),(SNOW,(-1850,-1950)),(TAIGA,(1500,-2050)),(TAIGA,(-250,-1000)),(MOUNTAIN,(0,-1750)),
    (MOUNTAIN,(-2050,-600)),(DESERT,(2150,-550)),(DESERT,(2050,450)),(WOOD,(0,0)),(WOOD,(-1450,350)),(WOOD,(1000,450)),
    (SWAMP,(-1750,1700)),(SWAMP,(-950,2150)),(ASH,(1750,2050)),(WOOD,(100,1700)),(TAIGA,(1050,-1250))]
# How hard the land rises where, which water then wears down: line, reach, strength.
RANGES = [([(-250,-2350),(-330,-1950),(-120,-1580),(200,-1320),(330,-950)],470,105),([(-120,-1580),(330,-1750)],290,55),
    ([(-2330,-1250),(-2080,-800),(-1870,-330),(-1980,20)],400,80),([(-1870,-330),(-1560,-700)],270,42),
    ([(1520,-1500),(1640,-1000),(1560,-520),(1700,-80),(1620,330)],310,36),
    ([(-520,620),(-200,860),(60,1250),(-80,1600)],260,11),([(1250,560),(1150,900)],240,12)]
VOLCANO = (1760,2060,560)
VOLCANO_TOP, CRATER = 300.0, 60.0
# The race tracks' middles, and the climb, where the land is eased for them.
TRACK_GROUND = [((-305,110),215,150),((2180,140),230,330),((-950,2190),220,190)]
CLIMB = [(680,-1171),(607,-1240),(548,-1331),(515,-1410),(420,-1455),(324,-1475),(285,-1540),(240,-1570),(168,-1579),(110,-1561)]
# The desert road, kept west of the Redrock Rally.
DESERT_ROAD = [(1830,-130),(1860,30),(1835,200),(1800,380),(1785,560),(1760,840),(1660,1010),(1560,1160)]
# The foot of the Stairs, brought down to the Low Lake's shore.
LANDING = [(-722,770),(-752,850),(-790,920)]
# The way through the red mesas, cut down between walls.
REDCUT = [(1330,250),(1500,170),(1620,90),(1690,-60),(1830,-130),(1960,-250),(2060,-330)]
# Where that is narrowest, and rocks come down (Slide Corner).
NARROWS = [(1640,60),(1760,-110)]
# Homely country, where the hills are drawn round and high enough to look over.
KNOLLS = [((330,-430),190,24),((-330,-330),150,18),((620,120),170,20),((470,-640),200,26),((-1230,60),220,28),((1240,150),190,22),
    ((180,2050),230,30),((-300,1980),190,20),((420,1700),150,18),((-1650,480),190,20)]

def spline(p, closed=False, n=14):
    p = [np.array(q, float) for q in p]; L = len(p); out = []
    for i in range(L if closed else L - 1):
        a, b, c, d = [p[j % L] if closed else p[min(max(j, 0), L - 1)] for j in (i - 1, i, i + 1, i + 2)]
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(.5 * ((2*b) + (-a+c)*t + (2*a-5*b+4*c-d)*t*t + (-a+3*b-3*c+d)*t**3)))
    return out if closed else out + [tuple(p[-1])]

axis = np.arange(N) * M - H
X, Z = np.meshgrid(axis, axis)
POINTS = np.stack([X.ravel(), Z.ravel()], 1)

def noise(cell, seed, octaves=4):
    r = np.random.default_rng(seed); out = np.zeros((N, N)); amp = 1.0; total = 0.0
    for _ in range(octaves):
        k = max(2, int(2 * H / cell) + 3); c = np.linspace(0, k - 3, N) + 1
        yy, xx = np.meshgrid(c, c, indexing='ij')
        out += nd.map_coordinates(r.standard_normal((k, k)), [yy, xx], order=3) * amp
        total += amp * amp; amp *= .5; cell /= 2
    return out / np.sqrt(total)

def mask(outlines):
    im = Image.new('L', (N, N)); d = ImageDraw.Draw(im)
    for q in outlines: d.polygon([((a[0] + H) / M, (a[1] + H) / M) for a in spline(q, True)], fill=255)
    return np.array(im) > 0

def inside(m):
    """Metres inside a mask, negative outside it."""
    return (nd.distance_transform_edt(m) - nd.distance_transform_edt(~m)) * M

def walk(path, step=2.0):
    q = spline(path, n=40)
    return np.array([p for a, b in zip(q, q[1:]) for p in np.linspace(a, b, max(2, int(np.hypot(a[0]-b[0], a[1]-b[1]) / step)), endpoint=False)])

def dist(path):
    return cKDTree(walk(path)).query(POINTS, workers=-1)[0].reshape(N, N)

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def lower(h, d, near, far, floor):
    """Brings the land down to `floor` within `near` metres, easing out by `far`."""
    return np.where(h > floor, floor + (h - floor) * smooth(near, far, d), h)

STEP = 4                           # the water works on a grid this much coarser

def erode(rise, base, fixed, rounds=70, dt=1.0, seed=51):
    """Land that rises at `rise` and is worn down by the rain running off it to
    the cells in `fixed`, which stay at `base`: valleys, spurs and gullies."""
    import heapq
    n = rise.shape[0]; dx = M * STEP; flat = n * n
    rng = np.random.default_rng(seed)
    h = (base + np.where(fixed, 0, 1 + rng.random((n, n)) * 2)).ravel(); rise = rise.ravel(); fix = fixed.ravel()
    fix = fix.copy(); edge = np.zeros((n, n), bool); edge[[0, -1]] = edge[:, [0, -1]] = True; fix |= edge.ravel()
    around = [(-1, 1.0), (1, 1.0), (-n, 1.0), (n, 1.0), (-n-1, 1.414), (-n+1, 1.414), (n-1, 1.414), (n+1, 1.414)]
    fixed_list = np.flatnonzero(fix).tolist(); up = (rise * dt).tolist()
    for _ in range(rounds):
        # Every cell's way down, found from the water up, so nothing is a pit.
        z = h.tolist(); to = [-1] * flat; far = [1.0] * flat; order = []; seen = bytearray(flat); heap = []
        for i in fixed_list: seen[i] = 1
        heap = [(z[i], i) for i in fixed_list]; heapq.heapify(heap)
        while heap:
            level, i = heapq.heappop(heap); order.append(i)
            if edge.flat[i]: continue
            for d, w in around:
                k = i + d
                if not seen[k]:
                    seen[k] = 1; to[k] = i; far[k] = w
                    heapq.heappush(heap, (max(z[k], level + 1e-3), k))
        # The steepest way down where there is one.
        H2 = np.array(z); best = np.zeros(flat); pick = np.array(to); dist_ = np.array(far); rank = np.empty(flat, int); rank[:] = flat
        rank[order] = np.arange(len(order))
        inner = np.flatnonzero(~fix)
        for d, w in around:
            fall = (H2[inner] - H2[inner + d]) / w; ok = (fall > best[inner]) & (rank[inner + d] < rank[inner])
            at = inner[ok]; best[at] = fall[ok]; pick[at] = at + d; dist_[at] = w
        to = pick.tolist(); far = (dist_ * dx).tolist(); area = [dx * dx] * flat
        for i in reversed(order):
            if to[i] >= 0: area[to[i]] += area[i]
        for i in order:
            r = to[i]
            if r < 0: continue
            f = dt * .06 * area[i] ** .5 / far[i]
            v = (z[i] + up[i] * .06 + f * z[r]) / (1 + f)
            z[i] = min(v, z[r] + .85 * far[i])           # no slope stands steeper than scree
        h = np.array(z)
    return h.reshape(n, n)

def main():
    sea = inside(mask([COAST]) & ~mask(SEA_ARMS) | mask(ISLES)) + noise(420, 11, 5) * 34 + noise(140, 12, 4) * 17
    wx, wz = X + noise(480, 21, 5) * 190, Z + noise(480, 22, 5) * 190
    region = np.argmin(np.stack([np.hypot(wx - c[0], wz - c[1]) for _, c in REGIONS]), 0)
    kind = np.array([b for b, _ in REGIONS])[region]
    hills = noise(170, 32, 3)
    # --- the lie of the land: how hard it rises, worn down by its own water
    islands = mask(LAKE_ISLES)
    lakes = [inside(mask(q) & ~islands) + noise(130, 71, 3) * 9 for q in (HIGH_LAKE, MIDDLE_LAKE, LOW_LAKE)]
    bog_d, beaver_d = dist(BOG_RIVER), dist(BEAVER_ARM); top_d, low_d = dist(TOP_RIVER), dist(LOW_RIVER)
    rise = np.zeros((N, N)); total = np.zeros((N, N))
    for b, u in {WOOD: 3.4, SWAMP: .25, DESERT: 2.4, MOUNTAIN: 12, TAIGA: 5.5, SNOW: 6.5, ASH: 3.0}.items():
        w = nd.gaussian_filter((kind == b).astype(float), 16); rise += w * u; total += w
    rise = rise / total * np.clip(1 + .5 * noise(520, 31, 4), .25, 2.2); peaks = np.zeros((N, N))
    for path, reach, top in RANGES:
        peaks = np.maximum(peaks, np.clip(1 - dist(path) / reach, 0, 1) ** .8 * top * np.clip(1 + .35 * noise(330, 41, 3), .45, 1.6))
    rise = np.maximum(rise, peaks); rise *= smooth(20, 260, np.hypot(X, Z))
    lines = np.minimum(np.minimum(bog_d, beaver_d), np.minimum(top_d, low_d))
    water_on = (lines < 16) | (np.maximum.reduce(lakes) > 0) | (sea < 0)
    base = np.where(sea < 0, 0, np.where(lakes[0] > 0, HIGH, np.where(lakes[1] > 0, MIDDLE, 1.0)))
    base = np.where((top_d < 16) & (lakes[0] <= 0) & (lakes[1] <= 0), np.where(Z < -1230, HIGH, 20), base)
    base = np.where((low_d < 16) & (lakes[1] <= 0) & (lakes[2] <= 0), np.where(Z < 430, MIDDLE, 1.5), base)
    s = slice(None, None, STEP)
    worn = erode(rise[s, s], base[s, s], nd.binary_dilation(water_on, iterations=1)[s, s])
    c = np.linspace(0, worn.shape[0] - 1, N); cz, cx = np.meshgrid(c, c, indexing='ij')
    h = nd.map_coordinates(nd.gaussian_filter(worn, .55), [cz, cx], order=3)
    # --- each country's own ground on top of that
    bumps = noise(60, 33, 2); m = noise(330, 34, 3); mesa = smooth(.15, .3, m) * 20 + smooth(.75, .95, m) * 18
    bog = .5 + .55 * noise(95, 35, 3); round_hills = np.maximum(noise(300, 36, 2), 0) ** 1.4 * 9
    extra = {WOOD: 3 + round_hills + .5 * bumps, SWAMP: np.where(bog < .05, -.9, np.maximum(bog, .35)), DESERT: 3 + mesa + .5 * bumps,
        MOUNTAIN: 3 + 3 * hills + 1.2 * bumps, TAIGA: 3 + 2.5 * np.maximum(hills, -1) + .8 * bumps, SNOW: 3 + 2 * hills, ASH: 4 + 4 * hills + bumps}
    add = np.zeros((N, N)); total = np.zeros((N, N))
    for b, e in extra.items():
        w = nd.gaussian_filter((kind == b).astype(float), 9); add += w * e; total += w
    marsh = nd.gaussian_filter((kind == SWAMP).astype(float), 9)
    h = h * (1 - .8 * marsh) + add / total
    for c, r, top in KNOLLS:
        h += top * smooth(1, 0, np.hypot(X - c[0], Z - c[1]) / r) * (1 + .12 * hills)
    home = 1 - smooth(120, 280, np.hypot(X, Z)); h = h * (1 - home) + (3.4 + .5 * bumps) * home
    peaks = np.where(rise > 14, h, 0)
    # --- the volcano, gullied down its sides
    a = np.arctan2(Z - VOLCANO[1], X - VOLCANO[0]); v = np.hypot(X - VOLCANO[0], Z - VOLCANO[1]) / VOLCANO[2]; crater = CRATER / VOLCANO[2]
    folds = np.clip(np.abs(noise(230, 61, 3)) * .8 + sum(np.abs(np.sin(a * k + p + 2.6 * noise(420, 60 + k, 3) * v)) * g for k, p, g in ((3, .3, .35), (7, 1.1, .25))), 0, 1)
    cone = np.clip(1 - v, 0, 1) ** 1.45 * VOLCANO_TOP * (1 - .5 * (1 - folds) * smooth(crater * 1.6, .45, v)); rim = (1 - crater) ** 1.45 * VOLCANO_TOP
    cone = np.where(v < crater, rim - 52 * (1 - smooth(.55 * crater, crater, v)), cone)
    h = np.where(v < 1, np.maximum(cone + h * np.clip(v, 0, 1), h * .3), h)
    # --- easier going where there is racing
    soft = nd.gaussian_filter(h, 22)
    for c, rx, rz in TRACK_GROUND:
        w = .75 - .75 * smooth(1.05, 1.6, np.hypot((X - c[0]) / rx, (Z - c[1]) / rz)); h = h * (1 - w) + soft * w
        h = np.where(w > .5, np.maximum(h, .7), h)              # no pools across a track
    w = (1 - smooth(15, 90, dist(CLIMB))) * .75; h = h * (1 - w) + nd.gaussian_filter(h, 14) * w
    w = (1 - smooth(20, 95, dist(DESERT_ROAD))) * .92; h = h * (1 - w) + nd.gaussian_filter(h, 16) * w
    cut = dist(REDCUT); tight = smooth(110, 40, dist(NARROWS))
    walls = np.maximum(h, 9 + 24 * tight * smooth(75, 50, cut))
    h = np.where((h > 9) & (kind == DESERT), 9 + (walls - 9) * smooth(17 - 7 * tight, 40 + 9 * noise(70, 96, 2) * (1 - tight) - 11 * tight, cut), h)
    # Beaches here, cliffs there: how quickly the land comes up from the sea.
    h = 1.3 + (h - 1.3) * smooth(0, 1, sea / np.clip(110 + 75 * noise(600, 13, 3), 30, 230))
    # --- water: the lakes, each lifted to its level, and the rivers between
    water = np.full((N, N), -99.0)
    h = lower(h, bog_d, 14, 110, 1.5); h = lower(h, beaver_d, 12, 90, 1.8)
    for q, level, reach in ((lakes[0], HIGH, 420), (lakes[1], MIDDLE, 330)):
        shore = level + 1.6 + np.clip(-q, 0, 60) * .05 + 1.2 * np.clip(noise(110, 77, 3), 0, 2)
        h = np.where(h < shore, h + (shore - h) * (1 - smooth(45, reach, -q)), h)
        h = lower(h, -q, 6, 150, level + 1.4)
    h = lower(h, -lakes[2], 8, 150, 1.3); h = lower(h, dist(LANDING), 22, 130, 2.0)
    falls = []; river_d = [bog_d, beaver_d]
    for i, (path, a, b, share, foot, half) in enumerate(((TOP_RIVER, HIGH, MIDDLE, .42, 20.0, 15.0), (LOW_RIVER, MIDDLE, 0.0, .60, 1.5, 13.0))):
        p = walk(path); along = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
        d, k = cKDTree(p).query(POINTS, workers=-1); d = d.reshape(N, N); t = along[k].reshape(N, N); end = along[-1]; lip = end * share
        level = lambda t, lip: np.where(t < lip, a - .8 * t / lip, foot + (b - foot) * np.clip((t - lip) / (end - lip), 0, 1))
        wide = half * (1 + .25 * noise(90, 80 + i, 2)); bed = level(t, lip - 8); on = (t > 2) & (t < end - 2)
        h = np.where((h < bed + 1.8) & on, h + (bed + 1.8 - h) * (1 - smooth(40, 170, d)), h)
        side = bed + 1.4 + np.clip(d - wide - 3, 0, None) * np.where(t < lip, .35, .75) + np.maximum(0, d - 70) * 2
        h = np.where(on & (d < 130), np.minimum(h, side), h)
        h = np.where(on & (d < wide + 2), bed - 1.9 * np.clip((wide + 2 - d) / 6, .2, 1), h)
        near = on & (d < wide + 9); water[near] = level(t, lip)[near]; river_d.append(d)
        f = int(np.argmin(abs(along - lip))); u = p[f + 6] - p[f - 6]; u /= np.hypot(*u)
        falls.append((p[f][0], p[f][1], u[0], u[1], a - .8, foot, wide[int((p[f][1] + H) / M), int((p[f][0] + H) / M)]))
    for q, level in ((lakes[0], HIGH), (lakes[1], MIDDLE)):
        h = np.where(q > 0, level - np.clip(q * .14, .5, 4.0), h); water[q > -13] = level
    h = np.where(lakes[2] > 0, -np.clip(lakes[2] * .12, .5, 3.2), h)
    tarn = inside(mask([FROSTPAN])); h = np.where(tarn > 0, TARN, TARN + (h - TARN) * smooth(0, 110, -tarn))
    h = np.where(sea < 18, -7 + (h + 7) * smooth(-55, 18, sea), h)
    # Nowhere may standing water end in the air: its rim is ground.
    leak = (water > -90) & (h < water + .3) & (nd.minimum_filter(water, 3) < -90); h = np.where(leak, water + .5, h)
    # --- what country each point is
    biome = np.where((peaks > 34) & (kind != DESERT), MOUNTAIN, kind)
    biome = np.where((biome == MOUNTAIN) & ((h > 125) | (kind == SNOW)), SNOW, biome)
    gorge = river_d[2] < 210 + noise(120, 95, 3) * 40
    biome = np.where(gorge & (lakes[0] < -25), np.where(river_d[2] < 70, MOUNTAIN, TAIGA), biome)
    biome = np.where((v < .97) & (sea > 0), ASH, biome); biome = np.where(tarn > 0, ICE, biome)
    lake_d = np.maximum(0, -np.maximum.reduce(lakes)); near_water = np.minimum(np.minimum.reduce(river_d), lake_d)
    data = b''.join([(np.round(h * 64) / 64).astype('<f4').tobytes(), (np.round(water * 64) / 64).astype('<f4').tobytes(),
        np.clip(near_water, 0, 255).astype('u1').tobytes(), biome.astype('u1').tobytes(), region.astype('u1').tobytes()])
    out = os.path.join(os.path.dirname(__file__), '..', '..', 'data', 'maps', 'three_steps.bin')
    open(out, 'wb').write(zlib.compress(data, 9))
    print('volcano: peak %.0f' % rim); print('%.1f MB, highest %.0f m, home %.2f m, %.1f km2 of land' % (os.path.getsize(out) / 1e6, h.max(), h[500, 500], (h > 0).sum() * 36e-6)); print('biomes', {n: (int((biome == i).sum() * 36e-4), int(h[(biome == i) & (h > 0)].max())) for i, n in enumerate('wood swamp desert mountain taiga snow ice ash'.split())})
    for f in falls: print('falls: at (%.1f, %.1f), flow (%.3f, %.3f), top %.2f, foot %.2f, half %.1f' % f)
    if len(sys.argv) > 1:
        c = np.array([[106,152,70],[88,106,62],[222,184,116],[134,130,122],[62,108,80],[236,241,248],[150,200,235],[70,60,60]])[biome].astype(float)
        gy, gx = np.gradient(h, M); c *= np.clip(.85 - (gx + gy) * .7, .35, 1.3)[..., None]; c[(h < 0) | (h < water)] = [40, 90, 140]
        Image.fromarray(np.clip(c, 0, 255).astype('u1')).resize((1501, 1501), 1).save(sys.argv[1])

if __name__ == '__main__':
    main()
