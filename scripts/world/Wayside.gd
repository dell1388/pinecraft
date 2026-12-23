class_name Wayside
extends Outpost

## Somewhere to come across on the way to somewhere else: a lived-in cabin
## with smoke at its chimney, a windmill turning on a rise, a campsite, a
## viewpoint with a bench, a ring of standing stones, a fallen giant of a tree
## hollow enough to walk through, an old footbridge, a pond with a jetty, and a
## waterfall. Both maps have them, mostly within a few minutes' walk of home.
##
## Built like an Outpost (one merged mesh, a handful of box colliders), and
## named on the map like one once found. The cabin, the windmill and the
## stones have a supply cache; the rest are there for themselves.

enum Sort { CABIN, WINDMILL, CAMPSITE, OVERLOOK, STONES, GIANT_LOG, FOOTBRIDGE, POND, FALLS }

const LIVING_ROOF := Color(0.36, 0.48, 0.26)
const PLASTER := Color(0.90, 0.86, 0.76)
const MOSS := Color(0.36, 0.56, 0.26)
const ROCK := Color(0.56, 0.56, 0.58)
const OLD_BARK := Color(0.17, 0.11, 0.07)
const HEARTWOOD := Color(0.70, 0.54, 0.34)
## Past this the turning, bobbing and drifting stop: nobody can see it.
const LIVELY := 320.0

var sort: Sort = Sort.CABIN
var terrain: Terrain
## The land's own description of a pond or a waterfall (see Terrain.features),
## or a footbridge's {across: which way it crosses, radians}.
var spec: Dictionary = {}

var _sails: Node3D
var _boat: Node3D
var _flag: Node3D
var _roar: AudioStreamPlayer3D
var _age: float = 0.0

func setup_wayside(p_sort: Sort, p_name: String, p_terrain: Terrain, seed_value: int,
		reward: int = 0, p_spec: Dictionary = {}) -> void:
	setup(Kind.CAMP, p_name, seed_value, reward)
	sort = p_sort
	terrain = p_terrain
	spec = p_spec

func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "Structure"
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_g = Greeble.new()
	_g.greys = Greeble.Stuff.STONE
	var plate := 6.0
	match sort:
		Sort.CABIN:
			_homestead()
		Sort.WINDMILL:
			_windmill()
			plate = 18.0
		Sort.CAMPSITE:
			_campsite()
		Sort.OVERLOOK:
			_overlook()
		Sort.STONES:
			_stones()
		Sort.GIANT_LOG:
			_giant_log()
		Sort.FOOTBRIDGE:
			_footbridge()
		Sort.POND:
			_pond()
		Sort.FALLS:
			_falls()
			plate = float(spec.get("height", 16.0)) + 6.0
	if not _g.is_empty():
		add_child(_g.instance("WaysideMesh"))
	Nameplate.landmark(self, place_name.to_upper(), plate, Color(0.80, 0.95, 0.70))
	set_process(_sails != null or _boat != null or _flag != null)

func _process(delta: float) -> void:
	_age += delta
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_squared_to(global_position) > LIVELY * LIVELY:
		return
	if _sails != null:
		# The wind is never quite steady.
		_sails.rotate_object_local(Vector3.BACK, delta * (0.55 + 0.2 * sin(_age * 0.23)))
	if _boat != null:
		_boat.position.y = float(_boat.get_meta("y")) + sin(_age * 0.9) * 0.05
		_boat.rotation.z = sin(_age * 0.7) * 0.03
		_boat.rotation.x = sin(_age * 0.53 + 1.0) * 0.02
	if _flag != null:
		_flag.rotation.y = 0.5 + sin(_age * 1.1) * 0.18 + sin(_age * 2.7) * 0.07

# --- Helpers -----------------------------------------------------------------

## The ground under a point given in this place's own space, in that space.
func _ground(x: float, z: float) -> float:
	var p := global_transform * Vector3(x, 0.0, z)
	return terrain.height_at(p.x, p.z) - global_position.y

## A thin thread of smoke going up from `at`.
func _smoke(at: Vector3, amount: int = 10) -> void:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.86, 0.88, 0.5)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.1
	p.gravity = Vector3(0.14, 0.05, 0.05)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.6
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.position = at
	p.visibility_range_end = 220.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

func _firelight(at: Vector3, reach: float = 8.0) -> void:
	var fire := OmniLight3D.new()
	fire.position = at
	fire.light_color = Color(1.0, 0.64, 0.30)
	fire.light_energy = 1.1
	fire.omni_range = reach
	fire.distance_fade_enabled = true
	fire.distance_fade_begin = 60.0
	add_child(fire)

