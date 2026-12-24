class_name Commissions
extends Node3D

## Commissions: people out on the map want something done at a set place, and
## the player goes and does it. Clear a blocked road; mend a bridge, or build
## something at a town; fell wood in a marked grove and bring it where it is
## wanted; run crates out to somebody far off. Each pays money and makes the
## player a name, a better name brings bigger jobs, and the place keeps what
## was done. The host decides everything; JobBook holds it all as plain data.

signal finished(job: Dictionary)

const CRATE := &"supply_crate"
static var OFFERS: int = int(Balance.num("commissions.offers", 4))
static var MOST_TAKEN: int = int(Balance.num("commissions.most_taken", 3))
static var BASE_PAY: float = Balance.num("commissions.base_pay", 80.0)
static var PER_METRE: float = Balance.num("commissions.pay_per_metre", 0.1)
static var PER_PIECE: float = Balance.num("commissions.pay_per_road_piece", 14.0)
static var PER_CRATE: float = Balance.num("commissions.pay_per_crate", 18.0)
static var PER_M3: float = Balance.num("commissions.pay_per_m3", 45.0)
static var SIZE_PAY: float = Balance.num("commissions.size_pay", 0.8)
static var RANK_BONUS: float = Balance.num("commissions.rank_bonus", 0.08)
static var NEAREST: float = Balance.num("commissions.nearest_metres", 160.0)
## Across and along the road, how far a piece has to be from the middle of the
## block to be out of the way.
const BLOCK_WIDE := 6.6
const BLOCK_LONG := 13.0
const DEBRIS := [&"wood_pine", &"stone_granite"]

var world: World
var terrain: Terrain
var manager: LooseItemManager
var _rng := RandomNumberGenerator.new()
var _sites: Dictionary = {}     ## job id -> JobSite
var _marks: Array = []          ## what finished jobs left, as built
var _marks_sig: int = -1
var _seen: int = -1
var _tick: float = 0.0
var _strewn: Dictionary = {}    ## job id -> seconds since its debris was put down
var _short: Dictionary = {}     ## job id -> seconds crates have been missing
var _board: Node3D
var _tries: int = 0
var _loads: int = 0

static func build(p_world: World) -> Commissions:
	var out := Commissions.new()
	out.name = "Commissions"
	out.world = p_world
	out.terrain = p_world.terrain
	out.manager = p_world.manager
	out._rng.randomize()
	p_world.add_child(out)
	for town in p_world.find_children("*", "Settlement", false, false):
		if (town as Settlement).style != Settlement.Style.POWER:
			var at: Vector3 = town.to_global(Vector3(4.8, 0, 11.0))
			out._put_board(out.terrain.place(at), town.rotation.y)
	return out

func _host() -> bool:
	return manager != null and not manager.mirror

func _process(delta: float) -> void:
	if _seen != JobBook.version:
		_seen = JobBook.version
		_show()
	if not _host() or world == null or not world.playing:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if _loads != JobBook.loads:
		_loads = JobBook.loads
		_strewn.clear()
		_short.clear()
	if JobBook.board.is_empty():
		_place_board()
	for j: Dictionary in JobBook.taken.duplicate():
		_work(j, 0.5)
	if JobBook.day != Economy.day:
		# A new day: what nobody took is taken down, and new jobs go up.
		JobBook.day = Economy.day
		JobBook.offers.clear()
		JobBook.version += 1
		_tries = 0
	elif JobBook.offers.size() < OFFERS and _tries < 30:
		_tries += 1
		var made := _make()
		if not made.is_empty():
			JobBook.offers.append(made)
			JobBook.version += 1

# --- Taking and dropping --------------------------------------------------------------

## Asked for by any player, on the host. Returns what to tell them.
func take(id: int) -> String:
	var j := JobBook.find(JobBook.offers, id)
	if j.is_empty():
		return "that job is gone"
	if JobBook.taken.size() >= MOST_TAKEN:
		return "you have %d jobs on already - finish one first" % MOST_TAKEN
	for t: Dictionary in JobBook.taken:
		if t.kind == j.kind and j.kind in ["clear", "supply"]:
			return "finish the %s you have on first" % ("road" if j.kind == "clear" else "supply run")
	JobBook.offers.erase(j)
	JobBook.taken.append(j)
	JobBook.version += 1
	_tries = 0
	return "job taken: %s" % j.title

