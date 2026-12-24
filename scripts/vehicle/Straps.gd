class_name Straps
extends Node3D

## Ratchet straps over a truck's or trailer's load. Fastened, the load is part
## of the truck until they are undone, whoever is or is not in the seat: through
## getting out, hitching, tipping over and saving. Not fastened, a load still
## rides still on an even road, but a hard knock or a steep lean shakes it loose.

## Seconds the key is held to fasten or undo them.
static var HOLD: float = Balance.num("handling.strap_seconds", 1.0)
## A load not strapped down can be shaken loose (1) or never is (0); how hard
## the truck has to be thrown up or down (m/s2), stopped dead (m/s2), or leaned
## over (degrees) to do it; and how long it then stays loose (s).
static var CAN_SPILL: float = Balance.num("handling.unstrapped_can_spill", 1.0)
static var SPILL_BUMP: float = Balance.num("handling.spill_bump", 14.0)
static var SPILL_CRASH: float = Balance.num("handling.spill_crash", 35.0)
static var SPILL_LEAN: float = Balance.num("handling.spill_lean_degrees", 30.0)
static var SPILL_SECONDS: float = Balance.num("handling.spill_seconds", 1.0)
## Fastest the truck may be rolling to work on the straps (m/s).
const STANDING := 1.0
const SMOOTH := 0.06         ## s: a knock shorter than this hardly counts

const WEBBING := Color(0.80, 0.47, 0.13)
const STEEL := Color(0.52, 0.53, 0.52)

var truck: Hauler
var on: bool = false
## Each strap as the line it lies along, in the truck's frame.
var bands: Array[PackedVector3Array] = []

var _looks: Node3D
var _drawn_for: int = -1
var _wait: float = 0.0
var _was := Vector3.ZERO
var _shake := Vector3.ZERO
var _loose: float = 0.0

func _init(p_truck: Hauler = null) -> void:
	truck = p_truck
	name = "Straps"

## Fastens them. Returns what to say.
func fasten() -> String:
	if on:
		return "already strapped down"
	if not truck.has_bed():
		return "nothing to strap down on the %s" % truck.display_name.to_lower()
	if truck.cargo_count() == 0:
		return "the bed is empty - load it first"
	if truck.unloading():
		return "wait for the bed to come down"
	if truck.linear_velocity.length() > STANDING:
		return "stop first, then strap the load"
	on = true
	_drawn_for = -1
	Sfx.play(&"clink", truck.global_position)
	return "strapped down %d piece%s" % [truck.cargo_count(), "" if truck.cargo_count() == 1 else "s"]

func undo() -> String:
	if not on:
		return "the load is not strapped down"
	if truck.linear_velocity.length() > STANDING:
		return "stop first, then undo the straps"
	let_go()
	Sfx.play(&"clink", truck.global_position)
	return "straps undone - the load is loose"

## Off without a word: the load is being replaced, or the truck is going.
func let_go() -> void:
	on = false
	_drawn_for = -1
	bands.clear()
	_draw()

## For a load just put back from a save.
func put_back() -> void:
	on = true
	_drawn_for = -1

## Whether the ride has just shaken an unstrapped load loose; and it stays so
## for a moment, so that it can shift before it is still again.
func shaken_loose(delta: float) -> bool:
	var v := truck.linear_velocity
	var pull := (v - _was) / maxf(delta, 0.0001)
	_was = v
	_shake = _shake.lerp(pull, clampf(delta / SMOOTH, 0.0, 1.0))
	_loose = maxf(0.0, _loose - delta)
	if on or CAN_SPILL < 0.5:
		return false
	var up := truck.global_transform.basis.y.normalized()
	var knock := absf(_shake.dot(up))
	var stop := (_shake - up * _shake.dot(up)).length()
	# Driven on a guest's machine it is put where they have it, in steps: only
	# how far it leans can be trusted.
	var hit := not truck.net_follow and (knock > SPILL_BUMP or stop > SPILL_CRASH)
	if hit or up.y < cos(deg_to_rad(SPILL_LEAN)):
		_loose = SPILL_SECONDS
	return _loose > 0.0

## Forgets the truck's last speed: it has been picked up and put somewhere.
func steady() -> void:
	_was = truck.linear_velocity
	_shake = Vector3.ZERO
	_loose = 0.0

## Draws them afresh when the load under them has changed.
func step(delta: float) -> void:
	if not on:
		return
	if truck.cargo_count() == 0:
		let_go()
		return
	_wait -= delta
	if _wait > 0.0 or truck.fixed_count() == _drawn_for:
		return
	_wait = 0.25
	_drawn_for = truck.fixed_count()
	_lay()
	_draw()

