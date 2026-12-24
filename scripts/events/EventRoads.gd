class_name EventRoads
extends EventScene

## Something across a road. Snow is driven or dug out, rocks are broken up or
## dragged off, fallen trees are cut and hauled, and mud wants planks laid.
## `d.spots` is every place blocked: {p, yaw, left}, `left` going from 1 to 0.

const HAND := 0.07                      ## of a drift, a shovelful at a time
const PLOW := 0.16                      ## a second, for a ten tonne truck
const ROAD := 13.0

var _heaps: Array = []                  ## [Node3D, drawn at] a spot
var _items: Array = []                  ## a spot's logs
var _rocks: Array = []                  ## a spot's rocks
var _count: Array = []
var _poll: float = 0.0
var _posts: Array = []

func block() -> String:
	return String(def.block)

func choose(places: EventPlaces) -> bool:
	var spots: Array = []
	for i in int(def.spots):
		var s := places.road_spot(def.biomes, num("near", 120.0), num("far", 5000.0), WorldEvents.CLEAR, def.has("steep"))
		if s.is_empty():
			continue
		places.taken.append({"at": s.at, "r": 60.0})
		spots.append({"p": arr(s.at), "yaw": snappedf(s.yaw, 0.001), "left": 1.0})
	if spots.is_empty():
		return false
	d["spots"] = spots
	e["at"] = spots[0].p
	return true

func spots() -> Array:
	return d.get("spots", [])

func left() -> int:
	var n := 0
	for s: Dictionary in spots():
		if float(s.left) > 0.0:
			n += 1
	return n

func frame(k: int) -> Transform3D:
	var s: Dictionary = spots()[k]
	return Transform3D(Basis(Vector3.UP, float(s.yaw)), vec(s.p))

func build() -> void:
	# Several places: this node stays at the middle of the map.
	transform = Transform3D()
	for k in spots().size():
		_heaps.append([null, -1.0])
		_items.append([])
		_rocks.append(null)
		_count.append(0)
		_posts.append(null)
		if block() == "mud":
			var x := frame(k)
			var g := Greeble.new()
			var holder := Node3D.new()
			holder.transform = x
			add_child(holder)
			var at := _verge(k)
			var labels := board(g, StringName("mud%d" % k), at, "ROAD SUNK\nplanks wanted")
			_posts[k] = labels
			EventProps.look_stakes(g, _verge(k, 5.5), 2.2)
			mesh(g, "Notice")

## Beside the road at a spot, facing it.
func _verge(k: int, along: float = 0.0) -> Transform3D:
	var x := frame(k)
	var p := x * Vector3(9.5, 0, along)
	var b := Basis(Vector3.UP, float(spots()[k].yaw) - PI * 0.5)
	return Transform3D(b, t.place(p))

func begin() -> void:
	for k in spots().size():
		if float(spots()[k].left) <= 0.0:
			continue
		var x := frame(k)
		match block():
			"rocks":
				var pts: Array = []
				for i in 6:
					pts.append(t.place(x * Vector3(-5.2 + float(i) * 2.1, 0, rng.randf_range(-2.2, 2.2))))
				var stone := _stone_of(vec(spots()[k].p))
				_rocks[k] = grow([{"item": stone, "volume": [0.7, 1.5], "embed": [0.12, 0.24]}], pts, false)
				_count[k] = pts.size()
				# Smaller stuff lying about in between, free to take.
				for i in 7:
					var p := x * Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-5, 5))
					world.manager.spawn(stone, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), t.place(p, 0.6)), 0, Vector3.ZERO, Solid.cube(rng.randf_range(0.04, 0.16)))
			"logs":
				for i in 3:
					var r := rng.randf_range(0.24, 0.36)
					var turn := x.basis * Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)) * Basis(Vector3.BACK, PI * 0.5)
					var p := t.place(x * Vector3(rng.randf_range(-1.0, 1.0), 0, -3.0 + float(i) * 3.0), r + 0.25)
					var item := world.manager.spawn(_wood_of(p), Transform3D(turn, p), 0, Vector3.ZERO, Solid.cylinder(r, r * 0.72, rng.randf_range(8.0, 10.5)))
					if item != null:
						_items[k].append(item)

func _stone_of(p: Vector3) -> StringName:
	return &"stone_sandstone" if t.biome_at(p.x, p.z) == Terrain.Biome.DESERT else &"stone_granite"

func _wood_of(p: Vector3) -> StringName:
	match t.biome_at(p.x, p.z):
		Terrain.Biome.SWAMP: return &"wood_willow"
		Terrain.Biome.MOUNTAIN: return &"wood_ironwood"
		Terrain.Biome.SNOW: return &"wood_spruce"
	return &"wood_pine"

