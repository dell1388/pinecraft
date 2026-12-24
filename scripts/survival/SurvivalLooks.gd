class_name SurvivalLooks
extends RefCounted

## Stand-in shapes for the survival things, one function each, for the art to
## replace.

const THINGS: Array[StringName] = [&"sun_gear", &"warm_gear", &"canteen", &"dune_tires", &"cooling", &"snow_chains",
	&"apple", &"sandwich", &"stew", &"feast", &"water", &"coffee", &"melon"]

static func draws(id: StringName) -> bool:
	return THINGS.has(id)

static func draw(g: Greeble, id: StringName) -> void:
	match id:
		&"sun_gear": _look_sun_hat(g)
		&"warm_gear": _look_jacket(g)
		&"canteen": _look_canteen(g)
		&"dune_tires": _look_dune_tires(g)
		&"cooling": _look_radiator(g)
		&"snow_chains": _look_snow_chains(g)
		&"apple": _look_apples(g)
		&"sandwich": _look_sandwich(g)
		&"stew": _look_pot(g)
		&"feast": _look_feast(g)
		&"water": _look_bottle(g)
		&"coffee": _look_mug(g)
		&"melon": _look_melon(g)

static func _up(at: Vector3) -> Transform3D:
	return Transform3D(Basis(), at)

static func _side(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.FORWARD, PI * 0.5), at)

static func _look_sun_hat(g: Greeble) -> void:
	g.prism(12, 0.5, 0.48, 0.05, _up(Vector3.ZERO), Color(0.86, 0.72, 0.42))
	g.prism(10, 0.24, 0.19, 0.26, _up(Vector3(0, 0.05, 0)), Color(0.86, 0.72, 0.42))

static func _look_jacket(g: Greeble) -> void:
	g.block(Vector3(0.6, 0.75, 0.3), Vector3(0, 0.38, 0), Color(0.62, 0.20, 0.16))
	g.block(Vector3(0.36, 0.16, 0.34), Vector3(0, 0.8, 0), Color(0.62, 0.20, 0.16))
	for x in [-0.4, 0.4]:
		g.block(Vector3(0.18, 0.62, 0.24), Vector3(x, 0.42, 0), Color(0.62, 0.20, 0.16))

static func _look_canteen(g: Greeble) -> void:
	g.prism(12, 0.32, 0.32, 0.18, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.34, -0.09)), Color(0.42, 0.46, 0.30))
	g.prism(8, 0.08, 0.08, 0.16, _up(Vector3(0, 0.64, 0)), Color(0.42, 0.46, 0.30))

static func _look_dune_tires(g: Greeble) -> void:
	# Fat, with paddles across the tread.
	g.prism(14, 0.42, 0.42, 0.5, _side(Vector3(-0.25, 0.46, 0)), Color(0.16, 0.15, 0.14))
	for i in 10:
		var turn := Basis(Vector3.RIGHT, TAU * float(i) / 10.0)
		g.box(Vector3(0.52, 0.08, 0.06), Transform3D(turn, Vector3(0, 0.46, 0) + turn * Vector3(0, 0.44, 0)), Color(0.16, 0.15, 0.14))

static func _look_radiator(g: Greeble) -> void:
	g.frame(Vector3(0.8, 0.75, 0.16), _up(Vector3(0, 0.4, 0)), 0.07, Color(0.62, 0.64, 0.66))
	for i in 7:
		g.block(Vector3(0.03, 0.62, 0.1), Vector3(-0.27 + 0.09 * i, 0.4, 0), Color(0.62, 0.64, 0.66))

static func _look_snow_chains(g: Greeble) -> void:
	for i in 12:
		var turn := Basis(Vector3.RIGHT, TAU * float(i) / 12.0)
		for x in [-0.16, 0.16]:
			g.box(Vector3(0.05, 0.05, 0.2), Transform3D(turn, Vector3(x, 0.44, 0) + turn * Vector3(0, 0.4, 0)), Color(0.70, 0.71, 0.74))
		g.box(Vector3(0.32, 0.05, 0.04), Transform3D(turn, Vector3(0, 0.44, 0) + turn * Vector3(0, 0.41, 0)), Color(0.70, 0.71, 0.74))

static func _look_melon(g: Greeble) -> void:
	g.dodecahedron(0.34, _up(Vector3(0, 0.34, 0)), Color(0.20, 0.42, 0.18))
	g.prism(12, 0.30, 0.30, 0.07, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(0.1, 0.30, 0.38)), Color(0.88, 0.26, 0.26))

static func _look_apples(g: Greeble) -> void:
	for at in [Vector3(-0.2, 0.18, 0), Vector3(0.2, 0.18, 0.05), Vector3(0, 0.18, -0.3), Vector3(0, 0.46, -0.08)]:
		g.dodecahedron(0.19, _up(at), Color(0.78, 0.16, 0.12))

