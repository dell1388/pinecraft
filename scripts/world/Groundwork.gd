class_name Groundwork
extends RefCounted

## The ground under the newer places: levelled sites, channels cut round a
## grove, pools, race tracks and the tracks out to them.
##
## Done after everything else about the land is settled - the roads, the
## outposts, the cave mouths - and never within reach of any of it, so adding
## a place here moves nothing that was there before. What is asked for is
## `Terrain.works`; where it went is `Terrain.works_done`, by name, and the
## water it holds is `Terrain.inland`.
##
## Kinds of work, each {name, kind, ...}:
##   site    a level patch: around, within, radius; `high` likes a hilltop,
##           `shore` wants the sea beside it (its `out` is the way to the water)
##   moat    a level island of `inner` metres, a channel `channel` wide round
##           it `depth` metres deep, wet (`water`) or dry
##   wall    the same the other way up: a ridge `height` high, with one gap
##   pool    still water `radius` across the middle, `depth` deep
##   track   a race track through `points` (`loop` closes it)
##   climb   a road worked out over the land through `route`
## `spur` on a site, moat or wall lays a dirt road to it from the nearest road.

const MARGIN := 24.0            ## metres a work eases back into the country over
const WATER_UNDER := 0.6        ## a channel's water stands this far under its rim

var t: Terrain

func _init(p_terrain: Terrain) -> void:
	t = p_terrain

func run() -> void:
	# Cells nothing here may touch: the built places and the cave mouths.
	var kept := t._road_core.duplicate()
	_protect(t._road_core)
	for w: Dictionary in t.works:
		match String(w.kind):
			"site", "moat", "wall", "pool":
				_place(w)
	var spurs: Array = []
	var links: Array = []
	# Crossing the water out here is the player's job, not a road's.
	t._keep_dry = true
	for w: Dictionary in t.works:
		match String(w.kind):
			"track":
				_track(w)
			"climb":
				_climb(w)
			"abutments":
				_abutments(w)
			"link":
				links.append(w)
			_:
				if w.get("spur", false) and t.works_done.has(w.name):
					spurs.append(w.name)
	_spurs(spurs)
	for w: Dictionary in links:
		_link(w)
	t._keep_dry = false
	t._no_road.clear()
	for i in kept.size():
		if t._road_core[i] == 2:
			t._road_core[i] = kept[i]

## Marks every cell of a built place or cave mouth as already laid, which the
## grading leaves alone.
func _protect(core: PackedByteArray) -> void:
	var spots: Array = []
	for bs in t.build_sites:
		spots.append([bs.centre, float(bs.radius) + 3.0])
	for cave in t.caves:
		var e: Vector3 = cave.entrance
		spots.append([e + (cave.dir as Vector3) * 18.0, 34.0])
	for s in spots:
		_each_cell(s[0], s[1], func(i: int, _d: float, _x: float, _z: float) -> void:
			if t._road_core[i] == 0:
				t._road_core[i] = 2)

func _each_cell(c: Vector3, reach: float, fn: Callable) -> void:
	for iz in range(maxi(0, int(floor(t._grid_coord(c.z - reach)))), mini(t._cells, int(ceil(t._grid_coord(c.z + reach)))) + 1):
		for ix in range(maxi(0, int(floor(t._grid_coord(c.x - reach)))), mini(t._cells, int(ceil(t._grid_coord(c.x + reach)))) + 1):
			var x := -t.half_extent + float(ix) * Terrain.CELL
			var z := -t.half_extent + float(iz) * Terrain.CELL
			var d := Vector2(x - c.x, z - c.z).length()
			if d <= reach:
				fn.call(t._index(ix, iz), d, x, z)

# --- Places --------------------------------------------------------------------

## How far a work reaches from its middle, before it eases into the country.
static func reach_of(w: Dictionary) -> float:
	match String(w.kind):
		"moat", "wall":
			return float(w.inner) + float(w.channel)
	return float(w.radius)

