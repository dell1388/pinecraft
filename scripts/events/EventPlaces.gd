class_name EventPlaces
extends RefCounted

## Finds somewhere on whichever map is being played for an event to happen.
## Every search returns {} when there is nowhere, and the event is passed over.

const TRIES := 260

var world: World
var t: Terrain
var rng: RandomNumberGenerator
## Kept clear of: {at: Vector3, r}.
var taken: Array[Dictionary] = []

func _init(p_world: World, p_rng: RandomNumberGenerator) -> void:
	world = p_world
	t = p_world.terrain
	rng = p_rng

func home() -> Vector3:
	return world.plot.global_position if world.plot != null else Vector3.ZERO

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func free_of(p: Vector3, r: float) -> bool:
	for x in taken:
		if flat(x.at, p) < float(x.r) + r:
			return false
	return true

## Clear of the player's land, the shops, the outposts and the caves.
func open(p: Vector3, r: float) -> bool:
	if absf(p.x) > t.half_extent - 60.0 or absf(p.z) > t.half_extent - 60.0:
		return false
	if t.in_clear_zone(p.x, p.z, r + 12.0) or t._in_build_site(p.x, p.z) or t.in_cave_zone(p.x, p.z):
		return false
	for o in world.outposts:
		if is_instance_valid(o) and flat(o.global_position, p) < r + 26.0:
			return false
	for s in world.all_stores():
		if flat(s.global_position, p) < r + 24.0:
			return false
	for c in world.trade_posts:
		if flat(c.global_position, p) < r + 30.0:
			return false
	return free_of(p, r)

func away(p: Vector3, metres: float) -> bool:
	for who in world.players():
		if flat(who.global_position, p) < metres:
			return false
	for v in world.vehicles():
		if flat(v.global_position, p) < metres:
			return false
	return true

func dry(p: Vector3) -> bool:
	return t.water_depth(p.x, p.z) <= 0.0

