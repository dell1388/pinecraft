class_name FrontierBuilder
extends RefCounted

## Puts the newer places up on the ground Groundwork made for them: what
## stands there, the crossings the player builds, the good wood behind them,
## the loose slope and the water. Called once by the world as it loads.

const PLACES := {
	"Abandoned Mine Camp": FrontierPlace.Look.MINE_CAMP,
	"Redsand Oasis": FrontierPlace.Look.OASIS,
	"Ranger Station": FrontierPlace.Look.RANGER,
	"Buried Caravan": FrontierPlace.Look.CARAVAN,
	"Summit Shrine": FrontierPlace.Look.SHRINE,
	"Smugglers' Dock": FrontierPlace.Look.DOCK,
	"Star Crater Dig": FrontierPlace.Look.DIG,
	"Raven's Table": FrontierPlace.Look.RAVEN,
	"Beaver Eyot": FrontierPlace.Look.BEAVER,
	"Old Root Island": FrontierPlace.Look.ROOTS,
	"Cinder Ledge": FrontierPlace.Look.CINDER,
	"The Needle's Eye": FrontierPlace.Look.NEEDLE,
}

## The wood in each: the kinds, how many stand at once, and how long one that
## is cut takes to be replaced (seconds).
const GROVES := {
	"Raven's Table": {"kinds": ["Redwood", "Ebony", "Cherry Blossom"], "quota": 14},
	"Beaver Eyot": {"kinds": ["Cherry Blossom", "Ebony", "Maple"], "quota": 14},
	"Old Root Island": {"kinds": ["Spirit Tree", "Spirit Tree", "Willow"], "quota": 12},
	"Cinder Ledge": {"kinds": ["Emberbark"], "quota": 9},
	"The Needle's Eye": {"kinds": ["Baobab", "Desert Ironwood", "Desert Ironwood"], "quota": 14},
}

## Things the player builds that go by another name than their place's.
const WORK_NAMES := {
	"Raven's Table": "Raven's Bridge",
	"Beaver Eyot": "Beaver Brook Dam",
	"Abandoned Mine Camp": "Old Shaft",
}

static var REFILL: float = Balance.num("frontier.grove_refill_seconds", 75.0)
static var PLANKS_M3: float = Balance.num("frontier.bridge_planks_m3", 5.0)
static var LOGS_M3: float = Balance.num("frontier.log_bridge_m3", 8.0)
static var DAM_M3: float = Balance.num("frontier.dam_m3", 6.0)
static var SHAFT_M3: float = Balance.num("frontier.shaft_props_m3", 2.0)
static var CACHE_SHARE: float = Balance.num("frontier.cache_reward_share", 0.7)

## The same tables for the map being played.
static func places() -> Dictionary:
	return ThreeSteps.LOOKS if WorldMap.is_steps() else PLACES

static func groves() -> Dictionary:
	return ThreeSteps.GROVES if WorldMap.is_steps() else GROVES

## Before anything is planted: no tree or tuft in the way of a crossing, on a
## broken road's end, or standing in the brook.
static func keep_clear(t: Terrain) -> void:
	for name in t.works_done:
		var w: Dictionary = t.works_done[name]
		if w.kind == "abutments":
			for s in [-1.0, 1.0]:
				for k in 5:
					t.mark_blocked(w.at + (w.b - w.a).normalized() * s * (float(w.reach) - 4.0 + 7.0 * float(k)), 9.0)
		elif w.has("feed"):
			for k in 12:
				t.mark_blocked(w.at + (w.feed as Vector3) * (float(w.outer) + 6.0 * float(k)), 8.0)
		if WorldMap.is_steps() and ThreeSteps.TOWNS.has(name) and ThreeSteps.TOWNS[name].farm:
			Settlement.keep_clear(t, w, way_in(t, w))
		if w.has("outer"):
			t.mark_blocked(w.at + way_in(t, w) * (float(w.outer) + 7.0), 11.0)

static func build(world: World) -> void:
	var t := world.terrain
	for w in t.inland:
		var sheet := InlandWater.new()
		sheet.name = String(w.name).validate_node_name()
		sheet.setup(w)
		world.add_child(sheet)
	var looks := places()
	for name: String in looks:
		if not t.works_done.has(name):
			continue
		var ground: Dictionary = t.works_done[name]
		var at: Vector3 = ground.at
		var place := FrontierPlace.new()
		place.name = name.replace(" ", "").validate_node_name()
		place.setup_place(looks[name], name, t, ground, int(80.0 + Vector2(at.x, at.z).length() * CACHE_SHARE))
		place.position = at
		var front := way_in(t, ground)
		place.rotation.y = atan2(front.x, front.z)
		world.add_child(place)
		world.outposts.append(place)
		if t.works_done[name].kind in ["site", "pool"]:
			_fringe(world, t, name, at, front, float(ground.reach))
	_crossings(world, t)
	var woods := groves()
	for name: String in woods:
		if t.works_done.has(name):
			_grove(world, t, name, woods[name])
	if WorldMap.is_steps():
		_steps_places(world, t)
	if t.works_done.has("Rockfall Road"):
		var slide := RockSlide.new()
		slide.name = "RockSlide"
		slide.setup(world.manager, t, t.works_done["Rockfall Road"].path, world.players)
		world.add_child(slide)

