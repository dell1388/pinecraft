class_name GhostCar
extends Node3D

## A pale copy of a truck, driving a lap again. It is only ever something to
## look at: no body, no collision, no shadow, nothing that could touch driving.

## Seconds between poses in a recorded lap.
const STEP := 0.2
const POSE := 7                 ## floats in one: x y z, and a quaternion

static var _pale: StandardMaterial3D

var _of: Node3D = null          ## the truck it is a copy of
var _poses := PackedFloat32Array()
var _loaded: String = ""

static func material() -> StandardMaterial3D:
	if _pale == null:
		_pale = StandardMaterial3D.new()
		_pale.albedo_color = Color(0.72, 0.88, 1.0, 0.30)
		_pale.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		_pale.emission_enabled = true
		_pale.emission = Color(0.25, 0.40, 0.52)
	return _pale

static func pose_of(t: Transform3D) -> PackedFloat32Array:
	var q := t.basis.orthonormalized().get_rotation_quaternion()
	return PackedFloat32Array([t.origin.x, t.origin.y, t.origin.z, q.x, q.y, q.z, q.w])

func load_lap(data: Dictionary) -> void:
	var x := String(data.get("x", ""))
	if x == _loaded:
		return
	_loaded = x
	var raw := Marshalls.base64_to_raw(x)
	_poses = raw.to_float32_array() if raw.size() % (POSE * 4) == 0 else PackedFloat32Array()

func count() -> int:
	return _poses.size() / POSE

## Where the lap was, `age` seconds in.
func pose_at(age: float) -> Transform3D:
	var n := count()
	if n == 0:
		return Transform3D()
	var u := clampf(age / STEP, 0.0, float(n - 1))
	var i := mini(int(u), maxi(0, n - 2))
	var f := u - float(i)
	var at := _pos(i).cubic_interpolate(_pos(i + 1), _pos(i - 1), _pos(i + 2), f)
	return Transform3D(Basis(_quat(i).slerp(_quat(i + 1), f)), at)

func _pos(i: int) -> Vector3:
	var k := clampi(i, 0, count() - 1) * POSE
	return Vector3(_poses[k], _poses[k + 1], _poses[k + 2])

func _quat(i: int) -> Quaternion:
	var k := clampi(i, 0, count() - 1) * POSE
	return Quaternion(_poses[k + 3], _poses[k + 4], _poses[k + 5], _poses[k + 6]).normalized()

## Takes on the shape of `truck`: its own meshes shared, not what it carries
## or who is in it.
func copy(truck: Node3D) -> void:
	if _of == truck and get_child_count() > 0:
		return
	_of = truck
	for c in get_children():
		c.free()
	_copy_from(truck, truck.global_transform.affine_inverse())

func _copy_from(node: Node, back: Transform3D) -> void:
	for c in node.get_children():
		if c is LooseItem or c is Player or c is Avatar or c is Hauler:
			continue
		if c is Node3D and not (c as Node3D).visible:
			continue
		var from := c as MeshInstance3D
		if from != null and from.mesh != null:
			var mi := MeshInstance3D.new()
			mi.mesh = from.mesh
			mi.material_override = material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.transform = back * from.global_transform
			add_child(mi)
		_copy_from(c, back)
