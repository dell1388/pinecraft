class_name Crossing
extends Node3D

## Something the player builds out on the map from ordinary wood and stone: a
## bridge mended with planks, whole logs laid over a ravine, a stream dammed,
## a mine shaft propped open.
##
## Bring the material to the stakes: [E] gives what you carry, and any piece of
## yours left on the ground inside the stakes (tipped off the truck, dragged
## there) is used too. It goes up a board at a time as the material comes in,
## in the colour of the wood it was given, and a half-built bridge holds as far
## as it reaches. How far it has got is WorldBuilt's to remember.

signal finished(crossing: Crossing)

enum Kind { PLANKS, LOGS, DAM, SHAFT }

const PILE := 4.5               ## metres round the stakes a piece is taken from
const BOARD := 0.5              ## metres of deck a plank covers
const LOG := 0.42               ## and a log
const THICK := 0.5
const OLD_WOOD := Color(0.36, 0.30, 0.24)
const STAKE := Color(0.86, 0.72, 0.40)

var kind: Kind = Kind.PLANKS
var place: String = "Crossing"
var manager: LooseItemManager
var terrain: Terrain
## Where it runs, end to end, at the level driven on. World coordinates.
var from_point: Vector3
var to_point: Vector3
var width: float = 5.0
## How much of each end is still standing.
var stub: float = 0.0
## Where the material goes. World coordinates.
var piles: Array[Vector3] = []
## Units of material wanted, and what a cubic metre of each kind counts for.
var need: float = 6.0
var worth: Dictionary = {}
var wants: String = "planks"
var job: String = "mend it"
## Pools, channels and brooks this lets down once done: [[name, metres], ...].
var lowers: Array = []

var _body: StaticBody3D
var _mesh: MeshInstance3D
var _posts: Array[Label3D] = []
var _seen: int = -1
var _laid: int = -1
var _was_done: bool = false
var _poll: float = 0.0
var _let_down: float = 0.0

func setup(p_kind: Kind, p_place: String, p_manager: LooseItemManager, p_terrain: Terrain,
		a: Vector3, b: Vector3) -> void:
	kind = p_kind
	place = p_place
	manager = p_manager
	terrain = p_terrain
	from_point = a
	to_point = b

func _ready() -> void:
	add_to_group(&"crossings")
	_body = StaticBody3D.new()
	_body.name = "Deck"
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	_body.physics_material_override = pm
	add_child(_body)
	for p in piles:
		_stakes(p)
	_look(true)

func done() -> bool:
	return WorldBuilt.units(place) >= need - 0.0005

func share() -> float:
	return clampf(WorldBuilt.units(place) / maxf(0.001, need), 0.0, 1.0)

# --- Taking material -----------------------------------------------------------

func can_accept(item_id: StringName) -> bool:
	if done():
		return false
	var def := GameData.item(item_id)
	return def != null and worth.has(String(def.category))

func accept_item(item: LooseItem) -> bool:
	if not can_accept(item.item_id):
		return false
	var per := float(worth[String(GameData.item(item.item_id).category)])
	var volume := item.volume()
	var room := (need - WorldBuilt.units(place)) / per
	var taken := minf(volume, room)
	var left := volume - taken
	var dims := item.dims
	var id := item.item_id
	var where := item.global_transform
	var plot := item.plot_id
	var whose := item.claim
	manager.despawn(item)
	if left > 0.002:
		# Cut to fit: what is left over is still the player's.
		var back: Dictionary = Solid.cube(left)
		if dims.get("shape", Solid.BOX) == Solid.CYLINDER:
			back = Solid.cylinder(float(dims.r0), float(dims.r1), float(dims.length) * left / volume)
		if not piles.is_empty():
			where.origin = _nearest_pile(where.origin) + Vector3(PILE + 1.0, 1.0, 0)
		var rest := manager.spawn(id, where, plot, Vector3.ZERO, back, true)
		if rest != null:
			rest.claim = whose
	WorldBuilt.add(place, id, taken * per)
	return true