func _bench(at: Vector3, yaw: float) -> void:
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	_solid(Vector3(2.0, 0.12, 0.5), f * Transform3D(Basis(), Vector3(0, 0.5, 0)), TIMBER)
	_g.box(Vector3(2.0, 0.5, 0.08), f * Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, 0.88, -0.27)), TIMBER.lightened(0.05))
	for sx in [-0.8, 0.8]:
		_g.box(Vector3(0.12, 0.5, 0.45), f * Transform3D(Basis(), Vector3(sx, 0.25, 0)), TIMBER_DARK)

## A boulder: a many-sided lump, sunk a little, with moss on top now and then.
func _boulder(at: Vector3, size: float, moss: bool = false) -> void:
	var tilt := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2))
	_g.dodecahedron(size, Transform3D(tilt.scaled(Vector3(1.0, 0.72, 1.0)), at + Vector3(0, size * 0.35, 0)),
		ROCK.lightened(_rng.randf_range(-0.06, 0.06)))
	if moss:
		_g.prism(6, size * 0.6, size * 0.4, size * 0.16, Transform3D(tilt, at + Vector3(0, size * 0.88, 0)), MOSS)
	_collider(Vector3(size * 1.4, size * 1.2, size * 1.4), Transform3D(tilt, at + Vector3(0, size * 0.35, 0)))

func _fire_ring(at: Vector3) -> void:
	for i in 8:
		var a := TAU * float(i) / 8.0
		_g.box(Vector3(0.35, 0.25, 0.3), Transform3D(Basis(Vector3.UP, a), at + Vector3(cos(a) * 0.8, 0.12, sin(a) * 0.8)), STONE)
	for i in 3:
		var a := TAU * float(i) / 3.0
		_g.pipe(at + Vector3(cos(a) * 0.5, 0.1, sin(a) * 0.5), at + Vector3(0, 0.5, 0), 0.08, Color(0.3, 0.2, 0.12), 5)
	_g.prism(5, 0.3, 0.0, 0.6, Transform3D(Basis(), at + Vector3(0, 0.1, 0)), Color(1.0, 0.55, 0.15), true)
	_firelight(at + Vector3(0, 1.0, 0))
	_smoke(at + Vector3(0, 0.9, 0), 8)

# --- The places --------------------------------------------------------------

## A cabin somebody lives in: smoke at the chimney, a covered porch with a
## bench, a well, a split-wood pile, and a fenced vegetable patch.
func _homestead() -> void:
	var wall := Color(0.60, 0.43, 0.27)
	_cabin(Vector3(0, 0, -3.0), Vector3(6.0, 2.8, 5.0), wall, LIVING_ROOF)
	# The porch: a deck, posts and a lean-to roof.
	_at(Vector3(6.0, 0.16, 2.2), Vector3(0, 0.08, 0.7), TIMBER)
	for sx in [-2.8, 2.8]:
		_at(Vector3(0.18, 2.3, 0.18), Vector3(sx, 1.15, 1.6), TIMBER_DARK)
	_g.box(Vector3(6.6, 0.14, 2.6), Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 2.45, 0.75)), LIVING_ROOF.darkened(0.12))
	_bench(Vector3(-1.9, 0.16, 0.2), 0.0)
	# The chimney, up the side.
	_at(Vector3(0.9, 5.2, 0.9), Vector3(-3.5, 2.6, -3.4), ROCK)
	_g.block(Vector3(1.1, 0.25, 1.1), Vector3(-3.5, 5.3, -3.4), ROCK.darkened(0.15))
	_smoke(Vector3(-3.5, 5.6, -3.4), 12)
	_firelight(Vector3(0, 1.9, 1.6), 7.0)
	# The well.
	_g.prism(8, 0.85, 0.85, 0.8, Transform3D(Basis(), Vector3(5.6, 0, 2.8)), ROCK.lightened(0.05))
	_g.prism(8, 0.6, 0.6, 0.02, Transform3D(Basis(), Vector3(5.6, 0.81, 2.8)), Color(0.10, 0.22, 0.34))
	_collider(Vector3(1.6, 0.9, 1.6), Transform3D(Basis(), Vector3(5.6, 0.45, 2.8)))
	for sx in [-0.8, 0.8]:
		_g.block(Vector3(0.12, 2.0, 0.12), Vector3(5.6 + sx, 1.0, 2.8), TIMBER_DARK)
	_g.pipe(Vector3(4.8, 1.7, 2.8), Vector3(6.4, 1.7, 2.8), 0.07, TIMBER, 6)
	for sz in [-1.0, 1.0]:
		_g.box(Vector3(2.0, 0.08, 0.9), Transform3D(Basis(Vector3.RIGHT, sz * 0.6), Vector3(5.6, 2.15, 2.8 + sz * 0.36)), LIVING_ROOF)
	_log_pile(Vector3(5.2, 0, -3.5), 0.0)
	# The vegetable patch: turned earth in rows, with something up in each.
	for row in 3:
		var z := 3.4 + float(row) * 1.1
		_g.block(Vector3(4.2, 0.22, 0.6), Vector3(-4.4, 0.08, z), Color(0.33, 0.23, 0.15))
		for k in 6:
			var x := -6.2 + float(k) * 0.72
			var green := [Color(0.36, 0.62, 0.22), Color(0.50, 0.70, 0.28), Color(0.28, 0.50, 0.24)][row] as Color
			_g.prism(5, 0.2, 0.05, _rng.randf_range(0.25, 0.42), Transform3D(Basis(), Vector3(x, 0.18, z)), green)
			if row == 1:
				_g.prism(6, 0.13, 0.1, 0.16, Transform3D(Basis(), Vector3(x + 0.18, 0.18, z + 0.1)), Color(0.94, 0.48, 0.14))
	_fence_run(Vector3(-7.0, 0, 2.6), Vector3(-7.0, 0, 6.4))
	_fence_run(Vector3(-7.0, 0, 6.4), Vector3(-1.8, 0, 6.4))
	_add_cache(Vector3(1.9, 0.16, 0.25))

