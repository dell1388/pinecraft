class_name Decor
extends Node3D

## The small stuff that makes open ground look like somewhere: grass and
## flowers in the woods, ferns and toadstools under the taiga, reeds and lily
## pads in the swamp, cacti and dry scrub in the desert, scree on the hills and
## drifts in the snow - and boulders everywhere, big enough to walk round.
##
## None of it is a resource and none of it (bar the boulders) collides. It is
## drawn as MultiMeshes in tiles, each tile fading out past a distance, so the
## whole map can be dressed for a few dozen draw calls in view at a time.

const TILE := 72.0
const REACH := 150.0

## Per biome: [kind, instances per terrain cell]. Fractions are chances.
const PLANTING := {
	Terrain.Biome.WOODLAND: [["grass", 0.45], ["flower_red", 0.05], ["flower_yellow", 0.05],
		["flower_white", 0.04], ["bush", 0.10]],
	Terrain.Biome.TAIGA: [["grass", 0.25], ["fern", 0.35], ["toadstool", 0.05], ["bush", 0.08]],
	Terrain.Biome.SWAMP: [["reeds", 0.7], ["grass", 0.25], ["lily", 0.4], ["toadstool", 0.03]],
	Terrain.Biome.DESERT: [["cactus", 0.04], ["scrub", 0.10]],
	Terrain.Biome.MOUNTAIN: [["grass", 0.10], ["shard", 0.04]],
	Terrain.Biome.SNOW: [["drift", 0.12]],
	Terrain.Biome.ASH: [["shard", 0.05], ["scrub", 0.03]],
}
## Boulders per terrain cell, by biome.
const BOULDERS := {
	Terrain.Biome.WOODLAND: 0.006, Terrain.Biome.TAIGA: 0.01, Terrain.Biome.SWAMP: 0.002,
	Terrain.Biome.DESERT: 0.008, Terrain.Biome.MOUNTAIN: 0.012, Terrain.Biome.SNOW: 0.008,
	Terrain.Biome.ASH: 0.014,
}

var terrain: Terrain
var instance_count: int = 0
var boulder_count: int = 0
var _meshes: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func setup(p_terrain: Terrain, seed_value: int) -> void:
	terrain = p_terrain
	_rng.seed = seed_value

func _ready() -> void:
	_build_meshes()
	_scatter()

# --- The pieces ------------------------------------------------------------