func _nearest_pile(p: Vector3) -> Vector3:
	var best := piles[0]
	for q in piles:
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best

func interact_prompt() -> String:
	if done():
		return "%s: done" % place
	return "%s: %d%% done, needs %.1f m³ more of %s - [E] give what you carry, or leave it by the stakes" % [
		place, int(share() * 100.0), (need - WorldBuilt.units(place)) / _best_worth(), wants]

## Quoted in what the job is really for: planks for a bridge, logs for a dam.
func _best_worth() -> float:
	return float(worth.values()[0]) if not worth.is_empty() else 1.0

func interact(player: Node) -> String:
	if done():
		return "%s is finished" % place
	var n := int(player.call("deposit_into", self))
	if n == 0:
		return "bring %s here to %s" % [wants, job]
	if done():
		return "%s: finished" % place
	return "%d piece(s) used - %s is %d%% done" % [n, place, int(share() * 100.0)]

func _physics_process(delta: float) -> void:
	if WorldBuilt.version != _seen:
		_look(false)
	_ease_water(delta)
	if _was_done or manager == null or manager.mirror:
		return
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.4
	for p in piles:
		for item in manager.owned_items(p, PILE):
			# On the ground here: not in a truck's bed, a hand or a machine.
			if item.state == LooseItem.State.FREE and item.carrier == null and item.linear_velocity.length() < 1.5 \
					and can_accept(item.item_id):
				accept_item(item)
				Sfx.play(&"place", p)
				return

## The stream drops over a few seconds rather than all at once.
func _ease_water(delta: float) -> void:
	if lowers.is_empty() or terrain == null:
		return
	var target := 1.0 if _was_done else 0.0
	if is_equal_approx(_let_down, target):
		return
	_let_down = move_toward(_let_down, target, delta / 6.0)
	_lower()

func _lower() -> void:
	for l in lowers:
		terrain.lower_water(String(l[0]), float(l[1]) * smoothstep(0.0, 1.0, _let_down))

# --- What is seen -----------------------------------------------------------------

## Draws it as far as it has got. `first` is as the world loads: nothing eases.
func _look(first: bool) -> void:
	_seen = WorldBuilt.version
	var is_done := done()
	for l in _posts:
		l.text = "%s\n%s" % [place.to_upper(), "FINISHED" if is_done else "%s  %d%%" % [wants.to_upper(), int(share() * 100.0)]]
	var steps := _steps()
	var laid := steps if is_done else int(share() * float(steps))
	if is_done and not _was_done:
		_was_done = true
		finished.emit(self)
		if not first:
			Sfx.play(&"cash", global_position)
	elif not is_done:
		_was_done = false
	if first:
		_let_down = 1.0 if is_done else 0.0
		_lower()
	if laid == _laid:
		return
	_laid = laid
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null
	var g := Greeble.new()
	match kind:
		Kind.DAM:
			_look_dam(g, laid, steps)
		Kind.SHAFT:
			_look_props(g, laid, steps)
		_:
			_look_deck(g, laid, steps)
	if not g.is_empty():
		_mesh = g.instance("Built")
		add_child(_mesh)

func _steps() -> int:
	match kind:
		Kind.DAM:
			return 6
		Kind.SHAFT:
			return 4
	return maxi(1, int((_span() - stub * 2.0) / (BOARD if kind == Kind.PLANKS else LOG)))

func _span() -> float:
	return from_point.distance_to(to_point)

## The wood used for the part `u` of the way through the job.
func _wood(u: float) -> Color:
	var at := u * need
	for part in WorldBuilt.mix(place):
		at -= float(part[1])
		if at <= 0.0:
			var def := GameData.item(StringName(String(part[0])))
			if def != null:
				return def.color
	return Color(0.58, 0.42, 0.26)

