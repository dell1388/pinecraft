class_name Plot
extends Node3D

## The player's buildable area: a grid of cells, the buildings on it, and the
## rules for placing, removing, saving and expanding them.

signal buildings_changed(plot: Plot)
signal vehicle_spawned(vehicle: Node3D)
signal expanded(tier: int, half_extent: float)

## Buildings are sized in whole metres (a belt is 1 x 1 x 4)...
const CELL := 1.0
## ...but placed on a finer grid: a quarter of a metre, sixteen to the square.
## Records' `cell` is counted in these.
static var SNAP: float = clampf(Balance.num("build.grid_snap", 0.25), 0.05, 1.0)
## Grid steps to a metre.
static var SUB: int = maxi(1, int(round(CELL / SNAP)))

@export var plot_id: int = 0

var manager: LooseItemManager
## Where a pad parents the vehicle it spawns. A truck cannot be a child of the
## pad it came off, or it could never drive away from it.
var vehicle_host: Node3D
var terrain: Terrain
var tier: int = 0
var half_extent: float = 22.0
var placed: Array[Dictionary] = []      ## {def, cell, rot, node}
var occupied: Dictionary = {}           ## Vector2i -> [indices into `placed`], oldest first; buildings may overlap

var _floor_body: StaticBody3D
var _floor_shape: CollisionShape3D
var _floor_mesh: MeshInstance3D
var _floor_material: ShaderMaterial

func setup(p_manager: LooseItemManager, p_plot_id: int = 0) -> void:
	manager = p_manager
	plot_id = p_plot_id

func _ready() -> void:
	_apply_expansion(tier, false)
	Settings.changed.connect(func(key: StringName):
		if key == &"show_labels":
			refresh_labels())

## Name labels over the buildings on, or off, as the setting says.
func refresh_labels() -> void:
	var on := Settings.flag(&"show_labels")
	for rec in placed:
		var node: Node3D = rec.node
		if node == null or not is_instance_valid(node):
			continue
		var plate := node.get_node_or_null("Nameplate")
		if on and plate == null:
			var def: BuildingDef = rec.def
			Nameplate.attach(node, def.display_name, float(def.size.y) * CELL + 0.7)
		elif not on and plate != null:
			plate.queue_free()

# --- Ground ----------------------------------------------------------------

func _ensure_floor() -> void:
	if _floor_body != null:
		return
	_floor_body = StaticBody3D.new()
	_floor_body.name = "PlotFloor"
	_floor_body.collision_layer = Layers.WORLD
	_floor_body.collision_mask = 0
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	_floor_body.physics_material_override = pm
	_floor_shape = CollisionShape3D.new()
	_floor_shape.shape = BoxShape3D.new()
	_floor_body.add_child(_floor_shape)
	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.mesh = BoxMesh.new()
	_floor_material = ShaderMaterial.new()
	_floor_material.shader = _pad_shader()
	_floor_material.set_shader_parameter(&"rock", load("res://assets/textures/look3/land/rock.webp"))
	_floor_mesh.material_override = _floor_material
	_floor_body.add_child(_floor_mesh)
	add_child(_floor_body)

func _apply_expansion(new_tier: int, announce: bool = true) -> void:
	var data := GameData.expansion(new_tier)
	tier = new_tier
	half_extent = float(data.get("half_extent", 22.0))
	if manager != null:
		manager.per_plot_cap = int(data.get("item_cap", Tuning.LOOSE_ITEMS_PER_PLOT))
	_ensure_floor()
	var size := half_extent * 2.0
	(_floor_shape.shape as BoxShape3D).size = Vector3(size, 1.0, size)
	_floor_shape.position = Vector3(0, -0.5, 0)
	(_floor_mesh.mesh as BoxMesh).size = Vector3(size, 1.0, size)
	_floor_mesh.position = _floor_shape.position
	_floor_material.set_shader_parameter("half_extent", half_extent)
	_floor_material.set_shader_parameter("snap", SNAP)
	if announce:
		expanded.emit(tier, half_extent)

## Build mode brings the grid up; the rest of the time it is a faint hint on
## the concrete.
func show_grid(on: bool) -> void:
	if _floor_material != null:
		_floor_material.set_shader_parameter("grid_strength", 0.42 if on else 0.10)

static var _shader_cache: Shader

