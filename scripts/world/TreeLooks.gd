class_name TreeLooks
extends RefCounted

## What the trees are made of to look at: clumps of leaves, crowns, roots,
## trunks and branches, the textures on them and the shader that draws them.
## ChoppableTree puts them together and does the cutting; nothing here has a
## collider or knows what wood is worth.
##
## Shapes hold no colour of their own. A point says how light it is (vertex
## colour), what it is (vertex alpha: LEAF, SOLID or WOOD) and which square of
## the texture array it wears (UV2.x); a tree brings its two colours, its bark
## and its leaves (see tinted). So one shape serves many kinds of tree.

const TEXTURES := "res://assets/textures/trees/trees.png"
const NORMALS := "res://assets/textures/trees/trees_n.png"

## The squares of the texture arrays (assets/models/source/trees/make_textures.py).
enum { PLAIN, BARK_PINE, BARK_OAK, BARK_FIBRE, BARK_BIRCH, BARK_PALM, BARK_SMOOTH, BARK_DEAD, BARK_CHAR,
	NEEDLES, OAK, MAPLE, SMALL, BLOSSOM, FROND, STRANDS, SNOW, CAP, GILLS, CUT_WOOD,
	NEEDLE_SKIN, OAK_SKIN, MAPLE_SKIN, SMALL_SKIN, BLOSSOM_SKIN }
## In a shape: "the tree's own bark" and "the tree's own leaves".
const OWN_BARK := -1.0
const OWN_LEAF := -2.0
## The same leaves as a clump's solid skin, and as a loose patch lying on it.
const OWN_SKIN := -3.0
const OWN_PATCH := -4.0
## Skins and patches are lit brighter than white at the top: their shade is
## kept in this many times less.
const LIGHT := 1.2

const LEAF := 0.0     ## cut out of its square, and flutters
const SOLID := 0.4    ## leaf-coloured but solid (a clump, a mushroom's cap)
const WOOD := 1.0

const FRESH_CUT := Color(0.80, 0.62, 0.40)

## Each kind's look. bark, leaf: squares. crown: which shape tops it. wide:
## the crown's radius in trunk heights (cone kinds) or as a multiple of the
## usual. from: where a conifer's crown starts, in trunk heights.
const KINDS := {
	"Pine": {"bark": BARK_PINE, "leaf": NEEDLES, "crown": &"conifer", "wide": 0.25, "from": 0.18},
	"Spruce": {"bark": BARK_PINE, "leaf": NEEDLES, "crown": &"conifer_snow", "wide": 0.235, "from": 0.10},
	"Redwood": {"bark": BARK_FIBRE, "leaf": NEEDLES, "crown": &"conifer", "wide": 0.145, "from": 0.50, "roots": &"buttress"},
	"Frostbark": {"bark": BARK_BIRCH, "leaf": NEEDLES, "crown": &"conifer_snow", "wide": 0.225, "from": 0.16},
	"Oak": {"bark": BARK_OAK, "leaf": OAK, "crown": &"crown", "wide": 1.1, "tuft": 1.15},
	"Willow": {"bark": BARK_FIBRE, "leaf": SMALL, "crown": &"weeping", "wide": 1.15},
	"Ironwood": {"bark": BARK_OAK, "leaf": SMALL, "crown": &"crown", "wide": 1.3, "tuft": 1.35, "flat": 0.85},
	"Desert Ironwood": {"bark": BARK_FIBRE, "leaf": SMALL, "crown": &"", "flat": 0.55, "tuft": 1.35},
	"Birch": {"bark": BARK_BIRCH, "leaf": SMALL, "crown": &"tall", "wide": 1.15, "tuft": 1.2},
	"Maple": {"bark": BARK_SMOOTH, "leaf": MAPLE, "crown": &"crown", "wide": 1.15, "tuft": 1.45},
	"Cherry Blossom": {"bark": BARK_BIRCH, "leaf": BLOSSOM, "crown": &"crown", "wide": 1.35, "tuft": 1.35, "flat": 0.8},
	"Palm": {"bark": BARK_PALM, "leaf": FROND, "crown": &"palm"},
	"Baobab": {"bark": BARK_SMOOTH, "leaf": SMALL, "crown": &"crown", "flat": 0.6, "rooted": 0.55, "wide": 1.3, "tuft": 1.3},
	"Spirit Tree": {"bark": BARK_BIRCH, "leaf": SMALL, "crown": &"weeping", "wide": 1.1},
	"Emberbark": {"bark": BARK_CHAR, "leaf": MAPLE, "crown": &"splinter", "tuft": 1.15},
	"Mahogany": {"bark": BARK_FIBRE, "leaf": OAK, "crown": &"crown", "roots": &"buttress", "tuft": 1.3, "wide": 1.1},
	"Ebony": {"bark": BARK_SMOOTH, "leaf": SMALL, "crown": &"crown", "wide": 3.6, "tuft": 2.3, "flat": 0.8},
	"Dead Snag": {"bark": BARK_DEAD, "leaf": SMALL, "crown": &"splinter"},
	"Glowcap": {"bark": BARK_SMOOTH, "leaf": CAP, "crown": &"cap", "roots": &"caplets"},
	"Whisperbark": {"bark": BARK_BIRCH, "leaf": SMALL, "crown": &"tall", "wide": 1.35, "tuft": 1.15},
	"Bog Cypress": {"bark": BARK_FIBRE, "leaf": NEEDLES, "crown": &"weeping", "flat": 0.8, "roots": &"buttress"},
	"Charred Snag": {"bark": BARK_CHAR, "leaf": SMALL, "crown": &"splinter"},
}
## The same for a tree with no kind of its own, by how its leaves are drawn.
const STYLES := {
	&"cone": {"bark": BARK_PINE, "leaf": NEEDLES, "crown": &"conifer", "wide": 0.2, "from": 0.24},
	&"ball": {"bark": BARK_OAK, "leaf": OAK, "crown": &"crown"},
	&"canopy": {"bark": BARK_OAK, "leaf": OAK, "crown": &"crown"},
	&"puff": {"bark": BARK_SMOOTH, "leaf": BLOSSOM, "crown": &"crown"},
	&"palm": {"bark": BARK_PALM, "leaf": FROND, "crown": &"palm"},
	&"cap": {"bark": BARK_SMOOTH, "leaf": CAP, "crown": &"cap", "roots": &"caplets"},
	&"bare": {"bark": BARK_DEAD, "leaf": SMALL, "crown": &"splinter"},
}

