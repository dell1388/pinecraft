class_name ChoppableTree
extends StaticBody3D

## A tree built from cylinders, each of which can be cut on its own.
##
## There is no single "tree health": the trunk and every branch is a limb with
## its own collider and its own accumulated axe work, and a cut goes through
## whichever limb the player is actually aiming at. Work needed scales with the
## area of the cut face, so a branch is a swing or two and a trunk is real
## labour, and a sharper axe removes more area per swing.
##
## Cutting the trunk severs it at the height of the cut. Everything above that
## line leaves as one falling piece with exactly the shape it grew to, the
## branches above it come away as their own pieces, and what is left standing
## is a shorter tree that can be cut again. Leaves are decoration: they carry no
## collider, and they are gone when the wood they hang on comes down.

signal felled(tree: ChoppableTree)
signal limb_cut(tree: ChoppableTree, wood_volume: float)

@export var wood_item: StringName = &"wood_pine"
@export var trunk_height: float = 6.5
@export var trunk_radius: float = 0.34
@export var trunk_taper: float = 0.62      ## top radius as a fraction of the base
@export var branch_count: int = 5
## Axe work per square metre of cut face. A fat trunk is many swings.
@export var work_per_m2: float = 900.0

## What kind of tree this is. Wood is a separate thing: a swamp willow and a
## woodland oak are different trees that both cut into oak.
@export var species: String = "Tree"
@export var leaf_color: Color = Color(0.16, 0.44, 0.20)
## Where up the trunk the lowest branch sits, as a fraction of its height. Low
## for a conifer, high for a broadleaf carrying its crown above open trunk.
@export var branch_start: float = 0.45
## How far branches are swept up or out, in radians from vertical. A small
## range is a spire; a wide one is a spreading canopy.
@export var branch_pitch: Vector2 = Vector2(0.5, 0.95)
## Branch length as a fraction of trunk height.
@export var branch_length: Vector2 = Vector2(0.18, 0.30)
## Foliage clump radius, as a multiple of the branch it hangs on.
@export var foliage_spread: float = 7.0
## The crown on top: radius as a multiple of trunk radius, and height as a
## fraction of trunk height. A zero radius leaves the tree bare-topped.
@export var crown_spread: float = 6.5
@export var crown_height: float = 0.45
## How the leaves are drawn: cone (a conifer's drooping tiers), ball (round
## lumpy clumps), canopy (broad, flatter clumps: oak and the like), puff (a
## cloud of blossom), palm (fronds from the top only), cap (a giant
## mushroom) or bare (a dead snag, or something stranger).
@export var foliage_style: StringName = &"cone"
## Bark colour when it is not the wood's own (a birch is white outside).
@export var bark_color: Color = Color(0, 0, 0, 0)
## Dark marks up the bark (a birch's).
@export var bark_marks: bool = false
## Leaves (or cracks) that give off light, for the stranger trees.
@export var leaf_glow: float = 0.0
## A second leaf colour mixed through the canopy (blossom, autumn).
@export var leaf_accent: Color = Color(0, 0, 0, 0)

## A dead tree still standing: bare grey wood, no leaves (see `form`).
var dead: bool = false
const DEAD_BARK := Color(0.50, 0.47, 0.43)
## No tree grows past these, whatever its age.
const TALLEST := 23.0
const FATTEST := 1.25

