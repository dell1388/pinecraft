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
TARN = 22.0                        # Frostpan's ice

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

COAST = [(-2400,-1500),(-1800,-2250),(-900,-2200),(-350,-2660),(550,-2380),(1000,-2650),(1750,-2350),(2100,-1750),
    (2650,-1300),(2300,-600),(2700,-50),(2350,600),(2600,1300),(1900,1700),(1600,2350),(850,2250),(300,2650),(-450,2350),
    (-1100,2650),(-1750,2250),(-2500,2100),(-2350,1300),(-2700,700),(-2150,200),(-2550,-500)]
ISLES = [blob((2500,2150),200,140,[1,.7,1.2,.8,1.1],.6), blob((-2600,-1950),100,190,[1,.7,1.2,.8],.4)]
HIGH_LAKE = [ribbon([(-250,-1850),(300,-1650),(850,-1750)],[90,190,60]), ribbon([(300,-1650),(420,-1350)],[110,60])]
MIDDLE_LAKE = [ribbon([(350,-850),(700,-450),(720,0),(600,350)],[70,210,230,70]),
    ribbon([(700,-450),(1250,-420),(1650,-650)],[150,100,40]), ribbon([(720,0),(1200,200),(1500,480)],[140,90,40])]
LOW_LAKE = [ribbon([(200,950),(-300,1100),(-850,900),(-1350,1050)],[80,220,200,60]),
    ribbon([(-300,1100),(-250,1550),(50,1900)],[140,110,45]), ribbon([(-850,900),(-1050,550)],[110,40]),
    ribbon([(-850,950),(-1150,1450)],[120,45])]
LAKE_ISLES = [blob((700,-250),110,70,[1,.65,1.2,.8,1.1],.8), blob((-500,1050),130,60,[1,.65,1.2,.8,1.1,.7],.1),
    blob((330,-1660),70,45,[1,.7,1.2,.8],.1)]
FROSTPAN = blob((-650,-2130),220,115,[1,.8,1.1,.9,1.05,.8],-.3)
TOP_RIVER = [(420,-1360),(330,-1150),(360,-880)]
LOW_RIVER = [(600,350),(480,600),(260,720),(220,930)]
BOG_RIVER = [(-1150,1450),(-1450,1700),(-1700,1950),(-2150,1950),(-2480,2080)]
BEAVER_ARM = [(-1700,-900),(-1450,-500),(-1300,0),(-1100,300),(-1060,560)]
WOOD, SWAMP, DESERT, MOUNTAIN, TAIGA, SNOW, ICE, ASH = range(8)
# The same order as ThreeSteps.REGIONS: biome, middle.
REGIONS = [(SNOW,(200,-2250)),(SNOW,(1200,-2150)),(TAIGA,(-1300,-1500)),(TAIGA,(-200,-1250)),(MOUNTAIN,(1500,-1350)),
    (MOUNTAIN,(-2000,-600)),(DESERT,(2150,150)),(DESERT,(2050,1150)),(WOOD,(0,0)),(WOOD,(-900,150)),(WOOD,(1050,700)),
    (SWAMP,(-1700,1500)),(SWAMP,(-900,2050)),(ASH,(1150,1900)),(WOOD,(250,1650))]
RANGES = [([(900,-2050),(1350,-1550),(1800,-1150),(2050,-700)],320,215),([(-1900,-1500),(-2100,-800),(-1900,-200)],270,170),
    ([(-300,-1450),(100,-1200),(650,-1150)],150,80),([(150,600),(-150,750)],110,45)]
