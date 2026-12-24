class_name EventProps
extends RefCounted

## How everything the world events set down looks. One function an object, into
## a Greeble, in the space given to it. They only draw: what is solid is added
## by the event beside them.

const TIMBER := Color(0.46, 0.32, 0.19)
const TIMBER_DARK := Color(0.33, 0.22, 0.13)
const PALE := Color(0.70, 0.55, 0.36)
const CANVAS := Color(0.84, 0.77, 0.62)
const RED := Color(0.72, 0.22, 0.16)
const BLUE := Color(0.22, 0.38, 0.55)
const GOLD := Color(0.93, 0.70, 0.24)
const IRON := Color(0.26, 0.26, 0.28)
const STONE := Color(0.50, 0.49, 0.47)
const SNOW := Color(0.93, 0.95, 0.98)
const CHAR := Color(0.09, 0.08, 0.08)

static func at(x: float, y: float, z: float, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

## A skin over a run of rings, each with the same number of points: hulls,
## canvas, bodywork. The outside is away from each ring's own middle.
static func loft(g: Greeble, rings: Array, color: Color, closed: bool = true, tint: Callable = Callable()) -> void:
	for i in rings.size() - 1:
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[i + 1]
		var mid := Vector3.ZERO
		for p in a:
			mid += p
		for p in b:
			mid += p
		mid /= float(a.size() + b.size())
		var n := a.size()
		for k in (n if closed else n - 1):
			var m := (k + 1) % n
			var c := (a[k] + a[m] + b[k] + b[m]) * 0.25
			g.quad(a[k], a[m], b[m], b[k], c - mid, tint.call(i, k, color) if tint.is_valid() else color)

static func look_sign(g: Greeble, x: Transform3D, wide: float = 2.6) -> void:
	for s in [-1.0, 1.0]:
		g.pipe(x * Vector3(s * wide * 0.42, -0.4, 0), x * Vector3(s * wide * 0.42, 2.45, 0), 0.085, TIMBER_DARK, 7)
		g.prism(7, 0.12, 0.03, 0.16, x * at(s * wide * 0.42, 2.45, 0), TIMBER_DARK)
	g.box(Vector3(wide, 1.15, 0.09), x * at(0, 1.72, 0), PALE)
	g.box(Vector3(wide + 0.12, 0.1, 0.15), x * at(0, 2.32, 0), TIMBER)
	g.box(Vector3(wide + 0.12, 0.1, 0.15), x * at(0, 1.12, 0), TIMBER)

## Four painted stakes and a rope round where material is set down.
static func look_stakes(g: Greeble, x: Transform3D, half: float) -> void:
	var c := [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]
	for k in 4:
		var p: Vector3 = c[k]
		g.pipe(x * (p - Vector3(0, 0.3, 0)), x * (p + Vector3(0, 0.95, 0)), 0.055, PALE, 6)
		g.pipe(x * (p + Vector3(0, 0.72, 0)), x * (p + Vector3(0, 0.96, 0)), 0.064, RED, 6)
		var q: Vector3 = c[(k + 1) % 4]
		var last := x * (p + Vector3(0, 0.8, 0))
		for i in range(1, 7):
			var u := float(i) / 6.0
			var here := x * (p.lerp(q, u) + Vector3(0, 0.8 - 0.22 * sin(PI * u), 0))
			g.pipe(last, here, 0.018, CANVAS, 4)
			last = here

## A ridge tent, its sides sagging a little, flaps tied back.
static func look_tent(g: Greeble, x: Transform3D, size: Vector3, color: Color = CANVAS) -> void:
	g.stuff = Greeble.Stuff.CLOTH
	var rings: Array = []
	for i in 7:
		var u := float(i) / 6.0
		var z := (u - 0.5) * size.z
		var sag := sin(u * PI) * 0.09
		var ring := PackedVector3Array()
		for k in 9:
			var v := float(k) / 8.0 * 2.0 - 1.0
			var y := size.y * (1.0 - pow(absf(v), 1.0)) - sag * (1.0 - absf(v)) - 0.16 * sin(absf(v) * PI)
			ring.append(x * Vector3(v * size.x * 0.5, maxf(0.02, y), z))
		rings.append(ring)
	loft(g, rings, color, false, func(i: int, k: int, c: Color) -> Color: return c.lightened(0.04 if (i + k) % 2 == 0 else 0.0))
	# The back closed, the front open with its flaps drawn aside.
	g.tri(x * Vector3(-size.x * 0.5, 0, -size.z * 0.5), x * Vector3(size.x * 0.5, 0, -size.z * 0.5), x * Vector3(0, size.y, -size.z * 0.5), x.basis * Vector3.FORWARD, color.darkened(0.08))
	for s in [-1.0, 1.0]:
		g.tri(x * Vector3(s * size.x * 0.5, 0, size.z * 0.5), x * Vector3(s * size.x * 0.26, 0.02, size.z * 0.56), x * Vector3(0, size.y, size.z * 0.5), x.basis * Vector3.BACK, color.darkened(0.05))
	g.stuff = Greeble.Stuff.AUTO
	for s in [-1.0, 1.0]:
		g.pipe(x * Vector3(0, 0, s * size.z * 0.49), x * Vector3(0, size.y + 0.22, s * size.z * 0.49), 0.045, TIMBER_DARK, 6)
		for k in [-1.0, 1.0]:
			g.pipe(x * Vector3(0, size.y, s * size.z * 0.49), x * Vector3(k * size.x * 0.62, 0.05, s * size.z * 0.72), 0.014, PALE, 4)
	g.box(Vector3(size.x * 0.8, 0.05, size.z * 0.86), x * at(0, 0.03, 0), color.darkened(0.4))

static func look_crate(g: Greeble, x: Transform3D, s: float, color: Color = TIMBER) -> void:
	g.box(Vector3.ONE * s * 0.94, x * at(0, s * 0.5, 0), color)
	for k in [-1.0, 1.0]:
		for y in [0.08, 0.92]:
			g.box(Vector3(s, s * 0.12, s * 0.06), x * at(0, s * y, k * s * 0.48), color.lightened(0.12))
			g.box(Vector3(s * 0.06, s * 0.12, s), x * at(k * s * 0.48, s * y, 0), color.lightened(0.12))

static func look_barrel(g: Greeble, x: Transform3D, color: Color = TIMBER) -> void:
	var rings: Array = []
	for i in 5:
		var u := float(i) / 4.0
		var ring := PackedVector3Array()
		for k in 10:
			var a := TAU * float(k) / 10.0
			var r := 0.27 + 0.06 * sin(u * PI)
			ring.append(x * Vector3(cos(a) * r, u * 0.85, sin(a) * r))
		rings.append(ring)
	loft(g, rings, color)
	g.prism(10, 0.27, 0.27, 0.03, x * at(0, 0.83, 0), color.lightened(0.1))
	for y in [0.16, 0.66]:
		g.prism(10, 0.335, 0.335, 0.05, x * at(0, y, 0), IRON)

static func look_fire(g: Greeble, x: Transform3D) -> void:
	for k in 9:
		var a := TAU * float(k) / 9.0
		g.dodecahedron(0.17, x * at(cos(a) * 0.62, 0.05, sin(a) * 0.62, a), STONE.darkened(0.1 * float(k % 3)))
	for k in 5:
		var a := TAU * float(k) / 5.0
		g.pipe(x * Vector3(cos(a) * 0.45, 0.05, sin(a) * 0.45), x * Vector3(cos(a) * -0.05, 0.5, sin(a) * -0.05), 0.06, CHAR, 6)
	for k in 5:
		var a := TAU * float(k) / 5.0
		g.dodecahedron(0.09, x * at(cos(a) * 0.2, 0.12, sin(a) * 0.2, a), Color(1.0, 0.45, 0.12), true)

## A string of little flags from one point to another, sagging.
static func look_bunting(g: Greeble, a: Vector3, b: Vector3, shift: int = 0) -> void:
	var n := maxi(3, int(a.distance_to(b) / 0.55))
	var last := a
	var side := (b - a).cross(Vector3.UP).normalized()
	var paint := [RED, CANVAS, BLUE, GOLD]
	g.stuff = Greeble.Stuff.CLOTH
	for i in range(1, n + 1):
		var u := float(i) / float(n)
		var p := a.lerp(b, u) - Vector3(0, sin(u * PI) * a.distance_to(b) * 0.09, 0)
		g.pipe(last, p, 0.012, CANVAS, 4)
		var mid := (last + p) * 0.5
		var half := (p - last) * 0.36
		var c: Color = paint[(i + shift) % 4]
		for s in [1.0, -1.0]:
			g.tri(mid - half + side * 0.004 * s, mid + half + side * 0.004 * s, mid - Vector3(0, 0.36, 0) + side * 0.004 * s, side * s, c)
		last = p
	g.stuff = Greeble.Stuff.AUTO

## The town's bandstand: a round deck, posts and a peaked canvas. `done` 0..1
## is how much of it has been put up.
static func look_bandstand(g: Greeble, x: Transform3D, done: float, wood: Color) -> void:
	g.prism(12, 3.5, 3.4, 0.35, x, STONE)
	var boards := int(ceil(13.0 * clampf(done * 2.2, 0.0, 1.0)))
	for k in boards:
		var z := -3.0 + float(k) * 0.5
		var w := 2.0 * sqrt(maxf(0.2, 3.3 * 3.3 - z * z))
		g.box(Vector3(w, 0.12, 0.46), x * at(0, 0.42, z), wood.lightened(0.05 * float(k % 3) - 0.05))
	var posts := int(ceil(8.0 * clampf(done * 2.2 - 0.6, 0.0, 1.0)))
	for k in posts:
		var a := TAU * float(k) / 8.0
		g.pipe(x * Vector3(cos(a) * 3.1, 0.4, sin(a) * 3.1), x * Vector3(cos(a) * 3.1, 3.2, sin(a) * 3.1), 0.1, wood.darkened(0.12), 8)
		g.prism(8, 0.17, 0.11, 0.2, x * at(cos(a) * 3.1, 0.45, sin(a) * 3.1), wood)
	if done > 0.65:
		g.stuff = Greeble.Stuff.CLOTH
		var rings: Array = []
		for i in 5:
			var u := float(i) / 4.0
			var ring := PackedVector3Array()
			for k in 16:
				var a := TAU * float(k) / 16.0
				ring.append(x * Vector3(cos(a) * lerpf(3.7, 0.06, u), 3.2 + 1.7 * pow(u, 1.3), sin(a) * lerpf(3.7, 0.06, u)))
			rings.append(ring)
		loft(g, rings, CANVAS, true, func(_i: int, k: int, c: Color) -> Color: return RED if (k / 2) % 2 == 0 else c)
		g.stuff = Greeble.Stuff.AUTO
		g.pipe(x * Vector3(0, 4.8, 0), x * Vector3(0, 5.8, 0), 0.04, TIMBER_DARK, 6)
	for k in 8:
		var a := TAU * float(k) / 8.0
		var r := 7.5
		if float(k) / 8.0 >= done:
			continue
		var top := x * Vector3(cos(a) * r, 3.0, sin(a) * r)
		g.pipe(x * Vector3(cos(a) * r, -0.3, sin(a) * r), top, 0.07, wood.darkened(0.2), 7)
		if done > 0.65:
			look_bunting(g, top, x * Vector3(cos(a) * 3.6, 3.3, sin(a) * 3.6), k)

## The section of a hull `u` along it (0 stern, 1 bow): half a beam, keel to rail.
static func hull_ring(u: float, long: float, beam: float, deep: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var full := beam * 0.5 * pow(clampf(1.0 - pow(maxf(0.0, u - 0.45) / 0.55, 2.4), 0.02, 1.0), 0.8) * (0.86 + 0.14 * clampf(u * 4.0, 0.0, 1.0))
	var rail := deep * (1.0 + 0.32 * pow(absf(u - 0.42) * 1.72, 2.2))
	for k in 13:
		var v := float(k) / 12.0 * 2.0 - 1.0
		var up := pow(absf(v), 1.7)
		ring.append(Vector3(signf(v) * full * pow(absf(v), 0.55), lerpf(0.0, rail, up), (u - 0.5) * long + maxf(0.0, u - 0.7) * up * 2.6))
	return ring

## A steam cargo ship, tied up: red below, dark sides, white house, a funnel.
static func look_ship(g: Greeble, x: Transform3D) -> void:
	var long := 34.0
	var rings: Array = []
	for i in 19:
		var ring := hull_ring(float(i) / 18.0, long, 8.6, 5.2)
		for k in ring.size():
			ring[k] = x * ring[k]
		rings.append(ring)
	g.stuff = Greeble.Stuff.PAINT
	loft(g, rings, Color(0.17, 0.24, 0.30), false, func(_i: int, k: int, c: Color) -> Color:
		return Color(0.55, 0.17, 0.13) if k >= 3 and k <= 8 else (CANVAS if k == 0 or k == 11 else c))
	g.stuff = Greeble.Stuff.AUTO
	# The stern, the deck, and a rail round it.
	var stern := hull_ring(0.0, long, 8.6, 5.2)
	for k in 12:
		g.tri(x * stern[k], x * stern[k + 1], x * Vector3(0, 3.4, stern[0].z), x.basis * Vector3.FORWARD, Color(0.17, 0.24, 0.30))
	for i in 34:
		var u := (float(i) + 0.5) / 34.0
		var ring := hull_ring(u, long, 8.6, 5.2)
		var w := absf(ring[0].x) * 1.92
		if w > 0.6:
			g.box(Vector3(w, 0.12, long / 34.0 + 0.02), x * at(0, 4.62, (u - 0.5) * long), PALE.darkened(0.04 * float(i % 3)))
		if i % 3 == 0 and w > 1.0:
			for s in [-1.0, 1.0]:
				g.pipe(x * Vector3(s * w * 0.5, 4.6, (u - 0.5) * long), x * Vector3(s * w * 0.5, 6.4, (u - 0.5) * long), 0.05, CANVAS, 5)
	# The house aft, and the wheelhouse on it.
	g.stuff = Greeble.Stuff.PAINT
	g.box(Vector3(5.6, 2.5, 7.0), x * at(0, 5.9, -10.2), CANVAS.lightened(0.3))
	g.box(Vector3(6.1, 0.2, 7.6), x * at(0, 7.2, -10.2), TIMBER)
	g.box(Vector3(4.6, 2.2, 3.4), x * at(0, 8.4, -9.0), CANVAS.lightened(0.3))
	g.box(Vector3(5.2, 0.2, 4.0), x * at(0, 9.6, -9.0), RED)
	for k in 4:
		g.box(Vector3(0.75, 0.8, 0.06), x * at(-1.6 + float(k) * 1.07, 8.7, -7.28), Color(1.0, 0.82, 0.48), true)
	for s in [-1.0, 1.0]:
		for k in 4:
			g.prism(10, 0.3, 0.3, 0.08, x * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 2.86, 6.0, -12.6 + float(k) * 1.6)), Color(1.0, 0.80, 0.45), true)
	g.prism(14, 0.95, 0.88, 3.4, x * at(0, 7.2, -12.2), RED)
	g.prism(14, 0.93, 0.93, 0.7, x * at(0, 9.9, -12.2), CHAR)
	g.stuff = Greeble.Stuff.AUTO
	# Masts with cargo booms, a hatch with timber on it.
	for z in [0.5, 9.5]:
		g.pipe(x * Vector3(0, 4.6, z), x * Vector3(0, 14.0, z), 0.17, TIMBER, 8)
		g.pipe(x * Vector3(0, 6.0, z), x * Vector3(-3.4, 11.6, z + 2.6), 0.09, TIMBER, 6)
		g.pipe(x * Vector3(0, 13.6, z), x * Vector3(-3.4, 11.6, z + 2.6), 0.025, IRON, 4)
	g.box(Vector3(4.0, 0.7, 5.0), x * at(0, 5.0, 5.0), TIMBER_DARK)
	for k in 7:
		for y in 2:
			g.box(Vector3(0.46, 0.2, 4.6), x * at(-1.6 + float(k) * 0.53, 5.5 + float(y) * 0.24, 5.0), PALE.darkened(0.06 * float((k + y) % 3)))
	g.pipe(x * Vector3(0, 13.9, 0.5), x * Vector3(0, 6.6, 18.0), 0.025, IRON, 4)

