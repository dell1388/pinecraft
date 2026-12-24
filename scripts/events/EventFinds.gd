class_name EventFinds
extends RefCounted

## Things that turn up: a burnt grove, a meteor, an old mine, a giant tree, a
## wreck, gold in the river. What there is to take is real trees, ore and loose
## timber, and there is only so much of it.

## A find with so many trees or rocks in it: `d.n` is how many are left.
class Stock extends EventScene:
	var _count_in: float = 1.0

	func total() -> int:
		return int(num("count", 8.0))

	func remaining() -> int:
		return int(d.get("n", total()))

	func share() -> float:
		return 1.0 - float(remaining()) / float(maxi(1, total()))

	func count_down(delta: float) -> void:
		_count_in -= delta
		if _count_in > 0.0:
			return
		_count_in = 1.0
		var n := standing()
		if n == remaining():
			return
		d["n"] = n
		if n == 0:
			all_gone()
		events.touch(self)

	func all_gone() -> void:
		events.tell_all("%s: that was the last of it" % def.name)
		over = true

	func tick(delta: float) -> void:
		count_down(delta)

	func ore_kinds() -> Array:
		var out: Array = []
		for id: String in def.ore:
			out.append({"item": StringName(id), "volume": def.volume, "embed": [0.12, 0.3]})
		return out