func _place(w: Dictionary) -> void:
	var at: Variant = _find(w)
	if at == null:
		push_warning("Groundwork: no room for %s" % w.name)
		return
	var c: Vector3 = at
	var reach := reach_of(w)
	var done := {"at": c, "kind": String(w.kind), "reach": reach}
	match String(w.kind):
		"moat":
			_moat(c, w, done)
		"wall":
			_wall(c, w, done)
		"pool":
			_pool(c, w, done)
		_:
			_level(c, reach)
	if w.has("shore"):
		done["out"] = _way_to_sea(c)
	t.works_done[String(w.name)] = done
	# A road stops nine tenths of the way out from the middle: on a channel's
	# rim, that is, and not over it.
	var rim := (reach + 6.0) / 0.9 if w.kind == "moat" else reach
	t.build_sites.append({"centre": c, "radius": rim, "done": true, "work": true})
	_each_cell(c, reach + 3.0, func(i: int, _d: float, _x: float, _z: float) -> void:
		if t._road_core[i] == 0:
			t._road_core[i] = 2)

## The flattest free ground near where it is wanted.
func _find(w: Dictionary) -> Variant:
	var around: Vector2 = w.around
	var within := float(w.within)
	var reach := reach_of(w)
	var best: Variant = null
	var best_score := -INF
	var stride := int(maxf(6.0, within / 14.0) / Terrain.CELL) * Terrain.CELL
	stride = maxf(Terrain.CELL, stride)
	var n := int(within / stride)
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var off := Vector2(ix, iz) * stride
			if off.length() > within:
				continue
			# On the grid, so the shapes cut are the shapes asked for.
			var p := Vector3(snappedf(around.x + off.x, Terrain.CELL), 0.0, snappedf(around.y + off.y, Terrain.CELL))
			var score := _score(p, reach, w)
			if score > best_score:
				best_score = score
				best = p
	if best == null:
		return null
	var at: Vector3 = best
	at.y = maxf(t.lake_level(at.x, at.z) + 0.6, snappedf(_mean(at, reach), 0.25))
	return at

func _mean(p: Vector3, radius: float) -> float:
	return t._mean_height(p, radius)

func _score(p: Vector3, reach: float, w: Dictionary) -> float:
	if w.has("biomes") and not (w.biomes as Array).has(int(t.biome_at(p.x, p.z))):
		return -INF
	for bs in t.build_sites:
		var c: Vector3 = bs.centre
		if Vector2(p.x - c.x, p.z - c.z).length() < float(bs.radius) * 1.45 + reach + 16.0:
			return -INF
	for cave in t.caves:
		var e: Vector3 = (cave.entrance as Vector3) + (cave.dir as Vector3) * 18.0
		if Vector2(p.x - e.x, p.z - e.z).length() < reach + MARGIN + 40.0:
			return -INF
	var lo := INF
	var hi := -INF
	for ring in [0.0, 0.5, 1.0, -1.0]:
		var r: float = reach + 12.0 if ring < 0.0 else reach * ring
		for i in (1 if ring == 0.0 else 12):
			var a := TAU * float(i) / 12.0
			var x := p.x + cos(a) * r
			var z := p.z + sin(a) * r
			var h := t.height_at(x, z)
			if t.is_road(x, z):
				return -INF
			if ring < 0.0:
				continue
			if h < t.lake_level(x, z) + 0.4 or not t._feature_at(x, z).is_empty():
				return -INF
			lo = minf(lo, h)
			hi = maxf(hi, h)
	var score := -(hi - lo)
	if w.get("high", false):
		score += t.height_at(p.x, p.z) * 0.6
	if w.has("shore"):
		# The nearer the sea the better, but standing out of it.
		var out := _way_to_sea(p)
		if out == Vector3.ZERO:
			return -INF
		score -= _sea_distance(p, out) * 0.5
	return score