## Given up: nothing is paid and nothing is lost, but what was brought stays.
func drop(id: int) -> String:
	var j := JobBook.find(JobBook.taken, id)
	if j.is_empty():
		return ""
	JobBook.taken.erase(j)
	if j.kind == "supply":
		for c in _crates():
			manager.despawn(c)
	elif j.kind == "clear":
		for p in _debris(j):
			manager.despawn(p)
	elif j.kind == "build" and j.what != "":
		WorldBuilt.sites.erase(j.place)
		WorldBuilt.version += 1
	JobBook.version += 1
	_tries = 0
	return "job given up: %s" % j.title

func _finish(j: Dictionary) -> void:
	JobBook.taken.erase(j)
	JobBook.rep += int(j.rep)
	JobBook.finished += 1
	Economy.add_money(int(j.pay))
	if j.kind == "supply":
		for c in _crates():
			manager.despawn(c)
	var stays := {"clear": "roadsign", "fell": "logs", "supply": "crates"}.get(j.kind, j.what) as String
	if stays != "":
		var at := JobBook.point(j.to)
		if j.kind == "clear":
			# By the side of the road, not on it.
			at = terrain.place(at + Basis(Vector3.UP, float(j.yaw)) * Vector3(8.0, 0, 0))
		JobBook.left.append({"what": stays, "at": JobBook.list(at), "yaw": float(j.yaw), "name": j.to_name})
		while JobBook.left.size() > JobBook.KEEP:
			var old: Dictionary = JobBook.left.pop_front()
			WorldBuilt.sites.erase(old.get("place", ""))
	JobBook.version += 1
	_tries = 0
	finished.emit(j)

# --- Working ----------------------------------------------------------------------------

func _work(j: Dictionary, delta: float) -> void:
	var id := int(j.id)
	match String(j.kind):
		"clear":
			if not _strewn.has(id):
				_strewn[id] = 0.0
				_strew(j, int(j.need) - int(j.have) - _debris(j).size())
				return
			_strewn[id] = float(_strewn[id]) + delta
			# Given time to come to rest before anything counts as moved.
			if float(_strewn[id]) < 3.0:
				return
			var have := maxi(0, int(j.need) - _debris(j).size())
			if have != int(j.have):
				j.have = have
				JobBook.version += 1
		"supply":
			var out := int(j.need) - int(j.have)
			var there := _crates().size()
			_short[id] = float(_short.get(id, 5.0)) + delta if there < out else 0.0
			# Not there yet, or lost down a hole: put out (again) where they wait.
			if there < out and float(_short[id]) > 5.0:
				_short[id] = 0.0
				_stack_crates(j, out - there)
		"build":
			var units := WorldBuilt.units(String(j.place))
			if absf(units - float(j.have)) > 0.001:
				j.have = minf(units, float(j.need))
				JobBook.version += 1
	if float(j.have) >= float(j.need) - 0.0005:
		_strewn.erase(id)
		_finish(j)

func _strew(j: Dictionary, n: int) -> void:
	var x := Transform3D(Basis(Vector3.UP, float(j.yaw)), JobBook.point(j.to))
	for k in n:
		# In a band right across, the big ones first and the rest among them.
		var p := x * Vector3(-4.2 + 8.4 * fposmod((float(k) + 0.5) * 0.382, 1.0), 0, _rng.randf_range(-2.4, 2.4))
		p.y = terrain.surface_at(p.x, p.z) + 0.7
		if k % 2 == 0:
			var r := _rng.randf_range(0.17, 0.25)
			manager.spawn(&"wood_pine", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5), p), 0,
				Vector3.ZERO, Solid.cylinder(r, r * 0.8, _rng.randf_range(3.0, 4.6)), true)
		else:
			manager.spawn(&"stone_granite", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), p), 0, Vector3.ZERO,
				Solid.cube(pow(_rng.randf_range(0.5, 0.85), 3.0)), true)