class Fire extends Stock:
	const BURNS := 0.3                  ## of its time, then it only smokes
	var _flames: Array[Node3D] = []
	var _burning: bool = true

	func total() -> int:
		return maxi(1, (d.get("trees", []) as Array).size())

	func choose(places: EventPlaces) -> bool:
		var all := world.census()
		var home := places.home()
		var r := num("radius", 30.0)
		for i in 200:
			var c: Dictionary = all[rng.randi() % all.size()] if not all.is_empty() else {}
			if c.is_empty() or String(c.species) == "":
				continue
			var p: Vector3 = c.pos
			var far := EventPlaces.flat(p, home)
			if far < num("near", 140.0) or far > num("far", 900.0) or not EventPlaces._in(def.biomes, t.biome_at(p.x, p.z)) \
					or not places.open(p, r) or not places.away(p, 45.0):
				continue
			var trees: Array = []
			for o in all:
				if String(o.species) != "" and trees.size() < int(def.count) and EventPlaces.flat(o.pos, p) < r:
					trees.append(arr(o.pos))
			if trees.size() < 7:
				continue
			d["trees"] = trees
			return settle({"at": t.place(p)})
		return false

	func begin() -> void:
		clear_ground(place(), num("radius", 30.0) + 1.0)
		var snag := species("Dead Snag")
		var kinds: Array = []
		for tall in [[5.0, 7.5], [3.2, 5.0], [6.5, 9.0]]:
			var k: Dictionary = snag.duplicate(true)
			k.merge({"name": "Charred Snag", "item": &"wood_charred", "bark": EventProps.CHAR.lightened(0.03), "height": tall, "radius": [0.24, 0.40], "work": 380.0}, true)
			kinds.append(k)
		var pts: Array = []
		for p: Array in (d.trees as Array).slice(0, remaining()):
			pts.append(t.place(vec(p)))
		grow(kinds, pts, true)

	func build() -> void:
		var g := Greeble.new()
		var r := num("radius", 30.0)
		# Burnt ground, ash and embers round the foot of each.
		for p: Array in d.trees:
			var at := to_local(vec(p))
			for k in 7:
				var a := rng.randf() * TAU
				var far := rng.randf_range(0.6, 3.6)
				var q := on_ground(at.x + cos(a) * far, at.z + sin(a) * far, a)
				if k % 3 == 0:
					g.pipe(q.origin + Vector3(0, 0.06, 0), q * Vector3(0, 0.12, rng.randf_range(0.7, 1.9)), 0.07, EventProps.CHAR, 6)
				else:
					g.dodecahedron(rng.randf_range(0.07, 0.16), q, Color(1.0, 0.40, 0.10) if k % 2 == 0 else EventProps.CHAR, k % 2 == 0)
		mesh(g)
		_scorch(r)
		_burning = not d.has("out")
		if _burning:
			for k in mini(9, d.trees.size()):
				_flames.append(_flame(to_local(vec(d.trees[k])), k))
			changed()
		var smoke := plume(Vector3(0, 5.0, 0), Color(0.24, 0.22, 0.21, 0.62), 60, 13.0, 7.0, 9.0, r * 0.4)
		smoke.name = "Smoke"

	func _scorch(r: float) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var step := 3.0
		var n := int(ceil(r * 1.15 / step))
		for iz in range(-n, n):
			for ix in range(-n, n):
				for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var x := float(ix + int(c[0])) * step
					var z := float(iz + int(c[1])) * step
					var k := Vector2(x, z).length() / r + 0.13 * sin(x * 0.33) * cos(z * 0.41)
					st.set_normal(Vector3.UP)
					st.set_color(Color(0.10, 0.085, 0.075, 0.86 * (1.0 - smoothstep(0.65, 1.05, k))))
					st.add_vertex(Vector3(x, ground(x, z) + 0.06, z))
		var mi := MeshInstance3D.new()
		mi.name = "Scorched"
		mi.mesh = st.commit()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	## Beaten out one by one with [E] while it still burns: `d.beaten`.
	func prompt(key: StringName) -> String:
		return "Burning. [E] beat it out   %d of %d done" % [(d.get("beaten", []) as Array).size(), mini(9, d.trees.size())]

	func use(key: StringName, player: Player, _post: EventPost) -> String:
		var k := int(String(key).trim_prefix("fire"))
		# Out of a save, whole numbers come back as fractions.
		var whole := func(j: Variant) -> int: return int(j)
		var beaten: Array = (d.get("beaten", []) as Array).map(whole)
		var was: Array = (d.get("hits", []) as Array).map(whole)
		if d.has("out") or beaten.has(k):
			return ""
		player.act(&"use")
		Sfx.play(&"step", player.global_position)
		was.append(k)
		d["hits"] = was
		if was.count(k) < int(num("beats", 4.0)):
			return ""
		d["hits"] = was.filter(func(j: Variant) -> bool: return int(j) != k)
		beaten.append(k)
		d["beaten"] = beaten
		if beaten.size() >= mini(9, d.trees.size()):
			d["out"] = true
			events.pay(int(num("reward", 0.0)), "You put the fire out")
		events.touch(self)
		return "that one is out"

	func _flame(at: Vector3, k: int) -> Node3D:
		var holder := Node3D.new()
		holder.position = at
		add_child(holder)
		var fire := plume(Vector3(0, 0.7, 0), Color(1.0, 0.52, 0.12, 0.85), 26, 2.3, 4.2, 1.1, 1.0)
		var hot := Gradient.new()
		hot.set_color(0, Color(1.0, 0.90, 0.45, 0.0))
		hot.add_point(0.12, Color(1.0, 0.80, 0.30, 0.9))
		hot.add_point(0.5, Color(1.0, 0.42, 0.08, 0.75))
		hot.set_color(hot.get_point_count() - 1, Color(0.35, 0.10, 0.05, 0.0))
		fire.color_ramp = hot
		var thin := Curve.new()
		thin.add_point(Vector2(0, 1.0))
		thin.add_point(Vector2(1, 0.2))
		fire.scale_amount_curve = thin
		fire.reparent(holder, false)
		glow(Vector3(0, 2.0, 0), Color(1.0, 0.52, 0.18), 15.0, 3.0).reparent(holder, false)
		var hot_spot := post(StringName("fire%d" % k), Transform3D(), Vector3(1.8, 2.2, 1.8))
		hot_spot.collision_layer = Layers.MACHINE
		hot_spot.reparent(holder, false)
		return holder

	func tick(delta: float) -> void:
		super.tick(delta)
		if not d.has("out") and num("seconds", 900.0) - float(e.left) > num("seconds", 900.0) * BURNS:
			d["out"] = true
			events.touch(self)

	func changed() -> void:
		for k: Variant in d.get("beaten", []):
			if int(k) < _flames.size() and is_instance_valid(_flames[int(k)]):
				_flames[int(k)].visible = false
				for part in _flames[int(k)].get_children():
					if part is EventPost:
						(part as EventPost).collision_layer = 0
		if _burning and d.has("out"):
			_burning = false
			for f in _flames:
				if is_instance_valid(f):
					f.queue_free()
			_flames.clear()
			var smoke := get_node_or_null("Smoke") as CPUParticles3D
			if smoke != null:
				smoke.scale_amount_min *= 0.5
				smoke.scale_amount_max *= 0.5

	func show_tick(_delta: float) -> void:
		for i in _flames.size():
			var l := _flames[i].get_child(1) as OmniLight3D
			if l != null:
				l.light_energy = 2.6 + 0.9 * sin(Time.get_ticks_msec() * 0.011 + float(i) * 2.0) * sin(Time.get_ticks_msec() * 0.017 + float(i))

	func zones() -> Array[Dictionary]:
		var p := place()
		return [{"at": Vector2(p.x, p.z), "radius": num("radius", 30.0) + 8.0, "climate": 0.35 if d.has("out") else 1.1}]

	func line() -> String:
		return "%s %d trees left." % ["The fire is out. The burnt wood sells cheap, but it stands ready to cut." if d.has("out") else "A grove is burning, and it is hot in there: eat something cold first, then beat the flames out with [E].", remaining()]