## A quay for it: posts and planks from the bank out to the side of the ship.
static func look_quay(g: Greeble, x: Transform3D, long: float, wide: float, drop: float) -> void:
	for k in int(long / 0.5):
		g.box(Vector3(wide, 0.12, 0.45), x * at(0, -0.06, (float(k) + 0.5) * 0.5), TIMBER.lightened(0.05 * float(k % 3)))
	for s in [-1.0, 1.0]:
		g.box(Vector3(0.25, 0.3, long), x * at(s * wide * 0.4, -0.27, long * 0.5), TIMBER_DARK)
		for k in int(long / 4.0) + 1:
			var z := minf(long - 0.3, 0.6 + float(k) * 4.0)
			g.pipe(x * Vector3(s * wide * 0.5, -drop, z), x * Vector3(s * wide * 0.5, 0.75, z), 0.17, TIMBER_DARK, 8)
			g.prism(8, 0.2, 0.2, 0.09, x * at(s * wide * 0.5, 0.72, z), CANVAS)

## Half a wooden ship on her side in the sand: ribs, a keel, some planking.
static func look_wreck(g: Greeble, x: Transform3D, rng: RandomNumberGenerator) -> void:
	var grey := Color(0.40, 0.33, 0.27)
	var lean := x * Transform3D(Basis(Vector3.BACK, 0.42) * Basis(Vector3.RIGHT, 0.05), Vector3(0, -0.9, 0))
	var long := 19.0
	var rings: Array = []
	for i in 21:
		var u := lerpf(0.16, 0.99, float(i) / 20.0)
		var ring := hull_ring(u, long, 6.4, 4.4)
		rings.append(ring)
		var broken := clampf(float(i) / 7.0 + rng.randf_range(-0.12, 0.2), 0.35, 1.0)
		# A rib, both sides, as far up as it still stands.
		for side in 2:
			var last: Vector3 = ring[6]
			for k in range(1, 7):
				if float(k) / 6.0 > broken:
					break
				var p: Vector3 = ring[6 + k] if side == 0 else ring[6 - k]
				g.pipe(lean * (last * 0.985), lean * (p * 0.985), 0.13 - 0.012 * float(k), grey.darkened(0.12), 6)
				last = p
	for i in 20:
		for k in 12:
			var up := absf(float(k) + 0.5 - 6.0) / 6.0
			if up > clampf(float(i) / 9.0, 0.3, 1.0) or rng.randf() < 0.16 + (0.35 if i < 5 else 0.0):
				continue
			var a: PackedVector3Array = rings[i]
			var b: PackedVector3Array = rings[i + 1]
			var c := (a[k] + a[k + 1] + b[k] + b[k + 1]) * 0.25
			var out := Vector3(c.x, c.y - 2.4, 0)
			var tone := grey.lightened(rng.randf_range(-0.05, 0.09))
			for f in [1.0, -1.0]:
				var lift := out.normalized() * (0.06 if f > 0.0 else -0.02)
				g.quad(lean * (a[k] + lift), lean * (a[k + 1] + lift), lean * (b[k + 1] + lift), lean * (b[k] + lift), lean.basis * (out * f), tone)
	g.pipe(lean * Vector3(0, 0, -long * 0.36), lean * Vector3(0, 0, long * 0.5), 0.2, grey.darkened(0.2), 7)
	# The mast, snapped and lying over the side, with a rag of sail.
	g.pipe(lean * Vector3(0, 0.4, 1.0), lean * Vector3(0.4, 5.6, 0.6), 0.2, TIMBER, 8)
	g.pipe(lean * Vector3(0.4, 5.5, 0.6), x * Vector3(-7.4, 0.35, 3.4), 0.16, TIMBER, 8)
	g.stuff = Greeble.Stuff.CLOTH
	for f in [1.0, -1.0]:
		g.quad(lean * Vector3(0.2, 5.3, 0.5 + f * 0.01), x * Vector3(-4.4, 2.3, 2.2 + f * 0.01), x * Vector3(-4.9, 0.2, 3.6 + f * 0.01), lean * Vector3(-0.8, 3.0, 1.6 + f * 0.01), Vector3(0, 0, f), CANVAS.darkened(0.1))
	g.stuff = Greeble.Stuff.AUTO