static func look(species: String, style: StringName, dead: bool = false) -> Dictionary:
	if dead:
		return STYLES[&"bare"]
	return KINDS.get(species, STYLES.get(style, STYLES[&"cone"]))

# --- Shapes ----------------------------------------------------------------------

## A shape being made: plain triangles, five lists side by side.
class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()

	func point(p: Vector3, nrm: Vector3, shade: float, what: float, tex: Vector2, layer: float) -> void:
		v.append(p)
		n.append(nrm)
		c.append(Color(shade, shade, shade, what))
		uv.append(tex)
		uv2.append(Vector2(layer, 1.0))

	## A leaf card from `at` along `along` (its length) and centred across
	## `side` (its width), bent down by `sag` at the far end. `dark` is its
	## shade at the near end, `light` at the far one.
	func card(at: Vector3, along: Vector3, side: Vector3, nrm: Vector3, dark: float, light: float,
			layer: float = OWN_LEAF, segs: int = 1, sag: float = 0.0, hang: bool = false) -> void:
		for k in segs:
			var t0 := float(k) / segs
			var t1 := float(k + 1) / segs
			var a := at + along * t0 + Vector3.DOWN * sag * t0 * t0
			var b := at + along * t1 + Vector3.DOWN * sag * t1 * t1
			var s0 := lerpf(dark, light, t0)
			var s1 := lerpf(dark, light, t1)
			var h := side * 0.5
			var q := [[a - h, t0, 0.0, s0], [a + h, t0, 1.0, s0], [b + h, t1, 1.0, s1], [b - h, t1, 0.0, s1]]
			for i: int in [0, 1, 2, 0, 2, 3]:
				var tex := Vector2(q[i][2], q[i][1]) if hang else Vector2(q[i][1], q[i][2])
				point(q[i][0], nrm, q[i][3], LEAF, tex, layer)

	## A round limb through `at`, `radii` thick. `tile`: metres (in the shape's
	## own measure) to one repeat of the bark.
	func tube(at: Array, radii: Array, sides: int, dark: float, light: float, tile: float,
			layer: float = OWN_BARK, wobble: float = 0.0, turn: float = 0.0, what: float = WOOD) -> void:
		var rings: Array = []
		var run := 0.0
		var x := Vector3.ZERO
		var around := maxf(1.0, roundf(TAU * float(radii[0]) / tile))
		for i in at.size():
			var dir: Vector3 = (at[mini(i + 1, at.size() - 1)] - at[maxi(i - 1, 0)]).normalized()
			if i > 0:
				run += (at[i] as Vector3).distance_to(at[i - 1])
			x = (x - dir * x.dot(dir)) if x != Vector3.ZERO else dir.cross(Vector3.FORWARD if absf(dir.z) < 0.8 else Vector3.RIGHT)
			x = x.normalized()
			var y := dir.cross(x)
			var ring: Array = []
			var shade := lerpf(dark, light, float(i) / maxf(1.0, at.size() - 1.0))
			for k in sides + 1:
				var a := TAU * float(k % sides) / sides + turn
				var out := x * cos(a) + y * sin(a)
				var r: float = float(radii[i]) * (1.0 + wobble * (sin(a * 3.0 + run * 0.35) * 0.6 + sin(a * 5.0 - run * 0.5 + 1.7) * 0.4))
				ring.append([at[i] + out * r, out, shade, Vector2(float(k) / sides * around, -run / tile)])
			rings.append(ring)
		for i in rings.size() - 1:
			for k in sides:
				var p: Array = [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
				for j: int in [0, 1, 2, 0, 2, 3]:
					point(p[j][0], p[j][1], p[j][2], what, p[j][3], layer)

	## The sawn or snapped end of a limb.
	func end(at: Vector3, dir: Vector3, r: float, sides: int) -> void:
		var x := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.8 else Vector3.RIGHT).normalized()
		var y := dir.cross(x)
		for k in sides:
			var a0 := TAU * float(k) / sides
			var a1 := TAU * float(k + 1) / sides
			for p: Vector3 in [Vector3.ZERO, x * cos(a0) + y * sin(a0), x * cos(a1) + y * sin(a1)]:
				point(at + p * r, dir, 1.0 if p == Vector3.ZERO else 0.8, WOOD, Vector2.ZERO, CUT_WOOD)

	func arrays() -> Array:
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = n
		out[Mesh.ARRAY_COLOR] = c
		out[Mesh.ARRAY_TEX_UV] = uv
		out[Mesh.ARRAY_TEX_UV2] = uv2
		return out

	func mesh() -> ArrayMesh:
		# Godot's front is clockwise.
		for t in range(0, v.size() - 2, 3):
			var face := (v[t + 1] - v[t]).cross(v[t + 2] - v[t])
			if face.dot(n[t] + n[t + 1] + n[t + 2]) > 0.0:
				_swap(t + 1, t + 2)
		# Points that triangles share are kept once.
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays())
		tool.index()
		return tool.commit()

	func _swap(a: int, b: int) -> void:
		var p := v[a]; v[a] = v[b]; v[b] = p
		p = n[a]; n[a] = n[b]; n[b] = p
		var k := c[a]; c[a] = c[b]; c[b] = k
		var t := uv[a]; uv[a] = uv[b]; uv[b] = t
		t = uv2[a]; uv2[a] = uv2[b]; uv2[b] = t

## A shared shape by name, and its light versions for further off (see LEVELS). Each comes in
## VARIANTS, so a wood is not one tree over and over. All fit a radius of 1.
const VARIANTS := 4
static var _pieces: Dictionary = {}
static var _far: Dictionary = {}
## How much of a shape there is: whole; the light version past
## ChoppableTree.NEAR_RANGE; the least, for stand-ins and shadows.
enum { NEAR, MID, LOW }

static func piece(name: StringName, variant: int = 0) -> ArrayMesh:
	var key := "%s%d" % [name, variant % VARIANTS]
	if not _pieces.has(key):
		_share(key, [_make(name, variant % VARIANTS, NEAR), _make(name, variant % VARIANTS, MID), _make(name, variant % VARIANTS, LOW)])
	return _pieces[key]