static func _look_sandwich(g: Greeble) -> void:
	for y in [0.06, 0.28]:
		g.block(Vector3(0.6, 0.12, 0.5), Vector3(0, y, 0), Color(0.80, 0.58, 0.32))
	g.block(Vector3(0.66, 0.06, 0.56), Vector3(0, 0.17, 0), Color(0.38, 0.60, 0.22))

static func _look_pot(g: Greeble) -> void:
	g.prism(12, 0.3, 0.36, 0.4, _up(Vector3.ZERO), Color(0.24, 0.24, 0.26))
	g.prism(12, 0.32, 0.32, 0.03, _up(Vector3(0, 0.38, 0)), Color(0.62, 0.32, 0.12))
	for x in [-0.4, 0.4]:
		g.block(Vector3(0.12, 0.05, 0.16), Vector3(x, 0.3, 0), Color(0.24, 0.24, 0.26))

static func _look_feast(g: Greeble) -> void:
	g.prism(14, 0.5, 0.55, 0.05, _up(Vector3.ZERO), Color(0.88, 0.86, 0.80))
	g.dodecahedron(0.26, _up(Vector3(-0.12, 0.26, 0)), Color(0.66, 0.36, 0.16))
	g.pipe(Vector3(0.05, 0.25, 0), Vector3(0.42, 0.34, 0.1), 0.05, Color(0.66, 0.36, 0.16))

static func _look_bottle(g: Greeble) -> void:
	g.prism(10, 0.16, 0.16, 0.5, _up(Vector3.ZERO), Color(0.42, 0.70, 0.88))
	g.prism(10, 0.16, 0.06, 0.14, _up(Vector3(0, 0.5, 0)), Color(0.42, 0.70, 0.88))
	g.prism(8, 0.07, 0.07, 0.08, _up(Vector3(0, 0.64, 0)), Color(0.6, 0.6, 0.6))

static func _look_mug(g: Greeble) -> void:
	g.prism(12, 0.22, 0.24, 0.44, _up(Vector3.ZERO), Color(0.86, 0.80, 0.68))
	g.frame(Vector3(0.2, 0.28, 0.06), _up(Vector3(0.32, 0.22, 0)), 0.05, Color(0.86, 0.80, 0.68))

# --- The cab, from inside -------------------------------------------------------------

## What the driver sees round the windscreen: a dashboard, two posts, the roof
## edge and a wheel that turns. Hung at the driver's eyes, in first person only.
static func dash() -> Node3D:
	var root := Node3D.new()
	root.name = "Dash"
	root.add_child(_look_dashboard())
	var wheel := _look_steering_wheel()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, -0.33, -0.42)
	wheel.rotation.x = -1.0
	root.add_child(wheel)
	return root

static func turn_wheel(dash_node: Node3D, steer: float) -> void:
	var wheel := dash_node.get_node_or_null("Wheel") as Node3D
	if wheel != null:
		wheel.basis = Basis(Vector3.RIGHT, -1.0) * Basis(Vector3.UP, lerp_angle(wheel.get_meta(&"turn", 0.0), steer * 1.6, 0.15))
		wheel.set_meta(&"turn", lerp_angle(wheel.get_meta(&"turn", 0.0), steer * 1.6, 0.15))

static func _look_dashboard() -> Node3D:
	var g := Greeble.new()
	var wood := Color(0.36, 0.22, 0.12)
	var iron := Color(0.16, 0.16, 0.17)
	g.block(Vector3(1.9, 0.16, 0.24), Vector3(0.3, -0.5, -0.66), wood)
	g.block(Vector3(1.9, 0.04, 0.3), Vector3(0.3, -0.41, -0.66), iron)
	for x in [-0.62, 1.22]:
		g.block(Vector3(0.035, 1.1, 0.07), Vector3(x, 0.05, -0.66), iron)
	g.block(Vector3(1.9, 0.08, 0.1), Vector3(0.3, 0.56, -0.66), iron)
	var node := g.instance("Dashboard")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

static func _look_steering_wheel() -> Node3D:
	var g := Greeble.new()
	var rim := Color(0.24, 0.14, 0.08)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var b := TAU * float(i + 1) / 12.0
		g.pipe(Vector3(cos(a), 0, sin(a)) * 0.19, Vector3(cos(b), 0, sin(b)) * 0.19, 0.014, rim)
	for i in 3:
		var a := TAU * float(i) / 3.0 + PI * 0.5
		g.pipe(Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * 0.19, 0.01, Color(0.7, 0.55, 0.25))
	var node := g.instance("SteeringWheel")
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
