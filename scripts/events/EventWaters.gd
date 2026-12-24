class_name EventWaters
extends RefCounted

## Rivers and lakes doing something else for a while: a ford under flood water,
## a gravel bar in a dry river, ice thick enough to drive on.

## True while somebody stands or drives within `r` of a point: the ice does
## not go from under them.
static func busy(scene: EventScene, p: Vector3, r: float) -> bool:
	for who in scene.world.players():
		if EventPlaces.flat(who.global_position, p) < r:
			return true
	for v in scene.world.vehicles():
		if EventPlaces.flat(v.global_position, p) < r:
			return true
	return false


class Flood extends EventScene:
	const RISE_FOR := 25.0
	const LONG := 75.0
	var _specs: Array[Dictionary] = []

	func choose(places: EventPlaces) -> bool:
		var s := places.river_spot(true)
		if s.is_empty() or not places.away(s.at, 60.0):
			return false
		# Not where it would come up over somebody's yard.
		if EventPlaces.flat(s.at, places.home()) < 110.0:
			return false
		d["half"] = snappedf(float(s.half), 0.1)
		return settle(s)

	func build() -> void:
		var along := Vector3(sin(float(e.yaw)), 0, cos(float(e.yaw))).cross(Vector3.UP)
		var mid := place()
		var up := mid.y
		var rise := num("rise", 1.5)
		# As wide as the land lets it be at that height.
		var across := along.cross(Vector3.UP)
		var half := float(d.half)
		while half < 34.0 and (t.height_at(mid.x + across.x * half, mid.z + across.z * half) < up + rise \
				or t.height_at(mid.x - across.x * half, mid.z - across.z * half) < up + rise):
			half += 1.5
		for s in [-1.0, 1.0]:
			var far: Vector3 = mid + along * s * LONG
			var spec := {"name": "%s %d" % [name, int(s)], "from": Vector2(mid.x, mid.z), "to": Vector2(far.x, far.z),
				"half": half + 2.0, "surface": up + rise, "end": up - 0.12, "lowered": rise + 0.2}
			_specs.append(spec)
			t.inland.append(spec)
			var sheet := InlandWater.new()
			sheet.setup(spec)
			sheet.top_level = true
			add_child(sheet)
		var g := Greeble.new()
		for s in [-1.0, 1.0]:
			var p := Transform3D(Basis(), Vector3(0, 0, s * (half + 5.0)))
			board(g, &"sign", on_ground(4.5, s * (half + 5.0), 0.0 if s > 0.0 else PI), "FORD CLOSED\nHIGH WATER", 2.4)
			EventProps.look_barrel(g, on_ground(p.origin.x - 2.0, p.origin.z), EventProps.RED)
		mesh(g)

	func level() -> float:
		var gone := num("seconds", 420.0) - float(e.left)
		return smoothstep(0.0, 1.0, minf(gone / RISE_FOR, float(e.left) / RISE_FOR))

	func show_tick(_delta: float) -> void:
		var rise := num("rise", 1.5)
		for spec in _specs:
			spec.lowered = (rise + 0.2) * (1.0 - level())

	func prompt(_key: StringName) -> String:
		return "The ford is closed until the river goes down"

	func _exit_tree() -> void:
		for spec in _specs:
			for i in range(t.inland.size() - 1, -1, -1):
				if is_same(t.inland[i], spec):
					t.inland.remove_at(i)
		_specs.clear()


class Drought extends EventScene:
	const WIDE := 11.0
	var _extra: float = 0.0

	func choose(places: EventPlaces) -> bool:
		var s := places.river_spot(false)
		if s.is_empty():
			return false
		d["half"] = snappedf(float(s.half), 0.1)
		return settle(s)

	func build() -> void:
		var half := float(d.half) + 7.0
		var rows: Array = []
		var n := int(half * 2.0 / 1.5)
		for iz in n + 1:
			var z := -half + half * 2.0 * float(iz) / float(n)
			var row := PackedVector3Array()
			for ix in 13:
				var u := float(ix) / 12.0 * 2.0 - 1.0
				var x := u * WIDE * (0.92 + 0.10 * sin(z * 0.45))
				var bank := ground(x, z)
				# The bar's back, dry, falling away into the water either side.
				var bar := 0.36 + 0.07 * sin(z * 0.6 + x) - 1.5 * smoothstep(0.55, 1.0, absf(u))
				var y := maxf(bar, bank + 0.03)
				if absf(z) > half - 2.5:
					# Its ends go down into the bank, with no step to climb.
					y = lerpf(y, bank - 0.08, (absf(z) - half + 2.5) / 2.5)
				row.append(Vector3(x, y, z))
			rows.append(row)
		solid(EventProps.heap_shape(rows))
		var mi := MeshInstance3D.new()
		mi.name = "Bar"
		mi.mesh = EventProps.look_heap(rows, Color.WHITE)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.60, 0.52, 0.42)
		mat.roughness = 0.95
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3.ONE * 0.35
		var noise := NoiseTexture2D.new()
		noise.seamless = true
		noise.width = 256
		noise.height = 256
		noise.noise = FastNoiseLite.new()
		(noise.noise as FastNoiseLite).frequency = 0.05
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.62, 0.60, 0.58))
		ramp.set_color(1, Color(1.12, 1.08, 1.02))
		noise.color_ramp = ramp
		mat.albedo_texture = noise
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		add_child(mi)
		var g := Greeble.new()
		g.greys = Greeble.Stuff.STONE
		for i in 90:
			var u := rng.randf_range(-1.0, 1.0)
			if absf(u) < 0.30:
				continue
			var z := rng.randf_range(-half + 3.0, half - 3.0)
			var x := u * WIDE * 0.92
			var y := maxf(ground(x, z), 0.36 - 1.5 * smoothstep(0.55, 1.0, absf(u)))
			g.dodecahedron(rng.randf_range(0.10, 0.42), EventProps.at(x, y, z, rng.randf() * TAU), Color(0.55, 0.52, 0.48).lightened(rng.randf_range(-0.14, 0.10)))
		# What the river left behind: a bleached trunk, a stranded boat.
		g.pipe(Vector3(WIDE * 0.62, 0.35, -3.0), Vector3(WIDE * 0.72, 0.5, 2.6), 0.24, Color(0.66, 0.60, 0.52), 8)
		g.pipe(Vector3(WIDE * 0.68, 0.45, 0.8), Vector3(WIDE * 0.5, 1.5, 1.6), 0.09, Color(0.66, 0.60, 0.52), 6)
		for s in [-1.0, 1.0]:
			board(g, &"sign", on_ground(6.5, s * (half + 2.0), 0.0 if s > 0.0 else PI), "RIVER LOW\nCROSS HERE", 2.4)
		mesh(g)

	func tick(delta: float) -> void:
		if float(e.left) < 2.0 and _extra < 90.0 and EventWaters.busy(self, place(), float(d.half) + 8.0):
			_extra += delta
			e.left = 2.0

	func prompt(_key: StringName) -> String:
		return "The river is low enough to drive over"