## What one tree of a kind grew into, from its seed: its age first - a
## sapling, a young tree, a grown one, an old one or a giant - then whether it
## leans, and whether it died on its feet. The same seed always gives the same
## tree, so a field can draw the right stand-in for one it has not built yet,
## and a co-op guest grows the very tree the host has. The sizes are weighed
## so that a wood holds about as much timber as it did when every tree was
## grown. {height, radius, branches, scale, tilt (Basis), dead}
static func form(kind: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := rng.randi_range(int(kind.branches[0]), int(kind.branches[1]))
	var h := rng.randf_range(float(kind.height[0]), float(kind.height[1]))
	var r := rng.randf_range(float(kind.radius[0]), float(kind.radius[1]))
	var out := {"height": h, "radius": r, "branches": n, "scale": 1.0, "tilt": Basis(), "dead": false}
	# The rare and the hand-placed ones are always grown, sound and upright.
	if kind.has("site") or kind.has("quota") or kind.get("steady", false) or kind.get("underground", false):
		return out
	var age := rng.randf()
	var size := rng.randf()
	var sc: float
	if age < 0.13:
		sc = lerpf(0.38, 0.58, size)
		n = maxi(mini(n, 3), n - 2)
	elif age < 0.33:
		sc = lerpf(0.68, 0.88, size)
	elif age < 0.82:
		sc = lerpf(0.92, 1.12, size)
	elif age < 0.95:
		sc = lerpf(1.15, 1.35, size)
		n += 1 if n > 0 else 0
	else:
		sc = lerpf(1.45, 1.7, size)
		n += 2 if n > 0 else 0
	out.scale = sc
	out.height = minf(h * sc, maxf(TALLEST, h))
	out.radius = minf(r * sc, maxf(FATTEST, r))
	out.branches = n
	# Most stand a degree or so off true; one in eight properly leans.
	var lean := rng.randf_range(0.0, 0.03)
	if rng.randf() < 0.125:
		lean = rng.randf_range(0.07, 0.17) * clampf(8.0 / float(out.height), 0.4, 1.0)
	var way := rng.randf() * TAU
	out.tilt = Basis(Vector3(cos(way), 0.0, sin(way)), lean)
	var style: StringName = kind.get("style", &"cone")
	out.dead = rng.randf() < 0.05 and age > 0.33 and float(kind.get("glow", 0.0)) <= 0.0 \
		and style != &"bare" and style != &"palm" and style != &"cap"
	return out

## Past this a tree is not drawn at all; the fog has it by then.
const VIEW_RANGE := 300.0
## How fast a severed trunk swings over, in radians per second about the cut.
const FALL_RATE := 0.9
## A trunk shorter than this is a stump: nothing left worth cutting.
const MIN_TRUNK := 0.6

var plot_id: int = 0
var manager: LooseItemManager

## Every branch still attached: {height, dir, radius, length, cut, mesh, leaf, shape}
var branches: Array[Dictionary] = []
## Work done on the trunk so far, and the height the current cut is being made.
var trunk_cut: float = 0.0
var trunk_cut_height: float = 0.0

var _trunk_mesh: MeshInstance3D
var _flare_mesh: MeshInstance3D
var _crown: MeshInstance3D
## This kind's look (TreeLooks.KINDS), and the height it grew to.
var _look: Dictionary = {}
var _grown: float = 0.0
var _leaf_tint: Color
var _bark_tint: Color

## Past NEAR_RANGE a tree is drawn from lighter versions of its shapes.
const NEAR_RANGE := 40.0

## A species' stand-in for the far distance (see ResourceField.impostor): the
## light versions of the very shapes its trees are built from, on a tree of the
## middle size, so near and far match. It casts the near trees' shadows too.
static func stand_in(kind: Dictionary) -> Mesh:
	var h := (float(kind.height[0]) + float(kind.height[1])) * 0.5
	var r := (float(kind.radius[0]) + float(kind.radius[1])) * 0.5
	var bark := _bark_of(kind.get("item", &""), kind.get("bark", Color(0, 0, 0, 0)))
	var leaf: Color = kind.leaf
	var accent: Color = kind.get("accent", Color(0, 0, 0, 0))
	var style: StringName = kind.get("style", &"cone")
	var glow := float(kind.get("glow", 0.0))
	var look := TreeLooks.look(String(kind.get("name", "")), style, bark == DEAD_BARK)
	var parts: Array = []
	var top := r * float(kind.taper)
	TreeLooks.prepare(look, _tuft_place(look, style, Vector3.ZERO, Vector3.RIGHT, 1.0, 0.1, 1.0, 0.0, h)[0])
	parts.append([TreeLooks.trunk(r, top, h, look.bark, false)[1], Transform3D(Basis(), Vector3(0, h * 0.5, 0)), leaf])
	if look.crown != &"":
		parts.append([TreeLooks.far_of(TreeLooks.piece(look.crown), TreeLooks.LOW),
			_crown_place(look, h, r, top, float(kind.crown[0])), leaf])
	if not TreeLooks.is_cone(look):
		var n := int(kind.branches[0])
		var tufts := mini(n, 7 if look.crown == &"" else 3)
		for k in tufts:
			var t := lerpf(float(kind.start), 0.98, float(k) / maxf(1.0, tufts - 1.0))
			var pitch := (float(kind.pitch[0]) + float(kind.pitch[1])) * 0.5
			var a := k * 2.4
			var dir := Vector3(cos(a) * sin(pitch), cos(pitch), sin(a) * sin(pitch))
			var l := h * (float(kind.length[0]) + float(kind.length[1])) * 0.5
			var br := lerpf(r, top, t) * 0.42
			var base := Vector3(0, h * t, 0)
			parts.append([TreeLooks.branch(br, br * 0.7, l, k, false)[1], Transform3D(_basis_from_up(dir), base + dir * l * 0.5), leaf])
			var place := _tuft_place(look, style, base, dir, l, br, float(kind.foliage), 0.0, h)
			parts.append([TreeLooks.far_of(TreeLooks.piece(place[0]), TreeLooks.LOW), place[1], accent if accent.a > 0.0 and k % 3 == 1 else leaf])
	var made := _new_arrays()
	for part: Array in parts:
		_add_shape(made, part[0], part[1], part[2], bark, look, glow)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	mesh.surface_set_material(0, plain_material())
	return mesh

static func _bark_of(item: StringName, own: Color) -> Color:
	if own.a > 0.0:
		return own
	var def := GameData.item(item)
	return def.color if def != null else Color(0.42, 0.29, 0.17)

## Where a crown goes, and how big, on a trunk `h` tall.
static func _crown_place(look: Dictionary, h: float, r: float, top: float, spread: float) -> Transform3D:
	var wide := float(look.get("wide", 1.0))
	if TreeLooks.is_cone(look):
		var low := h * float(look.from)
		return Transform3D(Basis.from_scale(Vector3(wide * h, h * 1.20 - low, wide * h)), Vector3(0, low, 0))
	match look.crown:
		&"palm":
			var reach := maxf(r * spread, 2.4)
			return Transform3D(Basis.from_scale(Vector3.ONE * reach), Vector3(0, h, 0))
		&"cap":
			return Transform3D(Basis.from_scale(Vector3.ONE * r * spread), Vector3(0, h, 0))
		&"splinter":
			return Transform3D(Basis.from_scale(Vector3.ONE * top), Vector3(0, h, 0))
	var across := maxf(r * spread * 0.85 * wide, top * 2.2)
	return Transform3D(Basis.from_scale(Vector3(across, across * float(look.get("flat", 1.0)), across)), Vector3(0, h - across * 0.12, 0))

## What hangs on a branch, and where: [shape, place]. Always on the branch: a
## clump of leaves is centred on its tip and at least half as big as it is long.
static func _tuft_place(look: Dictionary, style: StringName, base: Vector3, dir: Vector3, length: float,
		radius: float, foliage: float, turn: float, h: float) -> Array:
	var tip := base + dir * length
	if style == &"bare":
		return [&"twigs", Transform3D(_basis_from_up(dir) * Basis.from_scale(Vector3.ONE * maxf(length * 0.9, 0.5)), tip)]
	if look.get("hang", &"") == &"bough":
		# A bough like those round it, only a little longer.
		var low := h * float(look.from)
		var reach := float(look.wide) * h * TreeLooks.reach(look.crown, clampf((base.y - low) / (h * 1.20 - low), 0.0, 1.0)) * 1.12
		var out := Vector3(dir.x, -0.05, dir.z).normalized()
		var across := out.cross(Vector3.UP).normalized()
		return [&"bough", Transform3D(Basis(across, out, across.cross(out)) * Basis.from_scale(Vector3.ONE * maxf(reach, length * 1.05)), base)]
	var rad := maxf(radius * foliage * 0.85, length * 0.5) * float(look.get("tuft", 1.0))
	return [look.get("hang", &"drape" if look.crown == &"weeping" else &"clump"),
		Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(rad, rad * float(look.get("flat", 0.9)), rad)), tip + dir * rad * 0.15)]

