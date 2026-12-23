class_name VehicleModel
extends RefCounted

## Each part a millimetre proud of the last, so flush parts never z-fight.
const LAYER := 0.001

## Dresses a vehicle from its spec: cab, bed, wheels and all the little parts.
## Mesh only - the colliders are the vehicle's own, built from the same
## numbers, so the dressing and the physics cannot disagree about where a wall
## is. Everything on the hull is one merged Greeble mesh; the parts that move
## (tailgate, dump tub, wheels) are their own nodes.

const DARK := Color(0.14, 0.14, 0.15)
const STEEL := Color(0.60, 0.61, 0.64)
const GLASS := Color(0.22, 0.32, 0.40)
const WOOD := Color(0.46, 0.34, 0.22)
## Expanded steel mesh, as on a trailer gate.
const MESH := Color(0.30, 0.31, 0.33)
const AMBER := Color(1.0, 0.62, 0.15)
const HEADLIGHT := Color(1.0, 0.95, 0.75)
const TAIL := Color(1.0, 0.15, 0.1)

static func dress(v: Hauler) -> void:
	if AssetLook.has(String(v.vehicle_id)):
		_look(v)
		return
	var g := Greeble.new()
	g.layer_step = LAYER
	match v.style:
		&"quad":
			_quad(v, g)
		&"bike":
			_bike(v, g)
		&"buggy":
			_buggy(v, g)
		&"trailer":
			_trailer(v, g)
		_:
			_truck(v, g)
	if v.has_hitch():
		# A receiver under the back with a ball on it.
		var h := v.hitch_offset
		g.block(Vector3(0.14, 0.12, absf(h.z) - v.body_size.z * 0.5 + 0.2), Vector3(h.x, h.y, (h.z + v.body_size.z * 0.5) * 0.5), DARK)
		g.prism(8, 0.07, 0.05, 0.1, Transform3D(Basis(), h + Vector3(0, 0.05, 0)), STEEL)
	match v.bed_kind:
		&"sides", &"rack":
			_walled_bed(v, g)
		&"stakes":
			_stake_bed(v, g)
		&"tub":
			_tub(v)
		&"deck":
			_deck(v, g)
		&"gate":
			_gate_bed(v, g)
	var gear: Variant = v.spec.get("rig", null)
	if gear is Dictionary and bool(gear.get("carrier", false)):
		_carrier(v, g, Hauler._vec(gear.get("head", [0, 2.5, 1])))
	if gear is Dictionary and bool(gear.get("mast", false)):
		_mast(v, g, Hauler._vec(gear.get("head", [0, 3, -1])))
	if gear is Dictionary and v.style == &"buggy":
		# A light winch on the nose: a drum across a bumper bar, and a fairlead.
		var h := Hauler._vec(gear.get("head", [0, 0, -1.7]))
		g.block(Vector3(v.body_size.x * 0.7, 0.12, 0.14), h + Vector3(0, -0.1, 0.12), STEEL)
		g.prism(8, 0.11, 0.11, 0.42, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), h + Vector3(0, 0.04, 0.12)), DARK)
		g.block(Vector3(0.16, 0.08, 0.06), h + Vector3(0, 0.02, -0.02), STEEL)
	v.add_child(g.instance("Body"))
	_wheels(v)

## A vehicle with a model of its own (see AssetLook): the hull, whatever moves
## on it (tailgate, tub, ramps, a trailer's leg), and the wheels. Built from
## the same row of vehicles.json as the colliders.
static func _look(v: Hauler) -> void:
	var id := String(v.vehicle_id)
	v.add_child(AssetLook.part(id, "Body", v.paint))
	var gate := AssetLook.part(id, "Tailgate", v.paint)
	if gate != null:
		gate.position = Vector3(0, v.bed_floor, v.bed_back + 0.12)
		v._tailgate_mesh = gate
		v.add_child(gate)
	var tub := AssetLook.part(id, "Tub", v.paint)
	if tub != null:
		v._tub_mesh = tub
		v.add_child(tub)
	v._stand_mesh = AssetLook.part(id, "Stand", v.paint)
	if v._stand_mesh != null:
		v.add_child(v._stand_mesh)
	if v.has_ramps():
		v.ramp_meshes.clear()
		for x in v.ramp_xs():
			var ramp := AssetLook.part(id, "Gate" if v.bed_kind == &"gate" else "Ramp", v.paint)
			v.add_child(ramp)
			v.ramp_meshes.append(ramp)
	if AssetLook.has_mark(id, "smoke"):
		v._smoke = _smoke(AssetLook.mark(id, "smoke"))
		v.add_child(v._smoke)
	var twins := AssetLook.parts(id).has("WheelRear")
	for offset in v.wheel_offsets:
		var o: Vector3 = offset
		# The back axles of a heavy truck carry two tyres a side.
		var wheel := AssetLook.part(id, "WheelRear" if twins and o.z > 0.0 else "Wheel", v.paint)
		wheel.position = Vector3(o.x + signf(o.x) * 0.12, o.y, o.z)
		wheel.rotation = wheel_turn(o)
		v.add_child(wheel)
		v._wheels.append(wheel)

## How a wheel mesh, which stands on its Y with its outer face up, is laid on
## its axle: the outer face outward, on whichever side it is.
static func wheel_turn(offset: Vector3) -> Vector3:
	return Vector3(0, 0, -PI * 0.5 if offset.x > 0.0 else PI * 0.5)

# --- Bodies ----------------------------------------------------------------

static func _truck(v: Hauler, g: Greeble) -> void:
	var size := v.body_size
	var paint := v.paint
	var top := size.y * 0.5
	g.block(size, Vector3.ZERO, paint)
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.1, 0.18, size.z - 0.4), Vector3(side * (size.x * 0.5 + 0.03), -top + 0.15, 0), DARK)
	# The cab: body, glass, roof, a light bar, door lines and mirrors.
	var cab_spec: Dictionary = v.spec.get("cab", {})
	var cab_size := Hauler._vec(cab_spec.get("size", [2.3, 0.95, 1.5]))
	var cab := Vector3(float(cab_spec.get("x", 0.0)), top + cab_size.y * 0.5, float(cab_spec.get("z", -1.55)))
	var hx := cab_size.x * 0.5
	var hz := cab_size.z * 0.5
	g.block(cab_size, cab, paint.darkened(0.08))
	g.block(Vector3(cab_size.x + 0.06, 0.1, cab_size.z + 0.06), cab + Vector3(0, cab_size.y * 0.5 + 0.02, 0), paint.darkened(0.25))
	g.block(Vector3(cab_size.x - 0.3, cab_size.y * 0.5, 0.06), cab + Vector3(0, cab_size.y * 0.22, -hz - 0.01), GLASS)
	g.block(Vector3(cab_size.x - 0.4, cab_size.y * 0.35, 0.06), cab + Vector3(0, cab_size.y * 0.25, hz + 0.01), GLASS)
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.06, cab_size.y * 0.45, cab_size.z * 0.7), cab + Vector3(side * (hx + 0.01), cab_size.y * 0.22, 0.02), GLASS)
		g.block(Vector3(0.05, cab_size.y * 0.9, 0.04), cab + Vector3(side * (hx + 0.01), -0.02, hz * 0.8), paint.darkened(0.35))
		g.block(Vector3(0.12, 0.05, 0.05), cab + Vector3(side * (hx + 0.01), -cab_size.y * 0.1, hz * 0.4), STEEL)
		g.block(Vector3(0.3, 0.05, 0.05), cab + Vector3(side * (hx + 0.14), cab_size.y * 0.2, -hz + 0.1), DARK)
		g.block(Vector3(0.06, 0.28, 0.18), cab + Vector3(side * (hx + 0.29), cab_size.y * 0.2, -hz + 0.1), DARK)
	var lights := maxi(2, int(cab_size.x / 0.5))
	for i in lights:
		var x := -hx + 0.3 + (cab_size.x - 0.6) * float(i) / float(lights - 1)
		g.box(Vector3(0.24, 0.1, 0.14), Transform3D(Basis(), cab + Vector3(x, cab_size.y * 0.5 + 0.12, -hz + 0.25)), AMBER, true)
	g.block(Vector3(cab_size.x - 0.4, 0.06, 0.2), cab + Vector3(0, cab_size.y * 0.5 + 0.07, -hz + 0.25), DARK)
	# Front: grille, bumper, headlights. Back: tail lights and a step.
	var nose := -size.z * 0.5
	g.vent(size.x * 0.5, size.y * 0.6, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.05, nose)), Color(0.35, 0.35, 0.37), 5)
	g.block(Vector3(size.x + 0.1, 0.22, 0.22), Vector3(0, -top + 0.07, nose - 0.08), STEEL)
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.32, 0.2, 0.08), Vector3(side * (size.x * 0.5 - 0.35), 0.1, nose - 0.03), HEADLIGHT, true)
		g.block(Vector3(0.24, 0.16, 0.06), Vector3(side * (size.x * 0.5 - 0.25), 0.05, -nose + 0.03), TAIL, true)
	g.block(Vector3(1.2, 0.08, 0.3), Vector3(0, -top + 0.05, -nose + 0.1), STEEL)
	# An exhaust stack behind the cab, and a fuel tank under the door.
	var stack := Vector3(hx - 0.2, top, cab.z + hz + 0.1)
	g.pipe(stack, stack + Vector3(0, cab_size.y + 0.9, 0), 0.08, STEEL.darkened(0.2), 6)
	g.prism(6, 0.1, 0.1, 0.2, Transform3D(Basis(Vector3.FORWARD, 0.4), stack + Vector3(0, cab_size.y + 0.9, 0)), DARK)
	v._smoke = _smoke(stack + Vector3(0, cab_size.y + 1.05, 0))
	v.add_child(v._smoke)
	g.pipe(Vector3(-size.x * 0.5 - 0.05, -top + 0.25, cab.z - 0.3), Vector3(-size.x * 0.5 - 0.05, -top + 0.25, cab.z + 0.4), 0.2, STEEL, 8)
	_mudguards(v, g)

static func _bike(v: Hauler, g: Greeble) -> void:
	var size := v.body_size
	var paint := v.paint
	var top := size.y * 0.5
	# A slim frame, the engine low in it, a tank and a long seat, forks out to
	# the front wheel and a swing arm to the back.
	g.block(Vector3(size.x * 0.5, size.y, size.z * 0.8), Vector3.ZERO, DARK)
	g.block(Vector3(0.3, 0.3, 0.4), Vector3(0, -0.02, 0.0), Color(0.3, 0.3, 0.32))
	g.block(Vector3(0.34, 0.24, 0.5), Vector3(0, top + 0.12, -0.28), paint)
	g.block(Vector3(0.26, 0.1, 0.75), Vector3(0, top + 0.2, 0.25), Color(0.12, 0.12, 0.13))
	g.block(Vector3(0.3, 0.06, 0.5), Vector3(0, top + 0.08, 0.7), paint.darkened(0.1))
	for side in [-1.0, 1.0]:
		g.pipe(Vector3(side * 0.09, top + 0.3, -0.55), Vector3(side * 0.09, -0.2, -0.72), 0.03, STEEL, 6)
		g.pipe(Vector3(side * 0.09, 0.0, 0.05), Vector3(side * 0.09, -0.2, 0.7), 0.035, DARK, 6)
	g.block(Vector3(0.22, 0.05, 0.36), Vector3(0, top + 0.02, -0.72), paint.darkened(0.1))
	g.pipe(Vector3(-0.36, top + 0.42, -0.5), Vector3(0.36, top + 0.42, -0.5), 0.025, STEEL, 6)
	g.block(Vector3(0.14, 0.1, 0.05), Vector3(0, top + 0.3, -0.62), HEADLIGHT, true)
	g.block(Vector3(0.12, 0.05, 0.04), Vector3(0, top + 0.12, 0.96), TAIL, true)
	g.pipe(Vector3(0.12, -0.05, 0.2), Vector3(0.14, 0.12, 0.7), 0.04, STEEL, 6)

static func _quad(v: Hauler, g: Greeble) -> void:
	var size := v.body_size
	var paint := v.paint
	var top := size.y * 0.5
	# A frame, a fuel tank you straddle, a seat and handlebars.
	g.block(Vector3(size.x * 0.6, size.y, size.z), Vector3.ZERO, DARK)
	g.block(Vector3(size.x * 0.75, 0.3, 0.8), Vector3(0, top + 0.15, -0.45), paint)
	g.block(Vector3(size.x * 0.55, 0.16, 0.9), Vector3(0, top + 0.12, 0.15), Color(0.12, 0.12, 0.13))
	g.pipe(Vector3(0, top + 0.3, -0.7), Vector3(0, top + 0.6, -0.8), 0.04, DARK, 6)
	g.pipe(Vector3(-0.42, top + 0.62, -0.8), Vector3(0.42, top + 0.62, -0.8), 0.03, STEEL, 6)
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.1, 0.06, 0.06), Vector3(side * 0.46, top + 0.62, -0.8), DARK)
		# Big plastic fenders over every wheel.
		for z in [-0.72, 0.72]:
			g.block(Vector3(0.4, 0.08, 0.8), Vector3(side * 0.55, top + 0.12, z), paint.darkened(0.1))
			g.block(Vector3(0.4, 0.2, 0.08), Vector3(side * 0.55, top + 0.02, z - 0.4 * signf(z)), paint.darkened(0.1))
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.16, 0.1, 0.06), Vector3(side * 0.18, top + 0.15, -0.87), HEADLIGHT, true)
	g.block(Vector3(0.3, 0.08, 0.04), Vector3(0, top + 0.05, size.z * 0.5 + 0.02), TAIL, true)
	g.block(Vector3(size.x * 0.9, 0.08, 0.1), Vector3(0, -top + 0.1, -size.z * 0.5 - 0.05), STEEL)

static func _buggy(v: Hauler, g: Greeble) -> void:
	var size := v.body_size
	var paint := v.paint
	var top := size.y * 0.5
	# Floor pan, a wedge nose, an engine at the back and two bucket seats.
	g.block(size, Vector3.ZERO, DARK)
	g.wedge(Vector3(size.x * 0.8, 0.35, 0.9), Transform3D(Basis(Vector3.UP, PI), Vector3(0, top, -size.z * 0.5 + 0.45)), paint)
	g.block(Vector3(size.x * 0.7, 0.5, 0.9), Vector3(0, top + 0.25, size.z * 0.5 - 0.5), Color(0.3, 0.3, 0.32))
	g.vent(size.x * 0.5, 0.3, Transform3D(Basis(), Vector3(0, top + 0.3, size.z * 0.5 - 0.04)), DARK, 4)
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.5, 0.5, 0.12), Vector3(side * 0.35, top + 0.35, 0.45), Color(0.12, 0.12, 0.13))
		g.block(Vector3(0.5, 0.1, 0.5), Vector3(side * 0.35, top + 0.1, 0.2), Color(0.12, 0.12, 0.13))
		g.block(Vector3(0.14, 0.1, 0.06), Vector3(side * 0.5, top + 0.12, -size.z * 0.5 + 0.02), HEADLIGHT, true)
		g.block(Vector3(0.16, 0.1, 0.05), Vector3(side * 0.6, top + 0.2, size.z * 0.5 + 0.02), TAIL, true)
	# Roll cage: four uprights, hoops over the top, and a light bar.
	var cage := 1.15
	var front := -0.55
	var back := 0.75
	var hw := size.x * 0.45
	var c := paint.lightened(0.1)
	for x in [-hw, hw]:
		g.pipe(Vector3(x, top, front - 0.2), Vector3(x * 0.85, top + cage, front + 0.1), 0.05, c, 6)
		g.pipe(Vector3(x, top, back), Vector3(x * 0.85, top + cage, back), 0.05, c, 6)
		g.pipe(Vector3(x * 0.85, top + cage, front + 0.1), Vector3(x * 0.85, top + cage, back), 0.05, c, 6)
	# The hoops a hair thinner than the uprights, so where they meet the two
	# never share a face.
	g.pipe(Vector3(-hw * 0.85, top + cage, front + 0.1), Vector3(hw * 0.85, top + cage, front + 0.1), 0.046, c, 6)
	g.pipe(Vector3(-hw * 0.85, top + cage, back), Vector3(hw * 0.85, top + cage, back), 0.046, c, 6)
	g.pipe(Vector3(-hw * 0.85, top + cage, back), Vector3(hw * 0.85, top + 0.2, back), 0.04, c, 6)
	for i in 4:
		g.box(Vector3(0.2, 0.1, 0.1), Transform3D(Basis(), Vector3(-0.45 + float(i) * 0.3, top + cage + 0.08, front + 0.1)), AMBER, true)
	# Spare wheel on the engine cover.
	g.prism(10, v.wheel_radius * 0.8, v.wheel_radius * 0.8, 0.22, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, top + 0.5, size.z * 0.5 - 0.1)), Color(0.10, 0.10, 0.11))
	_mudguards(v, g)

## A trailer: a chassis with side rails, an A-frame drawbar out to the
## coupling, mudguards, tail lights and reflectors. Its leg is its own part,
## so it can fold away when the trailer is hitched.
## Diesel smoke out of the stack: black puffs that swell, drift up and thin
## out. Hauler turns it up with the throttle.
static func _smoke(at: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.position = at
	p.amount = 24
	p.lifetime = 1.6
	p.local_coords = false
	p.emitting = false
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _puff()
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 0.6, 0)
	p.damping_min = 0.6
	p.damping_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 3.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.05, 0.05, 0.05, 0.85))
	ramp.set_color(1, Color(0.25, 0.25, 0.25, 0.0))
	p.color_ramp = ramp
	return p

## A soft round puff, so smoke has no corners.
static func _puff() -> Texture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = fade
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

static func _trailer(v: Hauler, g: Greeble) -> void:
	var size := v.body_size
	var paint := v.paint
	var top := size.y * 0.5
	g.block(size, Vector3.ZERO, paint.darkened(0.1))
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.12, 0.2, size.z), Vector3(side * (size.x * 0.5 - 0.06), -top + 0.08, 0), DARK)
		g.block(Vector3(0.16, 0.1, 0.05), Vector3(side * (size.x * 0.5 - 0.15), 0.0, size.z * 0.5 + 0.02), TAIL, true)
		g.block(Vector3(0.1, 0.1, 0.04), Vector3(side * (size.x * 0.5 + 0.01), 0.0, -size.z * 0.5 + 0.3), AMBER, true)
	# The A-frame: from the front corners in to the coupling.
	var t := v.tongue_offset
	for side in [-1.0, 1.0]:
		var from := Vector3(side * (size.x * 0.5 - 0.2), t.y, -size.z * 0.5 + 0.1)
		g.pipe(from, t + Vector3(side * 0.08, 0, 0.25), 0.07, DARK, 6)
	g.block(Vector3(0.22, 0.16, 0.5), t + Vector3(0, 0, 0.2), DARK)
	g.prism(8, 0.1, 0.1, 0.12, Transform3D(Basis(), t + Vector3(0, -0.05, 0)), STEEL)
	_mudguards(v, g)
	# The leg, on its own so it can fold away.
	var leg := Greeble.new()
	leg.layer_step = LAYER
	var ride := v.wheel_radius - v._lowest_wheel_y() + Hauler.SAG
	var height := ride + t.y
	leg.block(Vector3(0.12, height, 0.12), Vector3(0, t.y - height * 0.5, t.z + 0.4), STEEL.darkened(0.2))
	leg.block(Vector3(0.3, 0.05, 0.3), Vector3(0, t.y - height + 0.025, t.z + 0.4), DARK)
	leg.block(Vector3(0.08, 0.2, 0.08), Vector3(0.1, t.y + 0.05, t.z + 0.4), DARK)
	var mi := leg.instance("Stand")
	v.add_child(mi)
	v._stand_mesh = mi

static func _mudguards(v: Hauler, g: Greeble) -> void:
	for offset in v.wheel_offsets:
		var o: Vector3 = offset
		var x: float = o.x + signf(o.x) * 0.12
		g.box(Vector3(v.wheel_width + 0.16, 0.08, v.wheel_radius * 2.3), Transform3D(Basis(), Vector3(x, o.y + v.wheel_radius + 0.12, o.z)), DARK)

# --- Beds ------------------------------------------------------------------

## Boards, slatted sides on stake posts (or a light rail frame on a rack), a
## headboard with a cab guard, and a tailgate on hinges.
static func _walled_bed(v: Hauler, g: Greeble) -> void:
	var rack := v.bed_kind == &"rack"
	var paint := v.paint
	var t := 0.12 if rack else 0.3
	var boards := maxi(2, int(v.bed_length / 0.5))
	for i in boards:
		var z := v.bed_front + (float(i) + 0.5) * v.bed_length / float(boards)
		g.block(Vector3(v.bed_half_width * 2.0, 0.05, v.bed_length / float(boards) - 0.04), Vector3(0, v.bed_floor + 0.025, z), DARK if rack else WOOD)
	var wall_mid := v.bed_floor + v.wall_height * 0.5
	for side in [-1.0, 1.0]:
		var x: float = side * (v.bed_half_width + t * 0.5)
		if rack:
			g.pipe(Vector3(x, v.bed_floor + v.wall_height, v.bed_front), Vector3(x, v.bed_floor + v.wall_height, v.bed_back), 0.03, STEEL, 6)
			for z in [v.bed_front, v.bed_mid_z, v.bed_back]:
				g.pipe(Vector3(x, v.bed_floor, z), Vector3(x, v.bed_floor + v.wall_height, z), 0.025, STEEL, 6)
			continue
		var slats := maxi(1, int(v.wall_height / 0.34))
		for k in slats:
			var y := v.bed_floor + 0.2 + float(k) * (v.wall_height - 0.2) / float(maxi(1, slats))
			g.block(Vector3(t, 0.26, v.bed_length + 0.1), Vector3(x, minf(y, v.bed_floor + v.wall_height - 0.13), v.bed_mid_z), paint.darkened(0.15))
		var posts := maxi(2, int(v.bed_length / 0.8) + 1)
		for k in posts:
			var z := v.bed_front + float(k) * v.bed_length / float(posts - 1)
			g.block(Vector3(t + 0.06, v.wall_height + 0.06, 0.12), Vector3(x, wall_mid + 0.03, z), DARK)
		g.block(Vector3(t + 0.08, 0.08, v.bed_length + 0.3), Vector3(x, v.bed_floor + v.wall_height + 0.02, v.bed_mid_z), STEEL)
		g.rivets(Vector3(x + side * (t * 0.5 + 0.01), v.bed_floor + v.wall_height - 0.12, v.bed_front + 0.2),
			Vector3(x + side * (t * 0.5 + 0.01), v.bed_floor + v.wall_height - 0.12, v.bed_back - 0.2), maxi(3, int(v.bed_length * 3.3)), STEEL, 0.04)
	# Headboard: a solid lower panel, and a steel grille above if it stands
	# taller than the sides.
	var head_z := v.bed_front - 0.12
	var across := v.bed_half_width * 2.0 + t * 2.0
	var solid := minf(v.wall_height, v.headboard_height)
	g.block(Vector3(across, solid, 0.24), Vector3(0, v.bed_floor + solid * 0.5, head_z), DARK if rack else paint.darkened(0.2))
	if v.headboard_height > v.wall_height + 0.05:
		var top := v.bed_floor + v.headboard_height
		g.block(Vector3(across, 0.1, 0.26), Vector3(0, top - 0.05, head_z), STEEL)
		var bars := maxi(3, int(across / 0.4))
		for k in bars:
			var x := -v.bed_half_width + float(k) * v.bed_half_width * 2.0 / float(bars - 1)
			g.block(Vector3(0.05, v.headboard_height - v.wall_height, 0.05), Vector3(x, v.bed_floor + (v.wall_height + v.headboard_height) * 0.5, head_z), STEEL.darkened(0.1))
		for sx in [-1.0, 1.0]:
			g.block(Vector3(0.14, v.headboard_height, 0.26), Vector3(sx * (v.bed_half_width + t - 0.07), v.bed_floor + v.headboard_height * 0.5, head_z), DARK)

	# The tailgate, hinged along its bottom edge.
	var gate := Greeble.new()
	gate.layer_step = LAYER
	gate.layer_base = LAYER * 0.5
	gate.block(Vector3(across, v.wall_height, 0.24 if not rack else 0.08), Vector3(0, v.wall_height * 0.5, 0), DARK if rack else paint.darkened(0.15))
	if not rack:
		gate.block(Vector3(across + 0.04, 0.08, 0.28), Vector3(0, v.wall_height - 0.04, 0), STEEL)
		for sx in [-1.0, 1.0]:
			gate.block(Vector3(0.1, 0.16, 0.06), Vector3(sx * (across * 0.5 - 0.3), v.wall_height * 0.6, 0.15), DARK)
			gate.block(Vector3(0.2, 0.14, 0.14), Vector3(sx * (across * 0.5 - 0.3), 0.07, 0.0), DARK)
	v._tailgate_mesh = gate.instance("Tailgate")
	v._tailgate_mesh.position = Vector3(0, v.bed_floor, v.bed_back + 0.12)
	v.add_child(v._tailgate_mesh)

## An open steel utility bed: a timber floor in a channel frame, sides of
## square tube - a top rail and a bottom rail with spindles between - and a
## mesh gate across the back on its own node, that folds down into a ramp.
static func _gate_bed(v: Hauler, g: Greeble) -> void:
	var frame := v.paint
	var rail := 0.06
	var boards := maxi(2, int(v.bed_length / 0.4))
	for i in boards:
		var z := v.bed_front + (float(i) + 0.5) * v.bed_length / float(boards)
		g.block(Vector3(v.bed_half_width * 2.0, 0.05, v.bed_length / float(boards) - 0.03), Vector3(0, v.bed_floor + 0.025, z), WOOD)
	var top := v.bed_floor + v.wall_height
	for side in [-1.0, 1.0]:
		var x: float = side * (v.bed_half_width + rail * 0.5)
		# The channel the floor sits in, then the rails and the spindles.
		g.block(Vector3(0.1, 0.16, v.bed_length + 0.1), Vector3(side * (v.bed_half_width + 0.05), v.bed_floor - 0.04, v.bed_mid_z), frame.darkened(0.2))
		g.block(Vector3(rail, rail, v.bed_length + 0.08), Vector3(x, top - rail * 0.5, v.bed_mid_z), frame)
		g.block(Vector3(rail, rail, v.bed_length), Vector3(x, v.bed_floor + 0.1, v.bed_mid_z), frame)
		if v.wall_height > 0.5:
			g.block(Vector3(rail * 0.8, rail * 0.8, v.bed_length), Vector3(x, v.bed_floor + v.wall_height * 0.55, v.bed_mid_z), frame)
		var spindles := maxi(3, int(v.bed_length / 0.3))
		for k in spindles + 1:
			var z := v.bed_front + float(k) * v.bed_length / float(spindles)
			g.block(Vector3(0.03, v.wall_height - 0.1, 0.03), Vector3(x, v.bed_floor + v.wall_height * 0.5 + 0.05, z), frame.lightened(0.05))
		for z in [v.bed_front, v.bed_back]:
			g.block(Vector3(rail + 0.02, v.wall_height + 0.06, rail + 0.02), Vector3(x, v.bed_floor + v.wall_height * 0.5, z), frame.darkened(0.1))
	# The front: the same rails across, over the A-frame.
	var across := v.bed_half_width * 2.0 + rail * 2.0
	var head_z := v.bed_front - 0.05
	g.block(Vector3(across, rail, rail), Vector3(0, v.bed_floor + v.headboard_height - rail * 0.5, head_z), frame)
	g.block(Vector3(across, rail, rail), Vector3(0, v.bed_floor + 0.1, head_z), frame)
	var bars := maxi(3, int(across / 0.3))
	for k in bars + 1:
		var x := -across * 0.5 + across * float(k) / float(bars)
		g.block(Vector3(0.03, v.headboard_height - 0.1, 0.03), Vector3(x, v.bed_floor + v.headboard_height * 0.5 + 0.05, head_z), frame.lightened(0.05))
	# The gate: a tube frame with expanded mesh in it, hinged at the floor.
	v.ramp_meshes.clear()
	var gate := Greeble.new()
	gate.layer_step = LAYER
	var w := v.ramp_width()
	var l := v.ramp_length()
	for sx in [-1.0, 1.0]:
		gate.block(Vector3(0.06, 0.06, l), Vector3(sx * (w * 0.5 - 0.03), 0.03, l * 0.5), frame)
	gate.block(Vector3(w, 0.06, 0.06), Vector3(0, 0.03, 0.03), frame)
	gate.block(Vector3(w, 0.06, 0.06), Vector3(0, 0.03, l - 0.03), frame)
	var mesh := MESH
	var cells := maxi(3, int(w / 0.12))
	for k in cells:
		var x := -w * 0.5 + 0.06 + (w - 0.12) * (float(k) + 0.5) / float(cells)
		gate.block(Vector3(0.015, 0.02, l - 0.1), Vector3(x, 0.03, l * 0.5), mesh)
	var rows := maxi(3, int(l / 0.12))
	for k in rows:
		var z := 0.06 + (l - 0.12) * (float(k) + 0.5) / float(rows)
		gate.block(Vector3(w - 0.1, 0.02, 0.015), Vector3(0, 0.035, z), mesh)
	# Spring-assist handles on the top corners.
	for sx in [-1.0, 1.0]:
		gate.block(Vector3(0.05, 0.1, 0.05), Vector3(sx * (w * 0.5 - 0.12), 0.08, l - 0.1), DARK)
	var mi := gate.instance("Gate")
	v.add_child(mi)
	v.ramp_meshes.append(mi)

## A low-loader's deck: timber boards on steel, a kerb each side, a
## headboard, and the two ramps, each its own node so it can fold.
static func _deck(v: Hauler, g: Greeble) -> void:
	var boards := maxi(2, int(v.bed_length / 0.5))
	for i in boards:
		var z := v.bed_front + (float(i) + 0.5) * v.bed_length / float(boards)
		g.block(Vector3(v.bed_half_width * 2.0, 0.05, v.bed_length / float(boards) - 0.04), Vector3(0, v.bed_floor + 0.025, z), WOOD)
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.14, v.wall_height, v.bed_length), Vector3(side * (v.bed_half_width + 0.07), v.bed_floor + v.wall_height * 0.5, v.bed_mid_z), AMBER)
	var across := v.bed_half_width * 2.0 + 0.28
	g.block(Vector3(across, v.headboard_height, 0.3), Vector3(0, v.bed_floor + v.headboard_height * 0.5, v.bed_front - 0.15), v.paint.darkened(0.2))
	g.block(Vector3(across + 0.04, 0.08, 0.34), Vector3(0, v.bed_floor + v.headboard_height - 0.04, v.bed_front - 0.15), STEEL)
	v.ramp_meshes.clear()
	for x in v.ramp_xs():
		var ramp := Greeble.new()
		ramp.layer_step = LAYER
		ramp.block(Vector3(Hauler.RAMP_WIDTH, 0.12, Hauler.RAMP_LENGTH), Vector3(0, 0, Hauler.RAMP_LENGTH * 0.5), STEEL.darkened(0.15))
		var rungs := int(Hauler.RAMP_LENGTH / 0.3)
		for k in rungs:
			ramp.block(Vector3(Hauler.RAMP_WIDTH - 0.08, 0.04, 0.06), Vector3(0, 0.08, 0.15 + float(k) * 0.3), STEEL)
		for sx in [-1.0, 1.0]:
			ramp.block(Vector3(0.06, 0.16, Hauler.RAMP_LENGTH), Vector3(sx * (Hauler.RAMP_WIDTH * 0.5 - 0.03), 0.02, Hauler.RAMP_LENGTH * 0.5), DARK)
		var mi := ramp.instance("Ramp")
		mi.position = Vector3(x, v.bed_floor, v.bed_back)
		v.add_child(mi)
		v.ramp_meshes.append(mi)

## Bolsters across the deck and tall steel stakes, with a big cab guard - a
## bed for whole trunks, open at the back.
static func _stake_bed(v: Hauler, g: Greeble) -> void:
	var top := v.bed_floor + v.wall_height
	g.block(Vector3(v.bed_half_width * 2.0, 0.04, v.bed_length), Vector3(0, v.bed_floor + 0.02, v.bed_mid_z), DARK)
	for z in v.stake_positions():
		g.block(Vector3(v.bed_half_width * 2.0 + 0.4, 0.16, 0.22), Vector3(0, v.bed_floor + 0.08, z), STEEL.darkened(0.25))
		for side in [-1.0, 1.0]:
			var x: float = side * (v.bed_half_width + 0.09)
			g.block(Vector3(0.18, v.wall_height, 0.18), Vector3(x, v.bed_floor + v.wall_height * 0.5, z), DARK)
			g.block(Vector3(0.2, 0.2, 0.2), Vector3(x, top - 0.1, z), v.paint)
	var head_z := v.bed_front - 0.15
	var across := v.bed_half_width * 2.0 + 0.5
	g.frame(Vector3(across, v.headboard_height, 0.3), Transform3D(Basis(), Vector3(0, v.bed_floor + v.headboard_height * 0.5, head_z)), 0.14, DARK)
	var bars := 8
	for k in bars:
		var x := -across * 0.5 + 0.2 + (across - 0.4) * float(k) / float(bars - 1)
		g.block(Vector3(0.06, v.headboard_height - 0.2, 0.06), Vector3(x, v.bed_floor + v.headboard_height * 0.5, head_z), STEEL)
	g.block(Vector3(across, 0.1, 0.32), Vector3(0, v.bed_floor + v.headboard_height * 0.55, head_z), v.paint)
	# Chain boxes along the chassis.
	for side in [-1.0, 1.0]:
		g.block(Vector3(0.25, 0.3, 0.8), Vector3(side * (v.body_size.x * 0.5 + 0.1), 0.0, v.bed_mid_z), DARK)

## The dump tub: its own node, so it swings up on its hinge with the colliders.
static func _tub(v: Hauler) -> void:
	var g := Greeble.new()
	g.layer_step = LAYER
	g.layer_base = LAYER * 0.5
	var paint := v.paint
	var across := v.bed_half_width * 2.0 + 0.4
	var run := v.bed_length + 0.3
	var mid := v.bed_mid_z
	g.block(Vector3(across, 0.15, run), Vector3(0, v.bed_floor - 0.075, mid), paint.darkened(0.3))
	for side in [-1.0, 1.0]:
		var x: float = side * (v.bed_half_width + 0.1)
		g.block(Vector3(0.2, v.wall_height, run), Vector3(x, v.bed_floor + v.wall_height * 0.5, mid), paint)
		# Ribs down the outside of the tub.
		for k in 5:
			var z := v.bed_front + 0.2 + (v.bed_length - 0.4) * float(k) / 4.0
			g.block(Vector3(0.1, v.wall_height, 0.14), Vector3(x + side * 0.14, v.bed_floor + v.wall_height * 0.5, z), paint.darkened(0.2))
		g.block(Vector3(0.28, 0.12, run + 0.1), Vector3(x + side * 0.05, v.bed_floor + v.wall_height, mid), paint.darkened(0.2))
	var head_z := v.bed_front - 0.12
	g.block(Vector3(across, v.headboard_height, 0.24), Vector3(0, v.bed_floor + v.headboard_height * 0.5, head_z), paint)
	# The cab protector: a canopy reaching forward over the cab roof.
	g.block(Vector3(across, 0.1, 1.3), Vector3(0, v.bed_floor + v.headboard_height, head_z - 0.55), paint.darkened(0.15))
	g.block(Vector3(across, v.wall_height, 0.2), Vector3(0, v.bed_floor + v.wall_height * 0.5, v.bed_back + 0.1), paint.darkened(0.1))
	g.block(Vector3(across + 0.04, 0.1, 0.24), Vector3(0, v.bed_floor + v.wall_height, v.bed_back + 0.1), STEEL)
	v._tub_mesh = g.instance("Tub")
	v.add_child(v._tub_mesh)

## The crane truck's mast: a pedestal behind the cab and a column. The boom
## itself is the working one (see VehicleRig), folded back over the bed.
static func _mast(v: Hauler, g: Greeble, head: Vector3) -> void:
	var base := Vector3(0, v.body_size.y * 0.5, head.z)
	g.prism(8, 0.55, 0.5, 0.35, Transform3D(Basis(), base), STEEL.darkened(0.3))
	g.block(Vector3(0.6, head.y - base.y, 0.6), base + Vector3(0, (head.y - base.y) * 0.5 + 0.35, 0), Color(0.95, 0.78, 0.15))
	g.block(Vector3(0.5, 0.5, 0.5), head + Vector3(0, 0.2, 0), DARK)
	for side in [-1.0, 1.0]:
		# Outriggers folded against the chassis.
		g.block(Vector3(0.3, 0.3, 0.9), Vector3(side * (v.body_size.x * 0.5 + 0.15), 0.0, head.z), DARK)
		g.block(Vector3(0.3, 0.06, 0.3), Vector3(side * (v.body_size.x * 0.5 + 0.15), -0.35, head.z + 0.3), STEEL)

## A mobile crane's carrier: the deck the house turns on, walkways and
## toolboxes down each side, outrigger boxes front and back, and the boom rest
## on the nose that the boom lies in on the road.
static func _carrier(v: Hauler, g: Greeble, head: Vector3) -> void:
	var size := v.body_size
	var top := size.y * 0.5
	var yellow := v.paint
	var cab_spec: Dictionary = v.spec.get("cab", {})
	var cab_x := float(cab_spec.get("x", 0.0))
	var cab_size := Hauler._vec(cab_spec.get("size", [1.4, 1.4, 1.8]))
	# Walkway plates along the top, with a diamond-plate shade.
	g.block(Vector3(size.x - 0.1, 0.06, size.z - 2.4), Vector3(0, top + 0.03, 0.9), STEEL.darkened(0.15))
	# Engine cover beside the cab, where the other half of a full cab would be.
	var nose_z := float(cab_spec.get("z", -4.0))
	g.block(Vector3(size.x - cab_size.x - 0.2, 0.9, cab_size.z), Vector3(cab_x + cab_size.x * 0.5 + (size.x - cab_size.x - 0.2) * 0.5 + 0.05, top + 0.45, nose_z), yellow.darkened(0.12))
	g.vent(0.9, 0.5, Transform3D(Basis(Vector3.UP, PI), Vector3(cab_x + cab_size.x * 0.5 + 0.6, top + 0.45, nose_z - cab_size.z * 0.5 - 0.01)), DARK, 5)
	# The boom rest: a cradle on a post, just behind the cab.
	var rest_z := nose_z + cab_size.z * 0.5 + 0.5
	g.block(Vector3(0.25, head.y - top - 0.55, 0.25), Vector3(0, top + (head.y - top - 0.55) * 0.5, rest_z), DARK)
	g.block(Vector3(0.95, 0.12, 0.35), Vector3(0, head.y - 0.5, rest_z), STEEL)
	for sx in [-1.0, 1.0]:
		g.block(Vector3(0.1, 0.35, 0.35), Vector3(sx * 0.45, head.y - 0.3, rest_z), STEEL)
		# Toolboxes and steps down the sides, between the axle groups.
		g.block(Vector3(0.35, 0.55, 2.2), Vector3(sx * (size.x * 0.5 + 0.12), -0.05, -0.55), yellow.darkened(0.2))
		for k in 3:
			g.block(Vector3(0.38, 0.03, 0.5), Vector3(sx * (size.x * 0.5 + 0.12), 0.24 + float(k) * 0.0, -1.3 + float(k) * 0.75), DARK)
		# Outrigger boxes, beams stowed in them.
		for z in [-size.z * 0.5 + 1.0, size.z * 0.5 - 0.35]:
			g.block(Vector3(0.28, 0.4, 0.55), Vector3(sx * (size.x * 0.5 + 0.1), -0.2, z), DARK)
			g.block(Vector3(0.4, 0.12, 0.4), Vector3(sx * (size.x * 0.5 + 0.15), -0.45, z), STEEL)
	# Hazard stripes across the back.
	g.stripes(size.x - 0.3, 0.2, Transform3D(Basis(), Vector3(0, -0.1, size.z * 0.5 + 0.01)))

# --- Wheels ----------------------------------------------------------------

static func _wheels(v: Hauler) -> void:
	var mesh := wheel_mesh(v.wheel_radius, v.wheel_width)
	for offset in v.wheel_offsets:
		var o: Vector3 = offset
		var wheel := MeshInstance3D.new()
		wheel.mesh = mesh
		wheel.position = Vector3(o.x + signf(o.x) * 0.12, o.y, o.z)
		# The wheel mesh stands on Y; a wheel spins about X.
		wheel.rotation = Vector3(0, 0, PI * 0.5)
		v.add_child(wheel)
		v._wheels.append(wheel)

## A tyre with a tread, a rim and lug nuts, so you can see it turn.
static func wheel_mesh(radius: float, width: float) -> ArrayMesh:
	var g := Greeble.new()
	g.layer_step = LAYER
	var half := width * 0.5
	var base := Transform3D(Basis(), Vector3(0, -half, 0))
	g.prism(12, radius, radius, width, base, Color(0.10, 0.10, 0.11))
	for i in 12:
		var a := TAU * (float(i) + 0.5) / 12.0
		g.box(Vector3(0.1, width * 0.9, 0.06), Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * (radius + 0.01)), Color(0.07, 0.07, 0.08))
	for s in [-1.0, 1.0]:
		g.prism(8, radius * 0.5, radius * 0.45, 0.04, Transform3D(Basis(), Vector3(0, s * half, 0)).rotated_local(Vector3.RIGHT, 0.0 if s > 0 else PI), Color(0.72, 0.72, 0.75))
		for k in 5:
			var a := TAU * float(k) / 5.0
			g.block(Vector3(0.05, 0.05, 0.05), Vector3(cos(a) * radius * 0.3, s * (half + 0.05), sin(a) * radius * 0.3), Color(0.35, 0.35, 0.37))
	return g.commit()