## The pieces still in the way.
func _debris(j: Dictionary) -> Array[LooseItem]:
	var out: Array[LooseItem] = []
	var x := Transform3D(Basis(Vector3.UP, float(j.yaw)), JobBook.point(j.to)).affine_inverse()
	for item in manager.owned_items(JobBook.point(j.to), 20.0):
		var p := x * item.global_position
		if DEBRIS.has(item.item_id) and absf(p.x) < BLOCK_WIDE and absf(p.z) < BLOCK_LONG and out.size() < int(j.need):
			out.append(item)
	return out

func _crates() -> Array[LooseItem]:
	return manager.owned_items().filter(func(i: LooseItem) -> bool: return i.item_id == CRATE)

func _stack_crates(j: Dictionary, n: int) -> void:
	var at := JobBook.point(j.from)
	for k in n:
		var p := at + Vector3(-0.9 + 0.9 * float(k % 3), 0, -0.5 + 0.95 * float((k / 3) % 2))
		p.y = terrain.surface_at(p.x, p.z) + 0.45 + 0.75 * float(k / 6)
		manager.spawn(CRATE, Transform3D(Basis(), p), 0, Vector3.ZERO, {}, true)

# --- Making them up ---------------------------------------------------------------------

func _make() -> Dictionary:
	var kinds := ["clear", "build", "fell", "supply"]
	# One of each while there is something of each to do.
	for o: Dictionary in JobBook.offers:
		if kinds.size() > 1:
			kinds.erase(o.kind)
	var size := _rng.randi_range(0, mini(3, JobBook.rank()))
	var kind: String = kinds[_rng.randi_range(0, kinds.size() - 1)]
	return make(kind, size)

## A job of this kind and size (0 to 3) somewhere on the map, or {} when no
## place was found this time.
func make(kind: String, size: int) -> Dictionary:
	var j := {"id": JobBook.next_id, "kind": kind, "title": "", "text": "", "from": [], "from_name": "", "to": [], "to_name": "",
		"yaw": 0.0, "item": "", "what": "", "place": "", "need": 1.0, "have": 0.0, "pay": 0, "rep": 2 + size, "rank": size}
	var work := 0.0
	match kind:
		"clear":
			work = _make_clear(j, size)
		"build":
			work = _make_build(j, size)
		"fell":
			work = _make_fell(j, size)
		"supply":
			work = _make_supply(j, size)
	if work <= 0.0:
		return {}
	var home := world.plot.global_position
	var to := JobBook.point(j.to)
	var far := home.distance_to(to)
	if not (j.from as Array).is_empty():
		var from := JobBook.point(j.from)
		far = home.distance_to(from) + from.distance_to(to)
	j.pay = int(round((BASE_PAY + PER_METRE * far + work) * (1.0 + SIZE_PAY * float(size)) * (1.0 + RANK_BONUS * float(JobBook.rank())) / 10.0) * 10.0)
	JobBook.next_id += 1
	return j

func _make_clear(j: Dictionary, size: int) -> float:
	var spot := _road_spot()
	if spot.is_empty():
		return 0.0
	j.to = JobBook.list(spot.at)
	j.yaw = spot.yaw
	j.to_name = "the road by %s" % _nearest_place(spot.at)
	j.need = 10 + 3 * size
	j.title = "Clear the road"
	j.text = "Logs and rocks are down across %s. Get them off it so trucks can pass. What you haul away is yours to keep." % j.to_name
	return PER_PIECE * float(j.need)