static func _share(key: String, levels: Array) -> void:
	_pieces[key] = levels[NEAR]
	_far[levels[NEAR]] = levels
	for m: Mesh in levels:
		m.set_meta(&"piece", true)

static func far_of(mesh: Mesh, level: int = MID) -> Mesh:
	return _far[mesh][level] if _far.has(mesh) else mesh

static func is_shared(mesh: Mesh) -> bool:
	return _far.has(mesh)

static func _make(name: StringName, variant: int, level: int) -> ArrayMesh:
	var far := level > NEAR
	var s := Shape.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash(name) + variant * 101
	match name:
		&"conifer", &"conifer_snow":
			_conifer(s, r, level, name == &"conifer_snow")
		&"bough":
			_lobe(s, r, Vector3(0, 0.62, 0), Vector3(0.24, 0.40, 0.07), 6, level, -0.4, 1.2, Vector3.UP)
		&"clump":
			_lobe(s, r, Vector3.ZERO, Vector3(1.0, 0.84, 1.0), 12, level, -0.8, 0.9)
		&"drape":
			_lobe(s, r, Vector3.ZERO, Vector3(1.0, 0.84, 1.0), 9, level, -0.8, 0.9)
			var count: int = [7, 4, 2][level]
			for k in count:
				_curtain(s, k * 2.4, 0.5 if level == NEAR else 0.7, r.randf_range(0.55, 0.92), r.randf_range(-0.1, 0.1), r.randf_range(0.9, 1.7), level == NEAR)
		&"crown", &"weeping", &"tall":
			_crown(s, r, level, name)
		&"palm":
			_palm(s, r, far)
		&"cap":
			_cap(s, Vector3.ZERO, 1.0, 10 if far else 22)
		&"splinter":
			_splinter(s, r, far)
		&"twigs":
			_twigs(s, r, far)
		&"roots", &"buttress", &"caplets":
			_roots(s, r, far, name)
	return s.mesh()

## A pine's crown, bottom (0) to tip (1) with a radius of 1: skirts of leaves
## one over another, each with a ragged hem. Made about four times as tall as
## wide, the way most stand.
const TALL := 3.9
static func _conifer(s: Shape, r: RandomNumberGenerator, level: int, snow: bool) -> void:
	var tiers := 7 if level < LOW else 6
	s.tube([Vector3(0, -0.02, 0), Vector3(0, 0.3, 0)], [0.10, 0.07], 4 if level > NEAR else 6, 0.5, 0.6, 0.5)
	for k in tiers:
		var t := float(k) / tiers
		var low := t * 0.80 / 0.857 * (6.0 / 7.0 if level < LOW else 0.857)
		var high := minf(low + 0.30 * (1.0 - t * 0.30), 1.0) if k < tiers - 1 else 1.0
		var rad := conifer_reach(t) * r.randf_range(0.95, 1.05)
		var turn := r.randf() * TAU
		var tilt := Vector2(r.randfn(0, 0.012), r.randfn(0, 0.012))
		# A point of the skirt: `f` of the way down it, at angle `a`.
		var on := func(f: float, a: float, lift: float) -> Vector3:
			var out := rad * (0.03 + 0.97 * pow(f, 0.85)) * (1.0 + 0.07 * cos(a * 7.0 + turn) * f) + lift
			return Vector3(cos(a) * out, lerpf(high, low, pow(f, 1.2)) - 0.012 * cos(a * 7.0 + turn) * f * f + lift * 0.10 + (tilt.x * cos(a) + tilt.y * sin(a)) * f, sin(a) * out)
		var light := func(f: float) -> float:
			return (0.62 + 0.24 * t + 0.22 * f) / LIGHT
		var sides: int = [18, 9, 6][level]
		var rings: int = [3, 1, 1][level]
		for i in rings:
			for j in sides:
				var q: Array = []
				for e: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
					var f := float(e[0]) / rings
					var a := TAU * float(e[1]) / sides
					q.append([on.call(f, a, 0.0), Vector3(cos(a), 0.55, sin(a)).normalized(), light.call(f) * 0.92,
						Vector2(f * 1.6, float(e[1]) / sides * maxf(1.0, roundf(rad * 4.0)))])
				for m: int in ([0, 1, 2, 0, 2, 3] if i > 0 else [0, 2, 3]):
					s.point(q[m][0], q[m][1], q[m][2], SOLID, q[m][3], OWN_SKIN)
		if level == LOW:
			if snow:
				for j in 3:
					_drop(s, on, 0.35, 0.95, TAU * j / 3.0 + turn, 0.42, 0.03, 1, 1, light, SNOW)
			continue
		# The dark underneath.
		for j in sides:
			for p: Vector3 in [on.call(1.0, TAU * j / sides, 0.0), on.call(1.0, TAU * (j + 1) / sides, 0.0), Vector3(0, lerpf(low, high, 0.3), 0)]:
				s.point(p, Vector3.DOWN, 0.36, SOLID, Vector2.ZERO, OWN_SKIN)
		# Loose leaves round the hem, and some higher up.
		var near := level == NEAR
		var hem := maxi(5, roundi((10.0 if near else 6.0) * sqrt(rad)))
		for j in hem:
			_drop(s, on, 0.52, r.randf_range(1.06, 1.16), TAU * (j + r.randf_range(-0.12, 0.12)) / hem + turn, 3.7 / hem, 0.05, 2 if near else 1, 2 if near else 1, light, OWN_PATCH)
		if near:
			for j in maxi(3, hem - 3):
				_drop(s, on, 0.18, 0.72, TAU * (j + r.randf_range(-0.2, 0.2)) / maxi(3, hem - 3) + turn + 0.4, 3.9 / maxi(3, hem - 3), 0.045, 1, 2, light, OWN_PATCH)
		if snow:
			for j in (5 if near else 3):
				_drop(s, on, r.randf_range(0.18, 0.35), r.randf_range(0.80, 0.98), TAU * (j + r.randf_range(-0.2, 0.2)) / (5 if near else 3) + turn, 0.46, 0.075, 2 if near else 1, 2 if near else 1, light, SNOW)

