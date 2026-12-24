class_name StackSpot
extends RefCounted

## Where a piece held over a truck's bed, or over a pile on the ground, would
## lie true: in the next free row, tight against its neighbour, or in the
## groove between two logs of the row below. No state and nothing is moved
## here: it answers with a place, and whoever asked puts the piece there.
##
## A place is found by trying: the piece's own shape is let down at each likely
## row, and where it comes to rest without being able to roll off, it fits.

## How far (m) a piece may be from a place, across the ground, for that place to
## be offered; 0 turns the whole thing off.
static var REACH: float = Balance.num("handling.snap_reach", 0.7)
## How far out of true with the row it may be held, in degrees.
static var ANGLE: float = deg_to_rad(Balance.num("handling.snap_degrees", 35.0))
const GAP := 0.012
const CLEAR := 0.02          ## set down this far above what it will rest on
const MASK := Layers.LOOSE | Layers.VEHICLE | Layers.WORLD | Layers.MACHINE

## Pieces that lie in rows: logs, boards, bars, crates. Not lumps of rock, and
## not a trunk with its branches still on.
static func stackable(item: LooseItem) -> bool:
	return item != null and is_instance_valid(item) and item.limbs.is_empty() and not item.is_rough_stone() \
		and item._shape != null and item._shape.shape != null

static func is_round(item: LooseItem) -> bool:
	return item.dims.get("shape", Solid.BOX) == Solid.CYLINDER

## The place for `item` as it is held now: in a bed near it, else on or beside a
## pile. {"at": Transform3D, "truck": Hauler or null}, or {} for none.
static func for_hand(item: LooseItem, manager: LooseItemManager) -> Dictionary:
	if REACH <= 0.0 or not stackable(item):
		return {}
	var over: Hauler = null
	for node in item.get_tree().get_nodes_in_group(&"vehicles"):
		var truck := node as Hauler
		if truck == null or not truck.has_bed() or truck.global_position.distance_to(item.global_position) > 12.0:
			continue
		if over_bed(truck, item):
			over = truck
			var at: Variant = in_bed(truck, item, true)
			if at != null:
				return {"at": at, "truck": truck}
	# Held over a bed with no room for it: not on the ground either.
	if over != null or manager == null:
		return {}
	var spot: Variant = on_pile(item, manager)
	return {"at": spot, "truck": null} if spot != null else {}

## Whether the piece is held over (or just in) the truck's bed.
static func over_bed(truck: Hauler, item: LooseItem) -> bool:
	var l := truck.global_transform.affine_inverse() * item.global_position
	return absf(l.x) < truck.bed_half_width + 0.3 and l.z > truck.bed_front - 0.3 and l.z < truck.bed_back + 0.8 \
		and l.y > truck.bed_floor - 0.1 and l.y < truck.bed_floor + truck.wall_height + 2.5

## A place in the bed. `near`: the nearest to where the piece is, lying the way
## it is held. Otherwise the lowest there is, filling up from one side. `angle`:
## how far off true it may lie to start with. Null if there is none.
static func in_bed(truck: Hauler, item: LooseItem, near: bool, angle: float = ANGLE) -> Variant:
	if not stackable(item) or truck.global_transform.basis.y.y < 0.8:
		return null
	var frame := truck.global_transform.orthonormalized()
	var home := frame.affine_inverse()
	var here := home * item.global_position
	var turns: Array = []
	if near:
		var lies := (home.basis * item.global_transform.basis).orthonormalized()
		# Anything long goes in lengthwise, whichever way round it is brought.
		if item.length() > truck.bed_half_width * 1.2:
			lies = _lengthwise(item, lies)
		var held: Variant = _true_up(lies, is_round(item), angle)
		if held == null:
			return null
		turns.append(held)
	else:
		var along := item.length() > truck.bed_half_width * 2.0 - 0.2
		for yaw in ([0.0] if along else [0.0, PI * 0.5]):
			turns.append(_true_up(LooseItem.lying_basis(yaw), is_round(item), angle))
	var others: Array = []
	for other in truck.cargo_list():
		if other != item and is_instance_valid(other):
			others.append(_footprint(home, other))
	var top := truck.bed_floor + maxf(truck.wall_height, truck.headboard_height)
	for o in others:
		top = maxf(top, float(o.y) + float(o.hy))
	for turn: Basis in turns:
		var half := _half(item, turn)
		var across := _spread(-truck.bed_half_width + half.x + 0.02, truck.bed_half_width - half.x - 0.02, half.x)
		if across.is_empty():
			continue
		var front := truck.bed_front + half.z + 0.03
		var back := truck.bed_back - half.z - 0.03
		var along: Array[float] = []
		if front <= back:
			along = _spread(front, back, half.z)
			if near:
				along = _ends(along, others, half.z, front, back, here.z)
		elif truck.back_open() and half.z * 1.2 < truck.bed_length:
			along = [front]       # hangs out over the back
		else:
			continue
		_beside(across, others, half, true)
		var found: Variant = _best(item, frame, turn, half, across, along, top + half.y + 0.1, truck.bed_floor - 0.1,
			here, near, truck.bed_half_width, Vector2(truck.bed_front, truck.bed_back))
		if found != null:
			return found
	return null