func _make_build(j: Dictionary, size: int) -> float:
	# A bridge or a dam that is still to do, as often as not.
	var open: Array = []
	for c: Crossing in get_tree().get_nodes_in_group(&"crossings"):
		if not c.done() and not _busy(c.global_position, 5.0):
			open.append(c)
	if not open.is_empty() and _rng.randf() < 0.5:
		var c: Crossing = open[_rng.randi_range(0, open.size() - 1)]
		j.to = JobBook.list(c.piles[0] if not c.piles.is_empty() else c.global_position)
		j.to_name = c.place
		j.place = c.place
		j.need = c.need
		j.have = WorldBuilt.units(c.place)
		j.title = c.place
		j.text = "Folk want to use the way at %s again: %s. Bring %s to the stakes there." % [c.place, c.job, c.wants]
		return PER_M3 * c.need
	var town := _somewhere(Vector3.INF)
	if town.is_empty():
		return 0.0
	var spot := _spot_by(town.pos)
	if spot.is_empty():
		return 0.0
	var what: StringName = JobLooks.BUILDS.keys()[_rng.randi_range(0, JobLooks.BUILDS.size() - 1)]
	var plan: Array = JobLooks.BUILDS[what]
	j.what = String(what)
	j.to = JobBook.list(spot.at)
	j.yaw = spot.yaw
	j.to_name = town.name
	j.title = "%s for %s" % [plan[0], town.name]
	j.place = "%s (job %d)" % [j.title, int(j.id)]
	j.need = float(plan[2]) * (1.0 + 0.25 * float(size))
	j.text = "%s %s. Bring %s to the stakes and it goes up as you bring it." % [town.name, plan[1], "logs or planks" if what == &"logstore" else "planks"]
	return PER_M3 * float(j.need)

func _make_fell(j: Dictionary, size: int) -> float:
	var need := snappedf(_rng.randf_range(2.0, 3.0) * (1.0 + 0.5 * float(size)), 0.5)
	var grove := _grove()
	if grove.is_empty():
		return 0.0
	var town := _somewhere(grove.at)
	if town.is_empty():
		return 0.0
	var spot := _spot_by(town.pos)
	if spot.is_empty():
		return 0.0
	j.item = String(grove.item)
	j.from = JobBook.list(grove.at)
	j.from_name = "a grove by %s" % _nearest_place(grove.at)
	j.to = JobBook.list(spot.at)
	j.yaw = spot.yaw
	j.to_name = town.name
	j.need = need
	j.title = "%s for %s" % [String(grove.name), town.name]
	j.text = "%s needs %.1f m³ of %s, as logs or planks. There is plenty at %s. Leave it between the stakes at %s." % [
		town.name, need, String(grove.name).to_lower(), j.from_name, town.name]
	return (PER_M3 + _worth(grove.item)) * need

## What a cubic metre of a wood fetches: the job pays for the wood as well.
func _worth(item: StringName) -> float:
	var def := GameData.item(item)
	return def.value_per_m3 if def != null else 0.0

func _make_supply(j: Dictionary, size: int) -> float:
	var shop: Node3D = world.grocery_store if world.grocery_store != null else world.store
	var start := {"name": "the Grocery" if shop == world.grocery_store else "the Hardware Store", "pos": shop.global_position} if shop != null else {}
	if start.is_empty():
		start = _somewhere(Vector3.INF)
	if start.is_empty():
		return 0.0
	var camp := _somewhere(start.pos, 500.0)
	if camp.is_empty():
		return 0.0
	var a := _spot_by(start.pos)
	var b := _spot_by(camp.pos)
	if a.is_empty() or b.is_empty():
		return 0.0
	j.item = String(CRATE)
	j.from = JobBook.list(a.at)
	j.from_name = start.name
	j.to = JobBook.list(b.at)
	j.yaw = b.yaw
	j.to_name = camp.name
	j.need = 4 + 2 * size
	j.title = "Supplies for %s" % camp.name
	j.text = "%s is short of food and fuel. Load the %d crates waiting by %s and take them there." % [camp.name, int(j.need), start.name]
	return PER_CRATE * float(j.need)

# --- Finding places -----------------------------------------------------------------------

func _places() -> Array:
	var out: Array = []
	for poi: Dictionary in world.points_of_interest():
		if poi.kind in ["trade", "place"] and not ThreeSteps.BROKEN.has(poi.name) and not _is_race(poi.name):
			out.append(poi)
	return out

func _is_race(name: String) -> bool:
	return bool((terrain.works_done.get(name, {}) as Dictionary).get("race", false))

func _near_race(at: Vector3, within: float) -> bool:
	if world.races != null:
		for t in world.races.tracks:
			if terrain._distance_to_path(at, t._pts).x < within:
				return true
	return false