## A patch of leaves lying on a skirt from `f0` to `f1` down it, `half` a turn
## to each side of `a`, its foot lifted off by `lift`.
static func _drop(s: Shape, on: Callable, f0: float, f1: float, a: float, half: float, lift: float, across: int, down: int,
		light: Callable, layer: float) -> void:
	for i in down:
		for j in across:
			var q: Array = []
			for e: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var u := float(e[0]) / down
				var v := float(e[1]) / across
				var f := lerpf(f0, f1, u)
				var b := a + (v - 0.5) * 2.0 * half * lerpf(1.25, 1.0, u)
				var shade: float = 0.98 if layer == SNOW else light.call(f)
				q.append([on.call(f, b, 0.015 + lift * u), Vector3(cos(b), 0.62, sin(b)).normalized(), shade, Vector2(u, v)])
			for m: int in [0, 1, 2, 0, 2, 3]:
				s.point(q[m][0], q[m][1], q[m][2], LEAF, q[m][3], layer)

## How far out a conifer's boughs reach, `t` of the way up its crown.
static func conifer_reach(t: float) -> float:
	return 1.0 - 0.80 * t

## A clump of leaves about `at`: a lumpy solid, `rad` across its three ways,
## in a skin of leaves with loose patches of them wrapped over it, lit from
## above. `low` and `high`: the heights full shade and full light are at.
## `flow`: the way the leaves point. `others`: the clumps round it, [middle,
## radii]; what would be inside one is left out.
static func _lobe(s: Shape, r: RandomNumberGenerator, at: Vector3, rad: Vector3, patches: int, level: int, low: float, high: float,
		flow: Vector3 = Vector3.DOWN, others: Array = []) -> void:
	var bumps: Array = []
	for k in 7:
		var y := 1.0 - 2.0 * (k + 0.5) / 7.0
		var a := k * 2.4 + r.randf_range(-0.4, 0.4)
		bumps.append((Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) + _shake(r, 0.12)).normalized())
	var on := func(d: Vector3, lift: float) -> Vector3:
		var near := 0.0
		for b: Vector3 in bumps:
			near = maxf(near, exp((b.dot(d) - 1.0) * 5.0))
		return at + d * rad * (0.84 + 0.20 * near + lift)
	var shade := func(p: Vector3, d: Vector3) -> float:
		return clampf((0.62 + 0.46 * smoothstep(low, high, p.y) + 0.12 * d.y) / LIGHT, 0.3, 1.0)
	# Poles along the flow, so the skin's leaves run the same way.
	var pole := -flow
	var side := pole.cross(Vector3(0.0, 0.1, 1.0)).normalized()
	var fore := side.cross(pole)
	var segs: int = [9, 7, 5][level]
	var rings: int = [6, 4, 3][level]
	for i in rings:
		for k in segs:
			var q: Array = []
			for e: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var th := PI * float(e[0]) / rings
				var a := TAU * float(e[1]) / segs
				var d: Vector3 = pole * cos(th) + (side * cos(a) + fore * sin(a)) * sin(th)
				var p: Vector3 = on.call(d, 0.0)
				q.append([p, (d / rad).normalized(), shade.call(p, d) * 0.90, Vector2(float(e[0]) / rings * 2.0, float(e[1]) / segs * 3.0)])
			var tris: Array = [0, 1, 2, 0, 2, 3]
			if i == 0:
				tris = [0, 2, 3]
			elif i == rings - 1:
				tris = [0, 1, 2]
			for j: int in tris:
				s.point(q[j][0], q[j][1], q[j][2], SOLID, q[j][3], OWN_SKIN)
	if level == LOW:
		return
	var count := patches if level == NEAR else maxi(3, patches / 2)
	var across := 2 if level == NEAR else 1
	var down := 2
	for k in count:
		var y := 1.0 - 2.0 * (k + 0.3) / count
		var a := k * 2.39996 + r.randf_range(-0.25, 0.25)
		var d := (Vector3(cos(a) * sqrt(maxf(0.0, 1.0 - y * y)), y, sin(a) * sqrt(maxf(0.0, 1.0 - y * y))) + _shake(r, 0.06)).normalized()
		var hidden := false
		for o: Array in others:
			hidden = hidden or ((on.call(d, 0.05) - (o[0] as Vector3)) / (o[1] as Vector3)).length() < 0.80
		if hidden:
			continue
		var along := (flow + _shake(r, 0.16))
		along = along - d * along.dot(d)
		if along.length() < 0.25:
			along = side.rotated(d, a) - d * d.dot(side)
		along = along.normalized()
		var wide := d.cross(along)
		var size := r.randf_range(0.50, 0.62) * (1.0 if level == NEAR else 1.25)
		var pts: Array = []
		for i in down + 1:
			for j in across + 1:
				var u := float(i) / down
				var v := float(j) / across
				var dd := (d + along * (u - 0.45) * 2.0 * size + wide * (v - 0.5) * 2.0 * size * 0.95).normalized()
				var p: Vector3 = on.call(dd, 0.035 + 0.13 * u * u)
				pts.append([p, (dd / rad).normalized(), minf(shade.call(p, dd) * r.randf_range(0.98, 1.06), 1.0), Vector2(u, v)])
		for i in down:
			for j in across:
				var c := i * (across + 1) + j
				for m: int in [c, c + 1, c + across + 2, c, c + across + 2, c + across + 1]:
					s.point(pts[m][0], pts[m][1], pts[m][2], LEAF, pts[m][3], OWN_PATCH)

static func _shake(r: RandomNumberGenerator, by: float) -> Vector3:
	return Vector3(r.randfn(0, by), r.randfn(0, by), r.randfn(0, by))

## A curtain of hanging leaves round the trunk's line, bowed as it hangs:
## `half` a turn to each side of `a`, `out` from the middle, `long` down from `top`.
static func _curtain(s: Shape, a: float, half: float, out: float, top: float, long: float, near: bool) -> void:
	var across := 2 if near else 1
	var down := 2 if near else 1
	for i in down:
		for j in across:
			var q: Array = []
			for e: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var u := float(e[0]) / down
				var v := float(e[1]) / across
				var b := a + (v - 0.5) * 2.0 * half
				var o := out * (1.0 + 0.10 * sin(u * PI * 0.8))
				q.append([Vector3(cos(b) * o, top - long * u, sin(b) * o), Vector3(cos(b), 0.35, sin(b)).normalized(), (1.02 - 0.26 * u) / LIGHT, Vector2(v, u)])
			for m: int in [0, 1, 2, 0, 2, 3]:
				s.point(q[m][0], q[m][1], q[m][2], LEAF, q[m][3], STRANDS)