## A mine's way in: a shoulder of rock with a timbered opening and a short way
## in behind it. Built to stand on open ground. +Z is out. `fresh` is broken
## rock, not an old working. Returns what is solid: [[size, transform], ...].
static func look_adit(g: Greeble, x: Transform3D, rng: RandomNumberGenerator, rock: Color, fresh: bool, deep: float = 11.0) -> Array:
	var solid: Array = []
	var inner := 2.3
	var tall := 3.4
	# The hill over it: rings of a rough half dome, open at the front.
	var rings: Array = []
	for i in 8:
		var u := float(i) / 7.0
		var z := 0.6 - u * (deep + 4.5)
		var swell := pow(sin(lerpf(0.42, PI * 0.93, u)), 0.55)
		var ring := PackedVector3Array()
		for k in 15:
			var a := PI * float(k) / 14.0
			var bump := 1.0 + 0.09 * sin(float(k) * 2.3 + float(i) * 1.7) + rng.randf_range(-0.05, 0.05)
			ring.append(x * Vector3(cos(a) * 7.4 * swell * bump, sin(a) * 6.3 * swell * bump - 0.5, z + rng.randf_range(-0.3, 0.3)))
		rings.append(ring)
	g.stuff = Greeble.Stuff.STONE
	loft(g, rings, rock, false, func(i: int, k: int, c: Color) -> Color: return c.lightened(0.035 * float((i * 5 + k * 3) % 4) - 0.05))
	# The face round the opening.
	var face: PackedVector3Array = rings[0]
	var gap := PackedVector3Array()
	for k in 15:
		var a := PI * float(k) / 14.0
		gap.append(x * Vector3(clampf(cos(a) * inner * 1.45, -inner, inner), clampf(sin(a) * tall * 1.35, 0.0, tall), 0.5))
	for k in 14:
		g.quad(face[k], face[k + 1], gap[k + 1], gap[k], x.basis * Vector3.BACK, rock.darkened(0.04 + 0.03 * float(k % 3)))
	# Inside: walls, roof and end, dark further in.
	var steps := 5
	for i in steps:
		var z0 := 0.5 - deep * float(i) / float(steps)
		var z1 := 0.5 - deep * float(i + 1) / float(steps)
		var dark := rock.darkened(0.2 + 0.1 * float(i))
		g.quad(x * Vector3(-inner, 0, z0), x * Vector3(-inner, tall, z0), x * Vector3(-inner, tall, z1), x * Vector3(-inner, 0, z1), x.basis * Vector3.RIGHT, dark)
		g.quad(x * Vector3(inner, 0, z0), x * Vector3(inner, tall, z0), x * Vector3(inner, tall, z1), x * Vector3(inner, 0, z1), x.basis * Vector3.LEFT, dark)
		g.quad(x * Vector3(-inner, tall, z0), x * Vector3(inner, tall, z0), x * Vector3(inner, tall, z1), x * Vector3(-inner, tall, z1), x.basis * Vector3.DOWN, dark.darkened(0.1))
		g.quad(x * Vector3(-inner, 0.04, z0), x * Vector3(inner, 0.04, z0), x * Vector3(inner, 0.04, z1), x * Vector3(-inner, 0.04, z1), x.basis * Vector3.UP, dark.lightened(0.05))
	g.quad(x * Vector3(-inner, 0, 0.5 - deep), x * Vector3(inner, 0, 0.5 - deep), x * Vector3(inner, tall, 0.5 - deep), x * Vector3(-inner, tall, 0.5 - deep), x.basis * Vector3.BACK, rock.darkened(0.55))
	g.stuff = Greeble.Stuff.AUTO
	for i in (2 if fresh else 5):
		var z := 0.75 - float(i) * 2.4
		var tip := rng.randf_range(-0.05, 0.05)
		for s in [-1.0, 1.0]:
			g.box(Vector3(0.34, tall, 0.34), x * Transform3D(Basis(Vector3.BACK, tip * s), Vector3(s * (inner - 0.18), tall * 0.5, z)), TIMBER.darkened(0.08 * float(i % 2)))
		g.box(Vector3(inner * 2.0 + 0.7, 0.4, 0.4), x * Transform3D(Basis(Vector3.BACK, tip), Vector3(0, tall - 0.18, z)), TIMBER_DARK)
	if fresh:
		for k in 22:
			var a := rng.randf_range(-1.35, 1.35)
			var r := rng.randf_range(3.3, 8.6)
			g.dodecahedron(rng.randf_range(0.25, 0.85), x * at(sin(a) * r, 0.1, cos(a) * r * 0.62 + 0.4, rng.randf() * TAU), rock.lightened(rng.randf_range(-0.12, 0.05)))
	else:
		# Rails out of it, a tub on them, a lamp on the lintel.
		for s in [-0.45, 0.45]:
			g.box(Vector3(0.07, 0.1, deep + 6.0), x * at(s, 0.1, 6.5 - (deep + 6.0) * 0.5), IRON.lightened(0.08))
		for k in int((deep + 6.0) / 0.9):
			g.box(Vector3(1.4, 0.08, 0.22), x * at(0, 0.05, 6.2 - float(k) * 0.9), TIMBER_DARK)
		g.box(Vector3(1.15, 0.7, 1.5), x * at(0, 0.75, 4.6), IRON)
		g.box(Vector3(1.0, 0.1, 1.35), x * at(0, 1.08, 4.6), Color(0.62, 0.48, 0.22))
		for s in [-1.0, 1.0]:
			for q in [-0.45, 0.45]:
				g.prism(10, 0.2, 0.2, 0.1, x * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.52, 0.32, 4.6 + q)), IRON.darkened(0.2))
		g.lamp(x * at(0, tall + 0.32, 1.05), Color(1.0, 0.78, 0.42), 0.3)
	# Solid: the two shoulders, the roof and the end.
	for s in [-1.0, 1.0]:
		solid.append([Vector3(3.6, 5.0, deep + 2.0), x * at(s * (inner + 1.8), 2.2, 0.4 - (deep + 2.0) * 0.5)])
	solid.append([Vector3(inner * 2.0 + 1.0, 1.8, deep + 2.0), x * at(0, tall + 0.9, 0.4 - (deep + 2.0) * 0.5)])
	solid.append([Vector3(inner * 2.0, tall, 1.8), x * at(0, tall * 0.5, 0.5 - deep - 0.9)])
	return solid

