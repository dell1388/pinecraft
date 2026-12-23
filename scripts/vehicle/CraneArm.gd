class_name CraneArm
extends Node3D

## What a crane's arm looks like, posed from the rig's joints. Mesh only: the
## rig works out where the hook is, and this bends whichever arm it wears to
## reach it. Two kinds, both made of parts that keep their own shape:
##  - "boom", the mobile crane's: a yellow outer box and five sections that
##    slide out of one another, held up by a pair of rams;
##  - "knuckle", the truck cranes': a column, a main arm and a folding fore arm
##    whose elbow straightens before its sections slide out.
## Frame: the origin is the boom's root pin, +Z the way the arm points.

const YELLOW := Color("#cf9a2b")

## The parts' own lengths, as modelled (see v_boom and v_knuckle in
## assets/models/source/look3/fleet/fleet.py).
const OUTER := 8.4
const BOOM_SLIDES := 5
const BOOM_STEP := 0.17
const MAIN := 4.2
const FORE := 3.0
const FORE_SLIDES := 3
const FORE_STEP := 0.1
const KNUCKLE_MIN := 6.3           ## the rig's shortest reach that size is drawn for
const FULL_BEND := 0.985           ## the elbow never quite locks straight

var kind := "knuckle"
var size := 1.0
var _parts: Dictionary = {}
var _ropes: Array[MeshInstance3D] = []
## Outriggers: [beam, foot, side, where it sits], and how far out they are.
var _legs: Array = []
var _out := 0.0
var _vehicle: Node3D

static func make(vehicle: Node3D, big: bool, shortest: float, legs: Dictionary) -> CraneArm:
	var arm := CraneArm.new()
	arm.name = "CraneArm"
	arm.top_level = true
	arm.kind = "boom" if big else "knuckle"
	arm.size = 1.0 if big else shortest / KNUCKLE_MIN
	arm._vehicle = vehicle
	var names := ["Outer", "Slide1", "Slide2", "Slide3", "Slide4", "Slide5", "Tip", "Barrel1", "Rod1"] if big \
		else ["Column", "Main", "Fore", "Slide1", "Slide2", "Slide3", "Tip", "Barrel1", "Rod1", "Barrel2", "Rod2"]
	for part: String in names:
		var mi := AssetLook.part(arm.kind, part, YELLOW)
		arm._parts[part] = mi
		arm.add_child(mi)
	if big:
		for i in 3:
			var rope := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.03, 0.03, 1.0)
			rope.mesh = mesh
			rope.material_override = AssetLook.material("rubber")
			arm.add_child(rope)
			arm._ropes.append(rope)
	for z: float in legs.get("z", []):
		for side in [-1.0, 1.0]:
			var beam := AssetLook.part(arm.kind, "Outrigger", YELLOW)
			var foot := AssetLook.part(arm.kind, "Foot", YELLOW)
			# Modelled for the left; the right one is turned about.
			beam.rotation.y = PI if side > 0.0 else 0.0
			arm.add_child(beam)
			arm.add_child(foot)
			beam.top_level = true
			foot.top_level = true
			arm._legs.append([beam, foot, side, Vector3(float(legs.get("x", 1.4)), float(legs.get("y", 0.0)), z)])
	return arm

## The grapple on the end of the line: the block, and a pair of claws on
## pivots the rig opens and closes.
static func grapple(big: bool, claws: Array[Node3D]) -> Node3D:
	var id := "boom" if big else "knuckle"
	var root := Node3D.new()
	root.name = "Grapple"
	root.add_child(AssetLook.part(id, "Block", YELLOW))
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.2, 0.4, 0)
		var claw := AssetLook.part(id, "Claw", YELLOW)
		claw.rotation.y = PI if side > 0.0 else 0.0
		pivot.add_child(claw)
		root.add_child(pivot)
		claws.append(pivot)
	return root

## Bends the arm to the rig's joints. `head` is the root pin in the truck's
## frame, `shortest` the rig's least reach.
func pose(frame: Transform3D, head: Vector3, joints: Dictionary, shortest: float, planted: bool) -> void:
	global_transform = Transform3D(frame.basis * Basis(Vector3.UP, float(joints.slew)), frame * head)
	var reach := float(joints.ext)
	if kind == "boom":
		_pose_boom(float(joints.luff), reach, shortest)
	else:
		_pose_knuckle(float(joints.luff), reach)
	_pose_legs(frame, planted)