## A windmill: a plastered tower, a timber cap, and four sails that turn.
func _windmill() -> void:
	var tall := 9.0
	_g.prism(8, 3.0, 2.1, tall, Transform3D(), PLASTER)
	_g.prism(8, 3.15, 3.1, 0.7, Transform3D(), ROCK)
	_collider(Vector3(5.2, 4.5, 5.2), Transform3D(Basis(), Vector3(0, 2.25, 0)))
	_collider(Vector3(5.2, 4.5, 5.2), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 2.25, 0)))
	_collider(Vector3(4.2, 5.5, 4.2), Transform3D(Basis(), Vector3(0, 7.0, 0)))
	_g.prism(8, 2.5, 2.4, 0.4, Transform3D(Basis(), Vector3(0, tall, 0)), TIMBER_DARK)
	_g.prism(8, 2.4, 0.0, 2.2, Transform3D(Basis(), Vector3(0, tall + 0.4, 0)), ROOF)
	_g.block(Vector3(1.3, 2.2, 0.3), Vector3(0, 1.1, 2.72), TIMBER_DARK)
	_g.block(Vector3(1.0, 1.95, 0.34), Vector3(0, 1.0, 2.74), TIMBER)
	for y in [3.9, 6.6]:
		_g.block(Vector3(0.8, 0.9, 0.3), Vector3(0, y, 2.62 - y * 0.1 + 0.28), TIMBER_DARK)
		_g.block(Vector3(0.55, 0.65, 0.34), Vector3(0, y, 2.62 - y * 0.1 + 0.3), Color(0.95, 0.85, 0.55), true)
	# The sails, on a shaft out of the cap, turned in the wind.
	var hub := Vector3(0, tall + 0.7, 3.1)
	_g.pipe(Vector3(0, tall + 0.7, 1.0), hub, 0.22, TIMBER_DARK, 8)
	_sails = Node3D.new()
	_sails.name = "Sails"
	_sails.position = hub
	add_child(_sails)
	var s := Greeble.new()
	s.prism(8, 0.42, 0.3, 0.5, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.15)), TIMBER_DARK)
	for k in 4:
		var turn := Basis(Vector3.BACK, TAU * float(k) / 4.0)
		s.box(Vector3(0.2, 6.6, 0.16), Transform3D(turn, turn * Vector3(0, 3.3, 0)), TIMBER_DARK)
		s.box(Vector3(1.3, 5.2, 0.05), Transform3D(turn, turn * Vector3(0.72, 3.9, 0.05)), CANVAS.lightened(0.12))
		for bar in 5:
			s.box(Vector3(1.4, 0.08, 0.1), Transform3D(turn, turn * Vector3(0.7, 1.5 + float(bar) * 1.2, 0.05)), TIMBER)
	_sails.add_child(s.instance("SailMesh"))
	# Flour sacks, crates and a millstone leaning on the wall.
	for p in [Vector3(-2.2, 0, 3.0), Vector3(-2.8, 0, 2.5), Vector3(-2.5, 0.55, 2.8)]:
		_g.prism(6, 0.38, 0.24, 0.65, Transform3D(Basis(Vector3.UP, _rng.randf()), p), CANVAS)
	_g.prism(12, 0.8, 0.8, 0.22, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.2), Vector3(2.3, 0.75, 2.6)), ROCK.lightened(0.1))
	_crate_stack(Vector3(4.2, 0, 1.2), 3)
	_fence_run(Vector3(-6.5, 0, -5.5), Vector3(-6.5, 0, 5.0))
	_fence_run(Vector3(6.5, 0, -5.5), Vector3(6.5, 0, 5.0))
	_add_cache(Vector3(1.9, 0, 3.7))