## A crater: a thrown-up rim, scorched earth in it, cracks still glowing, and
## what is left of the stone. `ground` gives the land's height at a point.
static func look_crater(g: Greeble, r: float, rng: RandomNumberGenerator, earth: Color, ground: Callable) -> void:
	var rings: Array = []
	var n := 30
	for band in [[1.32, 0.02], [1.12, 0.75], [0.98, 1.25], [0.86, 0.95], [0.66, 0.24], [0.36, 0.09], [0.04, 0.07]]:
		var ring := PackedVector3Array()
		for k in n:
			var a := TAU * float(k) / float(n)
			var wob := 1.0 + 0.055 * sin(a * 5.0 + 1.0) + 0.04 * sin(a * 9.0)
			var d := r * float(band[0]) * wob
			ring.append(Vector3(cos(a) * d, float(ground.call(cos(a) * d, sin(a) * d)) + float(band[1]) * (1.0 + 0.22 * sin(a * 7.0)) + 0.03, sin(a) * d))
		rings.append(ring)
	g.stuff = Greeble.Stuff.STONE
	var tones := [earth, earth.darkened(0.12), earth.darkened(0.3), earth.darkened(0.52), CHAR.lightened(0.07), CHAR]
	for i in rings.size() - 1:
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[i + 1]
		for k in n:
			var m := (k + 1) % n
			g.quad(a[k], a[m], b[m], b[k], Vector3.UP, (tones[i] as Color).lightened(0.03 * float(k % 3)))
	for k in 26:
		var a := rng.randf() * TAU
		var d := r * rng.randf_range(0.9, 1.7)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = float(ground.call(p.x, p.z)) + (0.9 if d < r * 1.1 else 0.1)
		g.dodecahedron(rng.randf_range(0.18, 0.62), Transform3D(Basis(Vector3.UP, a * 3.0), p), earth.darkened(rng.randf_range(0.2, 0.55)))
	g.stuff = Greeble.Stuff.AUTO
	for k in 7:
		var a := TAU * float(k) / 7.0 + rng.randf_range(-0.2, 0.2)
		var last := Vector3.ZERO
		for s in 4:
			var d := r * (0.14 + 0.13 * float(s))
			a += rng.randf_range(-0.22, 0.22)
			var p := Vector3(cos(a) * d, 0, sin(a) * d)
			p.y = float(ground.call(p.x, p.z)) + 0.1
			if s > 0:
				g.pipe(last, p, 0.085 - 0.015 * float(s), Color(1.0, 0.42, 0.10), 5, true)
			last = p