## A broadleaf's crown on top of its trunk (at 0), a radius of 1: limbs forking
## up out of the trunk, each into its own clump of leaves.
static func _crown(s: Shape, r: RandomNumberGenerator, level: int, name: StringName) -> void:
	var lobes: Array = []   # [middle, radii]
	var tall := name == &"tall"
	if tall:
		# A birch's: small clumps one above another round the leader.
		for k in 7:
			var a := k * 2.4 + r.randf_range(-0.4, 0.4)
			var out := 0.52 * (1.0 - k / 8.5)
			lobes.append([Vector3(cos(a) * out, -0.55 + k * 0.34, sin(a) * out), Vector3(1.0, 0.86, 1.0) * (0.56 - k * 0.035)])
	else:
		lobes.append([Vector3(0, 0.62, 0), Vector3(1.0, 0.86, 1.0) * 0.56])
		var turn := r.randf() * TAU
		for k in 6:
			var a := turn + TAU * k / 6.0 + r.randf_range(-0.25, 0.25)
			lobes.append([Vector3(cos(a) * r.randf_range(0.50, 0.60), r.randf_range(0.18, 0.44), sin(a) * r.randf_range(0.50, 0.60)), Vector3(1.0, 0.86, 1.0) * r.randf_range(0.42, 0.50)])
	var low := -0.8 if tall else -0.15
	var high := 1.5 if tall else 1.0
	for k in lobes.size():
		var at: Vector3 = lobes[k][0]
		var others := lobes.duplicate()
		others.remove_at(k)
		_lobe(s, r, at, lobes[k][1], 12, level, low, high, Vector3.DOWN, others)
		if level == NEAR:
			var foot := Vector3(0, at.y - 0.5, 0) if tall else Vector3(0, -0.12, 0)
			var knee := foot.lerp(at, 0.5) + Vector3(0, -0.07 if k > 0 and not tall else 0.0, 0) + _shake(r, 0.03)
			s.tube([foot, knee, at], [0.05, 0.035, 0.012] if tall else [0.085, 0.055, 0.02], 5, 0.75, 0.6, 0.35)
	if tall:
		s.tube([Vector3(0, -0.9, 0), Vector3(0, 0.4, 0), Vector3(0.04, 1.4, 0)], [0.09, 0.055, 0.012], 4 if level > NEAR else 6, 0.85, 0.7, 0.35)
	if name == &"weeping":
		# Curtains hanging from the rim, two deep.
		var count: int = [20, 11, 5][level]
		for k in count:
			var a := TAU * k / count + r.randf_range(-0.1, 0.1)
			var inner := k % 3 == 0 and level < LOW
			_curtain(s, a, 3.9 / count if not inner else 0.35, r.randf_range(0.45, 0.62) if inner else r.randf_range(0.80, 0.96),
				r.randf_range(0.22, 0.42), r.randf_range(0.75, 1.25), level == NEAR)

static func _palm(s: Shape, r: RandomNumberGenerator, far: bool) -> void:
	var fronds := 9 if far else 19
	var segs := 2 if far else 5
	for k in fronds:
		var a := k * 2.4 + r.randf_range(-0.1, 0.1)
		var rise := 1.05 - float(k) / fronds * 1.6
		var l := r.randf_range(0.86, 1.04)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var lit := 1.06 - 0.42 * float(k) / fronds
		for w: float in [-1.0, 1.0]:
			# Each half of the frond hangs off its rib like a roof.
			var half := (side * w * 0.62 + Vector3(0, -0.30, 0)) * l * 0.42
			var q := Vector3.ZERO
			var an := rise
			var nrm := (side * w * 0.45 + Vector3.UP).normalized()
			for j in segs:
				var dd := d * cos(an) + Vector3.UP * sin(an)
				var q1 := q + dd * l / segs
				var t0 := float(j) / segs
				var t1 := float(j + 1) / segs
				var edge := 0.0 if w < 0.0 else 1.0
				var p := [[q, Vector2(t0, 0.5), 0.72], [q1, Vector2(t1, 0.5), 0.82], [q1 + half, Vector2(t1, edge), 1.0], [q + half, Vector2(t0, edge), 0.9]]
				for i: int in [0, 1, 2, 0, 2, 3]:
					s.point(p[i][0], nrm, p[i][2] * lit, LEAF, p[i][1], OWN_LEAF)
				q = q1
				an -= 1.75 / segs
	# The heart the fronds grow from, and nuts under it.
	s.tube([Vector3(0, -0.10, 0), Vector3(0, 0.0, 0), Vector3(0, 0.09, 0)], [0.050, 0.075, 0.02], 5 if far else 8, 0.6, 0.9, 0.2)
	if not far:
		for k in 5:
			var a := k * 1.3
			var at := Vector3(cos(a) * 0.075, -0.075, sin(a) * 0.075)
			s.tube([at + Vector3(0, -0.045, 0), at + Vector3(0, -0.02, 0), at + Vector3(0, 0.02, 0), at + Vector3(0, 0.045, 0)], [0.004, 0.038, 0.038, 0.004], 6, 0.45, 0.6, 1.0, PLAIN)

## A mushroom's cap on top of its stem (at 0): a spotted dome, a lip, and
## gills underneath running in to the stem.
static func _cap(s: Shape, at: Vector3, rad: float, sides: int) -> void:
	var top := [[0.0, 0.52], [0.30, 0.49], [0.58, 0.39], [0.82, 0.21], [0.96, 0.0], [1.0, -0.14], [0.95, -0.20]]
	var under := [[0.95, -0.20], [0.62, -0.09], [0.16, -0.05]]
	for part: Array in [top, under]:
		var gills: bool = part == under
		for i in part.size() - 1:
			var p0 := Vector2(part[i][0], part[i][1])
			var p1 := Vector2(part[i + 1][0], part[i + 1][1])
			var slope := Vector2(p0.y - p1.y, p1.x - p0.x).normalized() * (-1.0 if gills else 1.0)
			for k in sides:
				var q: Array = []
				for e: Array in [[p0, 0, i], [p0, 1, i], [p1, 1, i + 1], [p1, 0, i + 1]]:
					var a := TAU * float(k + e[1]) / sides
					var ring: Vector2 = e[0]
					var out := Vector3(cos(a), 0, sin(a))
					q.append([at + (out * ring.x + Vector3(0, ring.y, 0)) * rad,
						(out * absf(slope.x) + Vector3(0, slope.y, 0)).normalized(),
						Vector2(float(k + e[1]) / sides * (2.0 if gills else 3.0), float(e[2]) / (part.size() - 1.0))])
				for j: int in [0, 1, 2, 0, 2, 3]:
					s.point(q[j][0], q[j][1], 0.9 if gills else 1.0, SOLID, q[j][2], GILLS if gills else CAP)