func _look_deck(g: Greeble, laid: int, steps: int) -> void:
	var a := to_local(from_point)
	var b := to_local(to_point)
	var span := _span()
	var dir := (b - a) / span
	var side := Vector3.UP.cross(dir).normalized()
	var f := Basis(side, dir.cross(side).normalized(), dir)
	var each := BOARD if kind == Kind.PLANKS else LOG
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(place)
	var parts: Array = []
	if stub > 0.0:
		# What is left of the old bridge, grey and gappy at its broken ends.
		for s in 2:
			var base := a if s == 0 else b
			var out := dir if s == 0 else -dir
			var n := int(stub / BOARD)
			for k in n:
				if k > n - 5 and rng.randf() < 0.35 and laid == 0:
					continue
				var tilt := rng.randf_range(-0.05, 0.05)
				g.box(Vector3(width * rng.randf_range(0.94, 1.04), 0.1, BOARD * 0.86),
					Transform3D(f * Basis(Vector3.UP, tilt), base + out * (float(k) + 0.5) * BOARD - Vector3(0, 0.05, 0)),
					OLD_WOOD.lightened(rng.randf_range(-0.06, 0.08)))
			parts.append([base, base + out * stub, s == 0, s == 1])
			_look_trestle(g, base + out * (stub - 1.0), side)
			_look_trestle(g, base + out * (stub * 0.45), side)
			# A long one stands on more legs than that.
			for k in range(1, int((stub - 14.0) / 11.0) + 1):
				if absf(float(k) * 11.0 - stub * 0.45) > 4.0:
					_look_trestle(g, base + out * float(k) * 11.0, side)
	var start := a + dir * stub
	for k in laid:
		var u := (float(k) + 0.5) / float(steps)
		var at := start + dir * (float(k) + 0.5) * each
		var c := _wood(u).lightened(rng.randf_range(-0.05, 0.06))
		if kind == Kind.PLANKS:
			g.box(Vector3(width, 0.1, BOARD * 0.92), Transform3D(f, at - Vector3(0, 0.05, 0)), c)
		else:
			var half := side * width * rng.randf_range(0.52, 0.6)
			g.pipe(at - half - Vector3(0, 0.2, 0), at + half - Vector3(0, 0.2, 0), 0.22, c.darkened(0.25), 7)
	if laid > 0:
		var reach := (span - stub) if laid >= steps else stub + float(laid) * each
		parts.append([a + dir * maxf(0.0, stub - 0.01), a + dir * reach, stub <= 0.0, stub <= 0.0 and laid >= steps])
	# Beams under it as far as it goes, and rails on a planked one.
	for p in parts:
		var p0: Vector3 = p[0]
		var p1: Vector3 = p[1]
		var mid := (p0 + p1) * 0.5
		var long := p0.distance_to(p1)
		for s in [-0.36, 0.0, 0.36]:
			g.box(Vector3(0.28, 0.34, long), Transform3D(f, mid + side * width * s - Vector3(0, 0.1 + 0.2 + (0.0 if kind == Kind.PLANKS else 0.3), 0)), OLD_WOOD.darkened(0.15))
		if kind == Kind.PLANKS:
			for s in [-1.0, 1.0]:
				var edge: Vector3 = side * s * (width * 0.5 - 0.1)
				g.box(Vector3(0.12, 0.12, long), Transform3D(f, mid + edge + Vector3(0, 0.95, 0)), OLD_WOOD.lightened(0.1))
				for k in int(long / 2.5) + 1:
					var post: Vector3 = p0 + (p1 - p0).normalized() * minf(long, float(k) * 2.5) + edge
					g.box(Vector3(0.14, 1.1, 0.14), Transform3D(f, post + Vector3(0, 0.45, 0)), OLD_WOOD)
				_solid_box(Vector3(0.2, 1.0, long), Transform3D(f, mid + edge + Vector3(0, 0.5, 0)))
		_solid_ribbon(p0, p1, side, width, bool(p[2]), bool(p[3]))
	if laid >= steps:
		for u in [0.33, 0.67]:
			_look_trestle(g, a.lerp(b, u), side)

