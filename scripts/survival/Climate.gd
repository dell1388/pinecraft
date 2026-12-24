class_name Climate
extends RefCounted

## How hot or cold a place is, from -1 (freezing) through 0 (mild) to +1
## (scorching). The country sets it, and anything in the group `climate_zone`
## shifts it round itself: metas `climate_shift` (added on) and
## `climate_radius` (metres). A campfire is +0.9 over 6 m, an oasis -0.8.

const GROUP := &"climate_zone"
## Country melts into its neighbour over about this far, metres.
const BLEND := 18.0

static var terrain: Terrain
## The sun, for what is in the shade. Set by World.
static var sun: DirectionalLight3D

static func at(point: Vector3) -> float:
	var t := land(point)
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for n in tree.get_nodes_in_group(GROUP):
			var node := n as Node3D
			if node == null or not node.is_inside_tree():
				continue
			var radius := float(node.get_meta(&"climate_radius", 6.0))
			var d := node.global_position.distance_to(point)
			if d < radius:
				# All of it close in, easing off over the outer part.
				t += float(node.get_meta(&"climate_shift", 0.0)) * (1.0 - smoothstep(radius * 0.6, radius, d))
	return clampf(t, -1.0, 1.0)

## The country alone.
static func land(point: Vector3) -> float:
	if terrain == null or not is_instance_valid(terrain):
		return 0.0
	# Underground is mild everywhere.
	if CaveNetwork.active != null and CaveNetwork.active.contains(point, 1.0):
		return 0.0
	var sum := 0.0
	for off in [Vector2.ZERO, Vector2(BLEND, 0), Vector2(-BLEND, 0), Vector2(0, BLEND), Vector2(0, -BLEND)]:
		sum += of_biome(terrain.biome_at(point.x + off.x, point.z + off.y), point.y)
	return sum / 5.0 + EventEffects.climate(point)

static func of_biome(biome: Terrain.Biome, height: float) -> float:
	match biome:
		Terrain.Biome.DESERT:
			return 0.8
		Terrain.Biome.ASH:
			return 0.55
		Terrain.Biome.SNOW:
			return -0.85
		Terrain.Biome.ICE:
			return -0.95
		Terrain.Biome.MOUNTAIN:
			# Colder the higher you climb.
			return lerpf(-0.4, -0.85, clampf((height - 25.0) / 70.0, 0.0, 1.0))
		Terrain.Biome.TAIGA:
			return -0.2
	return 0.0

## Marks a node as warming (or cooling) the air round it.
static func mark(node: Node3D, shift: float, radius: float) -> void:
	node.set_meta(&"climate_shift", shift)
	node.set_meta(&"climate_radius", radius)
	node.add_to_group(GROUP)

## Something solid close overhead: a roof, a ledge.
static func roofed(world: World3D, head: Vector3, skip: Array[RID]) -> bool:
	return _blocked(world, head, head + Vector3.UP * 12.0, skip)

## Out of the sun: night, a roof, anything solid between you and it, or a tree
## right beside you.
static func shaded(world: World3D, head: Vector3, skip: Array[RID]) -> bool:
	var toward := Vector3(0.3, 1.0, 0.2).normalized()
	if sun != null and is_instance_valid(sun):
		toward = sun.global_transform.basis.z.normalized()
		if toward.y < 0.03:
			return true
	if _blocked(world, head, head + toward * 60.0, skip) or roofed(world, head, skip):
		return true
	var ball := SphereShape3D.new()
	ball.radius = 2.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis(), head)
	q.collision_mask = Layers.TREE
	return not world.direct_space_state.intersect_shape(q, 1).is_empty()

static func _blocked(world: World3D, from: Vector3, to: Vector3, skip: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to,
		Layers.WORLD | Layers.TREE | Layers.MACHINE | Layers.VEHICLE, skip)
	return not world.direct_space_state.intersect_ray(q).is_empty()