## Fairly level, dry ground `r` across, off the roads.
func level(p: Vector3, r: float, steep: float = 0.3) -> bool:
	var lo := t.height_at(p.x, p.z)
	var hi := lo
	for ring in [0.5, 1.0]:
		for k in 8:
			var a := TAU * float(k) / 8.0
			var q := p + Vector3(cos(a), 0, sin(a)) * r * float(ring)
			if not dry(q) or t.is_road(q.x, q.z):
				return false
			var h := t.height_at(q.x, q.z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo <= maxf(1.2, r * steep)

func ring_point(centre: Vector3, near: float, far: float) -> Vector3:
	var a := rng.randf() * TAU
	var d := sqrt(lerpf(near * near, far * far, rng.randf()))
	return centre + Vector3(cos(a), 0, sin(a)) * d

## Open ground: {at, yaw}, facing the nearest road.
func open_spot(biomes: Array, near: float, far: float, r: float, centre: Vector3 = Vector3.INF, steep: float = 0.3) -> Dictionary:
	var c := home() if centre == Vector3.INF else centre
	for i in TRIES * 3:
		# Harder to please at first, then take what there is.
		var slack := steep * (1.0 + float(i) / float(TRIES))
		var p := ring_point(c, near, minf(far, t.half_extent * 1.3))
		if not biomes.is_empty() and not _in(biomes, t.biome_at(p.x, p.z)):
			continue
		if not dry(p) or not open(p, r) or not level(p, r, slack):
			continue
		p = t.place(p)
		return {"at": p, "yaw": facing_road(p)}
	return {}

static func _in(biomes: Array, b: int) -> bool:
	for x in biomes:
		if int(x) == b:
			return true
	return false

func facing_road(p: Vector3) -> float:
	var road := t._nearest_road_point(p)
	var to: Vector3 = road.at if not road.is_empty() else home()
	return atan2(to.x - p.x, to.z - p.z)

## A point on a road: {at, yaw}, +Z along the road. `steep` wants high ground
## close beside it. Not on a race track, by a bridge or at the player's gate.
func road_spot(biomes: Array, near: float, far: float, clear: float, steep: bool = false) -> Dictionary:
	var ways: Array = []
	var total := 0.0
	for road: Dictionary in t.road_paths:
		var path: Array = road.path
		var long := t._path_length(path)
		if long < 60.0 or String(road.style) in ["ice", "track"]:
			continue
		total += long
		ways.append([path, total, long])
	if ways.is_empty():
		return {}
	var best := {}
	var best_rise := 2.5
	for i in TRIES * 2:
		var pick := rng.randf() * total
		var way: Array = ways[0]
		for w: Array in ways:
			way = w
			if float(w[1]) >= pick:
				break
		var d := rng.randf_range(24.0, float(way[2]) - 24.0)
		var p := t._point_along(way[0], d)
		var home_d := flat(p, home())
		if home_d < near or home_d > far or not _in(biomes, t.biome_at(p.x, p.z)):
			continue
		if not t.is_road(p.x, p.z) or not dry(p) or _by_bridge(p, 26.0) or _on_track(p) or not open(p, 4.0) or not away(p, clear):
			continue
		var q := t._point_along(way[0], d + 5.0)
		var dir := Vector3(q.x - p.x, 0, q.z - p.z).normalized()
		if dir == Vector3.ZERO:
			continue
		var out := {"at": t.place(p), "yaw": atan2(dir.x, dir.z)}
		if not steep:
			return out
		var side := Vector3.UP.cross(dir) * 16.0
		var rise := maxf(t.height_at(p.x + side.x, p.z + side.z), t.height_at(p.x - side.x, p.z - side.z)) - t.height_at(p.x, p.z)
		if rise > best_rise:
			best_rise = rise
			best = out
			if rise > 7.0:
				break
	return best

func _by_bridge(p: Vector3, r: float) -> bool:
	for b in world.bridges:
		var on := Geometry3D.get_closest_point_to_segment(p, b.from_point, b.to_point)
		if flat(on, p) < r:
			return true
	return false

func _on_track(p: Vector3) -> bool:
	if world.races == null:
		return false
	for track in world.races.tracks:
		if track._off_track(p) < 30.0:
			return true
	return false

## Where the land meets open water: {at, yaw} with +Z out to the water, which
## is `deep` metres deep `reach` metres out.
func shore_spot(near: float, far: float, r: float, reach: float = 26.0, deep: float = 1.6) -> Dictionary:
	for i in TRIES * 8:
		var p := ring_point(home(), near, minf(far, t.half_extent * 1.35))
		if absf(p.x) > t.half_extent - 80.0 or absf(p.z) > t.half_extent - 80.0:
			continue
		var over := t.height_at(p.x, p.z) - t.lake_level(p.x, p.z)
		if over < 0.25 or over > 1.9:
			continue
		var a := rng.randf() * TAU
		for k in 8:
			var dir := Vector3(sin(a + TAU * float(k) / 8.0), 0, cos(a + TAU * float(k) / 8.0))
			var q := p + dir * reach
			var back := p - dir * r
			if t.water_depth(q.x, q.z) < deep or t.water_depth(q.x + dir.x * 14.0, q.z + dir.z * 14.0) < deep:
				continue
			if not dry(back) or absf(t.height_at(back.x, back.z) - t.height_at(p.x, p.z)) > 4.0:
				continue
			if not open(p, r) or t.is_road(p.x, p.z) or _by_bridge(p, 45.0):
				continue
			return {"at": t.place(p), "yaw": atan2(dir.x, dir.z)}
	return {}

## Across a river: {at (the middle, at the water's level), yaw (+Z across it),
## half (from the middle to dry bank), width, ford}. `ford` true wants one of
## the river's shallow crossings, false somewhere too deep to drive.
func river_spot(ford: bool) -> Dictionary:
	var found: Array[Dictionary] = []
	for river: Dictionary in t.rivers:
		var path: Array = river.path
		var long := t._path_length(path)
		var marks: Array = []
		if ford:
			for f in river.get("fords", []):
				marks.append(float(f.at))
		if not ford or marks.is_empty():
			for i in 60:
				marks.append(rng.randf_range(30.0, maxf(31.0, long - 30.0)))
		for d: float in marks:
			var p := t._point_along(path, d)
			var q := t._point_along(path, d + 6.0)
			var along := Vector3(q.x - p.x, 0, q.z - p.z).normalized()
			if along == Vector3.ZERO or absf(p.x) > t.half_extent - 90.0 or absf(p.z) > t.half_extent - 90.0:
				continue
			var depth := t.water_depth(p.x, p.z)
			if depth < (0.15 if ford else 1.0) or not open(p, 14.0) or (not ford and _by_bridge(p, 40.0)):
				continue
			var across := Vector3.UP.cross(along)
			var banks := [0.0, 0.0]
			for s in 2:
				var w := 3.0
				while w < 34.0 and not dry(p + across * w * (1.0 if s == 0 else -1.0)):
					w += 1.5
				banks[s] = w
			if banks[0] >= 34.0 or banks[1] >= 34.0:
				continue
			var mid := p + across * (float(banks[0]) - float(banks[1])) * 0.5
			var up := t.lake_level(p.x, p.z)
			var out := {"at": Vector3(mid.x, up, mid.z), "yaw": atan2(across.x, across.z),
				"half": (float(banks[0]) + float(banks[1])) * 0.5, "width": float(river.width), "ford": ford}
			# Banks a truck can get down.
			var steep := 0.0
			for s in [-1.0, 1.0]:
				var b: Vector3 = mid + across * s * (float(out.half) + 4.0)
				steep = maxf(steep, t.height_at(b.x, b.z) - up)
			if steep > 5.0:
				continue
			found.append(out)
			if found.size() > 12:
				break
	if found.is_empty():
		return {}
	return found[rng.randi() % found.size()]

## Still water wide enough to be worth driving over: {at (at its level), yaw}.
func lake_spot(r: float) -> Dictionary:
	for i in TRIES * 6:
		var p := ring_point(home(), 120.0, t.half_extent)
		if absf(p.x) > t.half_extent - r - 40.0 or absf(p.z) > t.half_extent - r - 40.0 or t.water_depth(p.x, p.z) < 0.9:
			continue
		var up := t.water_surface(p.x, p.z)
		var wet := 0
		var shore := 0
		for k in 16:
			var a := TAU * float(k) / 16.0
			var q := p + Vector3(cos(a), 0, sin(a)) * r * 0.42
			var e := p + Vector3(cos(a), 0, sin(a)) * r * 0.95
			if t.water_depth(q.x, q.z) > 0.3 and absf(t.water_surface(q.x, q.z) - up) < 0.05:
				wet += 1
			if dry(e) and t.height_at(e.x, e.z) < up + 5.0:
				shore += 1
		# Water in the middle, land to come off onto on more than one side.
		if wet < 12 or shore < 6 or not free_of(p, r) or _by_bridge(p, r) or not away(p, 60.0):
			continue
		return {"at": Vector3(p.x, up, p.z), "yaw": 0.0}
	return {}

## The towns and trading places: [{name, at}].
func towns() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for o in world.outposts:
		if not is_instance_valid(o) or o is RaceTrack:
			continue
		if (o is Settlement and (o as Settlement).houses > 0) or o.kind == Outpost.Kind.TRADING_POST:
			out.append({"name": o.place_name, "at": o.global_position})
	for tp in world.trade_posts:
		out.append({"name": tp.title().capitalize(), "at": tp.global_position})
	if world.store != null:
		out.append({"name": "The Hardware Store", "at": world.store.global_position})
	return out

## Room beside a town: {at, yaw, town}.
func town_spot(r: float) -> Dictionary:
	var all := towns()
	while not all.is_empty():
		var i := rng.randi() % all.size()
		var town := all[i]
		all.remove_at(i)
		var s := open_spot([], 30.0, 130.0, r, town.at)
		if not s.is_empty():
			s["town"] = town.name
			return s
	return {}