func _build_meshes() -> void:
	var g: Greeble
	var grass := Color(0.36, 0.60, 0.24)
	g = Greeble.new()
	for i in 5:
		var a := TAU * float(i) / 5.0
		var tilt := Basis(Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5)), 0.25)
		g.prism(3, 0.07, 0.0, 0.45 + 0.12 * float(i % 3), Transform3D(tilt, Vector3(cos(a) * 0.12, 0, sin(a) * 0.12)),
			grass.lightened(0.04 * float(i % 3)))
	_meshes["grass"] = g.commit()

	for spec in [["flower_red", Color(0.92, 0.30, 0.28)], ["flower_yellow", Color(0.98, 0.84, 0.25)],
			["flower_white", Color(0.95, 0.95, 0.92)]]:
		g = Greeble.new()
		for i in 3:
			var a := TAU * float(i) / 3.0
			var p := Vector3(cos(a) * 0.18, 0, sin(a) * 0.18)
			g.block(Vector3(0.03, 0.34, 0.03), p + Vector3(0, 0.17, 0), grass.darkened(0.1))
			g.box(Vector3(0.13, 0.05, 0.13), Transform3D(Basis(Vector3.UP, a), p + Vector3(0, 0.36, 0)), spec[1])
			g.block(Vector3(0.05, 0.06, 0.05), p + Vector3(0, 0.39, 0), Color(0.95, 0.75, 0.2))
		_meshes[spec[0]] = g.commit()

	g = Greeble.new()
	var leaf := Color(0.24, 0.46, 0.20)
	g.box(Vector3(1.1, 0.7, 0.9), Transform3D(Basis(Vector3.UP, 0.3), Vector3(0, 0.35, 0)), leaf)
	g.box(Vector3(0.8, 0.6, 0.8), Transform3D(Basis(Vector3.UP, 1.1), Vector3(0.35, 0.55, 0.2)), leaf.lightened(0.08))
	g.box(Vector3(0.7, 0.5, 0.6), Transform3D(Basis(Vector3.UP, 0.7), Vector3(-0.3, 0.5, -0.2)), leaf.darkened(0.06))
	_meshes["bush"] = g.commit()

	g = Greeble.new()
	var frond := Color(0.22, 0.44, 0.26)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var dir := Vector3(cos(a), 0, sin(a))
		var basis := Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, 0.55)
		g.box(Vector3(0.16, 0.03, 0.75), Transform3D(basis, dir * 0.3 + Vector3(0, 0.2, 0)), frond.lightened(0.05 * float(i % 2)))
	_meshes["fern"] = g.commit()

	g = Greeble.new()
	g.prism(6, 0.07, 0.06, 0.22, Transform3D(), Color(0.92, 0.88, 0.80))
	g.prism(6, 0.22, 0.05, 0.14, Transform3D(Basis(), Vector3(0, 0.2, 0)), Color(0.82, 0.18, 0.15))
	g.prism(5, 0.05, 0.04, 0.14, Transform3D(Basis(), Vector3(0.18, 0, 0.1)), Color(0.92, 0.88, 0.80))
	g.prism(5, 0.12, 0.03, 0.08, Transform3D(Basis(), Vector3(0.18, 0.13, 0.1)), Color(0.82, 0.18, 0.15))
	_meshes["toadstool"] = g.commit()

	g = Greeble.new()
	for i in 7:
		var a := TAU * float(i) / 7.0
		var r := 0.12 + 0.08 * float(i % 3)
		g.box(Vector3(0.05, 1.2 + 0.25 * float(i % 3), 0.05), Transform3D(Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), 0.08),
			Vector3(cos(a) * r, 0.6, sin(a) * r)), Color(0.46, 0.52, 0.28).lightened(0.05 * float(i % 2)))
	g.block(Vector3(0.08, 0.22, 0.08), Vector3(0.12, 1.35, 0.0), Color(0.40, 0.28, 0.18))
	_meshes["reeds"] = g.commit()

	g = Greeble.new()
	g.prism(7, 0.45, 0.45, 0.04, Transform3D(), Color(0.26, 0.50, 0.24))
	g.block(Vector3(0.12, 0.08, 0.12), Vector3(0.1, 0.05, 0.05), Color(0.95, 0.72, 0.85))
	_meshes["lily"] = g.commit()

	g = Greeble.new()
	var cactus := Color(0.30, 0.52, 0.30)
	g.box(Vector3(0.45, 2.4, 0.45), Transform3D(Basis(), Vector3(0, 1.2, 0)), cactus)
	g.box(Vector3(0.8, 0.3, 0.3), Transform3D(Basis(), Vector3(0.45, 1.1, 0)), cactus)
	g.box(Vector3(0.3, 0.9, 0.3), Transform3D(Basis(), Vector3(0.75, 1.55, 0)), cactus.lightened(0.05))
	g.box(Vector3(0.6, 0.28, 0.28), Transform3D(Basis(), Vector3(-0.38, 1.5, 0)), cactus)
	g.box(Vector3(0.28, 0.6, 0.28), Transform3D(Basis(), Vector3(-0.6, 1.75, 0)), cactus.lightened(0.05))
	g.block(Vector3(0.18, 0.12, 0.18), Vector3(0, 2.45, 0), Color(0.95, 0.55, 0.65))
	_meshes["cactus"] = g.commit()

	g = Greeble.new()
	var twig := Color(0.55, 0.42, 0.28)
	for i in 6:
		var a := TAU * float(i) / 6.0
		g.pipe(Vector3.ZERO, Vector3(cos(a) * 0.45, 0.5 + 0.1 * float(i % 2), sin(a) * 0.45), 0.03, twig, 4)
	_meshes["scrub"] = g.commit()

	g = Greeble.new()
	var stone := Color(0.52, 0.51, 0.49)
	g.box(Vector3(0.35, 0.18, 0.28), Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.07, 0)), stone)
	g.box(Vector3(0.22, 0.14, 0.2), Transform3D(Basis(Vector3.UP, 1.2), Vector3(0.3, 0.05, 0.12)), stone.darkened(0.08))
	g.box(Vector3(0.18, 0.1, 0.16), Transform3D(Basis(Vector3.UP, 2.1), Vector3(-0.22, 0.04, -0.2)), stone.lightened(0.08))
	_meshes["pebbles"] = g.commit()

	g = Greeble.new()
	g.prism(5, 0.3, 0.0, 1.1, Transform3D(Basis(Vector3.FORWARD, 0.2), Vector3.ZERO), Color(0.62, 0.62, 0.64))
	g.prism(5, 0.2, 0.0, 0.7, Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.3, 0, 0.1)), Color(0.55, 0.55, 0.58))
	_meshes["shard"] = g.commit()

	g = Greeble.new()
	g.prism(7, 1.3, 0.7, 0.45, Transform3D(), Color(0.95, 0.96, 0.99))
	g.prism(6, 0.7, 0.3, 0.25, Transform3D(Basis(), Vector3(0.2, 0.4, 0)), Color(0.98, 0.98, 1.0))
	_meshes["drift"] = g.commit()