## The snapped top of a dead trunk, whose own top has a radius of 1.
static func _splinter(s: Shape, r: RandomNumberGenerator, far: bool) -> void:
	var shards := 3 if far else 7
	for k in shards:
		var a := TAU * k / shards + r.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var tall := r.randf_range(0.8, 2.3) * (1.7 if k == 0 else 1.0)
		s.tube([out * 0.56 + Vector3(0, -0.8, 0), out * 0.60 + Vector3(0, tall * 0.45, 0), out * r.randf_range(0.4, 0.8) + Vector3(0, tall, 0)],
			[0.50, 0.32, 0.015], 4, 0.75, 1.0, 1.6, OWN_BARK, 0.0, a)

	# What is left of the limbs below it, thin and crooked.
	for k in (2 if far else 7):
		var a := k * 2.4 + r.randf_range(-0.5, 0.5)
		var from := Vector3(0, -1.5 - k * r.randf_range(2.2, 3.6), 0)
		var out := Vector3(cos(a), r.randf_range(0.15, 0.9), sin(a)).normalized()
		var l := r.randf_range(6.0, 13.0)
		var mid := from + out * l * 0.55 + _shake(r, 0.7)
		var tip := mid + (out + _shake(r, 0.45)).normalized() * l * 0.6
		s.tube([from, mid, tip], [0.42, 0.24, 0.03], 4 if far else 5, 0.85, 1.0, 1.6)
		if not far:
			for j in 2:
				var at := from.lerp(mid, 0.6 + 0.4 * j)
				s.tube([at, at + (out + _shake(r, 0.8)).normalized() * l * 0.42], [0.16, 0.02], 4, 0.9, 1.0, 1.6)

## The bare end of a dead branch, along +Y from its tip and about 1 long.
static func _twigs(s: Shape, r: RandomNumberGenerator, far: bool) -> void:
	for k in (2 if far else 5):
		var a := k * 2.4 + r.randf_range(-0.4, 0.4)
		var lean := r.randf_range(0.25, 0.75) if k > 0 else 0.1
		var d := Vector3(cos(a) * sin(lean), cos(lean), sin(a) * sin(lean))
		var foot := Vector3(0, -0.05 - 0.09 * k, 0)
		var l := r.randf_range(0.5, 0.95)
		var mid := foot + d * l * 0.5 + _shake(r, 0.05)
		s.tube([foot, mid, foot + (d + _shake(r, 0.18)).normalized() * l], [0.055, 0.035, 0.006], 4, 0.9, 1.0, 0.4)
		if not far:
			var side := (d + _shake(r, 0.6)).normalized()
			s.tube([mid, mid + side * l * 0.38], [0.028, 0.005], 3, 0.9, 1.0, 0.4)

## The foot of a trunk whose radius is 1 (heights are in the same measure).
static func _roots(s: Shape, r: RandomNumberGenerator, far: bool, name: StringName) -> void:
	if name == &"caplets":
		for k in (2 if far else 5):
			var a := k * 2.1 + r.randf_range(-0.4, 0.4)
			var size := r.randf_range(0.35, 0.7)
			var at := Vector3(cos(a), 0, sin(a)) * r.randf_range(1.35, 2.0)
			var up := at + Vector3(0, size * 1.6, 0)
			s.tube([at - Vector3(0, 0.3, 0), up], [size * 0.24, size * 0.16], 5, 0.7, 1.0, 1.0)
			_cap(s, up, size, 6 if far else 10)
		return
	var fins := name == &"buttress"
	var count := 4 if far else 7
	for k in count:
		var a := TAU * k / count + r.randf_range(-0.22, 0.22)
		var out := Vector3(cos(a), 0, sin(a))
		var bend := Vector3(-out.z, 0, out.x) * r.randf_range(-0.35, 0.35)
		var reach := r.randf_range(2.0, 2.7) if fins else r.randf_range(1.9, 2.5)
		var tall := r.randf_range(2.6, 3.8) if fins else r.randf_range(1.5, 2.3)
		s.tube([out * reach + bend + Vector3(0, -0.45, 0), out * (reach * 0.68) + bend * 0.4 + Vector3(0, 0.10, 0),
			out * 1.02 + Vector3(0, tall * 0.42, 0), out * 0.70 + Vector3(0, tall, 0)],
			[0.12, 0.30, 0.40, 0.24], 4 if far else 6, 0.62, 0.9, 1.6, OWN_BARK, 0.0, a)

# --- Trunks and branches ------------------------------------------------------------

## How big one repeat of the bark is (m).
const BARK_TILE := 1.25

## A trunk standing on its middle (y from -height/2, like the cylinder it
## collides as, and never much outside it; eight-sided, like the log it
## becomes), as [near, far] meshes. `cut`: its
## top is a fresh cut.
static func trunk(r0: float, r1: float, height: float, bark: int, cut: bool) -> Array:
	var out: Array = []
	for far: bool in [false, true]:
		var s := Shape.new()
		var rings := 1 if far else clampi(ceili(height / 1.1), 1, 12)
		var at: Array = []
		var radii: Array = []
		for i in rings + 1:
			var t := float(i) / rings
			at.append(Vector3(0, (t - 0.5) * height, 0))
			radii.append(lerpf(r0, r1, t))
		var rough := 0.03 if bark in [BARK_BIRCH, BARK_PALM, BARK_SMOOTH] else 0.05
		s.tube(at, radii, 6 if far else Tuning.ROUND_SIDES, 0.86, 1.0, BARK_TILE if bark != BARK_PALM else 1.0, OWN_BARK, 0.0 if far else rough)
		if cut and not far:
			s.end(Vector3(0, height * 0.5, 0), Vector3.UP, r1, Tuning.ROUND_SIDES)
		out.append(s.mesh())
	return out