## The crown of this tree as it is drawn from a way off (leaves only), in
## its own space, or an empty box when there is none yet.
func crown_box() -> AABB:
	if _merged == null:
		return AABB()
	var far: MeshInstance3D = _merged.get_node_or_null("MergedFar")
	var mesh: Mesh = far.mesh if far != null else _merged.mesh
	return leaf_box(mesh)

## The box round a mesh's leaves (vertex alpha under a half).
static func leaf_box(mesh: Mesh) -> AABB:
	if mesh == null or mesh.get_surface_count() == 0:
		return AABB()
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	if c.size() != v.size():
		return AABB()
	var box := AABB()
	var first := true
	for i in v.size():
		if c[i].a > 0.5:
			continue
		if first:
			box = AABB(v[i], Vector3.ZERO)
			first = false
		else:
			box = box.expand(v[i])
	return box

## A stand-in with its leaves moved and stretched to fill `crown` (a real
## tree's crown box, scaled to the stand-in's height), the trunk left as it
## is: the far tree then has the near one's spread and height, not a guess
## at them from the species' numbers.
static func refit_crown(stand: Mesh, crown: AABB) -> Mesh:
	var own := leaf_box(stand)
	if own.size.x <= 0.0 or own.size.y <= 0.0 or own.size.z <= 0.0 or crown.size.y <= 0.0:
		return stand
	# Round about the trunk: as wide both ways, centred on it.
	var wide := maxf(crown.size.x, crown.size.z)
	var target := AABB(Vector3(-wide * 0.5, crown.position.y, -wide * 0.5), Vector3(wide, crown.size.y, wide))
	var sc := target.size / own.size
	var arrays := stand.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in v.size():
		if c[i].a > 0.5:
			continue
		v[i] = target.position + (v[i] - own.position) * sc
		n[i] = (n[i] / sc).normalized()
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, stand.surface_get_material(0))
	return out

var _trunk_shape: CollisionShape3D
## While nobody has touched it, the whole tree is drawn as this one mesh -
## every part's shape and colour baked together - instead of a dozen and a
## half, one draw each. The parts stay built, hidden, and come back the moment
## the tree is cut.
var _merged: MeshInstance3D
var _hidden_parts: Array[MeshInstance3D] = []
## Set by a field that casts its trees' shadows itself, from a cheap stand-in
## batched with the rest of its tile: the merged tree then casts none of its own.
var field_shadows: bool = false
var _standing: bool = true
## Its parts are drawn one by one.
var _unmerged: bool = false
var _rng := RandomNumberGenerator.new()
## Set by the first blow. A field only ever retires trees nobody has started on.
var touched: bool = false

func _ready() -> void:
	collision_layer = Layers.TREE
	collision_mask = Layers.WORLD
	if _rng.seed == 0:
		_rng.seed = hash(name) + int(position.x * 31.0) + int(position.z * 17.0)
	_build()

## Lets the spawner decide the tree's form deterministically.
func seed_form(value: int) -> void:
	_rng.seed = value
	_form_seed = value

## Standing and never cut: safe for a field to take away and grow elsewhere.
func untouched() -> bool:
	return _standing and not touched

func standing() -> bool:
	return _standing

func trunk_dims() -> Dictionary:
	return Solid.cylinder(trunk_radius, trunk_radius * trunk_taper, trunk_height)

## Radius of the trunk at a given height above the ground.
func radius_at(height: float) -> float:
	var t := clampf(height / maxf(0.01, trunk_height), 0.0, 1.0)
	return lerpf(trunk_radius, trunk_radius * trunk_taper, t)

## Total wood still standing: what is left to be cut out of this tree.
func wood_volume() -> float:
	if not _standing:
		return 0.0
	var total := Solid.volume(trunk_dims())
	for b in branches:
		total += Solid.volume(_branch_dims(b))
	return total

func _branch_dims(b: Dictionary) -> Dictionary:
	return Solid.cylinder(float(b.radius), float(b.get("tip", float(b.radius) * 0.7)), float(b.length))

## How far out along branch `index` a world point is, from the trunk.
func _branch_along(index: int, world_point: Vector3) -> float:
	var b: Dictionary = branches[index]
	var local := to_local(world_point) - Vector3(0, float(b.height), 0)
	return clampf(local.dot(b.dir as Vector3), 0.0, float(b.length))

# --- Construction ----------------------------------------------------------