# --- Scattering --------------------------------------------------------------

## The map is far too big to dress all at once, so it is dressed in tiles
## round whoever is walking it: a tile is built as it comes within reach and
## freed once it is well behind. Each tile is seeded from its own position, so
## coming back to one grows exactly the same grass.
var focus: Node3D
var _tiles: Dictionary = {}           ## Vector2i -> Node3D
const BUILD_REACH := 260.0
const FREE_REACH := 420.0

func _scatter() -> void:
	set_process(true)

static var spent_usec: int = 0

func _process(_delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_stream()
	spent_usec += Time.get_ticks_usec() - t0

func _stream() -> void:
	if terrain == null:
		return
	var at := focus.global_position if focus != null and is_instance_valid(focus) else Vector3.ZERO
	var here := Vector2i(int(floor((at.x + terrain.half_extent) / TILE)), int(floor((at.z + terrain.half_extent) / TILE)))
	var reach := int(ceil(BUILD_REACH / TILE))
	# Nearest first, and only a couple a frame, so walking never hitches.
	var wanted: Array = []
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var key := Vector2i(here.x + dx, here.y + dz)
			if _tiles.has(key):
				continue
			var centre := _tile_centre(key)
			if Vector2(centre.x - at.x, centre.z - at.z).length() > BUILD_REACH + TILE:
				continue
			wanted.append([Vector2(centre.x - at.x, centre.z - at.z).length(), key])
	wanted.sort_custom(func(a, b): return a[0] < b[0])
	# One tile at a time, a few rows a frame: a whole tile at once is ten
	# milliseconds and more, which is a hitch.
	if _pending.is_empty() and not wanted.is_empty():
		_pending = _tile_start(wanted[0][1])
	if not _pending.is_empty():
		for r in ROWS_PER_FRAME:
			if int(_pending.row) >= int(_pending.per):
				break
			_tile_row(_pending, int(_pending.row))
			_pending.row = int(_pending.row) + 1
		if int(_pending.row) >= int(_pending.per):
			_tile_finish(_pending)
			_pending = {}
	for key in _tiles.keys():
		var c := _tile_centre(key)
		if Vector2(c.x - at.x, c.z - at.z).length() > FREE_REACH:
			var node: Node3D = _tiles[key]
			if not _pending.is_empty() and _pending.key == key:
				_pending = {}
			instance_count -= int(node.get_meta("instances", 0))
			boulder_count -= int(node.get_meta("boulders", 0))
			node.queue_free()
			_tiles.erase(key)

## Builds every tile within reach at once: for the first frame, and for tests.
func build_around(at: Vector3, reach: float = BUILD_REACH) -> void:
	var r := int(ceil(reach / TILE))
	var here := Vector2i(int(floor((at.x + terrain.half_extent) / TILE)), int(floor((at.z + terrain.half_extent) / TILE)))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var key := Vector2i(here.x + dx, here.y + dz)
			if not _tiles.has(key):
				_build_tile(key)

func _tile_centre(key: Vector2i) -> Vector3:
	return Vector3(-terrain.half_extent + (float(key.x) + 0.5) * TILE, 0.0,
		-terrain.half_extent + (float(key.y) + 0.5) * TILE)

func _build_tile(key: Vector2i) -> void:
	var state := _tile_start(key)
	for cz in int(state.per):
		_tile_row(state, cz)
	_tile_finish(state)

## A tile being built a few rows a frame while walking: {key, holder, ...}.
var _pending: Dictionary = {}
const ROWS_PER_FRAME := 3

func _tile_start(key: Vector2i) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "Tile_%d_%d" % [key.x, key.y]
	add_child(holder)
	_tiles[key] = holder
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + 7331
	var body := StaticBody3D.new()
	body.name = "Boulders"
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	holder.add_child(body)
	return {"key": key, "holder": holder, "rng": rng, "buckets": {}, "stones": {},
		"body": body, "before": boulder_count, "per": int(TILE / Terrain.CELL), "row": 0}

func _tile_row(state: Dictionary, cz: int) -> void:
	var key: Vector2i = state.key
	var per: int = state.per
	var buckets: Dictionary = state.buckets
	var body: StaticBody3D = state.body
	_rng = state.rng
	var half := terrain.half_extent
	var cells := int(round(half * 2.0 / Terrain.CELL))
	for cx in per:
		var ix := key.x * per + cx
		var iz := key.y * per + cz
		if ix < 0 or iz < 0 or ix >= cells or iz >= cells:
			continue
		var x0 := -half + float(ix) * Terrain.CELL
		var z0 := -half + float(iz) * Terrain.CELL
		var centre := Vector3(x0 + Terrain.CELL * 0.5, 0, z0 + Terrain.CELL * 0.5)
		# Open water between the islands: nothing grows there.
		if terrain.height_at(centre.x, centre.z) < terrain.lake_level(centre.x, centre.z) - 1.8:
			continue
		var biome := terrain.biome_at(centre.x, centre.z)
		if not _clear(centre.x, centre.z, 4.0):
			continue
		for entry in PLANTING.get(biome, []):
			var kind: String = entry[0]
			var n := _count(float(entry[1]))
			for i in n:
				var p := Vector3(x0 + _rng.randf() * Terrain.CELL, 0, z0 + _rng.randf() * Terrain.CELL)
				var depth := terrain.water_depth(p.x, p.z)
				if kind == "lily":
					if depth < 0.15 or depth > 1.6:
						continue
					p.y = terrain.lake_level(p.x, p.z) + 0.01
				else:
					if depth > 0.0 and kind != "reeds":
						continue
					if kind == "reeds" and depth > 0.5:
						continue
					if terrain.is_road(p.x, p.z) or _steep(p.x, p.z):
						continue
					p.y = terrain.height_at(p.x, p.z) - 0.02
				var s := _rng.randf_range(0.75, 1.3)
				var xform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s)), p)
				if not buckets.has(kind):
					buckets[kind] = []
				(buckets[kind] as Array).append(xform)
		if _rng.randf() < float(BOULDERS.get(biome, 0.0)) and _clear(centre.x, centre.z, 8.0):
			_boulder(state.stones, body, centre + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2)), biome)

func _tile_finish(state: Dictionary) -> void:
	var buckets: Dictionary = state.buckets
	var holder: Node3D = state.holder
	var before_boulders: int = state.before
	var made := 0
	buckets = _dressed(buckets)
	_extras(state.key, buckets)
	for name: String in state.stones:
		for x: Transform3D in state.stones[name]:
			_put(buckets, name, x)
	for kind in buckets:
		var list: Array = buckets[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[kind] if _meshes.has(kind) else LandLook.model(kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var big := String(kind).begins_with("cactus") or list.any(func(x: Transform3D): return x.basis.y.length() > 0.9 and String(kind).begins_with("rock"))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big or kind == "bush" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = REACH * 1.6 if big else REACH
		mmi.visibility_range_end_margin = 20.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mmi)
		made += list.size()
	instance_count += made
	holder.set_meta("instances", made)
	holder.set_meta("boulders", boulder_count - before_boulders)

## What each kind of piece is drawn as: [models, smallest, biggest, sunk]. The
## rest (toadstools, lily pads) are drawn as they were.
const DRESS := {
	"grass": [["dry"], 0.7, 1.1, 0.0], "fern": [["bush"], 0.3, 0.55, 0.05], "bush": [["bush"], 0.6, 1.15, 0.05],
	"flower_red": [["flowers"], 0.9, 1.4, 0.0], "flower_yellow": [["flowers"], 0.9, 1.4, 0.0],
	"flower_white": [["flowers"], 0.9, 1.4, 0.0], "reeds": [["dry", "tuft"], 1.9, 2.9, 0.0],
	"cactus": [["cactus0", "cactus1"], 0.6, 1.0, 0.0], "scrub": [["dry"], 0.9, 1.5, 0.0],
	"shard": [["rock0", "rock1", "rock2", "rock3"], 0.25, 0.7, 0.1], "drift": [["dry", "rock1", "dry", "rock3"], 0.4, 0.9, 0.05],
}

func _dressed(buckets: Dictionary) -> Dictionary:
	var out := {}
	for kind: String in buckets:
		if not DRESS.has(kind):
			out[kind] = buckets[kind]
			continue
		var how: Array = DRESS[kind]
		for x: Transform3D in buckets[kind]:
			var at := x.origin
			var pick := hash(Vector2i(int(at.x * 10.0), int(at.z * 10.0)))
			var name: String = how[0][posmod(pick, how[0].size())]
			var s := lerpf(how[1], how[2], float(posmod(pick / 7, 100)) / 100.0)
			_put(out, name, Transform3D(x.basis.orthonormalized() * Basis.from_scale(Vector3.ONE * s), at - Vector3(0, float(how[3]) * s, 0)))
	return out

func _put(buckets: Dictionary, name: String, x: Transform3D) -> void:
	if not buckets.has(name):
		buckets[name] = []
	(buckets[name] as Array).append(x)

## Stones half in the ground, and dry stalks where no grass grows. On dice of
## its own, so the boulders (which are solid) fall where they always did.
func _extras(key: Vector2i, buckets: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(key) + 991
	var corner := _tile_centre(key) - Vector3(TILE, 0, TILE) * 0.5
	for i in 110:
		var p := corner + Vector3(dice.randf(), 0, dice.randf()) * TILE
		var roll := dice.randf()
		var s := dice.randf_range(0.10, 0.42)
		var turn := dice.randf() * TAU
		var which := dice.randi_range(0, 3)
		if terrain.water_depth(p.x, p.z) > 0.0 or terrain.is_road(p.x, p.z) or _steep(p.x, p.z) or not _clear(p.x, p.z, 0.0):
			continue
		var biome := terrain.biome_at(p.x, p.z)
		var bare := biome == Terrain.Biome.DESERT or biome == Terrain.Biome.SNOW
		p.y = terrain.height_at(p.x, p.z)
		if bare and roll < 0.55:
			var d := s * 2.0 + 0.45
			_put(buckets, "dry", Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(d, d, d)), p))
		elif roll > 0.72:
			_put(buckets, ("rock_red%d" if biome == Terrain.Biome.DESERT else "rock%d") % which,
				Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(s, s * 0.8, s)), p - Vector3(0, s * 0.15, 0)))

func _count(rate: float) -> int:
	var n := int(rate)
	if _rng.randf() < rate - float(n):
		n += 1
	return n

## Clear of roads, the levelled sites, cave mouths and deep water.
func _clear(x: float, z: float, margin: float) -> bool:
	if terrain.in_cave_zone(x, z) or terrain.is_blocked(x, z):
		return false
	for site in terrain.build_sites:
		var c: Vector3 = site.centre
		if Vector2(x - c.x, z - c.z).length() < float(site.radius) + margin:
			return false
	return true

func _steep(x: float, z: float) -> bool:
	var dx := terrain.height_at(x + 1.0, z) - terrain.height_at(x - 1.0, z)
	var dz := terrain.height_at(x, z + 1.0) - terrain.height_at(x, z - 1.0)
	return Vector2(dx, dz).length() > 1.4

## A big rock, with one collider round it.
func _boulder(into: Dictionary, body: StaticBody3D, at: Vector3, biome: Terrain.Biome) -> void:
	if terrain.is_road(at.x, at.z) or terrain.water_depth(at.x, at.z) > 0.0:
		return
	var size := _rng.randf_range(1.4, 3.4)
	var ground := terrain.height_at(at.x, at.z)
	var yaw := _rng.randf() * TAU
	var frame := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, ground, at.z))
	var tip := _rng.randf_range(-0.2, 0.2)
	var which := int(_rng.randf_range(-0.3, 0.3) * 1000.0)
	# The stone fills the box it is solid by (1.5 x 0.9 x 1.1 of its size).
	var name := ("rock_red%d" if biome == Terrain.Biome.DESERT else "rock%d") % posmod(which, 4)
	var bounds := LandLook.model(name).get_aabb().size
	var fit := Basis.from_scale(Vector3(size * 1.62 / bounds.x, size * 1.12 / bounds.y, size * 1.24 / bounds.z))
	_put(into, name, frame * Transform3D(Basis(Vector3.RIGHT, tip * 0.5) * fit, Vector3(0, size * 0.36, 0)))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size * 1.5, size * 0.9, size * 1.1)
	cs.shape = box
	cs.transform = frame * Transform3D(Basis(), Vector3(0, size * 0.4, 0))
	body.add_child(cs)
	boulder_count += 1