## Two legs and a brace, from the deck down to the ground.
func _look_trestle(g: Greeble, at: Vector3, side: Vector3) -> void:
	if terrain == null:
		return
	var w := to_global(at)
	var foot := to_local(Vector3(w.x, terrain.height_at(w.x, w.z) - 0.6, w.z)).y
	if at.y - foot < 1.0:
		return
	for s in [-1.0, 1.0]:
		var top: Vector3 = at + side * s * width * 0.36 - Vector3(0, 0.4, 0)
		var low: Vector3 = Vector3(top.x, foot, top.z) + side * s * 0.8
		g.pipe(low, top, 0.2, OLD_WOOD.darkened(0.1), 6)
	var y := lerpf(foot, at.y, 0.55)
	g.pipe(Vector3(at.x, y - 1.2, at.z) - side * width * 0.42, Vector3(at.x, y + 1.2, at.z) + side * width * 0.42, 0.1, OLD_WOOD, 5)

## Logs laid across the stream, one course on another, chinked with stone.
func _look_dam(g: Greeble, laid: int, steps: int) -> void:
	var a := to_local(from_point)
	var b := to_local(to_point)
	var dir := (b - a).normalized()
	var side := Vector3.UP.cross(dir).normalized()
	var f := Basis(side, Vector3.UP, dir)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(place)
	for k in 5:
		# Stakes driven in to show where it goes.
		var p := a.lerp(b, (float(k) + 0.5) / 5.0)
		g.pipe(p - Vector3(0, 2.4, 0), p + Vector3(0, 0.7, 0), 0.09, STAKE.darkened(0.2), 5)
	var rise := 2.6
	for k in laid:
		var y := -1.9 + (float(k) + 0.5) * rise / float(steps)
		var c := _wood((float(k) + 0.5) / float(steps))
		var thick := lerpf(2.4, 1.0, float(k) / float(steps))
		for r in [-0.5, 0.0, 0.5]:
			var off: Vector3 = side * thick * r + Vector3(0, y, 0)
			g.pipe(a + off - dir * rng.randf_range(0.0, 0.8), b + off + dir * rng.randf_range(0.0, 0.8), 0.27, c.lightened(rng.randf_range(-0.08, 0.06)), 7)
		for s in 7:
			var p := a.lerp(b, rng.randf()) + side * (thick * 0.6 + 0.2) + Vector3(0, y, 0)
			g.dodecahedron(rng.randf_range(0.2, 0.42), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), Color(0.52, 0.52, 0.53))
	if laid > 0:
		var h := rise * float(laid) / float(steps)
		_solid_box(Vector3(2.2, h, from_point.distance_to(to_point)), Transform3D(f, (a + b) * 0.5 + Vector3(0, -1.9 + h * 0.5, 0)))

## The shaft's mouth: boarded over, and square sets of timber once it is safe.
func _look_props(g: Greeble, laid: int, steps: int) -> void:
	var a := to_local(from_point)
	var b := to_local(to_point)
	var dir := (b - a).normalized()
	var side := Vector3.UP.cross(dir).normalized()
	var f := Basis(side, Vector3.UP, dir)
	for k in laid:
		var at := a.lerp(b, float(k) / float(maxi(1, steps - 1)))
		var c := _wood((float(k) + 0.5) / float(steps))
		for s in [-1.0, 1.0]:
			g.box(Vector3(0.3, 2.9, 0.3), Transform3D(f, at + side * s * width * 0.45 + Vector3(0, 1.45, 0)), c)
		g.box(Vector3(width + 0.5, 0.35, 0.35), Transform3D(f, at + Vector3(0, 3.0, 0)), c.darkened(0.1))
	if laid < steps:
		for k in 5:
			g.box(Vector3(width + 0.3, 0.34, 0.09), Transform3D(f * Basis(Vector3.BACK, 0.05 if k % 2 == 0 else -0.07),
				a + Vector3(0, 0.4 + float(k) * 0.52, 0) - dir * 0.3), OLD_WOOD.lightened(0.04 * float(k % 3)))
		_solid_box(Vector3(width, 3.0, 0.4), Transform3D(f, a + Vector3(0, 1.5, 0)))