## The side of a place its road arrives on, flat; toward home without one.
static func way_in(t: Terrain, ground: Dictionary) -> Vector3:
	var at: Vector3 = ground.at
	var to := Vector3.ZERO
	if ground.has("gap"):
		return ground.gap
	if ground.has("road_end"):
		to = ground.road_end
	else:
		var near := t._nearest_road_point(at)
		if not near.is_empty():
			to = near.at
	var d := Vector3(to.x - at.x, 0.0, to.z - at.z)
	return d.normalized() if d.length() > 1.0 else Vector3.BACK

## The country's own trees, right up to the edge of a place: thicker behind it
## and thinning toward the way in, so it is come upon rather than set down.
static func _fringe(world: World, t: Terrain, name: String, at: Vector3, front: Vector3, reach: float) -> void:
	var biome := int(t.biome_at(at.x, at.z))
	var kinds: Array = World.SPECIES.filter(func(k: Dictionary) -> bool:
		return (k.biomes as Array).has(biome) and not k.has("near") and not k.has("site"))
	if t.works_done[name].kind == "pool":
		kinds = World.SPECIES.filter(func(k: Dictionary) -> bool: return k.name == "Palm")
	if kinds.is_empty():
		return
	var pool := PackedVector3Array()
	var n := int((reach + 22.0) / 5.0)
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var off := Vector3(ix, 0, iz) * 5.0
			var d := off.length()
			if d < reach * 0.8 or d > reach + 22.0:
				continue
			var turn := absf(front.signed_angle_to(off, Vector3.UP))
			if turn < 0.5 or (turn < 1.0 and (ix + iz) % 2 == 0):
				continue
			var p := at + off
			if t.is_road(p.x, p.z) or t.water_depth(p.x, p.z) > 0.0 or int(t.biome_at(p.x, p.z)) != biome \
					or t.is_blocked(p.x, p.z) or t.in_cave_zone(p.x, p.z):
				continue
			pool.append(t.place(p))
	if pool.size() < 4:
		return
	var field := ResourceField.new()
	field.name = "Fringe_" + name.replace(" ", "").validate_node_name()
	field.quota = mini(pool.size() / 2, 26)
	field.min_spacing = 4.5
	field.refill_seconds = 60.0
	field.wake_distance = World.TREE_WAKE
	field.impostor = World._tree_impostor(kinds[0])
	field.impostor_height = (float(kinds[0].height[0]) + float(kinds[0].height[1])) * 0.5
	field.stand_ins = World._stand_ins(kinds)
	field.setup(kinds, world._build_tree, func(rng: RandomNumberGenerator) -> Vector3:
		return pool[rng.randi() % pool.size()], hash(name + " fringe"))
	world.add_child(field)
	field.prefill()
	world.tree_fields.append(field)

static func _add(world: World, c: Crossing, at: Vector3) -> Crossing:
	c.name = c.place.replace(" ", "").validate_node_name() + "Work"
	c.position = at
	world.add_child(c)
	return c