## The stone itself, black and pitted, split by a glow.
static func look_meteor(g: Greeble, x: Transform3D, r: float) -> void:
	g.greys = Greeble.Stuff.STONE
	g.dodecahedron(r, x * at(0, r * 0.45, 0, 0.4), Color(0.17, 0.15, 0.17))
	g.dodecahedron(r * 0.72, x * at(r * 0.62, r * 0.3, r * 0.3, 1.3), Color(0.21, 0.18, 0.20))
	g.dodecahedron(r * 0.55, x * at(-r * 0.6, r * 0.25, -r * 0.35, 2.3), Color(0.15, 0.13, 0.15))
	g.dodecahedron(r * 0.30, x * at(r * 0.1, r * 1.25, r * 0.42, 0.7), Color(1.0, 0.5, 0.16), true)

## The trader's wagon stall: a counter under a striped awning, lamps, shelves.
static func look_stall(g: Greeble, x: Transform3D, wide: float = 4.4) -> void:
	g.box(Vector3(wide, 0.12, 0.95), x * at(0, 1.02, 0.6), PALE)
	g.box(Vector3(wide - 0.1, 0.95, 0.75), x * at(0, 0.5, 0.6), TIMBER)
	for k in int(wide / 0.55):
		g.box(Vector3(0.06, 0.95, 0.05), x * at(-wide * 0.5 + 0.3 + float(k) * 0.55, 0.5, 0.99), TIMBER_DARK)
	for s in [-1.0, 1.0]:
		g.pipe(x * Vector3(s * wide * 0.5, 0, 1.0), x * Vector3(s * wide * 0.5, 2.5, 1.0), 0.07, TIMBER_DARK, 7)
		g.pipe(x * Vector3(s * wide * 0.5, 0, -1.3), x * Vector3(s * wide * 0.5, 3.1, -1.3), 0.07, TIMBER_DARK, 7)
		g.lamp(x * at(s * wide * 0.36, 2.3, 0.95), Color(1.0, 0.76, 0.40), 0.2)
	g.stuff = Greeble.Stuff.CLOTH
	var n := 10
	for k in n:
		var x0 := -wide * 0.56 + wide * 1.12 * float(k) / float(n)
		var x1 := -wide * 0.56 + wide * 1.12 * float(k + 1) / float(n)
		var c := RED if k % 2 == 0 else CANVAS
		var pts := [Vector3(0, 3.2, -1.5), Vector3(0, 2.96, -0.5), Vector3(0, 2.68, 0.6), Vector3(0, 2.42, 1.5), Vector3(0, 2.08, 1.56)]
		for i in 4:
			for f in [1.0, -1.0]:
				var a: Vector3 = pts[i] + Vector3(0, 0.012 * f, 0)
				var b: Vector3 = pts[i + 1] + Vector3(0, 0.012 * f, 0)
				g.quad(x * Vector3(x0, a.y, a.z), x * Vector3(x1, a.y, a.z), x * Vector3(x1, b.y, b.z), x * Vector3(x0, b.y, b.z), x.basis * Vector3(0, f, 0.2 * f), c)
	g.stuff = Greeble.Stuff.AUTO
	g.box(Vector3(wide, 0.08, 0.4), x * at(0, 1.7, -1.2), PALE)
	for k in 5:
		if k % 2 == 0:
			look_barrel(g, x * Transform3D(Basis().scaled(Vector3.ONE * 0.55), Vector3(-1.6 + float(k) * 0.8, 1.74, -1.2)))
		else:
			look_crate(g, x * at(-1.6 + float(k) * 0.8, 1.74, -1.2), 0.42)