## A place on or beside pieces already lying on the ground (or a rack) nearby.
static func on_pile(item: LooseItem, manager: LooseItemManager) -> Variant:
	var here := item.global_position
	var reach := REACH + 2.0
	var near: LooseItem = null
	var near_d := INF
	var around: Array[LooseItem] = []
	for other in manager.free_items():
		if other == item or other.carrier != null or other.shop_stock or not stackable(other):
			continue
		var d := other.global_position.distance_to(here)
		if d > reach + (other.length() + item.length()) * 0.5 or other.linear_velocity.length() > 0.3:
			continue
		around.append(other)
		if d < near_d and _pile_frame(other) != null:
			near_d = d
			near = other
	if near == null:
		return null
	var frame: Transform3D = _pile_frame(near)
	var home := frame.affine_inverse()
	var turn: Variant = _true_up((home.basis * item.global_transform.basis).orthonormalized(), is_round(item), ANGLE)
	if turn == null:
		return null
	var half := _half(item, turn)
	var others: Array = []
	var top := 0.0
	for other in around:
		var o := _footprint(home, other)
		if absf(float(o.z)) > half.z + float(o.hz) or absf(float(o.y)) > 3.0:
			continue
		others.append(o)
		top = maxf(top, float(o.y) + float(o.hy))
	var across: Array[float] = []
	_beside(across, others, half, false)
	var theirs := _footprint(home, near)
	var along: Array[float] = [0.0]
	var slack := float(theirs.hz) - half.z
	if absf(slack) > 0.08:
		along.append_array([slack, -slack] as Array[float])
	return _best(item, frame, turn, half, across, along, top + half.y + 0.1, -float(theirs.hy) - 0.4,
		home * here, true, INF, Vector2(-INF, INF))

## A level frame to build a pile in from one piece of it: z along the piece, y
## up. Null if the piece stands on end or leans.
static func _pile_frame(of: LooseItem) -> Variant:
	var b := of.global_transform.basis.orthonormalized()
	var z := b.y
	if not is_round(of):
		var size: Vector3 = of.dims.size
		var most := -1.0
		for i in 3:
			if absf(b[i].y) < 0.17 and size[i] > most:
				most = size[i]
				z = b[i]
	if absf(z.y) > 0.17:
		return null
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x).normalized(), z.normalized()), of.global_position)

## `held` turned to lie true in the frame it is given in, or null when it is
## further off than `angle`. A log lies on one of its flats.
static func _true_up(held: Basis, round_stock: bool, angle: float) -> Variant:
	var within := cos(angle)
	if round_stock:
		var axis := held.y
		var to := Vector3(0, 0, signf(axis.z)) if absf(axis.z) >= absf(axis.x) else Vector3(signf(axis.x), 0, 0)
		if axis.dot(to) < within:
			return null
		return LooseItem.lying_basis(atan2(to.x, to.z)) * Basis(Vector3.UP, PI / float(Tuning.ROUND_SIDES))
	var y := _nearest_axis(held.y, Vector3.ZERO)
	var x := _nearest_axis(held.x, y)
	if held.y.dot(y) < within or held.x.dot(x) < within:
		return null
	return Basis(x, y, x.cross(y))