## One tent, a fire with logs to sit on round it, and wood stacked for later.
func _campsite() -> void:
	var f := Transform3D(Basis(Vector3.UP, 0.35), Vector3(-3.2, 0, -2.6))
	var half := 1.7
	var ridge := 2.2
	var cloth := [CANVAS, Color(0.72, 0.42, 0.28), Color(0.40, 0.54, 0.46)][_rng.randi() % 3] as Color
	for sx in [-1.0, 1.0]:
		_g.quad(f * Vector3(sx * half, 0, -1.8), f * Vector3(sx * half, 0, 1.8), f * Vector3(0, ridge, 1.8),
			f * Vector3(0, ridge, -1.8), f.basis * Vector3(sx, 0.6, 0), cloth.darkened(0.06 if sx > 0.0 else 0.0))
		# And its inside, which is what you see from the open front.
		_g.quad(f * Vector3(sx * half, 0, -1.8), f * Vector3(sx * half, 0, 1.8), f * Vector3(0, ridge, 1.8),
			f * Vector3(0, ridge, -1.8), f.basis * Vector3(-sx, -0.6, 0), cloth.darkened(0.3))
	for dz in [-1.0, 1.0]:
		_g.tri(f * Vector3(-half, 0, -1.8), f * Vector3(half, 0, -1.8), f * Vector3(0, ridge, -1.8), f.basis * Vector3(0, 0, dz),
			cloth.darkened(0.14 if dz < 0.0 else 0.36))
	_g.pipe(f * Vector3(0, ridge - 0.02, -2.0), f * Vector3(0, ridge - 0.02, 2.0), 0.05, TIMBER_DARK, 5)
	_g.block(Vector3(0.09, ridge, 0.09), f * Vector3(0, ridge * 0.5, 1.85), TIMBER_DARK)
	_g.box(Vector3(1.1, 0.14, 2.6), f * Transform3D(Basis(), Vector3(0, 0.08, 0)), Color(0.55, 0.26, 0.22))
	_collider(Vector3(half * 1.8, ridge * 0.6, 3.6), f * Transform3D(Basis(), Vector3(0, ridge * 0.3, 0)))
	_fire_ring(Vector3(0.8, 0, 1.2))
	for k in 3:
		var a := 0.5 + TAU * float(k) / 3.0
		var at := Vector3(0.8 + cos(a) * 2.5, 0.28, 1.2 + sin(a) * 2.5)
		var side := Vector3(-sin(a), 0, cos(a)) * 1.0
		_g.pipe(at - side, at + side, 0.28, OLD_BARK, 8)
		_collider(Vector3(0.5, 0.56, 2.0), Transform3D(Basis(Vector3.UP, -a), at))
	_log_pile(Vector3(5.2, 0, -2.8), 0.5)
	# A pot over the fire, on a pole between two forked sticks.
	for sx in [-1.1, 1.1]:
		_g.pipe(Vector3(0.8 + sx, 0, 1.2), Vector3(0.8 + sx, 1.5, 1.2), 0.05, TIMBER_DARK, 5)
	_g.pipe(Vector3(-0.4, 1.45, 1.2), Vector3(2.0, 1.45, 1.2), 0.04, TIMBER_DARK, 5)
	_g.prism(8, 0.18, 0.28, 0.32, Transform3D(Basis(), Vector3(0.8, 0.85, 1.2)), Color(0.18, 0.18, 0.20))

## The top of a hill with a view: a bench, a cairn, a flag and a spyglass.
func _overlook() -> void:
	_bench(Vector3(0, 0, 1.2), 0.0)
	for k in 5:
		var r := 1.0 - float(k) * 0.17
		_g.prism(7, r, r * 0.85, 0.36, Transform3D(Basis(Vector3.UP, float(k) * 0.7), Vector3(-3.4, float(k) * 0.34, -0.5)),
			ROCK.lightened(_rng.randf_range(-0.06, 0.08)))
	_collider(Vector3(1.5, 1.7, 1.5), Transform3D(Basis(), Vector3(-3.4, 0.85, -0.5)))
	_at(Vector3(0.14, 5.0, 0.14), Vector3(3.2, 2.5, -1.0), TIMBER_DARK)
	_flag = Node3D.new()
	_flag.name = "Flag"
	_flag.position = Vector3(3.2, 4.45, -1.0)
	add_child(_flag)
	var cloth := Greeble.new()
	cloth.box(Vector3(1.5, 0.85, 0.04), Transform3D(Basis(), Vector3(0.82, 0, 0)), Color(0.84, 0.30, 0.22))
	cloth.box(Vector3(1.5, 0.2, 0.05), Transform3D(Basis(), Vector3(0.82, 0, 0)), Color(0.97, 0.92, 0.80))
	_flag.add_child(cloth.instance("FlagMesh"))
	_g.block(Vector3(0.12, 1.2, 0.12), Vector3(2.0, 0.6, 3.2), TIMBER_DARK)
	_g.pipe(Vector3(2.0, 1.2, 2.9), Vector3(2.0, 1.35, 3.7), 0.09, Color(0.75, 0.62, 0.30), 8)
	_fence_run(Vector3(-3.5, 0, 4.6), Vector3(3.5, 0, 4.6))