## Concrete with the cell grid drawn on it (every metre, heavier every four) and
## a hazard stripe round the edge, so the plot reads as a build site and the
## grid a building will snap to is visible before you open build mode.
static func _pad_shader() -> Shader:
	if _shader_cache != null:
		return _shader_cache
	_shader_cache = Shader.new()
	_shader_cache.code = """
shader_type spatial;
render_mode cull_back;
uniform vec3 base : source_color = vec3(0.50, 0.49, 0.46);
uniform vec3 line : source_color = vec3(0.88, 0.90, 0.80);
uniform float grid_strength = 0.10;
uniform float half_extent = 22.0;
uniform float snap = 0.25;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

float grid_line(vec2 p, float width) {
	vec2 g = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(1e-4));
	return 1.0 - min(min(g.x, g.y) / width, 1.0);
}

void fragment() {
	vec3 c = base;
	if (local_normal.y > 0.5) {
		// A little unevenness in the concrete, in tiles.
		vec2 tile = floor(local_pos.xz / 4.0);
		float n = fract(sin(dot(tile, vec2(12.9898, 78.233))) * 43758.5453);
		c *= 0.90 + n * 0.12;
		// Poured concrete: mottled, stained, a joint round every slab.
		c *= mix(0.72, 1.22, smoothstep(0.08, 0.42, texture(rock, local_pos.xz / 3.7).g));
		c *= mix(0.80, 1.10, smoothstep(0.12, 0.34, texture(rock, local_pos.zx / 17.0).g));
		vec2 joint = abs(fract(local_pos.xz / 4.0 - 0.5) - 0.5) * 4.0;
		c *= mix(0.55, 1.0, smoothstep(0.008, 0.03 + fwidth(local_pos.x), min(joint.x, joint.y)));
		float fine = grid_line(local_pos.xz, 1.0);
		float major = grid_line(local_pos.xz / 4.0, 1.6);
		// The snapping grid inside each metre, faint, and only up close in
		// build mode (it would shimmer into a grey wash further off).
		vec2 sp = local_pos.xz / snap;
		float sub = grid_line(sp, 0.8) * (1.0 - smoothstep(0.12, 0.35, max(fwidth(sp).x, fwidth(sp).y)));
		float build = clamp((grid_strength - 0.2) * 2.0, 0.0, 1.0);
		c = mix(c, line, clamp(fine * grid_strength + major * grid_strength * 1.6 + sub * build * 0.22, 0.0, 1.0));
		float edge = max(abs(local_pos.x), abs(local_pos.z));
		if (edge > half_extent - 0.7) {
			float stripe = step(0.5, fract((local_pos.x + local_pos.z) * 0.5));
			c = mix(vec3(0.10, 0.10, 0.09), vec3(0.92, 0.70, 0.18), stripe);
		}
	} else {
		c *= 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = 0.93;
}
"""
	return _shader_cache

# --- Grid helpers ----------------------------------------------------------

## Is this point on the plot's land (inside its kerb, at any height)?
func contains_world(world_pos: Vector3, margin: float = 0.0) -> bool:
	var local := to_local(world_pos)
	return absf(local.x) <= half_extent + margin and absf(local.z) <= half_extent + margin

