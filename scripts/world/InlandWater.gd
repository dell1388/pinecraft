class_name InlandWater
extends Node3D

## The sheet of a pool, channel or brook that stands above the sea (see
## Terrain.inland), and goes down with it when the stream is dammed.

const STEPS := 48

var spec: Dictionary = {}
var _drawn_at: float = -1.0

var _sheet: MeshInstance3D

func set_fancy(on: bool) -> void:
	_sheet.material_override = LandLook.material("water") if on else _look_water()

func setup(p_spec: Dictionary) -> void:
	spec = p_spec

func _ready() -> void:
	var verts := PackedVector3Array()
	var y := float(spec.surface)
	if spec.has("centre"):
		var c: Vector2 = spec.centre
		position = Vector3(c.x, y, c.y)
		var inner := float(spec.inner)
		var outer := float(spec.outer)
		for i in STEPS:
			var a := Vector3(cos(TAU * i / STEPS), 0, sin(TAU * i / STEPS))
			var b := Vector3(cos(TAU * (i + 1) / STEPS), 0, sin(TAU * (i + 1) / STEPS))
			verts.append_array([a * inner, a * outer, b * outer, a * inner, b * outer, b * inner])
	else:
		var a: Vector2 = spec.from
		var b: Vector2 = spec.to
		position = Vector3(a.x, y, a.y)
		var along := Vector3(b.x - a.x, float(spec.end) - y, b.y - a.y)
		var side := Vector3.UP.cross(along).normalized() * float(spec.half)
		verts.append_array([-side, side, along + side, -side, along + side, along - side])
	set_meta("y", y)
	var mi := MeshInstance3D.new()
	mi.name = "Sheet"
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
	_sheet = mi
	add_to_group(LandLook.GROUP)
	set_fancy(LandLook.on)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

static func _look_water() -> Material:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.10, 0.42, 0.78, 0.82)
	mat.roughness = 0.15
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _process(_delta: float) -> void:
	var down := float(spec.lowered)
	if is_equal_approx(down, _drawn_at):
		return
	_drawn_at = down
	position.y = float(get_meta("y")) - down