func tick(delta: float) -> void:
	match block():
		"snow":
			for k in spots().size():
				if float(spots()[k].left) > 0.0:
					_plow(k, delta)
			return
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.5
	for k in spots().size():
		var s: Dictionary = spots()[k]
		if float(s.left) <= 0.0:
			continue
		match block():
			"rocks":
				var field: ResourceField = _rocks[k]
				if field != null:
					_set_left(k, float(field.count()) / maxf(1.0, float(_count[k])))
			"logs":
				_set_left(k, 1.0 if _wood_across(k) > 0.25 else 0.0)
			"mud":
				for item in laid_down(_verge(k, 5.5).origin, 3.2):
					if wants(item.item_id):
						_lay(k, item)
						break

## Cubic metres of wood still lying over the road at a spot.
func _wood_across(k: int) -> float:
	var x := frame(k).affine_inverse()
	var sum := 0.0
	for item in world.manager._active:
		if item.state == LooseItem.State.POOLED or item.state == LooseItem.State.HELD or item.carrier != null:
			continue
		var def_of := GameData.item(item.item_id)
		if def_of == null or def_of.category != &"wood":
			continue
		var p := x * item.global_position
		var reach := Solid.length_of(item.dims) * 0.4
		var lies := (x.basis * item.global_transform.basis.y).normalized()
		if absf(p.x) - absf(lies.x) * reach < Terrain.ROAD_HALF_WIDTH and absf(p.z) < 9.0 and absf(p.y) < 3.0:
			sum += item.volume()
	return sum

func _plow(k: int, delta: float) -> void:
	var x := frame(k).affine_inverse()
	for v in world.vehicles():
		if v.is_trailer or v.driver == null and not v.autopilot or absf(v.input_throttle) < 0.2:
			continue
		var p := x * v.global_position
		var nose := v.body_size.z * 0.5
		if absf(p.x) > 7.0 or absf(p.z) > nose + 4.6:
			continue
		var rate := PLOW * clampf(v.mass / 10000.0, 0.35, 1.6) * (2.5 if v.loader != null else 1.0)
		_set_left(k, float(spots()[k].left) - rate * delta)

func _set_left(k: int, value: float) -> void:
	var s: Dictionary = spots()[k]
	var was := float(s.left)
	var now := 0.0 if value < 0.12 else snappedf(value, 0.02)
	if block() == "snow" and now > 0.0:
		# Kept exact here and told on in steps, or slow digging never shows.
		s.left = value
		if snappedf(was, 0.08) != snappedf(value, 0.08):
			events.touch(self)
		return
	if is_equal_approx(now, was):
		return
	s.left = now
	if now <= 0.0:
		var total := spots().size()
		if left() == 0:
			events.pay(int(num("reward", 0.0)), "%s cleared" % def.name)
			over = true
		else:
			events.tell_all("Road cleared, %d of %d" % [total - left(), total])
	events.touch(self)

# --- Mud ----------------------------------------------------------------------------------

func wants(item_id: StringName) -> bool:
	var it := GameData.item(item_id)
	return block() == "mud" and it != null and it.category == &"lumber" and left() > 0

func take(item: LooseItem) -> bool:
	if not wants(item.item_id):
		return false
	for k in spots().size():
		if float(spots()[k].left) > 0.0:
			_lay(k, item)
			return true
	return false

func _lay(k: int, item: LooseItem) -> void:
	var v := item.volume()
	spots()[k]["wood"] = String(item.item_id)
	world.manager.despawn(item)
	Sfx.play(&"place", vec(spots()[k].p))
	_set_left(k, float(spots()[k].left) - v / num("need", 1.0))

func zones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if block() == "mud":
		for s: Dictionary in spots():
			if float(s.left) > 0.0:
				var p := vec(s.p)
				out.append({"at": Vector2(p.x, p.z), "radius": 11.0, "grip": 0.22, "speed": 0.3, "ease": 1.0})
	return out

# --- [E] ----------------------------------------------------------------------------------

func prompt(key: StringName) -> String:
	if block() == "mud":
		var k := int(String(key).trim_prefix("mud"))
		return "The road has sunk: %d%% planked. [E] lay the boards you carry, or leave them by the stakes" % int((1.0 - float(spots()[k].left)) * 100.0)
	var s: Dictionary = spots()[int(String(key).trim_prefix("snow"))]
	return "Snowdrift, %d%% left. [E] dig, or drive a truck at it" % int(ceil(float(s.left) * 100.0))

