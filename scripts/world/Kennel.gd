class_name Kennel
extends StaticBody3D

## A watchdog. Nobody takes anything lying within reach of it while you are
## away - and it says so when somebody tries.

static var REACH: float = Balance.num("base.dog_reach", 26.0)
static var LAMP: float = Balance.num("base.lamp_reach", 8.0)

var def: BuildingDef
var _head: Node3D
var _tail: Node3D
var _t: float = 0.0
var _alarm: float = 0.0

func setup(p_def: BuildingDef) -> void:
	def = p_def

func _ready() -> void:
	add_to_group(&"kennels")
	collision_layer = Layers.MACHINE
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.2, 1.3)
	cs.shape = box
	cs.position = Vector3(0, 0.6, 0.3)
	add_child(cs)
	var g := Greeble.new()
	var wood := Color(0.60, 0.42, 0.25)
	for k in 4:
		for s: float in [-1.0, 1.0]:
			g.block(Vector3(0.06, 0.2, 1.2), Vector3(s * 0.55, 0.14 + 0.21 * k, 0.3), wood.darkened(0.05 * (k % 2)))
		g.block(Vector3(1.1, 0.2, 0.06), Vector3(0, 0.14 + 0.21 * k, 0.88), wood)
		for s: float in [-1.0, 1.0]:
			g.block(Vector3(0.3, 0.2, 0.06), Vector3(s * 0.4, 0.14 + 0.21 * k, -0.28), wood)
	g.block(Vector3(1.1, 0.06, 1.2), Vector3(0, 0.03, 0.3), wood.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		g.box(Vector3(0.85, 0.07, 1.5), Transform3D(Basis(Vector3.BACK, s * -0.6), Vector3(s * 0.32, 1.12, 0.25)), Color(0.46, 0.18, 0.14))
	g.prism(10, 0.17, 0.13, 0.1, Transform3D(Basis(), Vector3(0.75, 0.0, -0.55)), Color(0.62, 0.64, 0.66))
	add_child(g.instance("Kennel"))
	_dog()

## Sat in front of his house: body and legs, and a head and tail that move.
func _dog() -> void:
	var fur := Color(0.34, 0.24, 0.16)
	var tan := Color(0.70, 0.50, 0.30)
	var black := Color(0.08, 0.07, 0.07)
	var at := Vector3(0, 0, -0.62)
	var g := Greeble.new()
	g.greys = Greeble.Stuff.AUTO
	g.box(Vector3(0.26, 0.56, 0.30), Transform3D(Basis(Vector3.RIGHT, 0.55), at + Vector3(0, 0.40, 0.06)), fur)
	g.box(Vector3(0.20, 0.30, 0.10), Transform3D(Basis(Vector3.RIGHT, 0.35), at + Vector3(0, 0.44, -0.13)), tan)
	for s: float in [-1.0, 1.0]:
		g.box(Vector3(0.08, 0.40, 0.09), Transform3D(Basis(Vector3.RIGHT, -0.06), at + Vector3(s * 0.09, 0.20, -0.17)), fur)
		g.block(Vector3(0.09, 0.06, 0.15), at + Vector3(s * 0.09, 0.03, -0.21), tan)
		g.block(Vector3(0.12, 0.18, 0.30), at + Vector3(s * 0.14, 0.12, 0.17), fur)
	add_child(g.instance("Dog"))
	var h := Greeble.new()
	h.block(Vector3(0.22, 0.22, 0.24), Vector3(0, 0.06, 0), fur)
	h.block(Vector3(0.12, 0.11, 0.18), Vector3(0, 0.02, -0.19), tan)
	h.block(Vector3(0.05, 0.04, 0.03), Vector3(0, 0.06, -0.285), black)
	for s: float in [-1.0, 1.0]:
		h.block(Vector3(0.03, 0.035, 0.015), Vector3(s * 0.06, 0.10, -0.123), black)
		h.wedge(Vector3(0.07, 0.13, 0.05), Transform3D(Basis(Vector3.BACK, s * 0.12), Vector3(s * 0.08, 0.22, 0.02)), fur.darkened(0.2))
	h.block(Vector3(0.24, 0.05, 0.22), Vector3(0, -0.07, 0.02), Color(0.68, 0.14, 0.12))
	_head = h.instance("Head")
	_head.position = at + Vector3(0, 0.74, -0.10)
	add_child(_head)
	var tl := Greeble.new()
	tl.pipe(Vector3.ZERO, Vector3(0, 0.06, 0.30), 0.035, fur, 6)
	_tail = tl.instance("Tail")
	_tail.position = at + Vector3(0, 0.12, 0.32)
	add_child(_tail)

func _process(delta: float) -> void:
	if _head == null:
		return
	_t += delta
	_alarm = maxf(0.0, _alarm - delta)
	_tail.rotation.y = sin(_t * 7.0) * 0.5 * (0.25 + 0.75 * maxf(0.0, sin(_t * 0.4)))
	_head.rotation.y = sin(_t * 0.5) * 0.5 + sin(_t * 1.3) * 0.15
	_head.rotation.x = 0.25 * absf(sin(_t * 9.0)) if _alarm > 0.0 else 0.06 * sin(_t * 1.7)

func bark() -> void:
	_alarm = 4.0
	Sfx.play(&"crack", global_position, -4.0, 0.7)

## The dog watching over a spot, or null.
static func at(tree: SceneTree, point: Vector3) -> Kennel:
	for k in tree.get_nodes_in_group(&"kennels"):
		if (k as Node3D).global_position.distance_to(point) < REACH:
			return k
	return null

func interact_prompt() -> String:
	return "%s\nnothing within %d m of him is taken while you are away" % [def.display_name, roundi(REACH)]