## Standing stones in a ring, older than anything else here. Some have fallen.
func _stones() -> void:
	var n := 9
	for k in n:
		var a := TAU * float(k) / float(n)
		var at := Vector3(cos(a) * 6.6, 0, sin(a) * 6.6)
		var tall := _rng.randf_range(2.4, 3.8)
		var grey := ROCK.lightened(_rng.randf_range(-0.08, 0.06))
		if k == 2 or k == 6:
			var f := Transform3D(Basis(Vector3.UP, a + 0.5) * Basis(Vector3.RIGHT, PI * 0.5 - 0.08), at + Vector3(0, 0.35, 0))
			_solid(Vector3(1.3, tall, 0.7), f, grey)
			_g.box(Vector3(1.0, tall * 0.6, 0.12), f * Transform3D(Basis(), Vector3(0, 0, -0.38)), MOSS)
			continue
		var lean := Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, _rng.randf_range(-0.09, 0.09))
		_solid(Vector3(1.4, tall, 0.75), Transform3D(lean, at + Vector3(0, tall * 0.5 - 0.15, 0)), grey)
		_g.box(Vector3(1.46, 0.16, 0.8), Transform3D(lean, at + Vector3(0, tall - 0.12, 0)), MOSS.darkened(_rng.randf_range(0.0, 0.12)))
		_g.box(Vector3(0.7, 0.5, 0.8), Transform3D(lean, at + lean * Vector3(0.36, 0.1, 0)), MOSS.darkened(0.1))
	# Two that still carry their lintel, facing home.
	for sx in [-1.5, 1.5]:
		_at(Vector3(1.1, 3.6, 0.9), Vector3(sx, 1.7, 9.0), ROCK)
	_at(Vector3(4.6, 0.8, 1.1), Vector3(0, 3.9, 9.0), ROCK.lightened(0.05))
	_g.block(Vector3(4.2, 0.14, 1.0), Vector3(0.1, 4.36, 9.0), MOSS)
	_at(Vector3(2.4, 0.7, 1.4), Vector3(0, 0.35, 0), ROCK.darkened(0.08))
	_add_cache(Vector3(0, 0, -2.4))

## A giant that came down long ago, its heart rotted out: walk right through.
func _giant_log() -> void:
	var long := 17.0
	var r := 2.5
	var sides := 10
	var sink := 0.75
	for k in sides:
		var a0 := TAU * (float(k) - 0.5) / float(sides) - PI * 0.5
		var a1 := TAU * (float(k) + 0.5) / float(sides) - PI * 0.5
		var am := (a0 + a1) * 0.5
		var out := Vector3(cos(am), sin(am), 0)
		var rim: Array = []
		for pair in [[a0, r], [a1, r], [a0, r * 0.82], [a1, r * 0.82]]:
			rim.append(Vector3(cos(float(pair[0])) * float(pair[1]), sin(float(pair[0])) * float(pair[1]) + r - sink, 0))
		var near := Vector3(0, 0, long * 0.5 - _rng.randf_range(0.0, 0.9))
		var far := Vector3(0, 0, -long * 0.5 + _rng.randf_range(0.0, 0.9))
		_g.quad(rim[0] + near, rim[1] + near, rim[1] + far, rim[0] + far, out, OLD_BARK.lightened(0.06 * float(k % 2)))
		_g.quad(rim[2] + near, rim[3] + near, rim[3] + far, rim[2] + far, -out, HEARTWOOD.darkened(0.25 + 0.05 * float(k % 2)))
		_g.quad(rim[0] + near, rim[1] + near, rim[3] + near, rim[2] + near, Vector3.BACK, HEARTWOOD)
		_g.quad(rim[0] + far, rim[1] + far, rim[3] + far, rim[2] + far, Vector3.FORWARD, HEARTWOOD)
		var mid := Vector3(cos(am), sin(am), 0) * r * 0.9 + Vector3(0, r - sink, 0)
		if mid.y > 0.1:
			_collider(Vector3(TAU * r / float(sides) + 0.1, r * 0.18, long - 1.0), Transform3D(Basis(Vector3.BACK, am - PI * 0.5), mid))
	# Moss along its back, and shelves of fungus up one side.
	for k in 7:
		var z := -6.5 + float(k) * 2.1
		_g.box(Vector3(_rng.randf_range(1.2, 2.2), 0.16, 1.7), Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)),
			Vector3(_rng.randf_range(-0.3, 0.3), r * 2.0 - sink - 0.02, z)), MOSS.darkened(_rng.randf_range(0.0, 0.12)))
		_g.prism(6, 0.42, 0.3, 0.12, Transform3D(Basis(), Vector3(r * 0.97, r - sink + _rng.randf_range(-0.6, 0.9), z + 0.5)), Color(0.90, 0.62, 0.34))
	# The plate of its roots, stood up at one end beside the way in.
	for k in 7:
		var a := lerpf(0.15, PI - 0.15, float(k) / 6.0)
		var root := Vector3(cos(a) * r * 0.9, sin(a) * r * 0.9 + r - sink, -long * 0.5 + 0.6)
		_g.pipe(root, root + Vector3(cos(a) * 1.7, sin(a) * 1.5, -0.9), 0.24, OLD_BARK.darkened(0.12), 6)