func use(key: StringName, player: Player, sink: EventPost) -> String:
	if block() == "mud":
		var n := player.deposit_into(sink)
		return "laid %d" % n if n > 0 else "bring boards from a sawmill"
	var k := int(String(key).trim_prefix("snow"))
	player.act(&"use")
	Sfx.play(&"step", vec(spots()[k].p))
	_set_left(k, float(spots()[k].left) - HAND)
	return ""

# --- Looks --------------------------------------------------------------------------------

func changed() -> void:
	for k in _heaps.size():
		var l := float(spots()[k].left)
		var step := snappedf(l, 0.08)
		if is_equal_approx(float(_heaps[k][1]), step) and l > 0.0 or float(_heaps[k][1]) == 0.0:
			continue
		_heaps[k][1] = step if l > 0.0 else 0.0
		if _heaps[k][0] != null:
			(_heaps[k][0] as Node3D).queue_free()
			_heaps[k][0] = null
		if block() == "snow" and l > 0.0:
			_heaps[k][0] = _drift(k, l)
		elif block() == "mud":
			_heaps[k][0] = _bog(k, l)
			for label in _posts[k]:
				label.text = "ROAD SUNK\n%d%% planked" % int((1.0 - l) * 100.0) if l > 0.0 else "ROAD OPEN"

func _height(k: int, x: float, z: float) -> float:
	var w := frame(k) * Vector3(x, 0, z)
	return t.height_at(w.x, w.z) - frame(k).origin.y

func _drift(k: int, l: float) -> Node3D:
	var rows := EventProps.heap(ROAD + 5.0, 8.5, 0.5 + 2.1 * l, int(e.n) * 7 + k, func(x: float, z: float) -> float: return _height(k, x, z))
	var heap := EventPost.new().setup(self, StringName("snow%d" % k), Vector3(0.1, 0.1, 0.1))
	heap.collision_layer = Layers.WORLD | Layers.MACHINE
	(heap.get_child(0) as CollisionShape3D).shape = EventProps.heap_shape(rows)
	(heap.get_child(0) as CollisionShape3D).position = Vector3.ZERO
	heap.transform = frame(k)
	var mi := MeshInstance3D.new()
	mi.mesh = EventProps.look_heap(rows, EventProps.SNOW)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.95, 1.0)
	mat.roughness = 0.75
	mat.rim_enabled = true
	mat.rim = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	heap.add_child(mi)
	add_child(heap)
	return heap

## Wet brown ground over the road, and the boards laid across it so far.
func _bog(k: int, l: float) -> Node3D:
	var holder := Node3D.new()
	holder.transform = frame(k)
	add_child(holder)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	for iz in n:
		for ix in n:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var u := (float(ix) + float(c[0])) / float(n) * 2.0 - 1.0
				var v := (float(iz) + float(c[1])) / float(n) * 2.0 - 1.0
				var x := u * 8.0
				var z := v * 8.0
				var r := sqrt(u * u + v * v) + 0.12 * sin(u * 9.0 + 1.0) * cos(v * 7.0)
				st.set_normal(Vector3.UP)
				st.set_color(Color(0.17, 0.115, 0.07, 1.0 - smoothstep(0.72, 1.0, r)))
				st.add_vertex(Vector3(x, _height(k, x, z) + 0.09, z))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.22
	mat.metallic_specular = 0.6
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	var it := GameData.item(StringName(String(spots()[k].get("wood", "lumber_pine"))))
	var wood: Color = it.color if it != null else EventProps.PALE
	var g := Greeble.new()
	var laid := int(round((1.0 - l) * 24.0))
	for i in laid:
		var z := -7.2 + float(i) * 0.62
		g.box(Vector3(7.4, 0.09, 0.5), Transform3D(Basis(Vector3.UP, 0.03 * sin(float(i) * 2.1)), Vector3(0.15 * sin(float(i) * 1.7), _height(k, 0, z) + 0.13, z)), wood.lightened(0.05 * float(i % 3) - 0.05))
	if l > 0.0:
		# Trucks went in here: ruts, and stones thrown out of them.
		for i in 9:
			g.dodecahedron(0.12 + 0.03 * float(i % 4), Transform3D(Basis(Vector3.UP, float(i)), Vector3(-5.0 + 1.3 * float(i), _height(k, -5.0 + 1.3 * float(i), 6.0) + 0.05, 6.0 * (1.0 if i % 2 == 0 else -1.0))), EventProps.STONE.darkened(0.25))
	if not g.is_empty():
		holder.add_child(g.instance("Boards"))
	return holder

func line() -> String:
	var total := spots().size()
	return "%s %d of %d roads still blocked." % [super.line(), left(), total] if total > 1 else super.line()