## A family car of the day, for the roads in a gold rush. +Z is forward.
static func look_car(g: Greeble, paint: Color) -> void:
	g.stuff = Greeble.Stuff.PAINT
	var rings: Array = []
	for row in [[-2.15, 0.62, 0.98], [-2.0, 0.80, 1.08], [-1.0, 0.86, 1.12], [0.6, 0.86, 1.10], [1.7, 0.82, 1.02], [2.1, 0.70, 0.92]]:
		rings.append(_car_ring(float(row[0]), float(row[1]), 0.36, float(row[2]), 0.14))
	loft(g, rings, paint)
	g.box(Vector3(1.4, 0.5, 0.05), at(0, 0.68, -2.14), paint.darkened(0.1))
	g.box(Vector3(1.4, 0.45, 0.05), at(0, 0.64, 2.09), paint.darkened(0.1))
	var top: Array = []
	for row in [[-1.45, 0.72, 1.12], [-1.1, 0.66, 1.62], [0.35, 0.66, 1.64], [0.95, 0.74, 1.10]]:
		top.append(_car_ring(float(row[0]), float(row[1]), 1.02, float(row[2]), 0.12))
	loft(g, top, paint.lightened(0.55), true, func(_i: int, k: int, c: Color) -> Color:
		return c if k >= 2 and k <= 5 else Color(0.16, 0.22, 0.26))
	g.stuff = Greeble.Stuff.METAL
	for z in [-2.2, 2.17]:
		g.box(Vector3(1.75, 0.16, 0.14), at(0, 0.45, z), Color(0.78, 0.77, 0.74))
	g.stuff = Greeble.Stuff.AUTO
	for s in [-1.0, 1.0]:
		g.prism(10, 0.13, 0.13, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 0.56, 0.72, 2.1)), Color(1.0, 0.92, 0.70), true)
		g.box(Vector3(0.24, 0.12, 0.05), at(s * 0.56, 0.74, -2.17), Color(0.9, 0.12, 0.08), true)
		for z in [-1.32, 1.3]:
			g.prism(14, 0.34, 0.34, 0.22, Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3(s * 0.68, 0.34, z)), Color(0.09, 0.09, 0.10))
			g.prism(10, 0.18, 0.18, 0.03, Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3(s * 0.895, 0.34, z)), Color(0.76, 0.75, 0.72))
	# Bags and a pan on the roof.
	g.box(Vector3(0.8, 0.26, 0.7), at(-0.1, 1.78, -0.6), Color(0.45, 0.30, 0.18))
	g.box(Vector3(0.6, 0.2, 0.5), at(0.15, 1.75, 0.0), Color(0.30, 0.36, 0.26))

