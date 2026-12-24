class_name EventScene
extends Node3D

## One world event while it is going on: what stands in the world for it, what
## can be done there and when it is over. What it *is* lives in `e`, a plain
## dictionary that is saved and sent to co-op guests; a scene is built from it
## and can be built again from it. The host decides everything; a guest's copy
## only draws. This base is an event with nothing to see (heat, a sale).

static var SOLO: float = Balance.num("events.solo_share", 0.6)
static var FULL_CREW: float = Balance.num("events.full_crew", 4.0)

## Word of something on its way: marked on the map with a while to get ready,
## to go and see to it, or to keep clear. Then the event itself takes its place.
class Soon extends EventScene:
	func title() -> String:
		return "%s coming" % def.name

	func line() -> String:
		return String(def.warning).format({"what": String(d.get("label", "it")), "town": String(d.get("town", "town"))})

	func marks() -> Array:
		return [["%s (coming)" % def.name, where()]] if where() != Vector3.INF else []

var events: WorldEvents
var world: World
var t: Terrain
var e: Dictionary
var def: Dictionary
## The event's own notes, inside `e`.
var d: Dictionary
var rng := RandomNumberGenerator.new()
var over: bool = false

var _fields: Array[ResourceField] = []
var _cells: Array[Vector2i] = []
var _body: StaticBody3D

func setup(p_events: WorldEvents, p_e: Dictionary, p_def: Dictionary) -> EventScene:
	events = p_events
	world = p_events.world
	t = world.terrain
	e = p_e
	def = p_def
	d = e.d
	rng.seed = hash("%s %d" % [e.id, int(e.n)])
	name = "%s_%d" % [String(e.id).to_pascal_case(), int(e.n)]
	return self

func host() -> bool:
	return not events.mirror

# --- For an event to fill in --------------------------------------------------------

## Finds its place and writes it into `e`. False: not here, not now.
func choose(_places: EventPlaces) -> bool:
	return true

## Draws it. Host and guest, and again after a load.
func build() -> void:
	pass

## The host's side: what really exists in the world (trees, ore, loose wood).
func begin() -> void:
	pass

func tick(_delta: float) -> void:
	pass

## Every frame, on every machine, for looks only.
func show_tick(_delta: float) -> void:
	pass

## `e` has changed: draw what is different.
func changed() -> void:
	pass

## The host's side, as it ends. `won` says somebody saw it through.
func finish(_won: bool) -> void:
	pass

func vehicles() -> Array[Hauler]:
	return []

func zones() -> Array[Dictionary]:
	return []

func prompt(_key: StringName) -> String:
	return ""

func use(_key: StringName, _player: Player, _post: EventPost) -> String:
	return ""

func wants(_item_id: StringName) -> bool:
	return false

func take(_item: LooseItem) -> bool:
	return false

func title() -> String:
	return String(def.name)

## How big a job it is made for the crew there was as it came: the whole of it
## for four, well over half of it for one alone.
func effort() -> float:
	return lerpf(SOLO, 1.0, clampf((float(e.get("crew", FULL_CREW)) - 1.0) / maxf(1.0, FULL_CREW - 1.0), 0.0, 1.0))

## What the card, the journal and the map say about it.
func line() -> String:
	return String(def.text).format({"what": String(d.get("label", "it")), "town": String(d.get("town", "town"))})

## How far along, 0 to 1, or -1 when there is nothing to do.
func share() -> float:
	return -1.0

## Where to go, or Vector3.INF for everywhere.
func where() -> Vector3:
	return place() if e.has("at") else Vector3.INF

## Everything worth marking on the map: [[name, point], ...].
func marks() -> Array:
	return [[String(def.name), where()]] if where() != Vector3.INF else []

# --- Helpers ---------------------------------------------------------------------------

func place() -> Vector3:
	var a: Array = e.get("at", [0, 0, 0])
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func settle(spot: Dictionary) -> bool:
	if spot.is_empty():
		return false
	e["at"] = arr(spot.at)
	e["yaw"] = float(spot.get("yaw", 0.0))
	if spot.has("town"):
		d["town"] = spot.town
	return true

static func arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

static func vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func num(key: String, fallback: float) -> float:
	return float(def.get(key, fallback))

func stand() -> void:
	transform = Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), place())

## The ground's height at a spot in this event's own space.
func ground(x: float, z: float) -> float:
	var w := transform * Vector3(x, 0, z)
	return t.height_at(w.x, w.z) - position.y

func on_ground(x: float, z: float, yaw: float = 0.0, up: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, ground(x, z) + up, z))

func mesh(g: Greeble, mesh_name: String = "Look") -> MeshInstance3D:
	var mi := g.instance(mesh_name)
	add_child(mi)
	return mi

func solid(shape: Shape3D, xform: Transform3D = Transform3D()) -> CollisionShape3D:
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "Solid"
		_body.collision_layer = Layers.WORLD
		_body.collision_mask = 0
		add_child(_body)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	_body.add_child(cs)
	return cs

func solid_box(size: Vector3, xform: Transform3D) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	return solid(box, xform)

func post(key: StringName, at: Transform3D, size: Vector3) -> EventPost:
	var p := EventPost.new().setup(self, key, size)
	p.transform = at
	add_child(p)
	return p