func _somewhere(not_near: Vector3, off: float = 250.0) -> Dictionary:
	var all := _places()
	for i in 12:
		if all.is_empty():
			return {}
		var p: Dictionary = all[_rng.randi_range(0, all.size() - 1)]
		if world.plot.global_position.distance_to(p.pos) > NEAREST and (not_near == Vector3.INF or not_near.distance_to(p.pos) > off):
			return p
	return {}

func _nearest_place(at: Vector3) -> String:
	var best := "home"
	var d := world.plot.global_position.distance_to(at)
	for p: Dictionary in _places():
		if at.distance_to(p.pos) < d:
			d = at.distance_to(p.pos)
			best = p.name
	return best

## Another job, or something one left, close to a point.
func _busy(at: Vector3, within: float) -> bool:
	for j: Dictionary in JobBook.taken + JobBook.offers:
		if JobBook.point(j.to).distance_to(at) < within or (not (j.from as Array).is_empty() and JobBook.point(j.from).distance_to(at) < within):
			return true
	for l: Dictionary in JobBook.left:
		if JobBook.point(l.at).distance_to(at) < within:
			return true
	return false

var _verges: Array = []         ## [point on a road, unit vector across it], every few metres

## Level, dry, open ground beside a road near a place, facing the road: {at, yaw}.
func _spot_by(pos: Vector3) -> Dictionary:
	if _verges.is_empty():
		for road: Dictionary in terrain.road_paths:
			var path: Array = road.path
			for k in path.size() - 1:
				var a: Vector3 = path[k]
				var b: Vector3 = path[k + 1]
				var dir := Vector3(b.x - a.x, 0, b.z - a.z)
				for n in maxi(1, int(dir.length() / 12.0)):
					if _near_race(a + dir * (float(n) * 12.0 / maxf(12.0, dir.length())), 24.0):
						continue
					_verges.append([a + dir * (float(n) * 12.0 / maxf(12.0, dir.length())), Vector3(-dir.z, 0, dir.x).normalized()])
	var near: Array = []
	for v: Array in _verges:
		var d := Vector2(v[0].x - pos.x, v[0].z - pos.z).length()
		if d < 170.0:
			near.append([d + _rng.randf() * 35.0, v[0], v[1]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in mini(near.size(), 40):
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		for s: float in [side, -side]:
			var out: Vector3 = near[k][2] * s
			for off: float in [13.0, 18.0]:
				var at := terrain.place((near[k][1] as Vector3) + out * off)
				if clear_ground(at):
					return {"at": at, "yaw": atan2(-out.x, -out.z)}
	return {}

func clear_ground(at: Vector3) -> bool:
	for d: Vector2 in [Vector2.ZERO, Vector2(5, 5), Vector2(-5, 5), Vector2(5, -5), Vector2(-5, -5)]:
		var x := at.x + d.x
		var z := at.z + d.y
		if terrain.water_depth(x, z) > 0.0 or absf(terrain.height_at(x, z) - at.y) > 0.75:
			return false
	if world.plot.contains_world(at, 12.0) or _busy(at, 16.0) or _near_race(at, 24.0) or terrain.road_gap(at) < RoadSurface.HALF + 6.0:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(11, 3.0, 11)
	q.shape = box
	q.transform = Transform3D(Basis(), at + Vector3(0, 2.8, 0))
	q.collision_mask = Layers.WORLD | Layers.MACHINE | Layers.TREE | Layers.VEHICLE
	if not world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	for f in world.tree_fields + world.rock_fields:
		# The trees and rocks not built yet, being far off: only the tiles here.
		var here: Vector3 = f.to_local(at)
		var looked := {}
		for d: Vector3 in [Vector3(7, 0, 7), Vector3(-7, 0, 7), Vector3(7, 0, -7), Vector3(-7, 0, -7)]:
			var key: Vector2i = f._tile_of(here + d)
			if looked.has(key):
				continue
			looked[key] = true
			for n: Dictionary in f._tiles.get(key, []):
				var p: Vector3 = (n.xform as Transform3D).origin
				if absf(p.x - here.x) < 7.0 and absf(p.z - here.z) < 7.0:
					return false
	return true

## A straight, dry, level stretch of road away from everything: {at, yaw}.
func _road_spot() -> Dictionary:
	var roads: Array = terrain.road_paths.filter(func(r: Dictionary) -> bool:
		return String(r.style) in ["asphalt", "dirt"] and (r.path as Array).size() > 2 and terrain._path_length(r.path) > 160.0 \
			and (r.path[0] as Vector3).distance_to(r.path[-1]) > 1.0)
	if roads.is_empty():
		return {}
	for i in 40:
		var path: Array = roads[_rng.randi_range(0, roads.size() - 1)].path
		var span := terrain._path_length(path)
		var d := _rng.randf_range(50.0, span - 50.0)
		var at := terrain._point_along(path, d)
		var a := terrain._point_along(path, d - 14.0)
		var b := terrain._point_along(path, d + 14.0)
		var dir := Vector3(b.x - a.x, 0, b.z - a.z)
		if dir.length() < 26.5 or world.plot.global_position.distance_to(at) < NEAREST * 1.5 or _busy(at, 60.0) or _near_race(at, 30.0):
			continue
		var ok := true
		for p: Vector3 in [a, at, b]:
			ok = ok and terrain.height_at(p.x, p.z) > terrain.lake_level(p.x, p.z) + 0.4
		ok = ok and absf(terrain.height_at(a.x, a.z) - terrain.height_at(b.x, b.z)) < 2.2
		for p: Dictionary in _places():
			ok = ok and at.distance_to(p.pos) > 55.0
		# Not where another road, or a race, crosses.
		for r: Dictionary in terrain.road_paths:
			ok = ok and (r.path == path or terrain._distance_to_path(at, r.path).x > 30.0)
		if ok:
			return {"at": terrain.place(at), "yaw": atan2(dir.x, dir.z)}
	return {}

## A stand of one kind of tree, no great way from a road: {at, item, name}.
func _grove() -> Dictionary:
	var fields: Array = world.tree_fields.filter(func(f: ResourceField) -> bool: return f.dormant.size() > 12)
	for i in 40:
		if fields.is_empty():
			return {}
		var f: ResourceField = fields[_rng.randi_range(0, fields.size() - 1)]
		var pick: Dictionary = f.dormant[_rng.randi_range(0, f.dormant.size() - 1)]
		if not pick.get("entry") is Dictionary:
			continue
		var kind := String(pick.entry.get("name", ""))
		var item := StringName(pick.entry.get("item", &""))
		var spot: Vector3 = (pick.xform as Transform3D).origin
		var at := f.to_global(spot)
		if item == &"" or kind == "Dead Snag" or world.plot.global_position.distance_to(at) < NEAREST or terrain.road_gap(at) > 160.0:
			continue
		var beside := 0
		for n: Dictionary in f._tiles.get(f._tile_of(spot), []):
			if n.get("entry") is Dictionary and n.entry.get("name", "") == kind and (n.xform as Transform3D).origin.distance_to(spot) < 60.0:
				beside += 1
		if beside >= 6:
			return {"at": terrain.place(at), "item": item, "name": GameData.item_name(item)}
	return {}

# --- What is seen ---------------------------------------------------------------------------

func _show() -> void:
	var live := {}
	for j: Dictionary in JobBook.taken:
		var id := int(j.id)
		live[id] = true
		if j.kind == "build" and j.what == "":
			continue                # the bridge has its own stakes
		if _sites.has(id):
			(_sites[id] as JobSite).task = j
			(_sites[id] as JobSite)._look(false)
			continue
		var site := JobSite.new()
		site.setup_task(j, self, manager, terrain)
		_sites[id] = site
		add_child(site)
		terrain.mark_blocked(site.position, 9.0)
	for id: int in _sites.keys():
		if not live.has(id):
			(_sites[id] as Node).queue_free()
			_sites.erase(id)
			_strewn.erase(id)
	var sig := hash(JobBook.left)
	if sig != _marks_sig:
		_marks_sig = sig
		for m: Node in _marks:
			m.queue_free()
		_marks.clear()
		for l: Dictionary in JobBook.left:
			_marks.append(_mark(l))
	if _board == null and JobBook.board.size() == 4:
		_board = _put_board(JobBook.point(JobBook.board), float(JobBook.board[3]))

func _mark(l: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Left"
	n.position = JobBook.point(l.at)
	n.rotation.y = float(l.yaw)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	n.add_child(body)
	var g := Greeble.new()
	JobLooks.draw(StringName(l.what), g, body, 1.0, JobLooks.behind(terrain, n.position, n.rotation.y) if l.what in ["logs", "crates"] else Vector3.ZERO)
	n.add_child(g.instance("Built"))
	if l.what == "roadsign":
		var t := Label3D.new()
		t.text = "ROAD OPEN\nthanks to the lumber yard"
		t.font_size = 48
		t.pixel_size = 0.0038
		t.outline_size = 0
		t.modulate = Color(0.95, 0.93, 0.85)
		t.position = Vector3(0, 1.55, 0.14)
		t.double_sided = false
		t.visibility_range_end = 80.0
		n.add_child(t)
	add_child(n)
	terrain.mark_blocked(n.position, 8.0)
	return n

func _place_board() -> void:
	var by: Node3D = world.store if world.store != null else world.plot
	for i in 6:
		var spot := _spot_by(by.global_position)
		if not spot.is_empty():
			JobBook.board = JobBook.list(spot.at) + [spot.yaw]
			JobBook.version += 1
			return

## The board jobs are pinned to: [E] opens the journal at them.
func _put_board(at: Vector3, yaw: float) -> Node3D:
	var n := RaceBoard.new()
	n.name = "JobBoard"
	n.collision_layer = Layers.WORLD
	n.collision_mask = 0
	n.position = at
	n.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 2.6, 0.3)
	cs.shape = box
	cs.position = Vector3(0, 1.3, 0)
	n.add_child(cs)
	var g := Greeble.new()
	for x: float in [-1.3, 1.3]:
		g.box(Vector3(0.16, 2.6, 0.16), Transform3D(Basis(), Vector3(x, 1.2, 0)), JobLooks.POST)
	g.box(Vector3(2.6, 1.4, 0.1), Transform3D(Basis(), Vector3(0, 1.55, 0)), JobLooks.BOARD)
	g.stuff = Greeble.Stuff.SHEET
	g.box(Vector3(3.1, 0.07, 0.8), Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, 2.62, 0.1)), JobLooks.TIN)
	g.stuff = Greeble.Stuff.CLOTH
	for k in 5:
		g.box(Vector3(0.4, 0.52, 0.02), Transform3D(Basis(Vector3.BACK, 0.06 * float(k % 3 - 1)), Vector3(-0.98 + 0.49 * float(k), 1.38 - 0.06 * float(k % 2), 0.065)), Color(0.94, 0.91, 0.82))
	n.add_child(g.instance("Board"))
	var t := Label3D.new()
	t.text = "JOBS"
	t.font = UITheme.display_font()
	t.font_size = 64
	t.pixel_size = 0.0052
	t.outline_size = 0
	t.modulate = Color(0.16, 0.11, 0.06)
	t.position = Vector3(0, 2.0, 0.07)
	t.double_sided = false
	t.visibility_range_end = 90.0
	n.add_child(t)
	n.prompt = func() -> String: return "Job board: %d jobs going - [E] read them" % JobBook.offers.size()
	n.act = func(p: Player) -> String:
		if p == world.player and world.hud != null:
			world.hud.open_journal("Jobs")
			return ""
		return "read the jobs in your journal"
	add_child(n)
	return n

## For the compass and the map: [name, where] for each job on. `slot` is
## which of them, `first` its starting place rather than where it ends.
static func marker(slot: int, first: bool) -> Variant:
	if slot >= JobBook.taken.size():
		return null
	var j: Dictionary = JobBook.taken[slot]
	if first:
		return null if (j.from as Array).is_empty() else ["Job: %s" % ("crates" if j.kind == "supply" else "fell here"), JobBook.point(j.from)]
	return ["Job: %s" % j.title, JobBook.point(j.to)]