func _sea_distance(p: Vector3, dir: Vector3) -> float:
	var d := 0.0
	while d < 120.0:
		var q := p + dir * d
		if t.height_at(q.x, q.z) < Terrain.WATER_LEVEL - 0.6:
			return d
		d += 3.0
	return INF

func _way_to_sea(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := 90.0
	for i in 16:
		var dir := Vector3(cos(TAU * i / 16.0), 0.0, sin(TAU * i / 16.0))
		var d := _sea_distance(p, dir)
		if d < best_d:
			best_d = d
			best = dir
	return best

func _shape(i: int, h: float, d: float, edge: float) -> void:
	if t._road_core[i] != 0:
		return
	var k := smoothstep(0.0, 1.0, clampf((d - edge) / MARGIN, 0.0, 1.0))
	t._heights[i] = lerpf(h, t._heights[i], k)

## Level in the middle, where the buildings stand; from there out the land's
## own rises and dips come back, so it is a clearing and not a pad.
func _level(c: Vector3, radius: float) -> void:
	var flat := maxf(minf(radius, 12.0), radius * 0.6) + 3.0
	_each_cell(c, flat + MARGIN, func(i: int, d: float, _x: float, _z: float) -> void:
		_shape(i, c.y, d, flat))

## An island in a channel. The banks take a third of the channel each side
## (never less than a grid cell), the bed is what is left in the middle.
func _moat(c: Vector3, w: Dictionary, done: Dictionary) -> void:
	var inner := float(w.inner)
	var outer := inner + float(w.channel)
	var bed := c.y - float(w.depth)
	var bank := maxf(Terrain.CELL, float(w.channel) * float(w.get("bank", 0.33)))
	_each_cell(c, outer + 3.0 + MARGIN, func(i: int, d: float, _x: float, _z: float) -> void:
		var h := c.y
		if d > inner and d < outer:
			var up := minf(d - inner, outer - d)
			h = lerpf(c.y, bed, clampf(up / bank, 0.0, 1.0))
		_shape(i, h, d, outer + 3.0)
		if t._road_core[i] == 0:
			t._work_cells[i] = 1)
	done["inner"] = inner
	done["outer"] = outer
	done["bed"] = bed
	if w.get("water", false):
		t.inland.append({"name": String(w.name), "centre": Vector2(c.x, c.z), "inner": inner, "outer": outer,
			"surface": c.y - float(w.get("under", WATER_UNDER)), "lowered": 0.0})
	if w.has("feed"):
		_feed(c, w, done, outer)

## The brook that fills a channel: from a spring uphill of it, down a shallow
## cut of its own to the channel. `dam` is where it can be stopped.
func _feed(c: Vector3, w: Dictionary, done: Dictionary, outer: float) -> void:
	var length := float(w.feed)
	var best := Vector3.RIGHT
	var best_h := -INF
	# Round the back, out of the way of the road in.
	var road := _toward_road(c)
	for i in 24:
		var dir := Vector3(cos(TAU * i / 24.0), 0.0, sin(TAU * i / 24.0))
		var end := c + dir * (outer + length)
		var h := t.height_at(end.x, end.z)
		if dir.dot(road) > 0.0:
			continue
		for s in 6:
			var q := c + dir * (outer + length * float(s + 1) / 6.0)
			if t._road_core[_cell_at(q)] != 0 or t.height_at(q.x, q.z) < c.y - 1.0:
				h = -INF
		if h > best_h:
			best_h = h
			best = dir
	var from := c + best * (outer + length)
	var to := c + best * (outer - 6.0)
	var low := c.y - float(w.get("under", WATER_UNDER))
	var top := clampf(best_h - WATER_UNDER, low, low + 5.0)
	var path := [Vector3(from.x, 0, from.z), Vector3(to.x, 0, to.z)]
	var span := t._path_length(path)
	var near := t._cells_near(path, 5.0 + 9.0)
	for i in near:
		if t._road_core[i] != 0:
			continue
		var d: float = near[i].x
		var surface := lerpf(top, low, float(near[i].y) / span)
		var k := smoothstep(0.0, 1.0, clampf((d - 5.0) / 9.0, 0.0, 1.0))
		t._heights[i] = minf(t._heights[i], lerpf(surface - 1.3, maxf(t._heights[i], surface + 0.4), k))
		t._work_cells[i] = 1
		if d < 9.0:
			t._road_core[i] = 2
	# Dammed two thirds of the way down, where the cut has banks to build
	# between: the water above stays up, the water below is let down.
	var u := clampf((length * 0.65) / span, 0.0, 1.0)
	var dam := from.lerp(to, u)
	dam.y = lerpf(top, low, u)
	t.inland.append({"name": "%s Upper Brook" % w.name, "from": Vector2(from.x, from.z), "to": Vector2(dam.x, dam.z),
		"half": 7.0, "surface": top, "end": dam.y, "lowered": 0.0})
	t.inland.append({"name": "%s Brook" % w.name, "from": Vector2(dam.x, dam.z), "to": Vector2(to.x, to.z),
		"half": 7.0, "surface": dam.y, "end": low, "lowered": 0.0})
	done["feed"] = best
	done["dam"] = dam

func _cell_at(p: Vector3) -> int:
	return t._index(clampi(int(round(t._grid_coord(p.x))), 0, t._cells), clampi(int(round(t._grid_coord(p.z))), 0, t._cells))

## A ridge round a level floor, with one way in through it.
func _wall(c: Vector3, w: Dictionary, done: Dictionary) -> void:
	var inner := float(w.inner)
	var outer := inner + float(w.channel)
	var height := float(w.height)
	var gap: Vector3 = _toward_road(c)
	_each_cell(c, outer + 3.0 + MARGIN, func(i: int, d: float, x: float, z: float) -> void:
		var h := c.y
		if d > inner and d < outer + 3.0:
			var up := minf(d - inner, outer + 3.0 - d)
			var rel := Vector3(x - c.x, 0.0, z - c.z)
			var aside := absf(rel.dot(Vector3(-gap.z, 0.0, gap.x)))
			var open := rel.dot(gap) > 0.0 and aside < 9.0
			if not open:
				h = c.y + height * smoothstep(0.0, 1.0, clampf(up / 9.0, 0.0, 1.0))
		_shape(i, h, d, outer + 3.0)
		if t._road_core[i] == 0:
			t._work_cells[i] = 1)
	done["inner"] = inner
	done["outer"] = outer
	done["gap"] = gap
	t._no_road.append([Vector2(c.x, c.z), outer + 4.0])

func _toward_road(c: Vector3) -> Vector3:
	var near := t._nearest_road_point(c)
	var to: Vector3 = near.at if not near.is_empty() else Vector3.ZERO
	return Vector3(to.x - c.x, 0.0, to.z - c.z).normalized()

func _pool(c: Vector3, w: Dictionary, done: Dictionary) -> void:
	var pool := float(w.pool)
	var depth := float(w.depth)
	_each_cell(c, float(w.radius) + 3.0 + MARGIN, func(i: int, d: float, _x: float, _z: float) -> void:
		var k := smoothstep(0.0, 1.0, clampf((d - pool * 0.45) / (pool * 0.55), 0.0, 1.0))
		_shape(i, lerpf(c.y - WATER_UNDER - depth, c.y, k), d, float(w.radius) + 3.0)
		if t._road_core[i] == 0:
			t._work_cells[i] = 1)
	done["pool"] = pool
	t.inland.append({"name": String(w.name), "centre": Vector2(c.x, c.z), "inner": 0.0, "outer": pool,
		"surface": c.y - WATER_UNDER, "lowered": 0.0})

# --- Roads -----------------------------------------------------------------------

## A smooth line through the points, a point every few metres.
static func curve(points: Array, loop: bool) -> Array:
	var n := points.size()
	var out: Array = []
	for i in (n if loop else n - 1):
		var get_p := func(k: int) -> Vector3:
			return points[posmod(k, n)] if loop else points[clampi(k, 0, n - 1)]
		var p0: Vector3 = get_p.call(i - 1)
		var p1: Vector3 = get_p.call(i)
		var p2: Vector3 = get_p.call(i + 1)
		var p3: Vector3 = get_p.call(i + 2)
		var steps := maxi(2, int(p1.distance_to(p2) / 8.0))
		for k in steps:
			var u := float(k) / float(steps)
			out.append(p1.cubic_interpolate(p2, p0, p3, u))
	out.append(points[0] if loop else points[n - 1])
	return out

func _track(w: Dictionary) -> void:
	var pts: Array = (w.points as Array).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0.0, p.y))
	_lay(w, curve(pts, bool(w.get("loop", false))))