## A branch along +Y, about its middle, swelling where it leaves the trunk and
## a little crooked: [near, far].
static func branch(r0: float, r1: float, length: float, seed_value: int, cut: bool) -> Array:
	var out: Array = []
	for far: bool in [false, true]:
		var s := Shape.new()
		var foot := -length * 0.5
		if far:
			s.tube([Vector3(0, foot, 0), Vector3(0, -foot, 0)], [r0, r1], 4, 0.8, 0.95, 0.9)
		else:
			var bend := Vector3(sin(seed_value * 1.7), 0, cos(seed_value * 2.3)) * minf(length * 0.05, r0 * 0.7)
			s.tube([Vector3(0, foot, 0), Vector3(0, foot + length * 0.18, 0) + bend * 0.5, Vector3(0, foot + length * 0.55, 0) + bend, Vector3(0, -foot, 0)],
				[r0 * 1.35, r0 * 1.02, lerpf(r0, r1, 0.55), r1], Tuning.ROUND_SIDES, 0.78, 1.0, 0.9, OWN_BARK, 0.05)
			if cut:
				s.end(Vector3(0, -foot, 0), Vector3.UP, r1, Tuning.ROUND_SIDES)
		out.append(s.mesh())
	return out

## A growing tree's trunk or branch comes off a shelf of ready-made ones, the
## nearest in size, with how much to stretch it to fit: [shape, fit].
static func trunk_piece(r0: float, taper: float, height: float, bark: int) -> Array:
	var rk := roundi(log(maxf(r0, 0.01)) / log(1.18))
	var hk := roundi(log(maxf(height, 0.05)) / log(1.18))
	var tk := roundi(taper * 50.0)
	var a := pow(1.18, rk)
	var h := pow(1.18, hk)
	var key := "trunk|%d|%d|%d|%d" % [rk, hk, tk, bark]
	if not _pieces.has(key):
		var made := trunk(a, a * tk / 50.0, h, bark, false)
		_share(key, [made[0], made[1], made[1]])
	return [_pieces[key], Vector3(r0 / a, height / h, r0 / a)]

static func branch_piece(r0: float, length: float, variant: int) -> Array:
	var rk := roundi(log(maxf(r0, 0.005)) / log(1.25))
	var lk := roundi(log(maxf(length, 0.05)) / log(1.25))
	var a := pow(1.25, rk)
	var l := pow(1.25, lk)
	var key := "branch|%d|%d|%d" % [rk, lk, variant % 3]
	if not _pieces.has(key):
		var made := branch(a, a * 0.7, l, variant % 3, false)
		_share(key, [made[0], made[1], made[1]])
	return [_pieces[key], Vector3(r0 / a, length / l, r0 / a)]

# --- Colour -------------------------------------------------------------------------

## A shape's points in a tree's own colours. Snow and cut wood keep theirs.
static func tinted(c: PackedColorArray, uv2: PackedVector2Array, leaf: Color, bark: Color) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(c.size())
	for i in c.size():
		var s := c[i]
		var t := bark if s.a > 0.5 else leaf
		if uv2[i].x == SNOW:
			t = Color(0.95, 0.97, 1.0)
		elif uv2[i].x == CUT_WOOD:
			t = FRESH_CUT
		if uv2[i].x == OWN_SKIN or uv2[i].x == OWN_PATCH or uv2[i].x == STRANDS or uv2[i].x == SNOW:
			out[i] = _lit(t, s.r * LIGHT, s.a)
			continue
		out[i] = Color(minf(t.r * s.r, 1.0), minf(t.g * s.g, 1.0), minf(t.b * s.b, 1.0), s.a)
	return out

## A colour in light or shade as a painter would have it: the lights warmer,
## the darks cooler.
static func _lit(t: Color, light: float, what: float) -> Color:
	var c := Color(t.r * light, t.g * light, t.b * light)
	if light > 1.0:
		c = c.lerp(Color(1.0, 0.9, 0.45), minf((light - 1.0) * 0.45, 0.3))
	else:
		c = c.lerp(Color(0.10, 0.17, 0.27), minf((1.0 - light) * 0.45, 0.4))
	return Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0), what)