## An old plank footbridge, bank to bank over the river it stands across.
func _footbridge() -> void:
	var way := Vector3(1, 0, 0)
	var ends: Array[Vector3] = []
	for s in [-1.0, 1.0]:
		var at: Vector3 = way * s * 30.0
		for k in range(4, 31):
			var p: Vector3 = way * s * float(k)
			if _ground(p.x, p.z) > 1.3:
				at = p + way * s * 1.5
				break
		at.y = maxf(_ground(at.x, at.z), 1.0) + 0.05
		ends.append(at)
	var run := ends[0].distance_to(ends[1])
	var arch := clampf(run * 0.05, 0.4, 1.4)
	var pieces := maxi(6, int(run / 1.6))
	var points: Array[Vector3] = []
	for k in pieces + 1:
		var t := float(k) / float(pieces)
		points.append(ends[0].lerp(ends[1], t) + Vector3(0, sin(t * PI) * arch, 0))
	for k in pieces:
		var a := points[k]
		var b := points[k + 1]
		var basis := Basis.looking_at(b - a, Vector3.UP)
		_collider(Vector3(2.0, 0.2, a.distance_to(b) + 0.15), Transform3D(basis, (a + b) * 0.5 - basis.y * 0.1))
		# Planks, each a little its own; moss on one here and there.
		for j in 4:
			var c := a.lerp(b, (float(j) + 0.5) / 4.0)
			_g.box(Vector3(2.0 + _rng.randf_range(-0.1, 0.12), 0.1, 0.36), Transform3D(basis * Basis(Vector3.UP, _rng.randf_range(-0.04, 0.04)),
				c - basis.y * 0.05), MOSS.darkened(0.15) if _rng.randf() < 0.1 else TIMBER.lightened(_rng.randf_range(-0.07, 0.08)))
		for side in [-1.0, 1.0]:
			var off: Vector3 = basis.x * side
			_g.pipe(a + off - basis.y * 0.2, b + off - basis.y * 0.2, 0.13, TIMBER_DARK, 6)
			_g.pipe(a + off + Vector3(0, 1.0, 0), b + off + Vector3(0, 1.0, 0), 0.06, TIMBER, 5)
			_g.block(Vector3(0.13, 1.15, 0.13), a + off + Vector3(0, 0.45, 0), TIMBER_DARK)
			_collider(Vector3(0.1, 1.0, a.distance_to(b)), Transform3D(basis, (a + b) * 0.5 + off + Vector3(0, 0.55, 0)))
		if k > 0 and k % 3 == 0:
			for side in [-1.0, 1.0]:
				var foot: Vector3 = a + basis.x * side * 0.9
				var bed := _ground(foot.x, foot.z) - 0.4
				if foot.y - bed > 0.6:
					_g.pipe(Vector3(foot.x, bed, foot.z), foot - Vector3(0, 0.2, 0), 0.14, TIMBER_DARK, 6)