## An old mine opened up again, or a tunnel an earthquake broke into.
class Mine extends Stock:
	const DEEP := 11.0
	var _floor: float = 0.0

	func fresh() -> bool:
		return String(def.look) == "quake"

	func choose(places: EventPlaces) -> bool:
		return settle(places.open_spot(def.biomes, num("near", 180.0), num("far", 1500.0), 12.0, Vector3.INF, 0.10))

	func rock() -> Color:
		match t.biome_at(place().x, place().z):
			Terrain.Biome.DESERT: return Color(0.62, 0.40, 0.27)
			Terrain.Biome.SNOW, Terrain.Biome.ICE: return Color(0.50, 0.54, 0.60)
		return Color(0.42, 0.40, 0.38)

	func build() -> void:
		_floor = ground(0, 0)
		for z in [-11.0, -8.0, -5.0, -2.0, 1.0]:
			for x in [-2.2, 0.0, 2.2]:
				_floor = maxf(_floor, ground(x, z))
		_floor += 0.06
		var g := Greeble.new()
		var x := Transform3D(Basis(), Vector3(0, _floor, 0))
		for s: Array in EventProps.look_adit(g, x, rng, rock(), fresh(), DEEP):
			solid_box(s[0], s[1])
		# Its floor, carried out and down to the ground in front.
		var rows: Array = []
		for z in [-DEEP, -6.0, -2.0, 1.0, 3.0, 5.0, 7.0, 9.0]:
			var row := PackedVector3Array()
			for k in 5:
				var w: float = (float(k) / 4.0 * 2.0 - 1.0) * (2.4 if z < 1.5 else 2.4 + (z - 1.0) * 0.35)
				row.append(Vector3(w, lerpf(_floor, ground(w, z) - 0.05, smoothstep(1.0, 9.0, z)), z))
			rows.append(row)
		solid(EventProps.heap_shape(rows))
		var mi := MeshInstance3D.new()
		mi.name = "Floor"
		mi.mesh = EventProps.look_heap(rows, Color.WHITE)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = rock().darkened(0.25)
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		add_child(mi)
		board(g, &"sign", on_ground(5.8, 5.0, -0.3), "TUNNEL OPEN\nMIND YOUR HEAD" if fresh() else "OLD MINE\nONE VEIN LEFT", 2.6)
		if not fresh():
			EventProps.look_crate(g, on_ground(-5.2, 4.2, 0.4), 0.9)
			EventProps.look_barrel(g, on_ground(-6.1, 3.4))
			g.pipe(on_ground(-4.6, 5.4).origin + Vector3(0, 0.08, 0), on_ground(-6.4, 6.0).origin + Vector3(0, 0.08, 0), 0.12, EventProps.TIMBER, 7)
			person(NpcFigure.Role.MINER, on_ground(-3.9, 3.2, 0.5))
		mesh(g)
		for z in [-2.5, -8.0]:
			glow(Vector3(0, _floor + 2.9, z), Color(1.0, 0.74, 0.42), 9.0, 1.7)
		if fresh():
			plume(Vector3(0, _floor + 0.6, 1.5), Color(0.55, 0.50, 0.44, 0.30), 18, 4.0, 1.2, 6.0, 2.0)
		Nameplate.landmark(self, String(def.name).to_upper(), 9.5, Color(0.98, 0.84, 0.52))

	func begin() -> void:
		clear_ground(place() - transform.basis.z * 4.0, 13.0)
		var pts: Array = []
		for i in total():
			var side := -1.0 if i % 2 == 0 else 1.0
			var z := -9.6 + 1.35 * float(i / 2) if i < total() - 2 else -10.0 + 0.5 * float(i % 2)
			var x := side * 1.55 if i < total() - 2 else side * 0.5
			pts.append(transform * Vector3(x, _floor, z))
		# The middle of the end wall goes last, so a part-worked vein is what is deepest.
		grow(ore_kinds(), pts.slice(0, remaining()), false)
		if def.has("shake") and float(e.left) > num("seconds", 1.0) - 2.0:
			events.sky.shake = 1.0

	func changed() -> void:
		if def.has("shake") and events.mirror and float(e.left) > num("seconds", 1.0) - 3.0:
			events.sky.shake = 1.0
		if def.has("shake") and float(e.left) > num("seconds", 1.0) - 2.0:
			Sfx.play(&"boom", null, 0.0, 0.4)

	func line() -> String:
		return "%s %d of %d pieces left." % [super.line(), remaining(), total()]