## Which squares a shape's points wear on a given tree, and how much they glow.
static func dressed(uv2: PackedVector2Array, leaf: int, bark: int, glow: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(uv2.size())
	for i in uv2.size():
		var l := uv2[i].x
		out[i] = Vector2(bark if l == OWN_BARK else (leaf if l == OWN_LEAF or l == OWN_PATCH else (leaf + NEEDLE_SKIN - NEEDLES if l == OWN_SKIN else l)), 0.0 if l == SNOW or l == CUT_WOOD else glow)
	return out

# --- Drawing ------------------------------------------------------------------------

static var _shader: Shader
static var _fancy: ShaderMaterial
static var _plain: ShaderMaterial

## The one material every tree, near or far, whole or cut, is drawn with.
## `fancy` (the Shaders setting): swaying in the wind, bark in relief, leaves lit
## through. Without it the same tree, still and plain.
static func material(fancy: bool) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
		_fancy = _new_material(1.0)
		_plain = _new_material(0.0)
	return _fancy if fancy else _plain

static func _new_material(fancy: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter(&"looks", load(TEXTURES))
	m.set_shader_parameter(&"relief", load(NORMALS))
	m.set_shader_parameter(&"gust", _gust_texture())
	m.set_shader_parameter(&"fancy", fancy)
	# The trees' colours are painted as sRGB. Forward+ and Mobile light in
	# linear, so they are converted; the Compatibility renderer uses them as
	# they are.
	m.set_shader_parameter(&"linearize", 0.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)
	return m

## The bark each wood wears, off the tree as on it.
const BARK_OF_WOOD := {
	&"wood_pine": BARK_PINE, &"wood_spruce": BARK_PINE, &"wood_oak": BARK_OAK, &"wood_ironwood": BARK_OAK,
	&"wood_willow": BARK_FIBRE, &"wood_redwood": BARK_FIBRE, &"wood_mahogany": BARK_FIBRE,
	&"wood_birch": BARK_BIRCH, &"wood_cherry": BARK_BIRCH, &"wood_frost": BARK_BIRCH, &"wood_spirit": BARK_BIRCH,
	&"wood_maple": BARK_SMOOTH, &"wood_baobab": BARK_SMOOTH, &"wood_ebony": BARK_SMOOTH, &"wood_glowcap": BARK_SMOOTH,
	&"wood_palm": BARK_PALM, &"wood_ember": BARK_CHAR,
}
static var _log_shader: Shader

## A felled log's or a cut limb's material, for the plain cylinder it is drawn
## as: bark round the side at the size it had on the tree, fresh wood at the
## ends. Null when that wood has no bark.
static func log_material(item: StringName, color: Color, radius: float, length: float) -> ShaderMaterial:
	if not BARK_OF_WOOD.has(item):
		return null
	if _log_shader == null:
		_log_shader = Shader.new()
		_log_shader.code = LOG_SHADER
	var m := ShaderMaterial.new()
	m.shader = _log_shader
	m.set_shader_parameter(&"looks", load(TEXTURES))
	m.set_shader_parameter(&"relief", load(NORMALS))
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"ends", FRESH_CUT.lerp(color, 0.35))
	m.set_shader_parameter(&"layer", float(BARK_OF_WOOD[item]))
	m.set_shader_parameter(&"tile", Vector2(maxf(1.0, roundf(TAU * radius / BARK_TILE)), length / BARK_TILE))
	return m

## A CylinderMesh's side is the top half of its UVs, its two ends the rest.
const LOG_SHADER := """
shader_type spatial;

uniform sampler2DArray looks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 color : source_color;
uniform vec4 ends : source_color;
uniform float layer;
uniform vec2 tile = vec2(1.0);

varying float v_end;

void vertex() {
	v_end = step(0.9, abs(NORMAL.y));
}

void fragment() {
	vec3 at = vec3(UV.x * tile.x, UV.y * 2.0 * tile.y, layer);
	vec4 look = texture(looks, at);
	if (v_end > 0.5) {
		ALBEDO = ends.rgb;
	} else {
		ALBEDO = color.rgb * look.rgb * look.rgb * 3.0;
		NORMAL_MAP = texture(relief, at).xyz;
		EMISSION = layer == %d.0 ? vec3(1.0, 0.27, 0.03) * look.a * 1.5 : vec3(0.0);
	}
	ROUGHNESS = 0.93;
	SPECULAR = 0.35;
}
""" % BARK_CHAR

## Soft gusts of wind; tiling.
static func _gust_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.03
	noise.fractal_octaves = 2
	var img := noise.get_seamless_image(128, 128, false, false, 0.1, true)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## The whole tree leans with the wind, more the higher up, each at its own
## pace; the leaves flutter on top of that. Leaves are cut out of their cards,
## a little fuller with distance so far crowns do not thin away. Points with
## no texture of their own (UV2 of 0) are drawn in their plain colour.
const SHADER := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2DArray looks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gust : filter_linear_mipmap, repeat_enable;
uniform float fancy = 1.0;
uniform float wind = 1.0;
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float linearize = 1.0;

varying vec3 v_world;
varying flat float v_what;
varying flat float v_layer;
varying flat float v_glow;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float leaf = 1.0 - step(0.25, COLOR.a);
	float h = max(VERTEX.y, 0.0);
	float t = TIME;
	float phase = dot(root.xz, vec2(0.131, 0.173));
	float blow = textureLod(gust, root.xz * 0.012 - wind_dir * t * 0.035, 0.0).r;
	float w = wind * fancy;
	float lean = w * (sin(t * 0.8 + phase) * 0.3 + (blow - 0.3) * 1.3) * pow(min(h * 0.07, 2.0), 1.6) * 0.3;
	vec3 along = (vec4(wind_dir.x, 0.0, wind_dir.y, 0.0) * MODEL_MATRIX).xyz;
	along = normalize(along + vec3(0.00001));
	VERTEX += along * lean;
	// Each point flutters by where it is, so corners two cards share move
	// together.
	vec3 flutter = vec3(sin(t * 4.3 + dot(VERTEX, vec3(2.3, 1.7, 2.9)) + phase),
		sin(t * 3.7 + dot(VERTEX, vec3(1.9, 2.9, 2.1))),
		sin(t * 4.9 + dot(VERTEX, vec3(2.7, 1.3, 1.9)) + phase));
	VERTEX += flutter * leaf * w * 0.035 * min(h * 0.25, 1.0);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_what = COLOR.a;
	v_layer = UV2.x;
	v_glow = UV2.y;
	COLOR.rgb = mix(COLOR.rgb, to_linear(COLOR.rgb), linearize);
}

void fragment() {
	float leaf = 1.0 - step(0.25, v_what);
	vec3 at = vec3(UV, floor(v_layer + 0.5));
	vec4 look = texture(looks, at);
	vec3 c = COLOR.rgb;
	float textured = step(0.5, v_layer);
	c *= mix(vec3(1.0), look.rgb * look.rgb * 3.0, textured);
	float shape = mix(1.0, look.a, textured);
	if (leaf > 0.5) {
		// Both faces of a card are lit as the side of the crown it is on.
		if (!FRONT_FACING) {
			NORMAL = -NORMAL;
		}
		vec2 px = UV * 512.0;
		float mip = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
		shape *= 1.0 + mip * 0.28;
		BACKLIGHT = c * 0.25 * fancy;
	}
	if (fancy > 0.5 && textured > 0.5) {
		vec3 bump = texture(relief, at).xyz * 2.0 - 1.0;
		// Which way the bark runs, from the surface itself.
		vec3 dp1 = dFdx(VERTEX);
		vec3 dp2 = dFdy(VERTEX);
		vec2 d1 = dFdx(UV);
		vec2 d2 = dFdy(UV);
		vec3 p2 = cross(dp2, NORMAL);
		vec3 p1 = cross(NORMAL, dp1);
		vec3 tx = p2 * d1.x + p1 * d2.x;
		vec3 ty = p2 * d1.y + p1 * d2.y;
		float k = inversesqrt(max(max(dot(tx, tx), dot(ty, ty)), 1e-12));
		NORMAL = normalize(tx * k * bump.x - ty * k * bump.y + NORMAL * bump.z);
	}
	ALBEDO = c;
	ALPHA = leaf > 0.5 ? shape : 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = mix(0.93, 0.75, leaf);
	SPECULAR = mix(0.35, 0.22, leaf);
	// Glowing leaves shine all over; bark only down its cracks.
	EMISSION = v_what > 0.5 ? vec3(1.0, 0.27, 0.03) * look.a * v_glow * 2.2 * textured
		: c * v_glow * mix(look.a * 0.5, 0.5, leaf);
}
"""
