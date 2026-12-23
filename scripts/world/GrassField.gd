class_name GrassField
extends Node3D

## Grass and wild flowers over the ground round the camera - only the look:
## nothing collides with it, nothing grows or is picked.
##
## The ground is cut into 16 m chunks. Every chunk draws the same few thousand
## tufts of blades (one MultiMesh, made once and shared), and its own small
## picture of the ground under it - a 9 x 9 lattice of heights, how grassy and
## how flowery each spot is, and the colour of the plate there - which the
## vertex shader reads to stand each tuft on the ground in the ground's own
## colour, or fold it away where nothing grows (roads, water, rock, sand,
## snow, the plot, the shops' yards). So a chunk costs a handful of height
## lookups to make, not one per blade, and nothing per frame.
##
## Cheap to draw: a tuft is three crossed cards with their normals up (lit like
## the ground it grows from), casts no shadow, and thin out with distance - a
## chunk further off draws a half or a quarter of its tufts, the shader
## thinning smoothly in between so nothing pops - then sink slowly into the
## ground over the last half of their range. Toward a road, a yard or the plot
## they grow fewer and shorter over a few metres rather than stopping at a line. The wind sways them (with shaders on) and they
## bend away from your legs as you walk through.

const CHUNK := 16.0
## Lattice intervals per chunk side: a point every 2 m.
const LATTICE := 8
## Tufts in a whole chunk (36 x 36, jittered): five a square metre, each three
## crossed cards.
const SIDE := 36
## Flowers in a chunk, before the ground says how many actually grow.
const FLOWER_SIDE := 11
## Milliseconds a frame spent making chunks, at most.
const BUDGET_MS := 1.2

## How far grass reaches, by the Grass setting (1 short, 2 far).
const REACH := [0.0, 36.0, 80.0]
## Metres over which it thins out toward a road, and toward a yard or the plot.
const ROADSIDE := 6.0
const YARDSIDE := 7.0

## Per biome: [grass 0..1, flowers 0..1].
const GROWTH := {
	Terrain.Biome.WOODLAND: [1.0, 0.4],
	Terrain.Biome.TAIGA: [0.75, 0.12],
	Terrain.Biome.SWAMP: [0.7, 0.12],
	Terrain.Biome.MOUNTAIN: [0.45, 0.25],
	Terrain.Biome.DESERT: [0.0, 0.0],
	Terrain.Biome.SNOW: [0.0, 0.0],
	Terrain.Biome.ICE: [0.0, 0.0],
	Terrain.Biome.ASH: [0.0, 0.0],
}

var terrain: Terrain
## Whoever the grass bends away from (the player).
var pusher: Node3D
## 0 off, 1 short, 2 far.
var level: int = 2
## Swaying in the wind (the Shaders setting).
var wind: bool = true
## The camera it grows round; the viewport's own if not set.
var camera: Camera3D
## Squares nothing grows on: [centre, half size] - the plot's concrete, which
## the grass would come up through. The levelled ground round it is grassed.
var keep_off: Array = []

var _chunks: Dictionary = {}          ## Vector2i -> Chunk
var _pool: Array = []
var _flower_noise := FastNoiseLite.new()
## Built tufts, for the tests and the perf harness.
var chunk_count: int = 0

class Chunk:
	var key: Vector2i
	var node: Node3D
	var grass: MultiMeshInstance3D
	var flowers: MultiMeshInstance3D
	var material: ShaderMaterial
	var ground: ImageTexture
	var tint: ImageTexture
	var lod: int = -1
	var empty: bool = false

static var _shader: Shader
static var _clump: Mesh
static var _flower: Mesh
static var _patterns: Array = []     ## grass MultiMesh: all, half, quarter
static var _flower_pattern: MultiMesh
static var _gust: Texture2D

func setup(p_terrain: Terrain) -> void:
	terrain = p_terrain
	_flower_noise.seed = 4411
	_flower_noise.frequency = 0.018

func _ready() -> void:
	_make_shared()

func reach() -> float:
	return float(REACH[clampi(level, 0, 2)])

## Grows it all again (after the plot has grown, say).
func refresh() -> void:
	_job = {}
	_roads.clear()
	_idle_at = Vector3(INF, INF, INF)
	for key in _chunks.keys():
		_free_chunk(key)

## Grass setting and shaders setting, applied.
func configure(p_level: int, p_wind: bool) -> void:
	var changed := p_level != level
	level = p_level
	wind = p_wind
	if level <= 0 or changed:
		refresh()
	for c: Chunk in _chunks.values():
		if c.material != null:
			_set_fade(c.material)
	visible = level > 0