## The grid step a world point is in, counted in SNAP steps from the centre.
func world_to_cell(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	return Vector2i(int(floor(local.x / SNAP + 0.0001)), int(floor(local.z / SNAP + 0.0001)))

## Where a building whose corner is on grid step `cell` stands: the middle of
## its footprint, on the pad.
func cell_to_world(cell: Vector2i, size: Vector3i, rot: Variant, trim: Vector3i = Vector3i.ZERO) -> Vector3:
	var fp := oriented_extent(Vector3(size) * CELL - Vector3(trim) * SNAP, _as_rot(rot))
	return to_global(Vector3(
		float(cell.x) * SNAP + fp.x * 0.5,
		0.0,
		float(cell.y) * SNAP + fp.z * 0.5))

## A size in metres after the same quarter turns as `oriented_size`.
static func oriented_extent(v: Vector3, rot: Vector3i) -> Vector3:
	var out := orientation_basis(rot) * v
	return Vector3(absf(out.x), absf(out.y), absf(out.z))

## Where a building's origin goes, from the middle of the floor of its
## footprint, so that a building turned on its side or upside down still
## fills its footprint exactly. Buildings are modelled standing on their
## origin, `extent` high; turned on its side that origin ends up at a side.
static func tilt_offset(extent: Vector3, rot: Vector3i) -> Vector3:
	var fp := oriented_extent(extent, rot)
	return Vector3(0, fp.y * 0.5, 0) - orientation_basis(rot) * Vector3(0, extent.y * 0.5, 0)

## Whether a building can be sized to the fine grid rather than whole metres.
static func fine_scalable(def: BuildingDef) -> bool:
	return def.kind == &"schematic" or (def.kind == &"conveyor" and (def.belt == &"straight" or def.belt == &"align"))

## A footprint after quarter turns about each axis. Rotation is in 90 degree
## steps per axis, so a rotated box still occupies whole cells and the
## occupancy grid stays exact.
static func oriented_size(size: Vector3i, rot: Vector3i) -> Vector3i:
	var out := orientation_basis(rot) * Vector3(size)
	return Vector3i(roundi(absf(out.x)), roundi(absf(out.y)), roundi(absf(out.z)))

static func rotated_footprint(size: Vector3i, yaw: int) -> Vector3i:
	return oriented_size(size, Vector3i(0, yaw, 0))

## Callers may pass a bare yaw where a full orientation is wanted; a yaw is
## just a turn about Y.
static func _as_rot(rot: Variant) -> Vector3i:
	if rot is Vector3i:
		return rot
	return Vector3i(0, int(rot), 0)

## The visual orientation matching `oriented_size`.
static func orientation_basis(rot: Vector3i) -> Basis:
	return Basis.from_euler(Vector3(
		float(posmod(rot.x, 4)) * PI * 0.5,
		float(posmod(rot.y, 4)) * PI * 0.5,
		float(posmod(rot.z, 4)) * PI * 0.5))

## Every grid step a footprint covers.
func cells_for(cell: Vector2i, size: Vector3i, rot: Variant) -> Array[Vector2i]:
	var fp := oriented_size(size, _as_rot(rot))
	var out: Array[Vector2i] = []
	for x in fp.x * SUB:
		for z in fp.z * SUB:
			out.append(Vector2i(cell.x + x, cell.y + z))
	return out

## Is this grid step on the pad? (A margin of a metre on the low sides, where
## the kerb stripe is.)
func in_bounds(cell: Vector2i) -> bool:
	var x := float(cell.x) * SNAP
	var z := float(cell.y) * SNAP
	return x >= -(half_extent - CELL) - 0.0001 and x + SNAP <= half_extent + 0.0001 \
		and z >= -(half_extent - CELL) - 0.0001 and z + SNAP <= half_extent + 0.0001

## Returns "" when placement is legal, otherwise the reason it is not.
func placement_error(def: BuildingDef, cell: Vector2i, rot: Variant, check_cost: bool = true,
		ignore_index: int = -1) -> String:
	if def == null:
		return "unknown building"
	if check_cost and not PlayerState.can_build(def):
		if GameData.sold_copy(def.id, def.tier):
			return "none left - buy another at the store"
		return "need $%d" % def.cost
	# Buildings may share space: several things can stand in one cell. Only
	# the footprint's corners need checking against the edge.
	var fp := oriented_size(def.size, _as_rot(rot))
	var far := Vector2i(cell.x + fp.x * SUB - 1, cell.y + fp.z * SUB - 1)
	if not in_bounds(cell) or not in_bounds(far):
		return "outside plot"
	return ""

func can_place(def: BuildingDef, cell: Vector2i, rot: Variant, check_cost: bool = true) -> bool:
	return placement_error(def, cell, rot, check_cost) == ""

# --- Placement -------------------------------------------------------------

func place(def: BuildingDef, cell: Vector2i, rot: Variant, charge: bool = true, lift: float = 0.0) -> Node3D:
	var orientation := _as_rot(rot)
	if not can_place(def, cell, orientation, charge):
		return null
	if charge and not _charge(def):
		return null
	var node := _spawn_node(def, cell, orientation, lift)
	if node == null:
		return null
	var record := {"def": def, "cell": cell, "rot": orientation, "node": node, "lift": lift}
	placed.append(record)
	var index := placed.size() - 1
	for c in cells_for(cell, def.size, orientation):
		_occupy(c, index)
	buildings_changed.emit(self)
	return node

func _occupy(c: Vector2i, index: int) -> void:
	if not occupied.has(c):
		occupied[c] = []
	(occupied[c] as Array).append(index)

## Every placed record standing in a cell, oldest first.
func indices_at_cell(c: Vector2i) -> Array:
	return occupied.get(c, [])

## Pays for building one: a plain shape is free (it is only a plan - the
## material is yours to bring), a store-bought building uses up one of the
## copies bought, anything else costs its price.
func _charge(def: BuildingDef) -> bool:
	if def.kind == &"schematic":
		return true
	if GameData.sold_copy(def.id, def.tier):
		return PlayerState.take_copy(def.id, def.tier)
	return Economy.try_spend(def.cost)

## Hands back what building it took: the copy, or half the price.
func _refund(def: BuildingDef) -> void:
	if def.kind == &"schematic":
		return
	if GameData.sold_copy(def.id, def.tier):
		PlayerState.add_copy(def.id, def.tier)
		return
	Economy.add_money(def.cost / 2)

func _spawn_node(def: BuildingDef, cell: Vector2i, orientation: Vector3i, lift: float) -> Node3D:
	var node := _instantiate(def)
	if node == null:
		return null
	node.position = to_local(cell_to_world(cell, def.size, orientation, def.trim)) + Vector3(0, lift, 0) \
		+ tilt_offset(def.extent(), orientation)
	node.basis = orientation_basis(orientation)
	add_child(node)
	# The models speak for themselves now; a name over each is optional.
	if Settings.flag(&"show_labels"):
		Nameplate.attach(node, def.display_name, float(def.size.y) * CELL + 0.7)
	return node

# --- Editing -----------------------------------------------------------------

## Which way a building can be resized, as [min size, max size] in cells, or
## [] for a building with a fixed size. Belts stretch and widen, plans and
## doodads scale; machines, bins and pads are what they are.
static func size_limits(def: BuildingDef) -> Array:
	var base := GameData.building(def.id)
	var b: Vector3i = base.size if base != null else def.size
	match def.kind:
		&"conveyor":
			# Straight belts and ramps stretch and widen; so does the aligning
			# belt, along its run. Bends and mergers are what they are.
			if def.belt == &"bend" or def.belt == &"merge":
				return []
			if def.belt == &"align":
				return [Vector3i(1, b.y, 2), Vector3i(1, b.y, 16)]
			return [Vector3i(1, b.y, 2), Vector3i(3, b.y, 16)]
		&"filter":
			# A straight belt with a grate in it: stretches and widens the same.
			return [Vector3i(1, b.y, 2), Vector3i(3, b.y, 16)]
		&"schematic":
			return [Vector3i(1, 1, 1), Vector3i(8, 8, 8)]
		&"doodad":
			return [Vector3i(1, 1, 1), b * 3]
	return []

## `def` at another size. The price stays the same: resizing never costs.
static func resized(def: BuildingDef, size: Vector3i, trim: Vector3i = Vector3i.ZERO) -> BuildingDef:
	var base := GameData.building(def.id)
	if base == null or (size == base.size and trim == base.trim):
		return def if base == null or def.tier != 1 else base
	var out: BuildingDef = base.duplicate()
	out.size = size
	out.trim = trim.clamp(Vector3i.ZERO, Vector3i.ONE * (SUB - 1)) if fine_scalable(base) else Vector3i.ZERO
	out.tier = def.tier
	out.display_name = def.display_name
	if base.kind == &"conveyor" and base.rise > 0.0:
		# A ramp keeps its slope: longer, it climbs higher, and stands taller.
		out.rise = base.rise * out.extent().z / base.extent().z
		out.size.y = maxi(base.size.y, int(ceil(out.rise)) + 1)
	# Resizing is free: a building costs its price at any size.
	out.cost = base.cost
	return out

## Moves, turns, resizes or lifts a building that is already placed. Returns
## "" or why not; on failure nothing changes. What the building was holding
## (a bin's stock, a belt's running state) comes with it.
func edit(index: int, cell: Vector2i, rot: Vector3i, size: Vector3i, lift: float,
		trim: Vector3i = Vector3i.ZERO) -> String:
	if index < 0 or index >= placed.size():
		return "nothing selected"
	var rec: Dictionary = placed[index]
	var def: BuildingDef = rec.def
	var new_def := def if size == def.size and trim == def.trim else resized(def, size, trim)
	var err := placement_error(new_def, cell, rot, false, index)
	if err != "":
		return err
	var old: Node3D = rec.node
	var state: Variant = old.call("to_dict") if old.has_method("to_dict") else null
	if old is VehiclePad:
		(old as VehiclePad).recall()
	old.queue_free()
	var node := _spawn_node(new_def, cell, rot, lift)
	rec.def = new_def
	rec.cell = cell
	rec.rot = rot
	rec.lift = lift
	rec.node = node
	_reindex()
	if node != null and state != null and node.has_method("from_dict"):
		node.call_deferred("from_dict", state)
	buildings_changed.emit(self)
	return ""

## The placed record under a world point, as an index, or -1.
func index_at_world(world_pos: Vector3) -> int:
	var here := indices_at_cell(world_to_cell(world_pos))
	return int(here.back()) if not here.is_empty() else -1

## The placed record a ray hit belongs to: the building whose collider was
## hit, so with several in one cell it is the one you aimed at. Falls back to
## the newest building in the cell hit.
func index_at_hit(hit: Dictionary) -> int:
	if hit.is_empty():
		return -1
	var n := hit.get("collider") as Node
	while n != null and n != self:
		for i in placed.size():
			if placed[i].node == n:
				return i
		n = n.get_parent()
	return index_at_world(hit.position)

## What a building looks like, and nothing else: its meshes, as built, on a
## bare node - no colliders, no logic. Build mode shows it as the ghost, so
## you can see what you are about to put down and which way it faces.
func preview_model(def: BuildingDef) -> Node3D:
	var node := _instantiate(def)
	if node == null:
		return null
	# Built in a switched-off corner of the tree: _ready makes its meshes, but
	# nothing of it runs or touches the physics world.
	var holder := Node3D.new()
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	holder.visible = false
	add_child(holder)
	holder.add_child(node)
	var out := Node3D.new()
	out.name = "Preview"
	_copy_meshes(node, node, out)
	remove_child(holder)
	holder.free()
	return out

static func _copy_meshes(root: Node3D, at: Node, out: Node3D) -> void:
	for child in at.get_children():
		if child is Label3D or child is GPUParticles3D or child is CPUParticles3D:
			continue
		var n3 := child as Node3D
		if n3 != null and not n3.visible:
			continue
		var mi := child as MeshInstance3D
		if mi != null and mi.mesh != null:
			var copy := MeshInstance3D.new()
			copy.mesh = mi.mesh
			copy.transform = root.global_transform.affine_inverse() * mi.global_transform
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.add_child(copy)
		_copy_meshes(root, child, out)

func _instantiate(def: BuildingDef) -> Node3D:
	match def.kind:
		&"machine":
			var m := Machine.new()
			m.setup(manager, def, plot_id)
			return m
		&"doodad":
			var dd := Doodad.new()
			dd.setup(def)
			return dd
		&"inline":
			var im := InlineMachine.new()
			im.setup_machine(manager, def, plot_id)
			im.sink_finder = find_sink_near
			return im
		&"conveyor":
			var c: Conveyor
			match def.belt:
				&"bend":
					var bend := ConveyorBend.new()
					bend.turn = def.turn
					c = bend
				&"merge":
					c = ConveyorMerge.new()
				&"align":
					c = ConveyorAlign.new()
				_:
					c = Conveyor.new()
			c.length = def.extent().z
			# A borderless belt runs right to the edge of its grid square, so
			# two laid side by side make one wide deck with no gap.
			c.width = def.extent().x * (0.9 if def.railed else 1.0)
			if def.belt == &"bend":
				c.width = 0.9
			c.speed = def.speed
			c.rise = def.rise
			c.railed = def.railed
			c.sink_finder = find_sink_near
			return c
		&"splitter":
			var s := Splitter.new()
			s.setup(def)
			# The T: left and right in turn, never straight on.
			if def.id == &"splitter_t":
				s.enabled_outputs = [true, false, true]
			s.sink_finder = find_sink_near
			return s
		&"filter":
			var f := Filter.new()
			f.setup(def)
			f.length = def.extent().z
			f.width = def.extent().x * 0.9
			f.speed = def.speed
			f.sink_finder = find_sink_near
			return f
		&"garage":
			var ga := Garage.new()
			ga.setup(def)
			return ga
		&"kennel":
			var ke := Kennel.new()
			ke.setup(def)
			return ke
		&"bunkhouse":
			var bu := Bunkhouse.new()
			bu.setup(manager, def, self)
			return bu
		&"storage":
			var b := StorageBin.new()
			b.setup(manager, def, plot_id)
			return b
		&"schematic":
			var sc := Schematic.new()
			sc.setup(manager, def, plot_id)
			return sc
		&"pad":
			var pad := VehiclePad.new()
			pad.setup(manager, def, plot_id, vehicle_host if vehicle_host != null else self)
			pad.terrain = terrain
			pad.vehicle_spawned.connect(func(_p, v): vehicle_spawned.emit(v))
			return pad
	push_error("Plot: unknown building kind '%s'" % def.kind)
	return null

## Takes a building down: a store-bought one goes back to your copies, a
## plain shape costs nothing, anything else refunds half its price.
func remove(node: Node3D) -> bool:
	for i in placed.size():
		if placed[i].node != node:
			continue
		var def: BuildingDef = placed[i].def
		var schematic := node as Schematic
		if schematic != null:
			schematic.reclaim()
		var pad := node as VehiclePad
		if pad != null:
			pad.recall()
		_refund(def)
		placed.remove_at(i)
		node.queue_free()
		_reindex()
		buildings_changed.emit(self)
		return true
	return false

## Takes a building off the plot with no refund and no side effects: a co-op
## guest's copy going because the host's went.
func drop_record(node: Node3D) -> void:
	for i in placed.size():
		if placed[i].node == node:
			placed.remove_at(i)
			node.queue_free()
			_reindex()
			buildings_changed.emit(self)
			return

func remove_at_hit(hit: Dictionary) -> bool:
	var index := index_at_hit(hit)
	if index < 0 or index >= placed.size():
		return false
	return remove(placed[index].node)

func remove_at_world(world_pos: Vector3) -> bool:
	var index := index_at_world(world_pos)
	if index < 0 or index >= placed.size():
		return false
	return remove(placed[index].node)

func _reindex() -> void:
	occupied.clear()
	for i in placed.size():
		var rec := placed[i]
		for c in cells_for(rec.cell, (rec.def as BuildingDef).size, rec.rot):
			_occupy(c, i)

func clear_buildings() -> void:
	for rec in placed:
		(rec.node as Node3D).queue_free()
	placed.clear()
	occupied.clear()
	buildings_changed.emit(self)

## The machine / bin / sell zone whose footprint contains (or nearly contains)
## a world point. Used by belts and splitters to hand items over directly.
func find_sink_near(world_pos: Vector3, radius: float = 1.2) -> Object:
	var cell := world_to_cell(world_pos)
	var span := int(ceil(radius / SNAP))
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			for index: int in indices_at_cell(Vector2i(cell.x + dx, cell.y + dz)):
				if index < 0 or index >= placed.size():
					continue
				var node: Node3D = placed[index].node
				if node != null and node.has_method("accept_item"):
					return node
	return null

func pads() -> Array[VehiclePad]:
	var out: Array[VehiclePad] = []
	for rec in placed:
		var pad := rec.node as VehiclePad
		if pad != null:
			out.append(pad)
	return out

func machines() -> Array[Machine]:
	var out: Array[Machine] = []
	for rec in placed:
		var m := rec.node as Machine
		if m != null:
			out.append(m)
	return out

func inline_machines() -> Array[InlineMachine]:
	var out: Array[InlineMachine] = []
	for rec in placed:
		var m := rec.node as InlineMachine
		if m != null:
			out.append(m)
	return out

func building_count(kind: StringName = &"") -> int:
	if kind == &"":
		return placed.size()
	var n := 0
	for rec in placed:
		if (rec.def as BuildingDef).kind == kind:
			n += 1
	return n

# --- Expansion -------------------------------------------------------------

func next_expansion_cost() -> int:
	if tier >= GameData.max_expansion_tier():
		return -1
	return int(GameData.expansion(tier + 1).get("cost", 0))

func try_expand() -> bool:
	var cost := next_expansion_cost()
	if cost < 0 or not Economy.try_spend(cost):
		return false
	_apply_expansion(tier + 1)
	return true

# --- Persistence -----------------------------------------------------------

func to_dict() -> Dictionary:
	var items: Array = []
	for rec in placed:
		var entry := {
			"id": String((rec.def as BuildingDef).id),
			"cell": [rec.cell.x, rec.cell.y],
			"rot": [rec.rot.x, rec.rot.y, rec.rot.z],
		}
		var base := GameData.building((rec.def as BuildingDef).id)
		if base != null and (rec.def as BuildingDef).size != base.size:
			var sz: Vector3i = (rec.def as BuildingDef).size
			entry["size"] = [sz.x, sz.y, sz.z]
		var tr: Vector3i = (rec.def as BuildingDef).trim
		if base == null or tr != base.trim:
			entry["trim"] = [tr.x, tr.y, tr.z]
		if (rec.def as BuildingDef).kind == &"pad":
			# As big as it is now, in case pads are made another size later.
			var made: Vector3i = (rec.def as BuildingDef).size
			entry["made"] = [made.x, made.y, made.z]
		if (rec.def as BuildingDef).tier != 1:
			entry["tier"] = (rec.def as BuildingDef).tier
		if float(rec.get("lift", 0.0)) != 0.0:
			entry["lift"] = float(rec.lift)
		var node: Node3D = rec.node
		if node != null and node.has_method("to_dict"):
			entry["state"] = node.call("to_dict")
		items.append(entry)
	return {"tier": tier, "grid": SNAP, "buildings": items}

## The pads that were smaller before the vehicles were remodelled (v0.2.115),
## for saves that do not say how big theirs were.
const PADS_ONCE := {"vehicle_pad": [4, 1, 6], "pad_pickup": [4, 1, 6], "pad_dump_truck": [4, 1, 8], "pad_low_loader": [4, 1, 10]}

## Where a building saved at one size goes at another: about the same middle,
## moved in from the edge of the plot if it would now reach over it.
func _regrown(cell: Vector2i, was: Vector3i, now: Vector3i, rot: Vector3i) -> Vector2i:
	if was == now:
		return cell
	var a := oriented_size(was, rot)
	var b := oriented_size(now, rot)
	var lo := int(ceil(-(half_extent - CELL) / SNAP - 0.001))
	var hi := int(floor(half_extent / SNAP + 0.001))
	return Vector2i(clampi(cell.x - (b.x - a.x) * SUB / 2, lo, maxi(lo, hi - b.x * SUB)),
		clampi(cell.y - (b.z - a.z) * SUB / 2, lo, maxi(lo, hi - b.z * SUB)))

func from_dict(d: Dictionary) -> void:
	clear_buildings()
	_apply_expansion(int(d.get("tier", 0)), false)
	# Saves from before the finer grid counted cells in whole metres.
	var scale := maxi(1, int(round(float(d.get("grid", CELL)) / SNAP)))
	for entry in d.get("buildings", []):
		var def := PlayerState.def_at_tier(StringName(entry.get("id", "")), int(entry.get("tier", 1)))
		if def == null:
			push_warning("Plot: save references unknown building '%s'" % entry.get("id", ""))
			continue
		var cell_array: Array = entry.get("cell", [0, 0])
		var cell := Vector2i(int(cell_array[0]), int(cell_array[1])) * scale
		# Saves written before three-axis rotation carry a bare yaw.
		var orientation := Vector3i(0, int(entry.get("yaw", 0)), 0)
		if entry.has("rot"):
			var r: Array = entry["rot"]
			orientation = Vector3i(int(r[0]), int(r[1]), int(r[2]))
		if entry.has("size") or entry.has("trim"):
			var sz: Array = entry.get("size", [def.size.x, def.size.y, def.size.z])
			var tr: Array = entry.get("trim", [def.trim.x, def.trim.y, def.trim.z])
			def = resized(def, Vector3i(int(sz[0]), int(sz[1]), int(sz[2])), Vector3i(int(tr[0]), int(tr[1]), int(tr[2])))
		if def.kind == &"pad":
			var made: Array = entry.get("made", PADS_ONCE.get(String(def.id), []))
			if made.size() == 3:
				cell = _regrown(cell, Vector3i(int(made[0]), int(made[1]), int(made[2])), def.size, orientation)
		var node := place(def, cell, orientation, false, float(entry.get("lift", 0.0)))
		if node != null and entry.has("state") and node.has_method("from_dict"):
			# Deferred: the node's _ready must run before its state is restored.
			node.call_deferred("from_dict", entry["state"])
	buildings_changed.emit(self)