func _build() -> void:
	_bark_tint = _bark_of(wood_item, bark_color)
	# A little variation per tree, so a stand is not one colour repeated.
	var vary := _rng.randi_range(-2, 2)
	_leaf_tint = leaf_color.lightened(vary * 0.05) if vary > 0 else leaf_color.darkened(-vary * 0.05)
	_look = TreeLooks.look(species, foliage_style, dead)
	_grown = trunk_height

	_trunk_shape = CollisionShape3D.new()
	_trunk_shape.shape = CylinderShape3D.new()
	add_child(_trunk_shape)

	# The foot of the trunk, turned a random way.
	_flare_mesh = _add_shape_node(TreeLooks.piece(_look.get("roots", &"roots"), _rng.randi()), Transform3D(
		Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * trunk_radius * float(_look.get("rooted", 1.0)) + Vector3(1, 0, 1) * trunk_radius * (1.0 - float(_look.get("rooted", 1.0))) * 0.6), Vector3.ZERO), _leaf_tint)
	_trunk_mesh = _add_shape_node(null, Transform3D(), Color.BLACK)
	if _look.crown != &"":
		var place := _crown_place(_look, trunk_height, trunk_radius, trunk_radius * trunk_taper, crown_spread)
		place.basis = Basis(Vector3.UP, _rng.randf_range(0.0, TAU)) * place.basis
		_crown = _add_shape_node(TreeLooks.piece(_look.crown, _rng.randi()), place, _leaf_tint)

	for i in branch_count:
		var span: float = maxf(0.05, 0.98 - branch_start)
		var t: float = branch_start + span * float(i) / maxf(1.0, float(branch_count - 1))
		var height: float = trunk_height * t
		var yaw: float = _rng.randf_range(0.0, TAU)
		var pitch: float = _rng.randf_range(branch_pitch.x, branch_pitch.y)
		var length: float = trunk_height * _rng.randf_range(branch_length.x, branch_length.y)
		var radius: float = radius_at(height) * 0.42
		var dir := Vector3(cos(yaw) * sin(pitch), cos(pitch), sin(yaw) * sin(pitch)).normalized()
		var base := Vector3(0, height, 0)
		var basis := _basis_from_up(dir)
		var made := TreeLooks.branch_piece(radius, length, i + int(yaw * 10.0))
		var mesh := _add_shape_node(made[0], Transform3D(basis, base + dir * length * 0.5), Color.BLACK, made[1])
		var tint := _leaf_tint
		if leaf_accent.a > 0.0 and _rng.randf() < 0.45:
			tint = leaf_accent
		var foliage: MeshInstance3D = null
		if foliage_style != &"palm" and foliage_style != &"cap":
			var place := _tuft_place(_look, foliage_style, base, dir, length, radius, foliage_spread, yaw, trunk_height)
			foliage = _add_shape_node(TreeLooks.piece(place[0], _rng.randi()), place[1], tint)
		# Each branch gets its own collider, so the aim ray can say which one
		# the player is standing under.
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = radius
		cyl.height = length
		shape.shape = cyl
		shape.transform = Transform3D(basis, base + dir * length * 0.5)
		add_child(shape)
		branches.append({"id": i, "height": height, "dir": dir, "radius": radius, "tip": radius * 0.7,
			"length": length, "cut": 0.0, "cut_at": -1.0, "mesh": mesh, "leaf": foliage, "shape": shape})

	_refresh_trunk()
	_merge()

## Rebuilds the trunk mesh and collider from the current height, after a cut has
## shortened the tree.
func _refresh_trunk() -> void:
	if _topped():
		var shapes := TreeLooks.trunk(trunk_radius, trunk_radius * trunk_taper, trunk_height, _look.bark, true)
		_set_shape(_trunk_mesh, shapes[0], shapes[1])
	else:
		var made := TreeLooks.trunk_piece(trunk_radius, trunk_taper, trunk_height, _look.bark + (TreeLooks.PEEL if _look.has("peel") else 0))
		_set_shape(_trunk_mesh, made[0], TreeLooks.far_of(made[0]), made[1])
	_trunk_mesh.position = Vector3(0, trunk_height * 0.5, 0)
	var cyl := _trunk_shape.shape as CylinderShape3D
	cyl.radius = trunk_radius
	cyl.height = trunk_height
	_trunk_shape.position = Vector3(0, trunk_height * 0.5, 0)
	_show_crown()

## Has the top come off?
func _topped() -> bool:
	return trunk_height < _grown - 0.05

## The crown goes with the top of the tree, or with its last branch.
func _show_crown() -> void:
	if _crown != null and is_instance_valid(_crown):
		_crown.visible = _standing and not _topped() \
			and (not branches.is_empty() or _look.crown in [&"palm", &"cap", &"splinter"])

## The Shaders setting: trees swaying, lit through and with their bark in
## relief, or the same trees still and plain.
static var fancy: bool = true

static func plain_material() -> ShaderMaterial:
	return TreeLooks.material(false)

static func foliage_material() -> ShaderMaterial:
	return TreeLooks.material(true)

## What trees are drawn with now.
static func merged_material() -> ShaderMaterial:
	return TreeLooks.material(fancy)

## Shaders on or off: every merged tree and stand-in switched now.
static func set_fancy(on: bool) -> void:
	fancy = on
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	tree.call_group(&"tree_merged", "set", "material_override", merged_material())
	tree.call_group(&"tree_impostors", "set", "material_override", merged_material())

## Merged meshes by species and seed: the same seed grows the same tree, so a
## tree that goes back to being a note and is built again reuses its mesh.
static var _merged_cache: Dictionary = {}
const MERGED_CACHE_MAX := 1500
var _form_seed: int = 0

## Bakes every visible part into one mesh with its colour in the vertices, and
## hides the parts.
func _merge() -> void:
	if _merged != null:
		return
	var key := "%s|%d|%.3f" % [species, _form_seed, trunk_height]
	var pair: Array = _merged_cache.get(key, []) if _form_seed != 0 else []
	var parts: Array[MeshInstance3D] = []
	var mesh: ArrayMesh
	var far_mesh: ArrayMesh
	if not pair.is_empty():
		mesh = pair[0]
		far_mesh = pair[1]
		for child in get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).visible:
				parts.append(child)
	else:
		mesh = _bake(false)
		if mesh == null:
			return
		far_mesh = _bake(true)
		for child in get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).visible:
				parts.append(child)
		if _form_seed != 0:
			if _merged_cache.size() >= MERGED_CACHE_MAX:
				_merged_cache.clear()
			_merged_cache[key] = [mesh, far_mesh]
	_merged = MeshInstance3D.new()
	_merged.name = "Merged"
	_merged.mesh = mesh
	_merged.material_override = merged_material()
	_merged.add_to_group(&"tree_merged")
	_merged.visibility_range_end = VIEW_RANGE
	if field_shadows:
		_merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_merged)
	# Near, every clump in full; further out, the light version.
	if far_mesh != null:
		_merged.visibility_range_end = NEAR_RANGE
		_merged.visibility_range_end_margin = 5.0
		var far := MeshInstance3D.new()
		far.name = "MergedFar"
		far.mesh = far_mesh
		far.material_override = merged_material()
		far.add_to_group(&"tree_merged")
		far.visibility_range_begin = NEAR_RANGE
		far.visibility_range_begin_margin = 5.0
		far.visibility_range_end = VIEW_RANGE
		far.cast_shadow = _merged.cast_shadow
		_merged.add_child(far)
	for part in parts:
		part.visible = false
	_hidden_parts = parts

## The visible parts baked into one mesh.
func _bake(far: bool) -> ArrayMesh:
	var made := _new_arrays()
	for child in get_children():
		var mi := child as MeshInstance3D
		if mi == null or not mi.visible or not mi.has_meta(&"shape"):
			continue
		var shape: Mesh = mi.get_meta(&"far") if far else mi.get_meta(&"shape")
		_add_shape(made, shape, mi.transform * _fit_of(mi), mi.get_meta(&"leaf"), _bark_tint, _look, leaf_glow)
	if (made[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	return mesh

static func _new_arrays() -> Array:
	var made := []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	made[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	made[Mesh.ARRAY_COLOR] = PackedColorArray()
	made[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	made[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	made[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return made

## A shared shape's lists, and those lists already in a tree's colours, worked
## out once: a tree is then mostly bulk copies rather than a loop per point.
static var _shape_cache: Dictionary = {}
static var _tint_cache: Dictionary = {}
static var _dress_cache: Dictionary = {}
## A shared shape's triangles as they are numbered when it starts at a given
## point. Shared shapes are filled up to a multiple of PAD points, so the same
## few starts come up over and over.
static var _index_cache: Dictionary = {}
const PAD := 128
const INDEX_CACHE_MAX := 4000
const TINT_CACHE_MAX := 3000

## Adds a shape to `made`, in a tree's colours, bark and leaves.
static func _add_shape(made: Array, shape: Mesh, at: Transform3D, leaf: Color, bark: Color, look: Dictionary, glow: float) -> void:
	var lists: Array = _shape_cache[shape] if _shape_cache.has(shape) else shape.surface_get_arrays(0)
	var start: int = (made[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var index: PackedInt32Array
	var colors: PackedColorArray
	var squares: PackedVector2Array
	if _is_piece(shape):
		if not _shape_cache.has(shape):
			_fill_up(lists)
			_shape_cache[shape] = lists
		var id := shape.get_instance_id()
		var spot := Vector2i(id & 0x7fffffff, start)
		if not _index_cache.has(spot):
			if _index_cache.size() >= INDEX_CACHE_MAX:
				_index_cache.clear()
			_index_cache[spot] = _numbered(lists[Mesh.ARRAY_INDEX], start)
		index = _index_cache[spot]
		var key := "%d|%s|%s" % [id, leaf.to_html(false), bark.to_html(false)]
		if not _tint_cache.has(key):
			if _tint_cache.size() >= TINT_CACHE_MAX:
				_tint_cache.clear()
			_tint_cache[key] = TreeLooks.tinted(lists[Mesh.ARRAY_COLOR], lists[Mesh.ARRAY_TEX_UV2], leaf, bark)
		colors = _tint_cache[key]
		var worn := "%d|%d|%d|%.2f" % [id, look.leaf, look.bark, glow]
		if not _dress_cache.has(worn):
			_dress_cache[worn] = TreeLooks.dressed(lists[Mesh.ARRAY_TEX_UV2], look.leaf, look.bark, glow)
		squares = _dress_cache[worn]
	else:
		index = _numbered(lists[Mesh.ARRAY_INDEX], start)
		colors = TreeLooks.tinted(lists[Mesh.ARRAY_COLOR], lists[Mesh.ARRAY_TEX_UV2], leaf, bark)
		squares = TreeLooks.dressed(lists[Mesh.ARRAY_TEX_UV2], look.leaf, look.bark, glow)
	made[Mesh.ARRAY_VERTEX].append_array(at * (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	made[Mesh.ARRAY_NORMAL].append_array(Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * (lists[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	made[Mesh.ARRAY_COLOR].append_array(colors)
	made[Mesh.ARRAY_TEX_UV].append_array(lists[Mesh.ARRAY_TEX_UV])
	made[Mesh.ARRAY_TEX_UV2].append_array(squares)
	made[Mesh.ARRAY_INDEX].append_array(index)

static func _numbered(index: PackedInt32Array, start: int) -> PackedInt32Array:
	if start == 0:
		return index
	var out := index.duplicate()
	for i in out.size():
		out[i] += start
	return out

## Repeats the last point until there is a multiple of PAD.
static func _fill_up(lists: Array) -> void:
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var list: Variant = lists[kind]
		var last: Variant = list[list.size() - 1]
		while list.size() % PAD != 0:
			list.append(last)
		lists[kind] = list

## One of the shared shapes, near or far, rather than this tree's own trunk or
## branch.
static func _is_piece(shape: Mesh) -> bool:
	return TreeLooks.is_shared(shape) or shape.has_meta(&"piece")

## Drawn as the one merged mesh (untouched, and not a glowing kind)?
func is_merged() -> bool:
	return _merged != null

## Back to separate parts, which cutting works on one at a time.
func _unmerge() -> void:
	if _merged == null:
		return
	_merged.queue_free()
	_merged = null
	_unmerged = true
	for part in _hidden_parts:
		if is_instance_valid(part):
			part.visible = true
			_dress(part)
	_hidden_parts.clear()

static func _basis_from_up(up: Vector3) -> Basis:
	var axis := Vector3.UP.cross(up)
	if axis.length_squared() < 0.0001:
		return Basis()
	return Basis(axis.normalized(), Vector3.UP.angle_to(up))

## One part of the tree, kept as a bare shape until the tree is cut and its
## parts have to be drawn one by one.
func _add_shape_node(shape: Mesh, xform: Transform3D, leaf: Color, fit: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.transform = xform
	mi.set_meta(&"leaf", leaf)
	mi.visibility_range_end = VIEW_RANGE
	mi.material_override = merged_material()
	add_child(mi)
	if shape != null:
		_set_shape(mi, shape, TreeLooks.far_of(shape), fit)
	return mi

## `fit`: how much the shape is stretched to this part's size. Kept off the
## node itself, whose scale the chopping plays with.
func _set_shape(mi: MeshInstance3D, shape: Mesh, far: Mesh, fit: Vector3 = Vector3.ONE) -> void:
	mi.set_meta(&"fit", fit)
	mi.set_meta(&"shape", shape)
	mi.set_meta(&"far", far)
	if touched or _unmerged:
		_dress(mi)

static func _fit_of(mi: MeshInstance3D) -> Transform3D:
	return Transform3D(Basis.from_scale(mi.get_meta(&"fit", Vector3.ONE)), Vector3.ZERO)

## Gives a part a mesh of its own, in this tree's colours.
func _dress(mi: MeshInstance3D) -> void:
	if not mi.has_meta(&"shape"):
		return
	var made := _new_arrays()
	_add_shape(made, mi.get_meta(&"shape"), _fit_of(mi), mi.get_meta(&"leaf"), _bark_tint, _look, leaf_glow)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	mi.mesh = mesh
	mi.material_override = merged_material()
	mi.add_to_group(&"tree_merged")

# --- Cutting ---------------------------------------------------------------

## Which limb a world point belongs to: -1 for the trunk, otherwise an index
## into `branches`. Points are matched to the nearest branch axis, so aiming at
## a branch cuts that branch and aiming past it cuts the trunk.
func limb_at(world_point: Vector3) -> int:
	var local := to_local(world_point)
	var best := -1
	var best_d := INF
	for i in branches.size():
		var b: Dictionary = branches[i]
		var base := Vector3(0, float(b.height), 0)
		var dir: Vector3 = b.dir
		var along: float = clampf((local - base).dot(dir), 0.0, float(b.length))
		var d: float = local.distance_to(base + dir * along)
		if d < best_d and d < float(b.radius) * 2.2:
			best_d = d
			best = i
	# The trunk wins when the point is inside it, whatever branch is nearby.
	var height := clampf(local.y, 0.0, trunk_height)
	var trunk_d := Vector2(local.x, local.z).length()
	if trunk_d <= radius_at(height) * 1.25:
		return -1
	return best

## Work one swing of the axe into the limb under `world_point`. Returns a short
## line describing what happened.
func cut(damage: float, world_point: Vector3, from: Vector3) -> String:
	if not _standing:
		return ""
	touched = true
	_unmerge()
	var index := limb_at(world_point)
	if index >= 0:
		return _cut_branch(index, damage, _branch_along(index, world_point))
	return _cut_trunk(damage, to_local(world_point).y, from)

## How far out from the trunk's centre a cut still takes a branch off whole.
func _joint_reach(b: Dictionary) -> float:
	var dir: Vector3 = b.dir
	var out := maxf(0.3, Vector2(dir.x, dir.z).length())
	return radius_at(float(b.height)) * 1.25 / out + LooseItem.MIN_STUB

## The radius of a branch `along` metres out from the trunk (at the joint, its
## full base).
func _branch_radius_at(b: Dictionary, along: float) -> float:
	if along < _joint_reach(b):
		return float(b.radius)
	return lerpf(float(b.radius), float(b.get("tip", float(b.radius) * 0.7)), along / maxf(0.01, float(b.length)))

## A cut anywhere along a branch: right at the trunk it takes the whole branch;
## further out the end drops and a stub stays on the tree.
func _cut_branch(index: int, damage: float, along: float) -> String:
	var b: Dictionary = branches[index]
	if float(b.cut_at) < 0.0 or absf(along - float(b.cut_at)) > 0.3:
		b.cut_at = along
		b.cut = 0.0
	var r := _branch_radius_at(b, float(b.cut_at))
	var needed: float = PI * r * r * work_per_m2
	b.cut = float(b.cut) + damage
	if float(b.cut) < needed:
		_nudge(b.mesh)
		return "cutting branch: %d%%" % int(float(b.cut) / needed * 100.0)
	var at := float(b.cut_at)
	# Cut close in to the trunk, the whole branch comes away.
	if at < _joint_reach(b):
		_drop_branch(index, Vector3.ZERO)
		return "branch off"
	var fell_off := float(b.length) - minf(at, float(b.length) - LooseItem.MIN_STUB)
	_cut_branch_back(index, at)
	return "branch cut back: %.2f m off" % fell_off

## Drops the end of a branch past `at` metres and leaves the stub. Returns the
## volume that fell.
func _cut_branch_back(index: int, at: float) -> float:
	var b: Dictionary = branches[index]
	var length := float(b.length)
	at = minf(at, length - LooseItem.MIN_STUB)
	var r_cut := _branch_radius_at(b, at)
	var outer := Solid.cylinder(r_cut, float(b.get("tip", float(b.radius) * 0.7)), length - at)
	var dir: Vector3 = b.dir
	var base := Vector3(0, float(b.height), 0)
	var basis := _basis_from_up(dir)
	if manager != null:
		manager.spawn(wood_item, Transform3D(global_transform.basis * basis,
			global_transform * (base + dir * (at + (length - at) * 0.5))), plot_id, dir * 0.4, outer)
	_shorten_branch(b, at, r_cut)
	return Solid.volume(outer)

## Redraws a branch cut back to `at` metres, its end radius now `r_cut`.
func _shorten_branch(b: Dictionary, at: float, r_cut: float) -> void:
	var dir: Vector3 = b.dir
	var base := Vector3(0, float(b.height), 0)
	var basis := _basis_from_up(dir)
	b.length = at
	b.tip = r_cut
	b.cut = 0.0
	b.cut_at = -1.0
	var mesh := b.mesh as MeshInstance3D
	if is_instance_valid(mesh):
		var shapes := TreeLooks.branch(float(b.radius), r_cut, at, int(b.get("id", 0)), true)
		_set_shape(mesh, shapes[0], shapes[1])
		mesh.transform = Transform3D(basis, base + dir * at * 0.5)
	# The leaves hung at the end that came off.
	if b.leaf != null and is_instance_valid(b.leaf):
		(b.leaf as Node).queue_free()
	b.leaf = null
	var shape := b.shape as CollisionShape3D
	var cyl := (shape.shape as CylinderShape3D).duplicate() as CylinderShape3D
	cyl.height = at
	shape.shape = cyl
	shape.transform = Transform3D(basis, base + dir * at * 0.5)

# --- Co-op ---------------------------------------------------------------------------

## What a guest needs to draw this tree as it now stands: the trunk and each
## branch still on it.
func net_state() -> Dictionary:
	var bs: Array = []
	for b in branches:
		bs.append([int(b.get("id", -1)), float(b.length), float(b.get("tip", float(b.radius) * 0.7))])
	return {"h": trunk_height, "tp": trunk_taper, "b": bs}

## A guest's copy takes the host's state: a shorter trunk, branches gone or
## cut back. It never grows anything back.
func net_apply(state: Dictionary) -> void:
	_unmerge()
	var h := float(state.get("h", trunk_height))
	if not is_equal_approx(h, trunk_height) or not is_equal_approx(float(state.get("tp", trunk_taper)), trunk_taper):
		trunk_height = h
		trunk_taper = float(state.get("tp", trunk_taper))
		_refresh_trunk()
	var keep: Dictionary = {}
	for e in state.get("b", []):
		keep[int(e[0])] = e
	for i in range(branches.size() - 1, -1, -1):
		var b: Dictionary = branches[i]
		var id := int(b.get("id", -1))
		if not keep.has(id):
			for part in [b.mesh, b.leaf, b.shape]:
				if part != null and is_instance_valid(part):
					(part as Node).queue_free()
			branches.remove_at(i)
			continue
		var e: Array = keep[id]
		if float(e[1]) < float(b.length) - 0.001:
			_shorten_branch(b, float(e[1]), float(e[2]))
	_show_crown()

## Severs the trunk at `height`. Everything above leaves; what is below stays
## standing and can be cut again.
func _cut_trunk(damage: float, height: float, from: Vector3) -> String:
	height = clampf(height, 0.0, trunk_height)
	# Moving the cut to a different height starts a new cut.
	if absf(height - trunk_cut_height) > 0.45:
		trunk_cut_height = height
		trunk_cut = 0.0
	var radius := radius_at(trunk_cut_height)
	var needed: float = PI * radius * radius * work_per_m2
	trunk_cut += damage
	if trunk_cut < needed:
		_nudge(_trunk_mesh)
		return "cutting trunk: %d%%" % int(trunk_cut / needed * 100.0)
	return _sever(trunk_cut_height, from)

## Drops everything above `height` as loose wood and leaves the rest standing.
func _sever(height: float, from: Vector3) -> String:
	var dir := global_position - from
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.FORWARD

	var cut_radius := radius_at(height)
	var top_radius := trunk_radius * trunk_taper
	var upper := Solid.cylinder(cut_radius, top_radius, maxf(0.05, trunk_height - height))
	var dropped := Solid.volume(upper)

	if manager != null and trunk_height - height > 0.05:
		# The severed length has to pivot about the cut, not spin about its own
		# middle: a cylinder given angular velocity about its centre drives one
		# edge of its base into whatever it is standing on and the contact
		# cancels it, which is what a standing quarter-tonne pole does - nothing.
		# So it gets a rotation about the cut plus the matching centre-of-mass
		# velocity, and a couple of degrees of lean to break the symmetry.
		var axis := Vector3.UP.cross(dir).normalized()
		var lean := Basis(axis, 0.06)
		var centre := global_transform * Vector3(0, height + (trunk_height - height) * 0.5, 0)
		var piece := manager.spawn(wood_item, Transform3D(lean * global_transform.basis.orthonormalized(), centre), plot_id,
			Vector3.ZERO, upper)
		if piece != null:
			# The branches above the cut come down on it, still attached:
			# limbing them off is the next job.
			for i in range(branches.size() - 1, -1, -1):
				if float(branches[i].height) >= height:
					dropped += _attach_branch(i, piece)
			var spin := axis * FALL_RATE
			piece.angular_velocity = spin
			piece.linear_velocity = spin.cross(Vector3(0, (trunk_height - height) * 0.5, 0))

	# Any branches above the cut not taken with it (no trunk piece) drop loose.
	for i in range(branches.size() - 1, -1, -1):
		if float(branches[i].height) >= height:
			dropped += _drop_branch(i, dir * 1.5)

	# The stump keeps the taper it actually grew: it runs from its base radius
	# to the radius at the cut, not to the radius the whole tree ended at. Get
	# this wrong and the two halves of a cut no longer add up to the tree.
	trunk_taper = cut_radius / maxf(0.001, trunk_radius)
	trunk_height = height
	trunk_cut = 0.0
	trunk_cut_height = 0.0
	_refresh_trunk()
	limb_cut.emit(self, dropped)
	if trunk_height <= MIN_TRUNK:
		_standing = false
		_trunk_shape.disabled = true
		_trunk_mesh.visible = false
		_flare_mesh.visible = false
		if _crown != null:
			_crown.visible = false
		collision_layer = 0
		Sfx.play(&"fall", global_position + Vector3.UP * 2.0)
		felled.emit(self)
		return "tree down"
	return "trunk severed at %.1f m" % height

## Takes one branch off the tree and turns it into loose wood. Returns its volume.
## Cuts the tree right through at the base, dropping the whole thing. What a
## perfect swing with an oversized axe would do, and how tests and the smoke
## run take a tree down in one call.
func fell(from: Vector3 = Vector3.ZERO) -> String:
	if not _standing:
		return ""
	_unmerge()
	var origin := from if from != Vector3.ZERO else global_position + Vector3(0, 0, 3)
	return _sever(0.0, origin)

## Moves a branch - its model, its foliage, its collider and its weight - on
## to the felled trunk piece. Returns its volume.
func _attach_branch(index: int, piece: LooseItem) -> float:
	var b: Dictionary = branches[index]
	var dims := _branch_dims(b)
	var inv := piece.global_transform.affine_inverse()
	var origin: Vector3 = inv * (global_transform * Vector3(0, float(b.height), 0))
	var dir: Vector3 = inv.basis * (global_transform.basis * (b.dir as Vector3))
	var visuals: Array = [b.mesh]
	# The leaves do not come down with it: a felled trunk is bare wood,
	# branches and all, and the leaves are not worth anything.
	if b.leaf != null and is_instance_valid(b.leaf):
		(b.leaf as Node).queue_free()
	b.leaf = null
	piece.add_limb(origin, dir, float(b.radius), float(b.length), visuals, Color(0.42, 0.3, 0.2),
		float(b.get("tip", float(b.radius) * 0.7)))
	(b.shape as CollisionShape3D).queue_free()
	branches.remove_at(index)
	_show_crown()
	return Solid.volume(dims)

func _drop_branch(index: int, impulse: Vector3) -> float:
	var b: Dictionary = branches[index]
	var dims := _branch_dims(b)
	if manager != null:
		var basis := global_transform.basis * _basis_from_up(b.dir)
		var pos: Vector3 = global_transform * (Vector3(0, float(b.height), 0) \
			+ (b.dir as Vector3) * float(b.length) * 0.5)
		manager.spawn(wood_item, Transform3D(basis, pos), plot_id,
			impulse + (b.dir as Vector3) * 0.8, dims)
	(b.mesh as MeshInstance3D).queue_free()
	if b.leaf != null and is_instance_valid(b.leaf):
		(b.leaf as MeshInstance3D).queue_free()
	(b.shape as CollisionShape3D).queue_free()
	branches.remove_at(index)
	_show_crown()
	return Solid.volume(dims)

func _nudge(mesh: MeshInstance3D) -> void:
	if not is_instance_valid(mesh):
		return
	mesh.scale = Vector3(1.05, 0.99, 1.05)
	create_tween().tween_property(mesh, "scale", Vector3.ONE, 0.12)

## How far through the limb under this point the current cut is, 0..1. Drives
## the aim prompt.
func cut_progress_at(world_point: Vector3) -> float:
	var index := limb_at(world_point)
	if index >= 0:
		var b: Dictionary = branches[index]
		if float(b.cut_at) < 0.0 or absf(_branch_along(index, world_point) - float(b.cut_at)) > 0.3:
			return 0.0
		var r := _branch_radius_at(b, float(b.cut_at))
		var needed: float = PI * r * r * work_per_m2
		return clampf(float(b.cut) / maxf(0.001, needed), 0.0, 1.0)
	var height := clampf(to_local(world_point).y, 0.0, trunk_height)
	if absf(height - trunk_cut_height) > 0.45:
		return 0.0
	var radius := radius_at(trunk_cut_height)
	return clampf(trunk_cut / maxf(0.001, PI * radius * radius * work_per_m2), 0.0, 1.0)