func _stakes(world_at: Vector3) -> void:
	var at := to_local(world_at)
	var g := Greeble.new()
	for k in 4:
		var c := at + Vector3(PILE * 0.7 * (1.0 if k % 2 == 0 else -1.0), 0, PILE * 0.7 * (1.0 if k < 2 else -1.0))
		if terrain != null:
			var w := to_global(c)
			c.y = to_local(Vector3(w.x, terrain.height_at(w.x, w.z), w.z)).y
		g.box(Vector3(0.1, 0.9, 0.1), Transform3D(Basis(), c + Vector3(0, 0.45, 0)), STAKE)
		g.box(Vector3(0.11, 0.2, 0.11), Transform3D(Basis(), c + Vector3(0, 0.82, 0)), Color(0.78, 0.22, 0.16))
	# The notice on its post, which is what [E] is pressed on.
	# (It stops under the board: through it, it would hide the words.)
	g.box(Vector3(0.16, 1.3, 0.16), Transform3D(Basis(), at + Vector3(0, 0.65, 0)), OLD_WOOD)
	g.box(Vector3(2.2, 1.0, 0.1), Transform3D(Basis(), at + Vector3(0, 1.75, 0)), STAKE.lightened(0.1))
	add_child(g.instance("Stakes"))
	var post := StaticBody3D.new()
	post.name = "Notice"
	post.collision_layer = Layers.MACHINE
	post.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 2.3, 0.3)
	cs.shape = box
	cs.position = at + Vector3(0, 1.15, 0)
	post.add_child(cs)
	add_child(post)
	for face in [1.0, -1.0]:
		var l := Label3D.new()
		l.font_size = 48
		l.pixel_size = 0.0036
		l.outline_size = 0
		l.modulate = Color(0.13, 0.09, 0.05)
		l.width = 575.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.double_sided = false
		l.position = at + Vector3(0, 1.75, face * 0.06)
		l.rotation.y = 0.0 if face > 0.0 else PI
		l.visibility_range_end = 60.0
		add_child(l)
		_posts.append(l)

# --- Collision ----------------------------------------------------------------------

func _solid_box(size: Vector3, xform: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = xform
	_body.add_child(cs)

func _solid_ribbon(p0: Vector3, p1: Vector3, side: Vector3, wide: float, dip0: bool, dip1: bool) -> void:
	var pts: Array[Vector3] = []
	var dir := (p1 - p0).normalized()
	if dip0:
		pts.append(p0 - dir * 2.5 - Vector3(0, 0.3, 0))
	var n := maxi(1, int(p0.distance_to(p1) / 1.0))
	for k in n + 1:
		pts.append(p0.lerp(p1, float(k) / float(n)))
	if dip1:
		pts.append(p1 + dir * 2.5 - Vector3(0, 0.3, 0))
	var sides: Array[Vector3] = []
	for p in pts:
		sides.append(side)
	var cs := CollisionShape3D.new()
	cs.name = "Surface"
	cs.shape = ribbon(pts, sides, wide)
	_body.add_child(cs)

## One smooth surface along a line of points, so a wheel meets no joint: top,
## underside and edges.
static func ribbon(pts: Array[Vector3], sides: Array[Vector3], wide: float) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var d := Vector3(0, -THICK, 0)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var ha := sides[i] * wide * 0.5
		var hb := sides[i + 1] * wide * 0.5
		faces.append_array([a - ha, a + ha, b + hb, a - ha, b + hb, b - hb])
		faces.append_array([a - ha + d, b + hb + d, a + ha + d, a - ha + d, b - hb + d, b + hb + d])
		faces.append_array([a + ha, a + ha + d, b + hb, b + hb, a + ha + d, b + hb + d])
		faces.append_array([a - ha, b - hb, a - ha + d, b - hb, b - hb + d, a - ha + d])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape
