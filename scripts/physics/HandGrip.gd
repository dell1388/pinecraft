class_name HandGrip
extends RefCounted

## How a pair of hands holds a loose piece: the physics of it, with no state.
## Player says where the hand is and at what angle it wants the piece; this
## says what the piece does about it.
##
## The hands take the piece's weight, but they are only so strong: how fast it
## gets going, how fast it is swung round and how firmly it is held at its angle
## all come from its mass. Everything is a push or a twist with a limit, never a
## speed set outright, so whatever the piece runs into pushes back: it stops,
## tips and swings instead of shoving its way through. The numbers are in
## balance.json, "handling".

## Pull to spare over the piece's own weight (N), and the most any piece is
## hurried (m/s2).
static var PULL: float = Balance.num("handling.pull_n", 2200.0)
static var MAX_ACCEL: float = Balance.num("handling.max_accel", 60.0)
## The most twist the wrists have (N m).
static var TWIST: float = Balance.num("handling.twist_nm", 2400.0)
## Fastest a light piece is moved (m/s) and turned (rad/s), and the mass (kg)
## at which that starts to fall away.
static var TOP_SPEED: float = Balance.num("handling.top_speed", 9.0)
static var TOP_SPIN: float = Balance.num("handling.top_spin", 8.0)
static var LIGHT_KG: float = Balance.num("handling.light_kg", 25.0)
## The work in a throw (J), what the arm itself weighs (kg), and the most of a
## throw's speed a piece keeps when it is only let go of.
static var THROW_WORK: float = Balance.num("handling.throw_work_j", 250.0)
static var ARM_KG: float = Balance.num("handling.arm_kg", 3.0)
static var LET_GO: float = Balance.num("handling.let_go_share", 0.5)
## Within this many degrees of lying true on what is under it, a piece held
## over a stack is turned to match.
static var SQUARE_UP: float = deg_to_rad(Balance.num("handling.square_up_degrees", 15.0))
const SQUARE_REACH := 0.6

const FOLLOW := 9.0          ## 1/s: how eagerly a gap to the hand is closed
const TURN_FOLLOW := 10.0
const FIRMNESS := 0.6        ## share of a speed error taken out in one step

static func top_speed(mass: float) -> float:
	return TOP_SPEED * pow(1.0 + mass / LIGHT_KG, -0.55)

static func top_spin(mass: float) -> float:
	return TOP_SPIN * pow(1.0 + mass / LIGHT_KG, -0.6)

## How fast a piece leaves the hands when it is thrown.
static func throw_speed(mass: float, limit: float) -> float:
	return minf(limit, sqrt(2.0 * THROW_WORK / (mass + ARM_KG)))

## The speed a piece keeps when let go of: what it had, up to a share of a
## throw, on top of the player's own.
static func let_go(velocity: Vector3, player_velocity: Vector3, mass: float, limit: float) -> Vector3:
	return player_velocity + (velocity - player_velocity).limit_length(throw_speed(mass, limit) * LET_GO)

## How much of the walking pace is left with this much in hand.
static func pace(mass: float) -> float:
	return clampf(pow(1.0 + maxf(0.0, mass - LIGHT_KG) / 150.0, -0.6), 0.3, 1.0)

## One physics step of holding `item` by `grip` (in its own frame): toward
## `hand`, turned to `want`, by someone moving at `walking`. With `hands` more
## than one, each bears a share, and the piece lies as they hold it between
## them: nobody's wrists turn it.
static func hold(item: LooseItem, grip: Vector3, hand: Vector3, want: Basis, walking: Vector3, dt: float, hands: int = 1) -> void:
	var body := PhysicsServer3D.body_get_direct_state(item.get_rid())
	if body == null:
		return
	item.sleeping = false
	var mass := item.mass
	var r := item.global_transform * grip - (item.global_position + body.center_of_mass)
	var inv_inertia := body.inverse_inertia_tensor

	var go := ((hand - item.global_transform * grip) * FOLLOW).limit_length(top_speed(mass / hands)) + walking
	var gap := go - (item.linear_velocity + item.angular_velocity.cross(r))
	# What the piece weighs as felt at the grip: an end gives more easily than
	# the middle.
	var skew := Basis(Vector3(0, r.z, -r.y), Vector3(-r.z, 0, r.x), Vector3(r.y, -r.x, 0))
	var give := skew * inv_inertia * skew
	var felt := Basis(Vector3(1.0 / mass, 0, 0) - give.x, Vector3(0, 1.0 / mass, 0) - give.y, Vector3(0, 0, 1.0 / mass) - give.z)
	var push := (felt.inverse() * gap * FIRMNESS).limit_length(minf(PULL, mass * MAX_ACCEL) * dt)
	push -= body.total_gravity * mass * dt / hands
	item.apply_impulse(push, r + body.center_of_mass)

	if hands > 1:
		return
	var q := (want * item.global_transform.basis.orthonormalized().inverse()).get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var spin := Vector3.ZERO
	var angle := 2.0 * acos(clampf(q.w, -1.0, 1.0))
	if angle > 0.0001:
		spin = Vector3(q.x, q.y, q.z).normalized() * minf(angle * TURN_FOLLOW, top_spin(mass))
	# Holding it by one end twists it; the wrists take that out first, and what
	# strength is left brings it round.
	var twist := inv_inertia.inverse() * (spin - item.angular_velocity) * FIRMNESS - r.cross(push)
	item.apply_torque_impulse(twist.limit_length(TWIST * dt))

## `want`, squared up with the loose piece it is held over if it is nearly true
## already: logs side by side, boxes face to face. Anything else is unchanged.
static func square_up(item: LooseItem, want: Basis) -> Basis:
	var space := item.get_world_3d().direct_space_state
	var down := Vector3.DOWN * (item.extent_along(Vector3.UP) + SQUARE_REACH)
	# Straight down, then a little to each side: over the groove between two
	# logs the middle looks right through to the ground.
	var side := want.y.cross(Vector3.UP)
	side = side.normalized() * item.extent_along(side.normalized()) * 0.5 if side.length() > 0.01 else Vector3.ZERO
	var hit := {}
	for off: Vector3 in [Vector3.ZERO, side, -side]:
		var from := item.global_position + off
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + down, Layers.LOOSE, [item.get_rid()]))
		if not hit.is_empty():
			break
	if hit.is_empty():
		return want
	var under := hit.collider as LooseItem
	if under == null or under.state != LooseItem.State.FREE:
		return want
	var axis := want.y.normalized()
	var best := Vector3.ZERO
	var near := cos(SQUARE_UP)
	var theirs := under.global_transform.basis.orthonormalized()
	var round_stock: bool = under.dims.get("shape", Solid.BOX) == Solid.CYLINDER
	for a: Vector3 in ([theirs.y] if round_stock else [theirs.x, theirs.y, theirs.z]):
		var d := axis.dot(a)
		if absf(d) > near:
			near = absf(d)
			best = a * signf(d)
	if best == Vector3.ZERO or axis.cross(best).length() < 0.0001:
		return want
	return (Basis(Quaternion(axis, best)) * want).orthonormalized()