class Meteor extends Stock:
	const FALLS_FOR := 3.4
	var _ball: Node3D
	var _landed: bool = true

	func choose(places: EventPlaces) -> bool:
		return settle(places.open_spot(def.biomes, num("near", 220.0), num("far", 1300.0), num("radius", 15.0), Vector3.INF, 0.16))

	func build() -> void:
		var r := num("radius", 15.0) * 0.62
		var earth := Color(0.44, 0.34, 0.24)
		match t.biome_at(place().x, place().z):
			Terrain.Biome.DESERT: earth = Color(0.70, 0.50, 0.32)
			Terrain.Biome.SNOW: earth = Color(0.60, 0.60, 0.62)
			Terrain.Biome.MOUNTAIN: earth = Color(0.45, 0.43, 0.41)
		var g := Greeble.new()
		EventProps.look_crater(g, r, rng, earth, ground)
		EventProps.look_meteor(g, on_ground(0, 0), 1.7)
		mesh(g, "Crater")
		var rock := SphereShape3D.new()
		rock.radius = 1.9
		solid(rock, on_ground(0, 0, 0, 0.6))
		glow(on_ground(0, 0, 0, 2.4).origin, Color(1.0, 0.45, 0.16), 14.0, 2.6)
		plume(on_ground(0, 0, 0, 1.4).origin, Color(0.30, 0.27, 0.26, 0.5), 30, 3.4, 3.2, 7.0, 1.2)
		Nameplate.landmark(self, "METEOR STRIKE", 11.0, Color(1.0, 0.72, 0.42))
		if float(e.left) > num("seconds", 2400.0) - 2.0:
			_landed = false
			_ball = Node3D.new()
			add_child(_ball)
			var b := Greeble.new()
			b.dodecahedron(3.2, Transform3D(), Color(1.0, 0.62, 0.22), true)
			_ball.add_child(b.instance("Fireball", false))
			var tail := plume(Vector3.ZERO, Color(1.0, 0.56, 0.20, 0.8), 70, 8.0, 0.4, 1.3, 1.4)
			tail.local_coords = false
			tail.reparent(_ball, false)
			for c in get_children():
				if c != _ball and c is Node3D:
					(c as Node3D).visible = false

	func show_tick(_delta: float) -> void:
		if _landed:
			return
		var u := (num("seconds", 2400.0) - float(e.left)) / FALLS_FOR
		if u < 1.0:
			_ball.position = Vector3(170, 330, -120) * (1.0 - u)
			return
		_landed = true
		_ball.queue_free()
		for c in get_children():
			if c is Node3D:
				(c as Node3D).visible = true
		events.sky.flash = 1.0
		var near := world.player.global_position.distance_to(place()) if world.player != null else 999.0
		events.sky.shake = clampf(1.1 - near / 700.0, 0.15, 1.0)
		Sfx.play(&"boom", null, lerpf(4.0, -14.0, clampf(near / 900.0, 0.0, 1.0)), 0.5)

	func begin() -> void:
		var r := num("radius", 15.0) * 0.62
		clear_ground(place(), num("radius", 15.0) + 2.0)
		var pts: Array = []
		for i in remaining():
			var a := TAU * float(i) / float(total()) + 0.3
			pts.append(t.place(place() + Vector3(cos(a), 0, sin(a)) * r * (0.42 if i % 2 == 0 else 0.62), 0.05))
		grow(ore_kinds(), pts, false)

	func line() -> String:
		return "%s %d of %d pieces left." % [super.line(), remaining(), total()]