## A still pond: a jetty with a rowing boat on it, a bench, rocks, reeds.
func _pond() -> void:
	var r := float(spec.radius)
	# The jetty runs in from the bank on the side toward home.
	var toward := Vector2(-global_position.x, -global_position.z).normalized()
	var dir := Vector3(toward.x, 0, toward.y)
	var bank := r
	for k in range(int(r * 0.5), int(r * 1.7)):
		if _ground(dir.x * float(k), dir.z * float(k)) > 0.55:
			bank = float(k)
			break
	var from := dir * (bank + 1.5)
	var to := dir * maxf(bank - 9.0, r * 0.3)
	var f := Basis.looking_at(to - from, Vector3.UP)
	var long := from.distance_to(to)
	var deck := 0.62
	_solid(Vector3(1.9, 0.16, long), Transform3D(f, (from + to) * 0.5 + Vector3(0, deck, 0)), TIMBER.darkened(0.08))
	for k in int(long / 0.45):
		_g.box(Vector3(2.0, 0.06, 0.38), Transform3D(f, from.lerp(to, (float(k) + 0.5) * 0.45 / long) + Vector3(0, deck + 0.1, 0)),
			TIMBER.lightened(_rng.randf_range(-0.04, 0.09)))
	for t in [0.35, 0.68, 0.98]:
		for side in [-0.95, 0.95]:
			var at: Vector3 = from.lerp(to, t) + f.x * side
			_g.pipe(Vector3(at.x, -2.2, at.z), Vector3(at.x, deck + 0.5, at.z), 0.12, TIMBER_DARK, 6)
	# The boat, tied up alongside, rocking.
	_boat = Node3D.new()
	_boat.name = "Boat"
	_boat.position = to.lerp(from, 0.22) + f.x * 2.0 + Vector3(0, 0.12, 0)
	_boat.basis = f
	_boat.set_meta("y", _boat.position.y)
	add_child(_boat)
	var b := Greeble.new()
	var hull := Color(0.30, 0.48, 0.56)
	b.box(Vector3(1.1, 0.12, 2.9), Transform3D(Basis(), Vector3(0, -0.12, 0)), hull.darkened(0.25))
	for side in [-1.0, 1.0]:
		b.box(Vector3(0.1, 0.48, 2.9), Transform3D(Basis(Vector3.BACK, -side * 0.18), Vector3(side * 0.6, 0.1, 0)), hull)
	b.box(Vector3(1.25, 0.46, 0.1), Transform3D(Basis(), Vector3(0, 0.1, 1.45)), hull)
	b.box(Vector3(1.25, 0.46, 0.1), Transform3D(Basis(), Vector3(0, 0.1, -1.45)), hull)
	for z in [-0.7, 0.6]:
		b.box(Vector3(1.15, 0.07, 0.34), Transform3D(Basis(), Vector3(0, 0.18, z)), TIMBER.lightened(0.1))
	b.pipe(Vector3(-0.3, 0.26, -1.2), Vector3(0.35, 0.26, 1.2), 0.04, TIMBER, 5)
	_boat.add_child(b.instance("BoatMesh"))
	var seat := dir.rotated(Vector3.UP, 0.5) * (bank + 4.0)
	seat.y = _ground(seat.x, seat.z)
	_bench(seat, atan2(-dir.x, -dir.z) + 0.5)
	# Reeds and rocks round the edge, lilies on the water.
	for k in 26:
		var a := _rng.randf() * TAU
		var way := Vector3(cos(a), 0, sin(a))
		if way.dot(dir) > 0.9:
			continue
		var at := _shore(way, r)
		if k % 5 == 0:
			_boulder(at + way * 1.0, _rng.randf_range(0.5, 1.2), k % 2 == 0)
			continue
		for j in 5:
			var foot := at + Vector3(_rng.randf_range(-0.7, 0.7), -0.5, _rng.randf_range(-0.7, 0.7))
			var top := foot + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(1.4, 2.3), _rng.randf_range(-0.2, 0.2))
			_g.pipe(foot, top, 0.03, Color(0.42, 0.56, 0.24), 3)
			if j < 2:
				_g.pipe(top - Vector3(0, 0.3, 0), top + Vector3(0, 0.05, 0), 0.07, Color(0.40, 0.25, 0.14), 5)
	for k in 16:
		var a := _rng.randf() * TAU
		var d := r * _rng.randf_range(0.35, 0.8)
		var at := Vector3(cos(a) * d, 0.02, sin(a) * d)
		if _ground(at.x, at.z) > -0.3 or at.distance_to(_boat.position) < 3.5:
			continue
		_g.prism(9, 0.5, 0.48, 0.03, Transform3D(Basis(Vector3.UP, a), at), Color(0.30, 0.56, 0.28))
		if k % 3 == 0:
			_g.prism(6, 0.08, 0.22, 0.16, Transform3D(Basis(), at + Vector3(0.1, 0.03, 0)), Color(0.98, 0.78, 0.88))

## Where the water's edge is, going out from the middle along `way`.
func _shore(way: Vector3, r: float) -> Vector3:
	for k in range(int(r * 0.4), int(r * 1.9)):
		var p := way * float(k)
		if _ground(p.x, p.z) > 0.0:
			return Vector3(p.x, 0.0, p.z)
	return way * r

const CASCADE := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float speed = 1.0;