func _climb(w: Dictionary) -> void:
	var pts: Array = (w.get("route", []) as Array).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0.0, p.y))
	if w.has("from") and t.works_done.has(w.from):
		# Out through the side of the place that faces where it is going.
		var here: Dictionary = t.works_done[w.from]
		var next: Vector3 = pts[0] if not pts.is_empty() else t.works_done[w.to].at
		var dir := Vector3(next.x - here.at.x, 0.0, next.z - here.at.z).normalized()
		pts.push_front(Vector3(here.at.x, 0.0, here.at.z) + dir * float(here.reach) * 0.9)
	if w.has("to") and t.works_done.has(w.to):
		pts.append(Vector3(t.works_done[w.to].at.x, 0.0, t.works_done[w.to].at.z))
	var path: Array = [pts[0]]
	for i in pts.size() - 1:
		var leg := t._route(pts[i], pts[i + 1], false)
		for k in range(1, leg.size()):
			path.append(leg[k])
	var first: Vector3 = pts[1] - pts[0]
	path = t._drive_path(t._smooth_path(path), first.normalized())
	if w.has("to") and t.works_done.has(w.to):
		var to: Dictionary = t.works_done[w.to]
		path = t._stop_at(path, to.at, float(to.reach) * 0.9)
		w["end_level"] = (to.at as Vector3).y
	_lay(w, path)