func _pose_boom(luff: float, reach: float, shortest: float) -> void:
	_put("Outer", Vector2.ZERO, luff)
	var each := maxf(0.0, reach - shortest) / float(BOOM_SLIDES)
	for k in BOOM_SLIDES:
		_put("Slide%d" % (k + 1), _along(luff, OUTER + (BOOM_STEP + each) * float(k + 1)), luff)
	_put("Tip", _along(luff, reach), luff)
	_ram("1", Vector2(0.55, -1.38), _along(luff, 2.85, -0.5), 2.25)
	# The hoist rope: up off the drum, over the wheel on the outer box, to the head.
	var points := [Vector2(-1.35, -0.4), _along(luff, -0.5, 0.42), _along(luff, OUTER - 0.12, 0.67), _along(luff, reach + 0.14, 0.36)]
	for i in 3:
		var from: Vector2 = points[i]
		var to: Vector2 = points[i + 1]
		_ropes[i].transform = _lay((from + to) * 0.5, (to - from).angle(), Vector3(1, 1, from.distance_to(to)))

func _pose_knuckle(luff: float, reach: float) -> void:
	var x := reach / size
	var folded := FORE + FORE_STEP * float(FORE_SLIDES + 1)
	var fore := maxf(folded, x / FULL_BEND - MAIN)
	var each := (fore - folded) / float(FORE_SLIDES)
	var lift := acos(clampf((MAIN * MAIN + x * x - fore * fore) / (2.0 * MAIN * x), -1.0, 1.0))
	var main := luff + lift
	var tip := _along(luff, x)
	var elbow := _along(main, MAIN)
	var bend := (tip - elbow).angle()
	_put("Column", Vector2.ZERO, 0.0)
	_put("Main", Vector2.ZERO, main)
	_put("Fore", elbow, bend)
	for k in FORE_SLIDES:
		_put("Slide%d" % (k + 1), elbow + _along(bend, FORE + (FORE_STEP + each) * float(k + 1)), bend)
	_put("Tip", tip, bend)
	_ram("1", Vector2(0.24, -0.36), _along(main, 1.42, -0.29), 1.0)
	_ram("2", _along(main, MAIN - 1.4, -0.21), elbow + _along(bend, 1.1, -0.2), 1.25)

## Out along a line at `angle`, and `off` square to it; x is forward, y is up.
static func _along(angle: float, far: float, off: float = 0.0) -> Vector2:
	return Vector2(far, off).rotated(angle)

func _lay(at: Vector2, angle: float, stretch := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -angle) * Basis.from_scale(stretch * size), Vector3(0, at.y, at.x) * size)

func _put(part: String, at: Vector2, angle: float) -> void:
	(_parts[part] as Node3D).transform = _lay(at, angle)

## A ram between two pins: the barrel on the first, and enough rod to reach.
func _ram(which: String, from: Vector2, to: Vector2, barrel: float) -> void:
	var angle := (to - from).angle()
	var bare := maxf(0.05, from.distance_to(to) - barrel + 0.1)
	_put("Barrel" + which, from, angle)
	(_parts["Rod" + which] as Node3D).transform = _lay(from + _along(angle, barrel - 0.1), angle, Vector3(1, 1, bare))

## The outriggers slide out, then put their feet down; back up the other way.
func _pose_legs(frame: Transform3D, planted: bool) -> void:
	_out = move_toward(_out, 1.0 if planted else 0.0, 0.03)
	var beam_out := smoothstep(0.0, 0.5, _out) * 0.6 * size
	var down := smoothstep(0.5, 1.0, _out)
	var s := 1.0 if kind == "boom" else 0.85
	var ground := -2.0
	if _vehicle is Hauler:
		var v := _vehicle as Hauler
		ground = v._lowest_wheel_y() - v.wheel_radius - Hauler.SAG
		# Where the tyres really are: it squats under a load.
		if not v.wheel_bodies.is_empty():
			ground = 0.0
			for wheel in v.wheel_bodies:
				ground += ((frame.affine_inverse() * wheel.global_position).y - v.wheel_radius) / float(v.wheel_bodies.size())
	for leg: Array in _legs:
		var side: float = leg[2]
		var rest: Vector3 = leg[3]
		var at := Vector3(side * (rest.x + beam_out), rest.y, rest.z)
		var beam := leg[0] as Node3D
		beam.global_transform = frame * Transform3D(Basis(Vector3.UP, PI if side > 0.0 else 0.0), at - Vector3(side * 0.15 * s, 0, 0))
		var top := rest.y + 0.33 * s
		var foot := lerpf(rest.y - 0.42 * s, ground, down)
		(leg[1] as Node3D).global_transform = frame * Transform3D(Basis.from_scale(Vector3(1, (top - foot) / (0.75 * s), 1)), Vector3(at.x, foot, at.z))