## `lies` swung round, level, until the piece's length runs along z.
static func _lengthwise(item: LooseItem, lies: Basis) -> Basis:
	var axis := lies.y
	if not is_round(item):
		var size: Vector3 = item.dims.size
		axis = lies[size.max_axis_index()]
	if Vector2(axis.x, axis.z).length() < 0.3:
		return lies
	var yaw := atan2(axis.x, axis.z)
	return Basis(Vector3.UP, -yaw if absf(yaw) <= PI * 0.5 else -(yaw - signf(yaw) * PI)) * lies

static func _nearest_axis(v: Vector3, but_not: Vector3) -> Vector3:
	var best := Vector3.UP
	var most := -1.0
	for i in 3:
		if absf(but_not[i]) > 0.5 or absf(v[i]) <= most:
			continue
		most = absf(v[i])
		best = Vector3.ZERO
		best[i] = signf(v[i]) if v[i] != 0.0 else 1.0
	return best

## Half the room a piece takes up along each axis of the frame `turn` is in.
static func _half(item: LooseItem, turn: Basis) -> Vector3:
	if is_round(item):
		var r := Solid.max_radius(item.dims) * cos(PI / float(Tuning.ROUND_SIDES))
		return Vector3(r, r, item.length() * 0.5) if absf(turn.y.z) > 0.5 else Vector3(item.length() * 0.5, r, r)
	var h: Vector3 = (item.dims.size as Vector3) * 0.5
	return (turn.x * h.x).abs() + (turn.y * h.y).abs() + (turn.z * h.z).abs()

static func _footprint(home: Transform3D, other: LooseItem) -> Dictionary:
	var at := home * other.global_position
	var axes := home.basis.inverse()
	return {"x": at.x, "y": at.y, "z": at.z, "hx": other.extent_along(axes.x), "hy": other.extent_along(axes.y),
		"hz": other.extent_along(axes.z), "round": is_round(other)}

## Rows side by side from one end of a span to the other, and one against the
## far end.
static func _spread(from: float, to: float, half: float) -> Array[float]:
	var out: Array[float] = []
	if from > to:
		return out
	var at := from
	while at <= to and out.size() < 24:
		out.append(at)
		at += half * 2.0 + GAP
	if to - out[-1] > 0.03:
		out.append(to)
	return out

## Where along a row to lay it: up against the headboard, a neighbour's end or
## the back when it is held near enough to one, else right where it is held.
static func _ends(slots: Array[float], others: Array, half: float, front: float, back: float, here: float) -> Array[float]:
	var all := slots.duplicate()
	for o in others:
		for side in [-1.0, 1.0]:
			all.append(float(o.z) + side * (float(o.hz) + half + GAP))
	var out: Array[float] = []
	for z: float in all:
		if z >= front and z <= back and absf(z - here) < 0.4:
			out.append(z)
	if out.is_empty():
		out.append(clampf(here, front, back))
	return out

## Adds the rows the pieces already there make: right beside each, and over the
## groove between each two that lie next to one another.
static func _beside(across: Array[float], others: Array, half: Vector3, bounded: bool) -> void:
	var lo := across[0] if bounded else -INF
	var hi := lo
	if bounded:
		for x in across:
			hi = maxf(hi, x)
	else:
		hi = INF
	var sorted := others.duplicate()
	sorted.sort_custom(func(a, b): return float(a.x) < float(b.x))
	for i in sorted.size():
		var o: Dictionary = sorted[i]
		var add: Array[float] = [float(o.x) - float(o.hx) - half.x - GAP, float(o.x) + float(o.hx) + half.x + GAP]
		if not bool(o.round):
			add.append(float(o.x))
		for k in range(i + 1, sorted.size()):
			var n: Dictionary = sorted[k]
			var apart := float(n.x) - float(o.x)
			if apart > float(o.hx) + float(n.hx) + half.x * 1.2:
				break
			if apart > half.x * 0.5:
				add.append((float(n.x) + float(o.x)) * 0.5)
		for x in add:
			if x < lo or x > hi or across.size() >= 60:
				continue
			if not across.any(func(had: float) -> bool: return absf(had - x) < 0.015):
				across.append(x)