func _lay(w: Dictionary, path: Array) -> void:
	var road := {"path": path, "bridge": false, "style": String(w.get("style", "track"))}
	if w.get("race", false):
		road["flat"] = [16.0, 14.0, 110.0]
		road["loop"] = bool(w.get("loop", false))
	if w.has("end_level"):
		road["end_level"] = w.end_level
		road["hold_end"] = 6.0
	t.road_paths.append({"path": path, "style": road.style, "bridge": false, "trim": float(w.get("trim", 0.0))})
	t._grade_roads([road])
	var laid: Array = []
	var entry: Dictionary = t.road_paths[t.road_paths.size() - 1]
	var span := float(entry.span)
	var n := maxi(2, int(span / 8.0))
	for k in n + 1:
		var p := t._point_along(path, span * float(k) / float(n))
		p.y = t._profile_height(entry.profile, span * float(k) / float(n), span)
		laid.append(p)
	t.works_done[String(w.name)] = {"kind": String(w.kind), "path": laid, "span": span, "at": laid[0],
		"loop": bool(w.get("loop", false)), "race": bool(w.get("race", false)), "reach": Terrain.ROAD_HALF_WIDTH}

## A dirt road from the end of a track, or a place, to the nearest road there
## is: `to` names it, `last` takes a track's far end rather than its start.
func _link(w: Dictionary) -> void:
	var done: Dictionary = t.works_done.get(w.to, {})
	if done.is_empty():
		return
	var end: Vector3 = done.at
	if w.get("last", false):
		end = (done.path as Array)[-1]
	var near := t._nearest_road_point(end)
	if near.is_empty():
		return
	var from: Vector3 = near.at
	var path: Array
	if w.has("via"):
		# Drawn by hand: from the road by its first point, through the rest,
		# onto the track's own line.
		var pts: Array = (w.via as Array).map(func(p: Vector2) -> Vector3: return Vector3(p.x, 0.0, p.y))
		var join := t._nearest_road_point(pts[0])
		pts[0] = Vector3(join.at.x, 0.0, join.at.z)
		var flat: Array = (done.path as Array).map(func(p: Vector3) -> Vector3: return Vector3(p.x, 0.0, p.z))
		pts.append(t._point_along(flat, t._distance_to_path(pts[-1], flat).y))
		path = curve(pts, false)
	elif float(near.d) < 90.0:
		path = curve([Vector3(from.x, 0, from.z), Vector3(from.x, 0, from.z).lerp(Vector3(end.x, 0, end.z), 0.5), Vector3(end.x, 0, end.z)], false)
	else:
		path = t._smooth_path(t._route(Vector3(from.x, 0, from.z), Vector3(end.x, 0, end.z), false))
	var road := w.duplicate()
	road["style"] = "dirt"
	road["trim"] = RoadSurface.HALF + 1.0
	if done.kind == "site":
		path = t._stop_at(path, done.at, float(done.reach) * 0.9)
		road["end_level"] = (done.at as Vector3).y
	_lay(road, path)