class Ancient extends Stock:
	func total() -> int:
		return 1

	func choose(places: EventPlaces) -> bool:
		return settle(places.open_spot(def.biomes, num("near", 220.0), num("far", 1400.0), 13.0, Vector3.INF, 0.25))

	func begin() -> void:
		clear_ground(place(), num("radius", 16.0))
		if remaining() <= 0:
			return
		# A redwood grown on for a thousand years: the same tree, half as big again.
		var giant := species("Redwood")
		var k := lerpf(0.75, 1.0, inverse_lerp(SOLO, 1.0, effort()))
		giant.merge({"radius": [1.42 * k, 1.55 * k], "height": [27.0 * k, 30.0 * k], "taper": 0.42, "branches": [9, 11], "foliage": 9.0, "crown": [8.5, 0.42], "min": 1}, true)
		grow([giant], [place()], true)

	func build() -> void:
		var g := Greeble.new()
		g.greys = Greeble.Stuff.STONE
		# Roots standing out of the ground round it, moss stones between them.
		for k in 9:
			var a := TAU * float(k) / 9.0 + rng.randf_range(-0.15, 0.15)
			var last := on_ground(cos(a) * 1.0, sin(a) * 1.0, 0, 1.5).origin
			var width := 0.5
			for s in range(1, 6):
				var far := 1.0 + float(s) * rng.randf_range(0.75, 1.0)
				a += rng.randf_range(-0.14, 0.14)
				var p := on_ground(cos(a) * far, sin(a) * far, 0, lerpf(0.95, -0.12, float(s) / 5.0) * (0.55 if s > 2 else 0.8)).origin
				g.pipe(last, p, width, Color(0.40, 0.22, 0.15), 8)
				width *= 0.76
				last = p
			var q := a + 0.33
			g.dodecahedron(rng.randf_range(0.3, 0.75), on_ground(cos(q) * 5.6, sin(q) * 5.6, q), Color(0.36, 0.42, 0.26))
		board(g, &"sign", on_ground(4.2, 9.5), "THE ANCIENT\nbring a crane", 2.6)
		mesh(g)
		Nameplate.landmark(self, "ANCIENT TREE", 36.0, Color(0.80, 0.92, 0.62))

	func all_gone() -> void:
		# It is down. The wood is there for as long as the event would have been.
		d["down"] = true
		events.pay(int(num("reward", 0.0)), "The ancient tree is down. Now to get it home")

	func tick(delta: float) -> void:
		if not d.has("down"):
			super.tick(delta)

	func line() -> String:
		return "The ancient tree is down. Cut it up, or lift it out with a crane." if d.has("down") else super.line()