static func _crossings(world: World, t: Terrain) -> void:
	var up := Vector3(0, 0.05, 0)
	for name: String in t.works_done:
		if t.works_done[name].kind == "abutments":
			_broken_bridge(world, t, name)
	var looks := places()
	for name: String in looks:
		if not t.works_done.has(name):
			continue
		var w: Dictionary = t.works_done[name]
		match looks[name]:
			FrontierPlace.Look.RAVEN:
				var front := way_in(t, w)
				var c := Crossing.new()
				c.setup(Crossing.Kind.LOGS, WORK_NAMES.get(name, name + " Bridge"), world.manager, t,
					w.at + front * (float(w.outer) + 1.0) + up, w.at + front * (float(w.inner) - 1.0) + up)
				c.width = 5.0
				c.need = LOGS_M3
				c.worth = {"wood": 1.0, "lumber": 2.0}
				c.wants = "logs"
				c.job = "lay a bridge over the ravine"
				c.piles.append(t.place(w.at + front * (float(w.outer) + 7.0) - Vector3.UP.cross(front) * 8.0))
				_add(world, c, w.at + front * float(w.outer))
			FrontierPlace.Look.BEAVER:
				var feed: Vector3 = w.feed
				var side := Vector3.UP.cross(feed)
				var dam: Vector3 = w.dam
				var c := Crossing.new()
				c.setup(Crossing.Kind.DAM, WORK_NAMES.get(name, name + " Dam"), world.manager, t, dam - side * 8.0, dam + side * 8.0)
				c.need = DAM_M3
				c.worth = {"wood": 1.0, "stone": 1.0, "lumber": 1.5}
				c.wants = "logs or stone"
				c.job = "dam the brook"
				c.lowers = [[name, 1.45], [name + " Brook", 1.2]]
				c.piles.append(t.place(dam - side * 15.0))
				_add(world, c, dam)
			FrontierPlace.Look.MINE_CAMP:
				var place := world.get_node_or_null(NodePath(name.replace(" ", ""))) as Node3D
				if place == null:
					continue
				var c := Crossing.new()
				var x := place.global_transform
				c.setup(Crossing.Kind.SHAFT, WORK_NAMES.get(name, name + " Shaft"), world.manager, t, x * Vector3(0, 0, -8.6), x * Vector3(0, 0, -12.8))
				c.width = 4.2
				c.need = SHAFT_M3
				c.worth = {"lumber": 1.0}
				c.wants = "planks"
				c.job = "prop the old shaft"
				c.piles.append(t.place(x * Vector3(-7.0, 0, 1.0)))
				_old_ore(world, t, c, x)
				_add(world, c, x * Vector3(0, 0, -8.0))

## A road bridge with its middle gone: planks mend it, or whole logs.
static func _broken_bridge(world: World, t: Terrain, name: String) -> void:
	var up := Vector3(0, 0.05, 0)
	var w: Dictionary = t.works_done[name]
	var how: Dictionary = ThreeSteps.BROKEN.get(name, {})
	var logs: bool = how.get("logs", false)
	var c := Crossing.new()
	c.setup(Crossing.Kind.LOGS if logs else Crossing.Kind.PLANKS, name, world.manager, t, w.a + up, w.b + up)
	c.stub = float(how.get("stub", 12.0))
	c.width = 5.4
	c.need = LOGS_M3 if logs else PLANKS_M3
	c.worth = {"wood": 1.0, "lumber": 2.0} if logs else {"lumber": 1.0}
	c.wants = "logs" if logs else "planks"
	c.job = "mend the bridge"
	var dir: Vector3 = (w.b - w.a).normalized()
	var side := Vector3.UP.cross(dir)
	for s in [-1.0, 1.0]:
		var end: Vector3 = (w.a if s < 0.0 else w.b) + dir * s * 6.0
		var p := end + side * 7.5
		# Its board and stakes clear of the lane, which may bend here.
		for off: float in [7.5, -7.5, 10.0, -10.0, 13.0, -13.0]:
			p = end + side * off
			if t.road_gap(p) > RoadSurface.HALF + 2.6:
				break
		c.piles.append(t.place(p))
	_add(world, c, w.at)
	# On the map and the compass like any place, and found the same way.
	var ends := FrontierPlace.new()
	ends.name = name.replace(" ", "").validate_node_name()
	ends.setup_place(FrontierPlace.Look.BRIDGE, name, t, w, 0)
	ends.position = w.a
	world.add_child(ends)
	world.outposts.append(ends)

## Three Steps' own: its towns, its traders and lookouts, and Slide Corner.
static func _steps_places(world: World, t: Terrain) -> void:
	for name: String in ThreeSteps.TOWNS:
		if not t.works_done.has(name):
			continue
		var ground: Dictionary = t.works_done[name]
		var town := Settlement.new()
		town.name = name.replace(" ", "")
		town.setup_town(name, t, ground, ThreeSteps.TOWNS[name])
		_stand(world, t, town, ground)
	for name: String in ThreeSteps.POSTS:
		if not t.works_done.has(name):
			continue
		var ground: Dictionary = t.works_done[name]
		var spec: Dictionary = ThreeSteps.POSTS[name]
		var at: Vector3 = ground.at
		var post := Outpost.new()
		post.name = name.replace(" ", "")
		post.setup(spec.kind, name, hash(name), int(60.0 + Vector2(at.x, at.z).length() * CACHE_SHARE))
		if spec.has("premium"):
			post.setup_trade(world.manager, world.quests, spec.premium)
		_stand(world, t, post, ground)
	var path := slide_path(t, ThreeSteps.SLIDE)
	if path.size() > 4:
		var slide := RockSlide.new()
		slide.name = "SlideCorner"
		slide.push = 1.9
		slide.setup(world.manager, t, path, world.players)
		world.add_child(slide)

static func _stand(world: World, t: Terrain, place: Outpost, ground: Dictionary) -> void:
	var front := way_in(t, ground)
	place.position = ground.at
	place.rotation.y = atan2(front.x, front.z)
	world.add_child(place)
	world.outposts.append(place)