## A board on two legs to read and press [E] on.
func board(g: Greeble, key: StringName, at: Transform3D, text: String, wide: float = 2.6) -> Array[Label3D]:
	EventProps.look_sign(g, at, wide)
	post(key, at, Vector3(wide, 2.5, 0.35))
	var out: Array[Label3D] = []
	for face in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = UITheme.display_font()
		l.font_size = 48
		l.pixel_size = 0.0044
		l.outline_size = 0
		l.modulate = Color(0.14, 0.09, 0.05)
		l.width = (wide - 0.2) / l.pixel_size
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.double_sided = false
		l.visibility_range_end = 70.0
		l.transform = at * Transform3D(Basis(Vector3.UP, 0.0 if face > 0.0 else PI), Vector3(0, 1.72, face * 0.06))
		add_child(l)
		out.append(l)
	return out

## Smoke, dust or flame rising from a spot.
func plume(at: Vector3, color: Color, amount: int, size: float, rise: float, life: float, spread: float = 0.3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3(0.18, 1, 0.05)
	p.spread = 9.0
	p.gravity = Vector3(0.25, 0.1, 0)
	p.initial_velocity_min = rise * 0.7
	p.initial_velocity_max = rise
	p.scale_amount_min = size * 0.7
	p.scale_amount_max = size * 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.4, 0.8))
	curve.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = curve
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.add_point(0.15, color)
	fade.set_color(fade.get_point_count() - 1, Color(color, 0.0))
	p.color_ramp = fade
	p.mesh = EventSky.puff()
	p.visibility_range_end = 700.0
	add_child(p)
	return p

func glow(at: Vector3, color: Color, reach: float, power: float = 2.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = reach
	l.light_energy = power
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 30.0
	add_child(l)
	return l

## Takes away the trees and rocks standing on a spot and keeps new ones off it
## until the event is over.
func clear_ground(centre: Vector3, r: float) -> void:
	if not host():
		return
	for field in world.tree_fields + world.rock_fields:
		if _fields.has(field):
			continue
		for node in field.alive.duplicate():
			if is_instance_valid(node) and EventPlaces.flat(node.global_position, centre) < r:
				field.alive.erase(node)
				field._shadows_changed(node)
				field._grid_remove(node.position)
				node.queue_free()
		for i in range(field.dormant.size() - 1, -1, -1):
			if EventPlaces.flat(field.to_global(field.dormant[i].position), centre) < r:
				field._remove_note_at(i)
	var g := Terrain.BLOCK_GRID
	for z in range(int(floor((centre.z - r) / g)), int(floor((centre.z + r) / g)) + 1):
		for x in range(int(floor((centre.x - r) / g)), int(floor((centre.x + r) / g)) + 1):
			var c := Vector2i(x, z)
			if not t._blocked.has(c):
				t._blocked[c] = true
				_cells.append(c)

## Trees or rocks of the event's own, at world points: replicated, felled and
## broken like any other, and never grown back.
func grow(kinds: Array, points: Array, trees: bool) -> ResourceField:
	var field := ResourceField.new()
	field.name = "Event_%d_%d" % [int(e.n), _fields.size()]
	field.quota = 0
	field.wake_distance = 0.0
	field.setup(kinds, world._build_tree if trees else world._build_rock, func(_r: RandomNumberGenerator) -> Vector3: return Vector3.ZERO, int(e.n) + 11)
	world.add_child(field)
	if trees:
		world.tree_fields.append(field)
	else:
		world.rock_fields.append(field)
	field.focus = world.player
	_fields.append(field)
	for i in points.size():
		field._build(kinds[i % kinds.size()], rng.randi(), points[i])
	return field

func standing() -> int:
	var n := 0
	for f in _fields:
		if is_instance_valid(f):
			n += f.count()
	return n

## Gives back everything `begin` took. Called for every event, however it ends.
func clean_up() -> void:
	for f in _fields:
		if is_instance_valid(f):
			world.tree_fields.erase(f)
			world.rock_fields.erase(f)
			f.queue_free()
	_fields.clear()
	for c in _cells:
		t._blocked.erase(c)
	_cells.clear()

func species(want: String) -> Dictionary:
	for kind: Dictionary in World.SPECIES:
		if kind.name == want:
			var copy := kind.duplicate(true)
			copy["biomes"] = Terrain.Biome.values()
			return copy
	return {}

## The player's own pieces lying still on the ground near a point.
func laid_down(centre: Vector3, r: float) -> Array[LooseItem]:
	var out: Array[LooseItem] = []
	for item in world.manager.owned_items(centre, r):
		if item.state == LooseItem.State.FREE and item.carrier == null and not item.shop_stock and item.linear_velocity.length() < 1.5:
			out.append(item)
	return out

## Somebody standing about, turned the way `at` faces (+Z).
func person(role: int, at: Transform3D, still: bool = true) -> NpcFigure:
	var who := NpcFigure.new(role, "")
	who.stationary = still
	# The figures are modelled facing the other way.
	who.transform = Transform3D(at.basis * Basis(Vector3.UP, PI), at.origin)
	add_child(who)
	return who

func nearest(p: Vector3) -> float:
	var best := INF
	for who in world.players():
		best = minf(best, EventPlaces.flat(who.global_position, p))
	return best