# --- Every frame ------------------------------------------------------------------

## Microseconds spent this frame (read by the perf harness).
static var spent_usec: int = 0

func _process(_delta: float) -> void:
	var t_in := Time.get_ticks_usec()
	_step()
	spent_usec += Time.get_ticks_usec() - t_in

func _step() -> void:
	if level <= 0 or terrain == null:
		return
	var cam := _camera()
	if cam == null:
		return
	var eye := cam.global_position
	var push := Vector3(0, -10000, 0)
	if pusher != null and is_instance_valid(pusher):
		push = pusher.global_position
	# Drop what is out of reach, set how many tufts each chunk draws.
	var r := reach()
	for key in _chunks.keys():
		var c: Chunk = _chunks[key]
		var near := _nearest(key, eye)
		if near > r + CHUNK:
			_free_chunk(key)
			continue
		if c.empty:
			continue
		_set_lod(c, near)
		c.material.set_shader_parameter(&"pusher", push)
	# Make what has come into reach, nearest first, a few rows of its lattice
	# at a time, within the time allowed.
	# (Nothing to look for until the camera has moved or a chunk was made.)
	if _job.is_empty() and _idle_at.distance_to(eye) < 2.0:
		return
	var t0 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t0) / 1000.0 < BUDGET_MS:
		if _job.is_empty():
			var wanted := _wanted(eye, r)
			if wanted.is_empty():
				_idle_at = eye
				break
			_job = _start_chunk(wanted[0])
		_chunk_row(_job)
		if int(_job.row) > LATTICE:
			_finish_chunk(_job)
			_job = {}

## Where the camera was when every chunk in reach was made.
var _idle_at := Vector3(INF, INF, INF)

## A chunk being made: {key, row, ground, tint, ...}.
var _job: Dictionary = {}

## Every chunk in reach round a point at once: for the first frame, and tests.
func build_around(at: Vector3) -> void:
	_job = {}
	for key in _wanted(at, reach()):
		var job := _start_chunk(key)
		while int(job.row) <= LATTICE:
			_chunk_row(job)
		_finish_chunk(job)
	for key in _chunks:
		var c: Chunk = _chunks[key]
		if not c.empty:
			_set_lod(c, _nearest(key, at))

func _camera() -> Camera3D:
	if camera != null and is_instance_valid(camera) and camera.is_inside_tree():
		return camera
	return get_viewport().get_camera_3d() if is_inside_tree() else null

## The chunks in reach of `eye` not made yet, nearest first.
func _wanted(eye: Vector3, r: float) -> Array:
	var out: Array = []
	# High above the ground there is nothing near enough to see.
	var ground := terrain.height_at(eye.x, eye.z)
	if is_nan(ground):
		ground = eye.y
	var up := eye.y - ground
	if up > r:
		return out
	var flat := sqrt(maxf(0.0, r * r - up * up))
	var lo := Vector2i(int(floor((eye.x - flat) / CHUNK)), int(floor((eye.z - flat) / CHUNK)))
	var hi := Vector2i(int(floor((eye.x + flat) / CHUNK)), int(floor((eye.z + flat) / CHUNK)))
	var list: Array = []
	for kz in range(lo.y, hi.y + 1):
		for kx in range(lo.x, hi.x + 1):
			var key := Vector2i(kx, kz)
			if _chunks.has(key):
				continue
			var d := _nearest(key, Vector3(eye.x, ground, eye.z))
			if d <= flat:
				list.append([d, key])
	list.sort_custom(func(a, b): return a[0] < b[0])
	for e in list:
		out.append(e[1])
	return out

## How close `eye` comes to a chunk, flat on the ground.
func _nearest(key: Vector2i, eye: Vector3) -> float:
	var x0 := float(key.x) * CHUNK
	var z0 := float(key.y) * CHUNK
	var dx := maxf(0.0, maxf(x0 - eye.x, eye.x - (x0 + CHUNK)))
	var dz := maxf(0.0, maxf(z0 - eye.z, eye.z - (z0 + CHUNK)))
	return Vector2(dx, dz).length()

## How many of its tufts a spot this far off keeps (the shader's own rule,
## see keep() there): all near, half, then a quarter.
func keep_at(d: float) -> float:
	var r := reach()
	var a := r * 0.22
	var b := r * 0.42
	var c := r * 0.68
	if d <= a:
		return 1.0
	if d <= b:
		return lerpf(1.0, 0.5, (d - a) / (b - a))
	if d <= c:
		return lerpf(0.5, 0.25, (d - b) / (c - b))
	return 0.25

func _set_lod(c: Chunk, near: float) -> void:
	var keep := keep_at(near)
	var lod := 0 if keep > 0.5 else (1 if keep > 0.25 else 2)
	if lod != c.lod:
		c.lod = lod
		c.grass.multimesh = _patterns[lod]
		# Flowers only nearer in; out there they are specks.
		c.flowers.visible = lod < 2

func _set_fade(m: ShaderMaterial) -> void:
	var r := reach()
	m.set_shader_parameter(&"thin", Vector3(r * 0.22, r * 0.42, r * 0.68))
	m.set_shader_parameter(&"gone", Vector2(r * 0.5, r * 0.98))
	m.set_shader_parameter(&"wind", 1.0 if wind else 0.0)

# --- A chunk ------------------------------------------------------------------------

func _start_chunk(key: Vector2i) -> Dictionary:
	var n := LATTICE + 1
	var x0 := float(key.x) * CHUNK
	var z0 := float(key.y) * CHUNK
	var ground := PackedFloat32Array()
	ground.resize(n * n * 4)
	var tint := PackedByteArray()
	tint.resize(n * n * 4)
	# Only the yards and cave mouths near this chunk are looked at, point by
	# point.
	var sites := PackedFloat32Array()
	for site in terrain.build_sites:
		var c: Vector3 = site.centre
		if terrain.in_clear_zone(c.x, c.z):
			continue
		var reach_out := float(site.radius) + 1.0 + YARDSIDE
		if c.x + reach_out >= x0 and c.x - reach_out <= x0 + CHUNK and c.z + reach_out >= z0 and c.z - reach_out <= z0 + CHUNK:
			sites.append_array(PackedFloat32Array([c.x, c.z, float(site.radius) + 1.0]))
	var caves := PackedFloat32Array()
	for cave in terrain.caves:
		var e: Vector3 = cave.entrance
		var d: Vector3 = cave.dir
		var m := e + d * Cave.SHAFT_LENGTH * 0.5
		if m.x + 22.0 >= x0 and m.x - 22.0 <= x0 + CHUNK and m.z + 22.0 >= z0 and m.z - 22.0 <= z0 + CHUNK:
			caves.append_array(PackedFloat32Array([m.x, m.z]))
	return {"key": key, "row": 0, "ground": ground, "tint": tint, "lo": INF, "hi": -INF, "grows": false,
		"sites": sites, "caves": caves, "roads": _roads_by(key)}

func _chunk_row(job: Dictionary) -> void:
	var n := LATTICE + 1
	var step := CHUNK / float(LATTICE)
	var key: Vector2i = job.key
	var x0 := float(key.x) * CHUNK
	var z0 := float(key.y) * CHUNK
	var ground: PackedFloat32Array = job.ground
	var tint: PackedByteArray = job.tint
	var iz: int = job.row
	var z := z0 + float(iz) * step
	for ix in n:
		var x := x0 + float(ix) * step
		var here := terrain.ground_sample(x, z)
		var h: float = here[0]
		var col: Color = here[1]
		var growth := Vector2.ZERO
		if is_nan(h):
			h = terrain.grid_height(x, z)
		else:
			growth = _growth(x, z, h, col, job.sites, job.caves, job.roads)
		job.lo = minf(float(job.lo), h)
		job.hi = maxf(float(job.hi), h)
		if growth.x > 0.0 or growth.y > 0.0:
			job.grows = true
		var i := (iz * n + ix) * 4
		ground[i] = h
		ground[i + 1] = growth.x
		ground[i + 2] = growth.y
		ground[i + 3] = 0.0
		tint[i] = int(clampf(col.r, 0.0, 1.0) * 255.0)
		tint[i + 1] = int(clampf(col.g, 0.0, 1.0) * 255.0)
		tint[i + 2] = int(clampf(col.b, 0.0, 1.0) * 255.0)
		tint[i + 3] = 255
	# Packed arrays are copied on write: put them back.
	job.ground = ground
	job.tint = tint
	job.row = iz + 1

func _finish_chunk(job: Dictionary) -> void:
	var n := LATTICE + 1
	var key: Vector2i = job.key
	var x0 := float(key.x) * CHUNK
	var z0 := float(key.y) * CHUNK
	var c: Chunk = _pool.pop_back() if not _pool.is_empty() else _new_chunk()
	c.key = key
	c.lod = -1
	c.empty = not bool(job.grows)
	_chunks[key] = c
	chunk_count += 1
	if c.empty:
		c.node.visible = false
		return
	c.node.visible = true
	c.node.position = Vector3(x0, 0.0, z0)
	var gimg := Image.create_from_data(n, n, false, Image.FORMAT_RGBAF, (job.ground as PackedFloat32Array).to_byte_array())
	var timg := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, job.tint)
	if c.ground == null:
		c.ground = ImageTexture.create_from_image(gimg)
		c.tint = ImageTexture.create_from_image(timg)
		c.material.set_shader_parameter(&"ground", c.ground)
		c.material.set_shader_parameter(&"tint", c.tint)
	else:
		c.ground.update(gimg)
		c.tint.update(timg)
	c.material.set_shader_parameter(&"origin", Vector3(x0, 0.0, z0))
	_set_fade(c.material)
	# The tufts are laid flat in the MultiMesh; the shader stands them on the
	# ground, so the box they are culled by has to be the ground's.
	var lo: float = job.lo
	var hi: float = job.hi
	var box := AABB(Vector3(-1.0, lo - 1.0, -1.0), Vector3(CHUNK + 2.0, hi - lo + 3.0, CHUNK + 2.0))
	c.grass.custom_aabb = box
	c.flowers.custom_aabb = box

func _new_chunk() -> Chunk:
	var c := Chunk.new()
	c.node = Node3D.new()
	add_child(c.node)
	c.material = ShaderMaterial.new()
	c.material.shader = _shader
	c.material.set_shader_parameter(&"gust", _gust)
	for t in ["tuft", "dry", "flowers", "grass"]:
		c.material.set_shader_parameter(t, LandLook.tex(t))
	LandLook.give_map(c.material, terrain)
	c.material.set_shader_parameter(&"chunk", CHUNK)
	c.material.set_shader_parameter(&"lattice", float(LATTICE))
	c.grass = MultiMeshInstance3D.new()
	c.grass.multimesh = _patterns[0]
	c.flowers = MultiMeshInstance3D.new()
	c.flowers.multimesh = _flower_pattern
	for mmi in [c.grass, c.flowers]:
		mmi.material_override = c.material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.node.add_child(mmi)
	return c

func _free_chunk(key: Vector2i) -> void:
	var c: Chunk = _chunks.get(key)
	if c == null:
		return
	_chunks.erase(key)
	chunk_count -= 1
	c.node.visible = false
	_pool.append(c)

## How grassy and how flowery a spot is: [grass, flowers], each 0..1.
## `sites`: [x, z, radius] of the yards near (the shops' and traders' - not
## the levelled ground round the plot, which is only lawn; its concrete is
## kept clear by `keep_off`); `caves`: [x, z] of the cave mouths near;
## `roads`: see _roads_by.
func _growth(x: float, z: float, h: float, col: Color, sites: PackedFloat32Array,
		caves: PackedFloat32Array, roads: PackedFloat32Array) -> Vector2:
	var level := terrain.lake_level(x, z)
	if h < level + 0.05 or terrain.is_blocked(x, z):
		return Vector2.ZERO
	# How open the ground is here: 0 at the edge of whatever is kept clear,
	# 1 a few metres off it.
	var open := smoothstep(0.05, 0.7, h - level)
	for i in range(0, roads.size(), 5):
		var ax := roads[i]
		var az := roads[i + 1]
		var bx := roads[i + 2]
		var bz := roads[i + 3]
		var t := clampf(((x - ax) * bx + (z - az) * bz) / maxf(bx * bx + bz * bz, 0.001), 0.0, 1.0)
		var off := Vector2(x - ax - bx * t, z - az - bz * t).length() - roads[i + 4]
		if off <= 0.0:
			return Vector2.ZERO
		open = minf(open, off / ROADSIDE)
	for d: Vector2 in [Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3)]:
		if terrain.is_blocked(x + d.x, z + d.y):
			open -= 0.2
	for square in keep_off:
		var sc: Vector3 = square[0]
		var half := float(square[1])
		var off := maxf(absf(x - sc.x), absf(z - sc.z)) - half
		if off <= 0.0:
			return Vector2.ZERO
		open = minf(open, 0.25 + off / YARDSIDE)
	for i in range(0, sites.size(), 3):
		var off := Vector2(x - sites[i], z - sites[i + 1]).length() - sites[i + 2]
		if off <= 0.0:
			return Vector2.ZERO
		open = minf(open, off / YARDSIDE)
	for i in range(0, caves.size(), 2):
		var off := Vector2(x - caves[i], z - caves[i + 1]).length() - 16.0
		if off <= 0.0:
			return Vector2.ZERO
		open = minf(open, off / 6.0)
	if open <= 0.0:
		return Vector2.ZERO
	var g: Array = GROWTH.get(terrain.biome_at(x, z), [0.0, 0.0])
	# Grass grows where the ground is green: not on the rock of a steep
	# plate, nor the sand by the water.
	var green := smoothstep(0.015, 0.07, col.g - maxf(col.r, col.b))
	var patch := smoothstep(-0.05, 0.30, _flower_noise.get_noise_2d(x, z))
	return Vector2(float(g[0]) * green, float(g[1]) * green * patch) * minf(open, 1.0)

## The stretches of road near each chunk: chunk -> [x, z, dx, dz, half the
## width kept bare] over and over. Sorted out once for the whole map.
var _roads: Dictionary = {}

func _roads_by(key: Vector2i) -> PackedFloat32Array:
	if _roads.is_empty():
		_roads[Vector2i(1 << 30, 0)] = PackedFloat32Array()      # looked, even if there are none
		for road in terrain.road_paths:
			var bare := RoadSurface.HALF * (0.75 if String(road.get("style", "")) == "dirt" else 1.0) + 0.3
			var path: Array = road.path
			for i in path.size() - 1:
				var a: Vector3 = path[i]
				var b: Vector3 = path[i + 1]
				var pad := bare + ROADSIDE
				for kz in range(int(floor((minf(a.z, b.z) - pad) / CHUNK)), int(floor((maxf(a.z, b.z) + pad) / CHUNK)) + 1):
					for kx in range(int(floor((minf(a.x, b.x) - pad) / CHUNK)), int(floor((maxf(a.x, b.x) + pad) / CHUNK)) + 1):
						var k := Vector2i(kx, kz)
						var near: PackedFloat32Array = _roads.get(k, PackedFloat32Array())
						near.append_array(PackedFloat32Array([a.x, a.z, b.x - a.x, b.z - a.z, bare]))
						_roads[k] = near
	return _roads.get(key, PackedFloat32Array())

# --- Made once ------------------------------------------------------------------------

func _make_shared() -> void:
	if _shader != null:
		return
	_shader = load("res://scripts/world/land/grass.gdshader")
	_clump = LandLook.model("tuft")
	_flower = LandLook.model("flowers")
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	# The tufts, jittered over the chunk, each with its own random numbers:
	# r - grows where the ground is at least this grassy; a - kept while the
	# distance keeps at least this share. Sorted by a, so the first half of
	# them are the ones kept at half, the first quarter at a quarter.
	var tufts: Array = []
	for j in SIDE:
		for i in SIDE:
			var p := Vector3((float(i) + rng.randf()) * CHUNK / float(SIDE), 0.0,
				(float(j) + rng.randf()) * CHUNK / float(SIDE))
			var s := rng.randf_range(0.8, 1.25)
			var xform := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)), p)
			# g - a touch lighter or darker, yellower or bluer, tuft by tuft.
			tufts.append([rng.randf(), xform, Color(rng.randf(), rng.randf(), 0.0, 0.0)])
	tufts.sort_custom(func(a, b): return a[0] < b[0])
	_patterns.clear()
	for share in [1.0, 0.5, 0.25]:
		var n := int(float(tufts.size()) * share)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _clump
		mm.instance_count = n
		for k in n:
			mm.set_instance_transform(k, tufts[k][1])
			var cd: Color = tufts[k][2]
			cd.a = tufts[k][0]
			mm.set_instance_custom_data(k, cd)
		_patterns.append(mm)
	_flower_pattern = MultiMesh.new()
	_flower_pattern.transform_format = MultiMesh.TRANSFORM_3D
	_flower_pattern.use_custom_data = true
	_flower_pattern.mesh = _flower
	_flower_pattern.instance_count = FLOWER_SIDE * FLOWER_SIDE
	var k2 := 0
	for j in FLOWER_SIDE:
		for i in FLOWER_SIDE:
			var p := Vector3((float(i) + rng.randf()) * CHUNK / float(FLOWER_SIDE), 0.0,
				(float(j) + rng.randf()) * CHUNK / float(FLOWER_SIDE))
			var s := rng.randf_range(0.8, 1.2)
			_flower_pattern.set_instance_transform(k2, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), p))
			# r - grows where the ground is at least this flowery; b - a flower;
			# a - kept to this share of the distance, as the grass.
			_flower_pattern.set_instance_custom_data(k2, Color(rng.randf() * 0.25, rng.randf(), 1.0, rng.randf() * 0.5))
			k2 += 1
	_gust = _gust_texture()

## Soft blotches of wind, tiling, blown across the grass.
static func _gust_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.03
	noise.fractal_octaves = 2
	var img := noise.get_seamless_image(128, 128, false, false, 0.1, true)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