class Wreck extends EventScene:
	func choose(places: EventPlaces) -> bool:
		return settle(places.shore_spot(120.0, 2200.0, 13.0, 30.0, 1.4))

	func begin() -> void:
		clear_ground(place(), 15.0)
		if d.has("spilled"):
			return
		d["spilled"] = true
		var kinds := [&"lumber_oak", &"lumber_mahogany", &"wood_oak", &"lumber_redwood", &"lumber_oak", &"crate"]
		for i in int(def.count):
			var p := Vector3.ZERO
			for k in 12:
				p = place() + transform.basis * Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-13, 0.5))
				if t.water_depth(p.x, p.z) <= 0.05 and absf((transform.affine_inverse() * p).x) > 3.5:
					break
			var id: StringName = kinds[i % kinds.size()]
			var dims := {}
			var lie := Basis(Vector3.UP, rng.randf() * TAU)
			if String(id).begins_with("lumber"):
				dims = Solid.box(Vector3(rng.randf_range(0.22, 0.34), rng.randf_range(2.2, 3.6), 0.12))
				lie = lie * Basis(Vector3.RIGHT, PI * 0.5)
			elif id != &"crate":
				dims = Solid.cylinder(0.24, 0.2, rng.randf_range(3.0, 4.6))
				lie = lie * Basis(Vector3.RIGHT, PI * 0.5)
			world.manager.spawn(id, Transform3D(lie, t.place(p, 0.7)), 0, Vector3.ZERO, dims)

	func build() -> void:
		var g := Greeble.new()
		# Broadside to the sea, her keel in the sand at the water's edge.
		var x := on_ground(0, -2.0, PI * 0.5 + 0.25)
		EventProps.look_wreck(g, x, rng)
		solid_box(Vector3(5.0, 3.6, 15.0), x * Transform3D(Basis(Vector3.BACK, 0.42), Vector3(0.6, 1.0, 1.0)))
		for k in 5:
			EventProps.look_barrel(g, on_ground(-7.0 + 3.6 * float(k) + rng.randf_range(-1, 1), -8.0 + rng.randf_range(-2, 2), rng.randf()) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 if k % 2 == 0 else 0.0), Vector3(0, 0.3 if k % 2 == 0 else 0.0, 0)))
		mesh(g, "Wreck")
		Nameplate.landmark(self, "SHIPWRECK", 9.0, Color(0.98, 0.84, 0.52))