## The stretch of road with the steepest slope above it near a point: where
## rocks would come down. A point every few metres, on the road's surface.
static func slide_path(t: Terrain, spec: Dictionary) -> Array:
	var best: Array = []
	var best_rise := 0.0
	var around: Vector2 = spec.around
	for road: Dictionary in t.road_paths:
		if String(road.style) != "asphalt":
			continue
		var way: Array = road.path
		var span := t._path_length(way)
		var long := float(spec.long)
		var d := 0.0
		while d + long < span:
			var mid := t._point_along(way, d + long * 0.5)
			if Vector2(mid.x, mid.z).distance_to(around) < float(spec.within):
				var stretch: Array = []
				var rise := 0.0
				var k := 0.0
				while k <= long:
					var p := t._point_along(way, d + k)
					var q := t._point_along(way, d + k + 4.0)
					var side := Vector3(q.z - p.z, 0, p.x - q.x).normalized() * RockSlide.ABOVE
					var here := t.height_at(p.x, p.z)
					rise += maxf(t.height_at(p.x + side.x, p.z + side.z), t.height_at(p.x - side.x, p.z - side.z)) - here
					stretch.append(t.place(p))
					k += 8.0
				if rise > best_rise:
					best_rise = rise
					best = stretch
			d += 24.0
	return best

## The old workings: ore along the yard's edges once the shaft is safe to use.
static func _old_ore(world: World, t: Terrain, shaft: Crossing, x: Transform3D) -> void:
	var pool := PackedVector3Array()
	for spot in [Vector2(-1.2, -11.2), Vector2(1.2, -10.2), Vector2(16.5, 3.0), Vector2(17.0, -1.5), Vector2(14.0, 8.0), Vector2(-16.0, 7.0), Vector2(-17.0, 3.0)]:
		pool.append(t.place(x * Vector3(spot.x, 0, spot.y)))
	var field := ResourceField.new()
	field.name = "OldShaft_Ore"
	field.quota = 5
	field.min_spacing = 2.4
	field.spawn_clearance = 0.0
	field.refill_seconds = 90.0
	field.setup([{"item": &"ore_silver", "volume": [0.3, 1.2], "embed": [0.3, 0.55]},
		{"item": &"ore_magnetite", "volume": [0.3, 1.2], "embed": [0.3, 0.55]}],
		world._build_rock, func(rng: RandomNumberGenerator) -> Vector3: return pool[rng.randi() % pool.size()], 77)
	shaft.finished.connect(func(_c: Crossing) -> void:
		if field.get_parent() == null:
			world.add_child(field)
			world.rock_fields.append(field)
			field.focus = world.player
			field.prefill())
	shaft.tree_exited.connect(func() -> void:
		if is_instance_valid(field) and field.get_parent() == null:
			field.free())

static func _grove(world: World, t: Terrain, name: String, spec: Dictionary) -> void:
	var ground: Dictionary = t.works_done[name]
	var at: Vector3 = ground.at
	var reach := float(ground.get("inner", float(ground.reach))) - 6.0
	var front := way_in(t, ground)
	var pool := PackedVector3Array()
	var n := int(reach / 3.0)
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var off := Vector3(ix, 0, iz) * 3.0
			# Room to drive in and turn round: the middle and the way to it.
			var ahead := off.dot(front)
			var aside := absf(off.dot(Vector3.UP.cross(front)))
			if off.length() > reach or off.length() < 8.0 or (ahead > 0.0 and aside < 6.0):
				continue
			if t.is_road(at.x + off.x, at.z + off.z):
				continue
			pool.append(t.place(at + off))
	var kinds: Array = []
	for want: String in spec.kinds:
		for kind: Dictionary in World.SPECIES:
			if kind.name == want:
				var copy := kind.duplicate()
				# These stand where they were put, whatever the country.
				copy["biomes"] = Terrain.Biome.values()
				kinds.append(copy)
	if pool.is_empty() or kinds.is_empty():
		return
	var field := ResourceField.new()
	field.name = "Grove_" + name.replace(" ", "").validate_node_name()
	field.quota = int(spec.quota)
	field.min_spacing = 6.0
	field.refill_seconds = REFILL
	field.wake_distance = World.TREE_WAKE
	field.impostor = World._tree_impostor(kinds[0])
	field.impostor_height = (float(kinds[0].height[0]) + float(kinds[0].height[1])) * 0.5
	field.stand_ins = World._stand_ins(kinds)
	field.setup(kinds, world._build_tree, func(rng: RandomNumberGenerator) -> Vector3:
		return t.place(pool[rng.randi() % pool.size()] + Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0))), hash(name))
	world.add_child(field)
	field.prefill()
	world.tree_fields.append(field)