float hash2(vec2 p) {
	uvec2 q = uvec2(ivec2(floor(p + 0.5))) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	return float((n ^ (n >> 13u)) >> 8u) / 16777215.0;
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// UV: across the water in x, metres along it in y. COLOR.r: how steeply it
// falls there - glassy where it runs level, white where it drops.
void fragment() {
	float drop = COLOR.r;
	float t = TIME * mix(1.2, 6.0, drop) * speed;
	float streaks = noise2(vec2(UV.x * 9.0, (UV.y - t) * 0.55)) * 0.6
		+ noise2(vec2(UV.x * 21.0, (UV.y - t * 1.2) * 1.1)) * 0.4;
	float foam = smoothstep(mix(0.72, 0.12, drop), mix(0.95, 0.58, drop), streaks);
	vec3 water = mix(vec3(0.10, 0.42, 0.78), vec3(0.45, 0.72, 0.92), drop * 0.7);
	ALBEDO = mix(water, vec3(0.97, 0.99, 1.0), foam);
	ROUGHNESS = mix(0.15, 0.6, foam);
	float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(0.0, 0.12, 1.0 - UV.x);
	ALPHA = mix(0.80, 0.96, max(foam, drop)) * edge;
}
"""

## A waterfall: a spring up on the crag, a run to the lip, the fall itself
## laid down the rock as the rock lies, foam and mist at the foot, and the
## sound of it. The pool and the crag are the terrain's (Terrain._falls_at).
func _falls() -> void:
	var r := float(spec.radius)
	var a := float(spec.get("angle", 0.0))
	var out := Vector3(cos(a), 0, sin(a))          # the way the brook leaves
	var side := Vector3(-out.z, 0, out.x)
	var half := 4.2
	var cols := 8
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var rows: Array = []
	var s := r + 24.0
	var wet := 0
	# Down the rock and out over the pool till the bed is well under water.
	while s >= r * 0.2 and wet < 3:
		var row: Array[Vector3] = []
		var highest := -INF
		for c in cols + 1:
			var p := -out * s + side * lerpf(-half, half, float(c) / float(cols))
			# Clear of the rock either way along it, so none pokes through.
			var y := _ground(p.x, p.z)
			highest = maxf(highest, y)
			for dd in [-1.2, 1.2]:
				var q: Vector3 = p - out * float(dd)
				y = maxf(y, _ground(q.x, q.z) - 0.4)
			row.append(Vector3(p.x, maxf(y + 0.3, 0.03), p.z))
		rows.append(row)
		if highest < -0.25:
			wet += 1
		s -= 1.0
	var foot := s + 2.0
	var colors := PackedColorArray()
	var along := 0.0
	for k in rows.size() - 1:
		var top: Array[Vector3] = rows[k]
		var low: Array[Vector3] = rows[k + 1]
		var mid := cols / 2
		var length := top[mid].distance_to(low[mid])
		var steep := clampf((top[mid].y - low[mid].y) / maxf(0.1, length) * 1.4, 0.0, 1.0)
		for c in cols:
			var u0 := float(c) / float(cols)
			var u1 := float(c + 1) / float(cols)
			for v in [[top[c], u0, along], [top[c + 1], u1, along], [low[c + 1], u1, along + length],
					[top[c], u0, along], [low[c + 1], u1, along + length], [low[c], u0, along + length]]:
				verts.append(v[0])
				uvs.append(Vector2(v[1], v[2]))
				colors.append(Color(steep, 0, 0))
		along += length
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, verts.size(), 3):
		var n := (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i]).normalized()
		if n.y < 0.0:
			n = -n
		for j in 3:
			normals[i + j] = n
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var shader := Shader.new()
	shader.code = CASCADE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var water := MeshInstance3D.new()
	water.name = "Cascade"
	water.mesh = mesh
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# Rocks round the spring, beside the lip, and in the pool.
	for spot in [[r + 25.0, 0.0, 1.9], [r + 24.0, 3.6, 1.5], [r + 23.5, -3.6, 1.6], [r + 16.0, 5.6, 1.2], [r + 15.0, -5.5, 1.0],
			[foot + 0.5, 5.4, 1.5], [foot, -5.6, 1.3], [foot - 3.0, 3.9, 0.8], [foot - 2.5, -3.4, 0.9]]:
		var p: Vector3 = -out * float(spot[0]) + side * float(spot[1])
		p.y = maxf(_ground(p.x, p.z), -0.5)
		_boulder(p, float(spot[2]), _rng.randf() < 0.6)
	_mist(-out * (foot + 1.0) + Vector3(0, 0.3, 0), side)
	var seat := out * (r * 0.35) + side * (r + 5.0)
	seat.y = _ground(seat.x, seat.z)
	_bench(seat, atan2(-out.x - side.x, -out.z - side.z))
	_roar = Sfx.loop(&"falls")
	var roar := _roar
	roar.position = -out * foot + Vector3(0, 2.0, 0)
	roar.max_distance = 110.0
	roar.unit_size = 12.0
	roar.volume_db = Sfx.sfx_db() - 6.0
	add_child(roar)
	Settings.changed.connect(_on_setting)

func _on_setting(_key: StringName) -> void:
	_roar.volume_db = Sfx.sfx_db() - 6.0

func _mist(at: Vector3, side: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "Mist"
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0, 0.35)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh
	p.amount = 26
	p.lifetime = 2.2
	p.preprocess = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(absf(side.x) * 3.8 + 0.6, 0.2, absf(side.z) * 3.8 + 0.6)
	p.direction = Vector3.UP
	p.spread = 45.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -0.5, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.7))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.position = at
	p.visibility_range_end = 200.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