VOLCANO = (1200,1950,380)
# The race tracks' middles and climbs, where the land is eased for them.
TRACK_GROUND = [((-620,60),230,150),((2130,1000),220,330),((-1850,1500),250,190)]
CLIMB = [(1250,-930),(1400,-1030),(1290,-1160),(1480,-1230),(1390,-1380),(1580,-1430),(1500,-1590),(1680,-1690)]
# The way through the red mesas, cut down between walls.
REDCUT = [(1700,520),(1860,400),(2000,350),(2130,270),(2230,160),(2310,30),(2350,-80)]
# Homely country, where the hills are drawn round and high enough to look over.
# Where that is narrowest, and rocks come down (Slide Corner).
NARROWS = [(2050,322),(2190,212)]
KNOLLS = [((-330,-380),190,26),((290,-520),170,24),((-560,520),150,17),((-1010,-330),230,30),((1050,980),210,28),
    ((520,1500),220,30),((-60,1500),150,16),((1330,900),180,24),((330,190),120,13),((-1500,330),200,24)]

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

def main():
    sea = inside(mask([COAST] + ISLES)) + noise(420, 11, 5) * 42
    wx, wz = X + noise(480, 21, 5) * 190, Z + noise(480, 22, 5) * 190
    region = np.argmin(np.stack([np.hypot(wx - c[0], wz - c[1]) for _, c in REGIONS]), 0)
    kind = np.array([b for b, _ in REGIONS])[region]
    # --- each country's own lie of the land
    e = np.clip(noise(520, 31, 5) * .28 + .5, 0, 1); hills = noise(170, 32, 3); bumps = noise(60, 33, 2)
    m = noise(330, 34, 3); mesa = smooth(.15, .3, m) * 20 + smooth(.75, .95, m) * 18
    bog = .5 + .55 * noise(95, 35, 3); round_hills = np.maximum(noise(300, 36, 2), 0) ** 1.4 * 13
    shape = {WOOD: 5 + 13*e + 5.5*np.maximum(hills, 0)**1.3 + round_hills + .5*bumps,
        SWAMP: np.where(bog < .05, -.9, np.maximum(bog, .35)), DESERT: 5 + 6*e + mesa + .5*bumps,
        MOUNTAIN: 18 + 34*e + 7*hills, TAIGA: 7 + 28*e + 7*hills + .8*bumps, SNOW: 9 + 18*e + 5*hills, ASH: 9 + 16*e + 5*hills}
    h = np.zeros((N, N)); total = np.zeros((N, N))
    for b, s in shape.items():
        w = nd.gaussian_filter((kind == b).astype(float), 9); h += w * s; total += w
    h /= total
    for c, r, top in KNOLLS:
        h += top * smooth(1, 0, np.hypot(X - c[0], Z - c[1]) / r) * (1 + .12 * hills)
    home = 1 - smooth(120, 280, np.hypot(X, Z)); h = h * (1 - home) + (2.6 + 3 * e) * home
    # --- mountains and the volcano
    ridge = 1 - np.abs(noise(300, 41, 4)) * .75 + .12 * noise(90, 42, 2); peaks = np.zeros((N, N))
    for path, reach, top in RANGES:
        peaks = np.maximum(peaks, np.clip(1 - dist(path) / reach, 0, 1) ** 1.25 * top * np.clip(ridge, .25, 1.2))
    h += peaks
    v = np.hypot(X - VOLCANO[0], Z - VOLCANO[1]) / VOLCANO[2]; crater = 60 / VOLCANO[2]
    cone = np.clip(1 - v, 0, 1) ** 1.25 * 250; rim = (1 - crater) ** 1.25 * 250
    cone = np.where(v < crater, rim - 52 * (1 - smooth(.55 * crater, crater, v)), cone)
    h = np.where(v < 1, np.maximum(cone + h * np.clip(v, 0, 1), h * .3), h)
    # --- easier going where there is racing
    soft = nd.gaussian_filter(h, 22)
    for c, rx, rz in TRACK_GROUND:
        w = .75 - .75 * smooth(1.05, 1.6, np.hypot((X - c[0]) / rx, (Z - c[1]) / rz)); h = h * (1 - w) + soft * w
        h = np.where(w > .5, np.maximum(h, .7), h)              # no pools across a track
    w = (1 - smooth(15, 90, dist(CLIMB))) * .75; h = h * (1 - w) + nd.gaussian_filter(h, 14) * w
    cut = dist(REDCUT); tight = smooth(110, 40, dist(NARROWS))
    walls = np.maximum(h, 9 + 24 * tight * smooth(75, 50, cut))
    h = np.where((h > 9) & (kind == DESERT), 9 + (walls - 9) * smooth(17 - 7 * tight, 40 + 9 * noise(70, 96, 2) * (1 - tight) - 11 * tight, cut), h)
    h = 1.3 + (h - 1.3) * smooth(0, 1, sea / 200)
    # --- water: the lakes, each lifted to its level, and the rivers between
    islands = mask(LAKE_ISLES)
    lakes = [inside(mask(q) & ~islands) + noise(130, 71, 3) * 9 for q in (HIGH_LAKE, MIDDLE_LAKE, LOW_LAKE)]
    water = np.full((N, N), -99.0)
    bog_d, beaver_d = dist(BOG_RIVER), dist(BEAVER_ARM)
    h = lower(h, bog_d, 14, 110, 1.5); h = lower(h, beaver_d, 12, 90, 1.8)
    for q, level, reach in ((lakes[0], HIGH, 420), (lakes[1], MIDDLE, 330)):
        shore = level + 1.6 + np.clip(-q, 0, 60) * .05 + 1.2 * np.clip(noise(110, 77, 3), 0, 2)
        h = np.where(h < shore, h + (shore - h) * (1 - smooth(45, reach, -q)), h)
        h = lower(h, -q, 6, 150, level + 1.4)
    h = lower(h, -lakes[2], 8, 150, 1.3)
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
    biome = np.where((peaks > 30) & (kind != DESERT), MOUNTAIN, kind)
    biome = np.where((biome == MOUNTAIN) & ((h > 112) | (kind == SNOW)), SNOW, biome)
    gorge = river_d[2] < 210 + noise(120, 95, 3) * 40
    biome = np.where(gorge & (lakes[0] < -25), np.where(river_d[2] < 70, MOUNTAIN, TAIGA), biome)
    biome = np.where((v < .97) & (sea > 0), ASH, biome); biome = np.where(tarn > 0, ICE, biome)
    lake_d = np.maximum(0, -np.maximum.reduce(lakes)); near_water = np.minimum(np.minimum.reduce(river_d), lake_d)
    data = b''.join([(np.round(h * 64) / 64).astype('<f4').tobytes(), (np.round(water * 64) / 64).astype('<f4').tobytes(),
        np.clip(near_water, 0, 255).astype('u1').tobytes(), biome.astype('u1').tobytes(), region.astype('u1').tobytes()])
    out = os.path.join(os.path.dirname(__file__), '..', '..', 'data', 'maps', 'three_steps.bin')
    open(out, 'wb').write(zlib.compress(data, 9))
    print('%.1f MB, highest %.0f m, home %.2f m, %.1f km2 of land' % (os.path.getsize(out) / 1e6, h.max(), h[500, 500], (h > 0).sum() * 36e-6))
    for f in falls: print('falls: at (%.1f, %.1f), flow (%.3f, %.3f), top %.2f, foot %.2f, half %.1f' % f)
    if len(sys.argv) > 1:
        c = np.array([[106,152,70],[88,106,62],[222,184,116],[134,130,122],[62,108,80],[236,241,248],[150,200,235],[70,60,60]])[biome].astype(float)
        gy, gx = np.gradient(h, M); c *= np.clip(.85 - (gx + gy) * .7, .35, 1.3)[..., None]; c[(h < 0) | (h < water)] = [40, 90, 140]
        Image.fromarray(np.clip(c, 0, 255).astype('u1')).save(sys.argv[1])

if __name__ == '__main__':
    main()