static func _car_ring(z: float, half: float, low: float, high: float, round_by: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(half, low, z), Vector3(half * 1.02, (low + high) * 0.5, z), Vector3(half, high - round_by, z), Vector3(half - round_by, high, z),
		Vector3(-half + round_by, high, z), Vector3(-half, high - round_by, z), Vector3(-half * 1.02, (low + high) * 0.5, z), Vector3(-half, low, z)])

## A settler's cabin, as far up as `done`: sills, walls course by course, roof.
static func look_cabin(g: Greeble, x: Transform3D, done: float, wood: Color) -> void:
	var w := 4.4
	var l := 5.4
	g.box(Vector3(w + 0.3, 0.3, l + 0.3), x * at(0, 0.1, 0), STONE)
	var courses := int(9.0 * clampf(done * 1.6, 0.0, 1.0))
	for k in courses:
		var y := 0.38 + float(k) * 0.28
		var c := wood.darkened(0.05 * float(k % 3))
		for s in [-1.0, 1.0]:
			g.pipe(x * Vector3(s * w * 0.5, y, -l * 0.5 - 0.25), x * Vector3(s * w * 0.5, y, l * 0.5 + 0.25), 0.15, c, 7)
			if s < 0.0 or k >= 7:
				g.pipe(x * Vector3(-w * 0.5 - 0.25, y + 0.1, s * l * 0.5), x * Vector3(w * 0.5 + 0.25, y + 0.1, s * l * 0.5), 0.15, c, 7)
			else:
				# Either side of the doorway.
				g.pipe(x * Vector3(-w * 0.5 - 0.25, y + 0.1, l * 0.5), x * Vector3(-0.6, y + 0.1, l * 0.5), 0.15, c, 7)
				g.pipe(x * Vector3(0.6, y + 0.1, l * 0.5), x * Vector3(w * 0.5 + 0.25, y + 0.1, l * 0.5), 0.15, c, 7)
	if done < 0.75:
		return
	for s in [-1.0, 1.0]:
		var slope := Basis(Vector3.BACK, -0.62 * s)
		for k in 9:
			g.box(Vector3(0.36, 0.1, l + 1.1), x * Transform3D(slope, Vector3(s * (0.16 + float(k) * 0.29), 4.32 - float(k) * 0.207, 0)), wood.darkened(0.22 + 0.05 * float(k % 2)))
		for z in [-l * 0.5, l * 0.5]:
			for k in 5:
				g.box(Vector3((w - 0.4) * (1.0 - float(k) / 5.0), 0.3, 0.12), x * at(0, 2.95 + float(k) * 0.28, z), wood)
	g.box(Vector3(1.05, 2.0, 0.1), x * at(0, 1.3, l * 0.5 - 0.05), RED.darkened(0.1))
	g.box(Vector3(0.8, 0.7, 0.08), x * at(w * 0.5 - 0.02 + 0.12, 1.8, 0.0, PI * 0.5), Color(1.0, 0.80, 0.45), true)
	g.box(Vector3(0.7, 4.6, 0.7), x * at(-w * 0.5 - 0.35, 2.4, -0.9), STONE.darkened(0.05))