## Two level ends either side of a river, for a bridge to be mended between:
## `over` a point on the river, `across` the way it is crossed, `half` how far
## each end stands from the middle.
func _abutments(w: Dictionary) -> void:
	var mid: Vector2 = w.over
	var dir: Vector2 = (w.across as Vector2).normalized()
	var half := float(w.half)
	var ends: Array = []
	var level := -INF
	for s in [-1.0, 1.0]:
		var p: Vector2 = mid + dir * s * (half + 7.0)
		level = maxf(level, _mean(Vector3(p.x, 0, p.y), 6.0))
		ends.append(p)
	# Over the water it crosses, however high that stands.
	var water := maxf(0.0, t.lake_level(mid.x, mid.y))
	level = snappedf(clampf(level, water + 3.0, water + 14.0), 0.25)
	for k in 2:
		var c := Vector3(ends[k].x, level, ends[k].y)
		_level(c, 7.0)
		var name := "%s %s" % [w.name, ["West", "East"][k]]
		t.works_done[name] = {"at": c, "kind": "site", "reach": 7.0}
		t.build_sites.append({"centre": c, "radius": 7.0, "done": true, "work": true})
	var a := Vector3(mid.x - dir.x * half, level, mid.y - dir.y * half)
	var b := Vector3(mid.x + dir.x * half, level, mid.y + dir.y * half)
	t.works_done[String(w.name)] = {"kind": "abutments", "at": (a + b) * 0.5, "a": a, "b": b, "reach": half}

## Dirt roads out to the places that asked, from the nearest road there is.
func _spurs(names: Array) -> void:
	if names.is_empty():
		return
	var old_spurs := t.spur_sites
	var old_drives := t.driveways
	var old_found := t.found_sites
	var before := t.road_ends.duplicate()
	t.driveways = []
	t.found_sites = {}
	for n in names:
		var w: Dictionary = t.works_done[n]
		t.found_sites[n] = w.at
		if w.has("gap"):
			# To the gap in the wall, not to the middle over it.
			t.found_sites[n] = (w.at as Vector3) + (w.gap as Vector3) * (float(w.outer) + 14.0)
		t.spur_sites = [n]
		t._grade_roads(t._spur_roads())
		if t.road_ends.has(n):
			t.works_done[n]["road_end"] = t.road_ends[n]
	t.spur_sites = old_spurs
	t.driveways = old_drives
	t.found_sites = old_found
	t.road_ends = before