func share() -> float:
	var sum := 0.0
	for s: Dictionary in spots():
		sum += 1.0 - float(s.left)
	return sum / maxf(1.0, float(spots().size()))

## The nearest one still blocked.
func where() -> Vector3:
	var best := Vector3.INF
	var here := world.player.global_position if world.player != null else Vector3.ZERO
	for s: Dictionary in spots():
		if float(s.left) > 0.0 and (best == Vector3.INF or vec(s.p).distance_to(here) < best.distance_to(here)):
			best = vec(s.p)
	return best


## A road bridge gone down in the middle. Planks at either end put it back up;
## when nobody has by the end, the county does, so nobody is cut off for good.
class Collapse extends EventScene:
	const PILE := 3.4
	var _bridge: Bridge
	var _labels: Array[Label3D] = []
	var _drawn: int = -1
	var _part: Node3D
	var _poll: float = 0.0

	func choose(places: EventPlaces) -> bool:
		var can: Array[int] = []
		for i in world.bridges.size():
			var b := world.bridges[i]
			var span := EventPlaces.flat(b.from_point, b.to_point)
			var mid := (b.from_point + b.to_point) * 0.5
			if span < 18.0 or span > 220.0 or not places.away(mid, span * 0.5 + WorldEvents.CLEAR) or not places.free_of(mid, 40.0):
				continue
			if EventPlaces.flat(mid, places.home()) < 120.0:
				continue
			can.append(i)
		if can.is_empty():
			return false
		var i := can[rng.randi() % can.size()]
		var b := world.bridges[i]
		d["bridge"] = i
		# Told from the end nearer home.
		var near := b.from_point if EventPlaces.flat(b.from_point, places.home()) < EventPlaces.flat(b.to_point, places.home()) else b.to_point
		e["at"] = arr(near)
		return true

	func build() -> void:
		transform = Transform3D()
		_bridge = world.bridges[int(d.bridge)]
		_down(true)
		var g := Greeble.new()
		for s in 2:
			var end := _bridge.from_point if s == 0 else _bridge.to_point
			var out := (end - (_bridge.from_point + _bridge.to_point) * 0.5)
			out.y = 0.0
			out = out.normalized()
			var side := Vector3.UP.cross(out)
			var yaw := atan2(out.x, out.z)
			_labels.append_array(board(g, StringName("end%d" % s), Transform3D(Basis(Vector3.UP, yaw), t.place(end + out * 9.0 + side * 8.0)), "BRIDGE OUT"))
			EventProps.look_stakes(g, Transform3D(Basis(Vector3.UP, yaw), t.place(end + out * 15.0 + side * 9.0)), 2.4)
			# A striped bar across the road, which a truck can push past.
			for k in [-1.0, 1.0]:
				g.pipe(t.place(end + out * 7.0 + side * k * 3.6), t.place(end + out * 7.0 + side * k * 3.6, 1.2), 0.08, EventProps.TIMBER_DARK, 7)
			g.stripes(7.6, 0.28, Transform3D(Basis(side, Vector3.UP, out), t.place(end + out * 7.0, 1.05)))
		mesh(g, "Ends")

	## Takes the bridge away, or puts it back.
	func _down(gone: bool) -> void:
		if _bridge == null or not is_instance_valid(_bridge):
			return
		_bridge.visible = not gone
		_bridge.collision_layer = 0 if gone else Layers.WORLD
		if gone:
			_bridge.remove_from_group(&"bridges")
		else:
			_bridge.add_to_group(&"bridges")

	func _exit_tree() -> void:
		_down(false)

	func need() -> float:
		return num("need", 4.0) * effort()

	func share() -> float:
		return clampf(float(e.got) / need(), 0.0, 1.0)

	func tick(delta: float) -> void:
		_poll -= delta
		if _poll > 0.0:
			return
		_poll = 0.4
		for s in 2:
			for item in laid_down(_pile(s), PILE):
				if wants(item.item_id):
					take(item)
					return

	func _pile(s: int) -> Vector3:
		var end := _bridge.from_point if s == 0 else _bridge.to_point
		var out := (end - (_bridge.from_point + _bridge.to_point) * 0.5)
		out.y = 0.0
		out = out.normalized()
		return t.place(end + out * 15.0 + Vector3.UP.cross(out) * 9.0)

	func wants(item_id: StringName) -> bool:
		var it := GameData.item(item_id)
		return it != null and it.category == &"lumber" and share() < 1.0

	func take(item: LooseItem) -> bool:
		if not wants(item.item_id):
			return false
		e.got = snappedf(float(e.got) + item.volume(), 0.001)
		d["wood"] = String(item.item_id)
		world.manager.despawn(item)
		Sfx.play(&"place", place())
		if share() >= 1.0:
			events.pay(int(num("reward", 0.0)), "The bridge is open again")
			over = true
		events.touch(self)
		return true

	func prompt(_key: StringName) -> String:
		return "Bridge out: %.1f of %.1f m³ of boards. [E] give what you carry, or leave it inside the stakes" % [float(e.got), need()]

	func use(_key: StringName, player: Player, sink: EventPost) -> String:
		var n := player.deposit_into(sink)
		return "used %d" % n if n > 0 else "bring boards from a sawmill"

	func changed() -> void:
		var steps := 12
		var now := int(share() * float(steps))
		for l in _labels:
			l.text = "BRIDGE OUT\nboards %d%%" % int(share() * 100.0)
		if now == _drawn:
			return
		_drawn = now
		if _part != null:
			_part.queue_free()
		_part = Node3D.new()
		add_child(_part)
		_look_broken(_part, share())

	## What still stands of it: a third of the deck from each bank, jagged at
	## the ends, piers bare in the water, and the new boards going out.
	func _look_broken(into: Node3D, done: float) -> void:
		var a := _bridge.from_point
		var b := _bridge.to_point
		var span := EventPlaces.flat(a, b)
		var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := Vector3.UP.cross(dir)
		var it := GameData.item(StringName(String(d.get("wood", "lumber_pine"))))
		var fresh: Color = it.color if it != null else EventProps.PALE
		var old := Color(0.42, 0.32, 0.22)
		var stub := lerpf(minf(0.30, 13.0 / span), 0.5, done)
		var g := Greeble.new()
		var steps := int(span / 0.6)
		var pts := [[] as Array[Vector3], [] as Array[Vector3]]
		for i in steps + 1:
			var u := float(i) / float(steps)
			var end := 0 if u < 0.5 else 1
			var into_it := u if end == 0 else 1.0 - u
			var p := a + dir * span * u
			p.y = _bridge.deck_height(u)
			if into_it <= stub:
				pts[end].append(p)
				var new := into_it > minf(0.30, 13.0 / span)
				var jag := 1.0 if into_it < stub - 0.02 or done > 0.0 else rng.randf_range(0.35, 0.9)
				var c := fresh if new else old
				g.box(Vector3(Bridge.WIDTH * jag, 0.14, 0.54), Transform3D(Basis(side, Vector3.UP, dir), p - Vector3(0, 0.07, 0) + side * (1.0 - jag) * rng.randf_range(-3, 3)), c.lightened(0.05 * float(i % 3) - 0.05))
				if i % 4 == 0:
					for s in [-1.0, 1.0]:
						g.box(Vector3(0.16, 1.1, 0.16), Transform3D(Basis(side, Vector3.UP, dir), p + side * s * 4.8 + Vector3(0, 0.5, 0)), Color(0.62, 0.22, 0.16))
			elif i % 14 == 0:
				var bed := t.height_at(p.x, p.z)
				if bed < p.y - 1.5:
					for s in [-1.0, 1.0]:
						var top := lerpf(bed, p.y, rng.randf_range(0.55, 0.85))
						g.pipe(Vector3(p.x, bed - 0.5, p.z) + side * s * 3.2, Vector3(p.x, top, p.z) + side * s * 3.2 + dir * rng.randf_range(-0.6, 0.6), 0.36, EventProps.STONE, 9)
		for i in 9:
			# Boards of it floating and stuck in the shallows.
			var p := a.lerp(b, rng.randf_range(0.3, 0.7)) + side * rng.randf_range(-9, 9)
			p.y = maxf(t.water_surface(p.x, p.z), t.height_at(p.x, p.z)) + 0.05
			g.box(Vector3(0.4, 0.12, rng.randf_range(2.0, 4.0)), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, 0.1)), p), old.darkened(0.1))
		into.add_child(g.instance("Broken"))
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		into.add_child(body)
		for end in 2:
			var line_of: Array[Vector3] = pts[end]
			if line_of.size() < 2:
				continue
			if end == 0:
				line_of.push_front(a - dir * Bridge.RUN_OFF - Vector3(0, 0.25, 0))
			else:
				line_of.append(b + dir * Bridge.RUN_OFF - Vector3(0, 0.25, 0))
			var sides: Array[Vector3] = []
			for p in line_of:
				sides.append(side)
			var cs := CollisionShape3D.new()
			cs.shape = Crossing.ribbon(line_of, sides, Bridge.WIDTH)
			body.add_child(cs)