## Where each strap goes: up from the rail, taut over whatever is highest, and
## down to the other rail.
func _lay() -> void:
	bands.clear()
	var from := INF
	var to := -INF
	var top := truck.bed_floor
	var home := truck.global_transform.affine_inverse()
	for item in truck.cargo_list():
		var z := (home * item.global_position).z
		var half := item.extent_along(truck.global_transform.basis.z)
		from = minf(from, z - half)
		to = maxf(to, z + half)
		top = maxf(top, (home * item.global_position).y + item.extent_along(truck.global_transform.basis.y))
	from = maxf(from, truck.bed_front)
	to = minf(to, truck.bed_back)
	if from >= to:
		return
	var count := clampi(int(ceil((to - from) / 1.6)) + 1, 2, 4)
	# Over the sides to the rail outside; or, with a load that lies below the top
	# of solid sides, to rings in the corners of the floor.
	var open := truck.bed_kind == &"stakes" or truck.bed_kind == &"deck"
	var rail := truck.bed_half_width - 0.03
	if open or top > truck.bed_floor + truck.wall_height:
		rail = truck.bed_half_width + {&"sides": 0.33, &"stakes": 0.12, &"deck": 0.17}.get(truck.bed_kind, 0.15) as float
	var low := truck.bed_floor + (0.03 if rail < truck.bed_half_width else -0.05)
	var space := truck.get_world_3d().direct_space_state
	for i in count:
		var z := lerpf(from, to, (float(i) + 0.5) / float(count))
		var line: Array[Vector2] = [Vector2(-rail, low)]
		for k in 33:
			var x := lerpf(-rail, rail, float(k) / 32.0)
			var a := truck.global_transform * Vector3(x, top + 0.5, z)
			var b := truck.global_transform * Vector3(x, truck.bed_floor, z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, Layers.VEHICLE | Layers.LOOSE))
			if not hit.is_empty():
				line.append(Vector2(x, (home * (hit.position as Vector3)).y + 0.012))
		line.append(Vector2(rail, low))
		var band := PackedVector3Array()
		for p in taut(line):
			band.append(Vector3(p.x, p.y, z))
		bands.append(band)

## The line pulled tight over the points: only what sticks up holds it.
static func taut(line: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in line:
		while out.size() >= 2 and (out[-1] - out[-2]).cross(p - out[-2]) >= 0.0:
			out.pop_back()
		out.append(p)
	return out

func _draw() -> void:
	if _looks != null:
		_looks.queue_free()
		_looks = null
	if bands.is_empty():
		return
	_looks = look_straps(bands, truck != null and bands[0][0].y > truck.bed_floor)
	add_child(_looks)

## Canvas webbing, faded and a little grubby, with a ratchet on one side: on the
## outside of the bed, or up on the load when they are hooked `inside` it.
static func look_straps(lines: Array[PackedVector3Array], inside: bool = false) -> Node3D:
	var g := Greeble.new()
	for band in lines:
		g.stuff = Greeble.Stuff.CLOTH
		for i in range(1, band.size()):
			var a := band[i - 1]
			var b := band[i]
			var along := b - a
			if along.length() < 0.01:
				continue
			var y := along.normalized()
			var basis := Basis(y.cross(Vector3.BACK).normalized(), y, Vector3.BACK)
			g.box(Vector3(0.014, along.length() + 0.012, 0.065), Transform3D(basis, (a + b) * 0.5), WEBBING)
		if band.size() < 2:
			continue
		g.stuff = Greeble.Stuff.METAL
		for side in 2:
			var end := band[0] if side == 0 else band[-1]
			var out := -1.0 if side == 0 else 1.0
			g.box(Vector3(0.05, 0.07, 0.09), Transform3D(Basis(), end + Vector3((-0.02 if inside else 0.01) * out, 0, 0)), STEEL)
		# The ratchet, a hand's breadth up from the rail on the driver's side.
		var up := (band[1] - band[0]).normalized()
		var at := band[0] + up * minf(0.3, (band[1] - band[0]).length() * 0.5) + Vector3(-0.025, 0, 0)
		var lie := Transform3D(Basis(), at)
		if inside and band.size() > 2:
			lie = Transform3D(Basis(Vector3.BACK, -PI * 0.5), band[1] + (band[2] - band[1]).normalized() * 0.14 + Vector3(0, 0.025, 0))
		g.box(Vector3(0.05, 0.16, 0.085), lie, STEEL)
		g.box(Vector3(0.03, 0.11, 0.10), lie * Transform3D(Basis(Vector3.BACK, 0.35), Vector3(-0.035, 0.06, 0)), STEEL.darkened(0.2))
	return g.instance("StrapLook")

# --- Co-op ------------------------------------------------------------------------

func to_net() -> Array:
	return bands.duplicate() if on else []

## A guest's picture of them: on when there are any.
func from_net(lines: Array) -> void:
	on = not lines.is_empty()
	bands.clear()
	for l in lines:
		bands.append(l as PackedVector3Array)
	_draw()