class Ice extends EventScene:
	const CELL := 4.0
	const LIFT := 0.26                  ## over the water: enough to be out of it
	var _extra: float = 0.0
	var _warned: bool = false

	func choose(places: EventPlaces) -> bool:
		for r: float in [num("radius", 85.0), 55.0, 34.0]:
			var s := places.lake_spot(r)
			if not s.is_empty():
				d["r"] = r
				return settle(s)
		return false

	func build() -> void:
		var r := float(d.r) + 14.0
		var n := int(ceil(r / CELL))
		var up := place().y
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var faces := PackedVector3Array()
		var noise := FastNoiseLite.new()
		noise.seed = int(e.n)
		noise.frequency = 0.045
		for iz in range(-n, n):
			for ix in range(-n, n):
				var c: Array[Vector3] = []
				var wet := false
				var same := true
				for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var p: Vector2 = (Vector2(ix, iz) + o) * CELL
					# Squares brought in to a round edge.
					if p.length() > r:
						p = p.normalized() * r
					c.append(Vector3(p.x, LIFT, p.y))
					var w := transform * Vector3(p.x, 0, p.y)
					if t.height_at(w.x, w.z) < up + LIFT:
						wet = true
					if absf(t.lake_level(w.x, w.z) - up) > 0.3 and t.water_depth(w.x, w.z) > 0.0:
						same = false
				if not wet or not same or c[0].distance_to(c[2]) < 0.3:
					continue
				for k in [0, 1, 2, 0, 2, 3]:
					var p := c[k]
					var frost := clampf(0.5 + noise.get_noise_2d(p.x, p.z) * 1.4, 0.0, 1.0)
					var edge := smoothstep(r * 0.86, r, Vector2(p.x, p.z).length())
					st.set_normal(Vector3.UP)
					st.set_color(Color(0.52, 0.72, 0.83).lerp(Color(0.95, 0.98, 1.0), maxf(frost * 0.85, edge)))
					st.add_vertex(p)
					faces.append(p)
		if faces.is_empty():
			return
		var mi := MeshInstance3D.new()
		mi.name = "Ice"
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.16
		mat.metallic_specular = 0.75
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		add_child(mi)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		solid(shape)
		var pm := PhysicsMaterial.new()
		pm.friction = 0.35
		_body.physics_material_override = pm
		# Cracks, and slabs pushed up along the shore.
		var g := Greeble.new()
		for k in 16:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * r * sqrt(rng.randf()) * 0.75
			for i in 6:
				a += rng.randf_range(-0.6, 0.6)
				var q := p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.0, 6.0)
				if ground(q.x, q.z) > -0.2 or ground(p.x, p.z) > -0.2 or q.length() > r - 2.0:
					break
				var mid := (p + q) * 0.5 + Vector3(0, LIFT + 0.012, 0)
				g.box(Vector3(0.07, 0.012, p.distance_to(q)), Transform3D(Basis(Vector3.UP, atan2(q.x - p.x, q.z - p.z)), mid), Color(0.93, 0.98, 1.0))
				p = q
		for k in 46:
			var a := TAU * float(k) / 46.0 + rng.randf_range(-0.05, 0.05)
			var far := 3.0
			while far < r and ground(cos(a) * far, sin(a) * far) < LIFT:
				far += 1.0
			if far >= r:
				continue
			g.box(Vector3(rng.randf_range(0.8, 2.2), 0.16, rng.randf_range(0.6, 1.5)), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), a, rng.randf_range(-0.4, 0.4))), Vector3(cos(a) * far, LIFT + 0.12, sin(a) * far)), Color(0.84, 0.93, 0.98))
		if not g.is_empty():
			mesh(g)

	func zones() -> Array[Dictionary]:
		var p := place()
		return [{"at": Vector2(p.x, p.z), "radius": float(d.r) + 10.0, "grip": 0.5, "ease": 1.0}]

	func tick(delta: float) -> void:
		if not _warned and float(e.left) < 60.0:
			_warned = true
			events.tell_all("The ice on the lake is starting to crack")
			Sfx.play(&"crack", place(), 2.0, 0.6)
		if float(e.left) < 2.0 and _extra < 120.0 and EventWaters.busy(self, place(), float(d.r) + 14.0):
			_extra += delta
			e.left = 2.0