## Tries every row: the piece's shape is let down there, and a place counts if
## it cannot roll off to either side and is borne at both ends.
static func _best(item: LooseItem, frame: Transform3D, turn: Basis, half: Vector3, across: Array[float], along: Array[float],
		top: float, bottom: float, here: Vector3, near: bool, wall: float, ends: Vector2) -> Variant:
	var space := item.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = item._shape.shape
	q.collision_mask = MASK
	q.exclude = [item.get_rid()]
	var slab := BoxShape3D.new()
	# Narrow the way the piece is long, for one end of it at a time.
	slab.size = Vector3(half.x * 1.6, 0.04, minf(0.2, half.z * 0.4)) if half.z >= half.x \
		else Vector3(minf(0.2, half.x * 0.4), 0.04, half.z * 1.6)
	var foot := PhysicsShapeQueryParameters3D.new()
	foot.shape = slab
	foot.collision_mask = MASK
	foot.exclude = [item.get_rid()]
	var options: Array = []
	for z in along:
		for x in across:
			var off := Vector2(x - here.x, z - here.z)
			if near and (absf(off.x) > REACH or absf(off.y) > REACH * 1.7):
				continue
			var y := _rest(space, q, frame, turn, x, z, top, bottom)
			if y == INF:
				continue
			var cost := off.x * off.x + 0.3 * off.y * off.y + 0.1 * (y - here.y) * (y - here.y) if near else y * 100.0 + z + x * 0.1
			# Over a bed it may be held as high as it takes to clear the sides.
			if near and wall == INF and absf(y - here.y) > 1.6:
				continue
			options.append([cost, Vector3(x, y, z)])
	options.sort_custom(func(a, b): return a[0] < b[0])
	for o in options:
		var at: Vector3 = o[1]
		if is_round(item) and absf(turn.y.z) > 0.5 and _rolls(space, q, frame, turn, at, half, top, bottom, wall):
			continue
		if not _borne(space, foot, frame, at, half, ends):
			continue
		return frame * Transform3D(turn, at + Vector3(0, CLEAR, 0))
	return null

## The height the shape comes to rest at when let down there; INF for nowhere.
static func _rest(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, frame: Transform3D, turn: Basis,
		x: float, z: float, top: float, bottom: float) -> float:
	q.transform = frame * Transform3D(turn, Vector3(x, top, z))
	q.motion = frame.basis.y * (bottom - top)
	var hit := space.cast_motion(q)
	if hit.is_empty() or hit[1] >= 1.0 or hit[0] <= 0.0:
		return INF
	return lerpf(top, bottom, hit[0])

static func _rolls(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, frame: Transform3D, turn: Basis,
		at: Vector3, half: Vector3, top: float, bottom: float, wall: float) -> bool:
	for side in [-1.0, 1.0]:
		var x: float = at.x + side * half.x * 0.95
		if absf(x) > wall - half.x:
			continue             # the wall holds it that side
		var y := _rest(space, q, frame, turn, x, at.z, top, bottom)
		if y < at.y - half.y * 0.05 - 0.004 or (y == INF and wall == INF):
			return true
	return false

static func _borne(space: PhysicsDirectSpaceState3D, foot: PhysicsShapeQueryParameters3D, frame: Transform3D, at: Vector3,
		half: Vector3, ends: Vector2) -> bool:
	for side in [-1.0, 1.0]:
		var end := Vector3(at.x, at.y, clampf(at.z + side * half.z * 0.7, ends.x + 0.12, ends.y - 0.12))
		if half.x > half.z:
			end = Vector3(at.x + side * half.x * 0.7, at.y, at.z)
		foot.transform = frame * Transform3D(Basis(), end)
		foot.motion = frame.basis.y * -(half.y + 0.15)
		var hit := space.cast_motion(foot)
		if hit.is_empty() or hit[1] >= 1.0:
			return false
	return true