## Gold in the river: small nuggets along both banks, a camp of prospectors,
## and their cars on the nearest road.
class Rush extends Stock:
	const PACE := 12.5
	const GAP := 9.0
	var _cars: Array = []               ## [node, along, way, speed]
	var _road: Array = []
	var _long: float = 0.0

	func choose(places: EventPlaces) -> bool:
		var s := places.river_spot(rng.randf() < 0.5)
		if s.is_empty() or EventPlaces.flat(s.at, places.home()) < 90.0:
			return false
		d["half"] = snappedf(float(s.half), 0.1)
		if not settle(s):
			return false
		var pts: Array = []
		for i in 80:
			if pts.size() >= int(def.count):
				break
			var side := -1.0 if i % 2 == 0 else 1.0
			var p := transform_of() * Vector3(rng.randf_range(-24, 24), 0, side * (float(d.half) + rng.randf_range(-1.5, 2.5)))
			if t.water_depth(p.x, p.z) < 0.5 and t.height_at(p.x, p.z) < place().y + 2.5:
				pts.append(arr(t.place(p)))
		d["spots"] = pts
		return pts.size() >= 5

	func transform_of() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, float(e.yaw)), place())

	func total() -> int:
		return (d.get("spots", []) as Array).size()

	func begin() -> void:
		var pts: Array = []
		for p: Array in (d.spots as Array).slice(0, remaining()):
			pts.append(vec(p))
		grow(ore_kinds(), pts, false)

	func build() -> void:
		var g := Greeble.new()
		var bank := float(d.half)
		for s in [-1.0, 1.0]:
			var out: float = s * (bank + 9.0)
			for k in 2:
				var x := -9.0 + 17.0 * float(k)
				if ground(x, out) < 4.0 and ground(x, out) > 0.2 and not _on_road(x, out):
					EventProps.look_tent(g, on_ground(x, out, PI if s > 0.0 else 0.0), Vector3(3.2, 2.2, 3.6), [EventProps.CANVAS, Color(0.55, 0.60, 0.44), Color(0.72, 0.55, 0.40), EventProps.CANVAS][k + (2 if s > 0.0 else 0)])
			# A sluice running down to the water, gravel heaped at its head.
			var top := on_ground(-1.0 * s, s * (bank + 4.6), 0, 1.25).origin
			var low := on_ground(-1.0 * s, s * (bank - 0.4), 0, 0.45).origin
			var way := (low - top)
			var b := Basis(Vector3.RIGHT, way.normalized().cross(Vector3.RIGHT).normalized(), -way.normalized())
			var mid := (top + low) * 0.5
			g.box(Vector3(0.7, 0.06, way.length()), Transform3D(b, mid), EventProps.PALE)
			for q in [-0.36, 0.36]:
				g.box(Vector3(0.06, 0.3, way.length()), Transform3D(b, mid + Vector3(q, 0.12, 0)), EventProps.TIMBER)
			for i in 6:
				g.box(Vector3(0.66, 0.08, 0.05), Transform3D(b, top.lerp(low, (float(i) + 0.5) / 6.0) + Vector3(0, 0.06, 0)), EventProps.TIMBER_DARK)
			for u in [0.08, 0.6]:
				var p := top.lerp(low, u)
				for q in [-0.4, 0.4]:
					g.pipe(Vector3(p.x + q, ground(p.x + q, p.z) - 0.2, p.z), p + Vector3(q, 0, 0), 0.05, EventProps.TIMBER_DARK, 6)
			for i in 12:
				g.dodecahedron(rng.randf_range(0.12, 0.3), on_ground(-1.0 * s + rng.randf_range(-1.3, 1.3), s * (bank + 5.6 + rng.randf_range(-0.6, 0.8)), rng.randf() * TAU, 0.05), Color(0.58, 0.50, 0.38))
			EventProps.look_barrel(g, on_ground(2.2, s * (bank + 5.0)))
			person(NpcFigure.Role.MINER, on_ground(1.0 - s, s * (bank + 1.6), PI if s > 0.0 else 0.0))
			person(NpcFigure.Role.HELPER, on_ground(5.5, s * (bank + 5.4), PI if s > 0.0 else 0.0))
		EventProps.look_fire(g, on_ground(-3.5, bank + 8.0))
		mesh(g)
		Nameplate.landmark(self, "GOLD RUSH", 9.0, Color(1.0, 0.84, 0.36))
		_traffic()

	func _on_road(x: float, z: float) -> bool:
		var w := transform * Vector3(x, 0, z)
		return t.is_road(w.x, w.z)

	# Cars going up and down the nearest long road. Each machine runs its own:
	# they give way to whatever is in front of them and nothing hangs on them.
	func _traffic() -> void:
		var best := INF
		for road: Dictionary in t.road_paths:
			if String(road.style) in ["ice", "track"] or road.has("race"):
				continue
			var path: Array = road.path
			var long := t._path_length(path)
			if long < 260.0:
				continue
			for p: Vector3 in path:
				var far := EventPlaces.flat(p, place())
				if far < best:
					best = far
					_road = path
					_long = long
		if _road.is_empty():
			return
		var paint := [Color(0.62, 0.20, 0.15), Color(0.24, 0.42, 0.44), Color(0.78, 0.66, 0.42), Color(0.35, 0.42, 0.26), Color(0.70, 0.42, 0.18), Color(0.30, 0.34, 0.50)]
		var reach := minf(_long - 40.0, 900.0)
		var mid := 0.0
		var closest := INF
		var along := 0.0
		while along < _long:
			var far := EventPlaces.flat(t._point_along(_road, along), place())
			if far < closest:
				closest = far
				mid = along
			along += 20.0
		var from := clampf(mid - reach * 0.5, 20.0, _long - 20.0 - reach)
		for k in int(def.cars):
			var car := AnimatableBody3D.new()
			car.name = "Car%d" % k
			car.sync_to_physics = false
			car.top_level = true
			car.collision_layer = Layers.WORLD
			car.collision_mask = 0
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.75, 1.2, 4.3)
			cs.shape = box
			cs.position.y = 0.85
			car.add_child(cs)
			var g := Greeble.new()
			EventProps.look_car(g, paint[k % paint.size()])
			car.add_child(g.instance("Car"))
			add_child(car)
			_cars.append([car, from + reach * (float(k) + 0.5) / float(def.cars), 1.0 if k % 2 == 0 else -1.0, 0.0, from, from + reach])
			_drive(_cars[k], 0.0)

	func show_tick(delta: float) -> void:
		for c: Array in _cars:
			_drive(c, minf(delta, 0.1))

	func _drive(c: Array, delta: float) -> void:
		var car: AnimatableBody3D = c[0]
		var ahead := car.global_transform.basis.z
		var want := PACE
		var things: Array = []
		things.append_array(world.players())
		things.append_array(world.vehicles())
		for o: Array in _cars:
			things.append(o[0])
		for thing: Node3D in things:
			if thing == car:
				continue
			var to := thing.global_position - car.global_position
			var front := to.dot(ahead)
			var room := GAP if thing is Hauler or thing is AnimatableBody3D else 6.0
			if front > 0.5 and front < room + float(c[3]) * 1.1 and absf(to.dot(car.global_transform.basis.x)) < (2.6 if thing is Hauler else 1.9) and absf(to.y) < 4.0:
				want = 0.0
		c[3] = move_toward(float(c[3]), want, delta * (14.0 if want < float(c[3]) else 4.0))
		c[1] = float(c[1]) + float(c[3]) * float(c[2]) * delta
		# At the end of its stretch it turns round and goes back.
		if float(c[1]) > float(c[5]) or float(c[1]) < float(c[4]):
			c[1] = clampf(float(c[1]), float(c[4]), float(c[5]))
			c[2] = -float(c[2])
		var p := t._point_along(_road, float(c[1]))
		var q := t._point_along(_road, clampf(float(c[1]) + 4.0 * float(c[2]), 1.0, _long - 1.0))
		var dir := Vector3(q.x - p.x, 0, q.z - p.z)
		if dir.length() < 0.1:
			return
		dir = dir.normalized()
		var at := p + Vector3.UP.cross(dir) * -2.6
		at.y = _road_y(at)
		var nose := at + dir * 1.6
		var rise := _road_y(nose) - at.y
		var f := (dir * 1.6 + Vector3(0, rise, 0)).normalized()
		var right := Vector3.UP.cross(f).normalized()
		var goal := Basis(right, f.cross(right), f)
		car.global_transform = Transform3D(goal if delta <= 0.0 else car.global_transform.basis.orthonormalized().slerp(goal, minf(1.0, delta * 6.0)), at)

	func _road_y(p: Vector3) -> float:
		for b in world.bridges:
			if b.visible and b.over_deck(p):
				var long := EventPlaces.flat(b.from_point, b.to_point)
				return b.deck_height(clampf(EventPlaces.flat(b.from_point, p) / long, 0.0, 1.0))
		return maxf(t.height_at(p.x, p.z), t.lake_level(p.x, p.z)) + 0.03

	func line() -> String:
		return "%s %d of %d nuggets left." % [super.line(), remaining(), total()]