## Rough ground heaped over a road, `h` high: snow, or what a slide leaves.
## Rows of points on a grid: used for the mesh and for what is solid.
static func heap(wide: float, long: float, high: float, seed_value: int, ground: Callable) -> Array:
	var rows: Array = []
	for iz in 9:
		var row := PackedVector3Array()
		var v := float(iz) / 8.0 * 2.0 - 1.0
		for ix in 13:
			var u := float(ix) / 12.0 * 2.0 - 1.0
			var h := high * (1.0 - pow(absf(u), 3.0)) * pow(cos(v * PI * 0.5), 0.8) * (0.86 + 0.18 * sin(float(ix * 7 + seed_value % 13)) * cos(float(iz * 5 + seed_value % 7)))
			var x := u * wide * 0.5
			var z := v * long * 0.5 * (0.9 + 0.12 * sin(float(ix) * 1.3 + float(seed_value % 5)))
			row.append(Vector3(x, float(ground.call(x, z)) - 0.12 + maxf(0.0, h), z))
		rows.append(row)
	return rows

static func look_heap(rows: Array, color: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in rows.size() - 1:
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[i + 1]
		for k in a.size() - 1:
			for p in [a[k], a[k + 1], b[k + 1], a[k], b[k + 1], b[k]]:
				st.set_color(color)
				st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()

static func heap_shape(rows: Array) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	for i in rows.size() - 1:
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[i + 1]
		for k in a.size() - 1:
			faces.append_array([a[k], a[k + 1], b[k + 1], a[k], b[k + 1], b[k]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape
