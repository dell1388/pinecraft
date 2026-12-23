class_name Waterfall
extends Node3D

## A river going over a cliff (see ThreeSteps.FALLS): a curtain of water that
## leaves the lip, curves over and drops, white where it is torn; spray where it
## lands; and the roar. The rivers above and below are the terrain's.

const STRIPS := 14
const STEPS := 12
## How far out from the lip it has got by the time it lands, per metre of drop.
const REACH := 0.16
const SHADER := """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D streaks : repeat_enable, filter_linear_mipmap;
uniform float tall = 20.0;
void fragment() {
	vec2 at = vec2(UV.x, UV.y - TIME * 9.0);
	float a = texture(streaks, vec2(at.x / 7.0, at.y / 46.0)).r;
	float b = texture(streaks, vec2(at.x / 2.3 + 0.4, at.y / 21.0 - TIME * 0.12)).r;
	float down = UV.y / tall;
	float torn = smoothstep(0.36, 0.62, a * 0.6 + b * 0.4 + down * 0.16);
	ALBEDO = mix(vec3(0.20, 0.42, 0.50), vec3(0.90, 0.95, 0.97), clamp(torn + down * 0.25, 0.0, 1.0));
	ROUGHNESS = 0.5;
	SPECULAR = 0.3;
}
"""

var spec: Dictionary = {}

func setup(p_spec: Dictionary) -> void:
	spec = p_spec
	name = String(spec.name).replace(" ", "")

func _ready() -> void:
	var at: Vector2 = spec.at
	var flow: Vector2 = spec.flow
	position = Vector3(at.x, float(spec.top), at.y)
	# Local +Z runs with the river.
	rotation.y = atan2(flow.x, flow.y)
	_curtain()
	_spray()
	var roar := Sfx.loop(&"falls")
	roar.unit_size = 16.0
	roar.max_distance = 240.0
	roar.position = Vector3(0, -drop(), 4.0)
	roar.volume_db = Sfx.sfx_db() - 3.0
	add_child(roar)
	Settings.changed.connect(func(_key: StringName): roar.volume_db = Sfx.sfx_db() - 3.0)

func drop() -> float:
	return float(spec.top) - float(spec.foot)

## The curtain's line at `t` of the way down: level at the lip, then falling.
func _line(t: float, lag: float) -> Vector2:
	var tall := drop() + 1.0
	return Vector2(lag + sqrt(t) * tall * REACH + t * 0.6, -tall * t)

func _curtain() -> void:
	var half := float(spec.half) + 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spec.name)
	# Each strip leaves the lip a little further on or back than the next, so
	# it falls in folds and not as one flat sheet.
	var lag := PackedFloat32Array()
	for i in STRIPS + 1:
		lag.append(rng.randf_range(-0.7, 0.7))
	for i in STRIPS:
		for k in STEPS:
			var corners: Array = []
			for c in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
				var t := float(c[1]) / float(STEPS)
				var x := lerpf(-half, half, float(c[0]) / float(STRIPS))
				var line := _line(t, lag[c[0]] * minf(1.0, t * 5.0))
				corners.append([Vector3(x, line.y, line.x), Vector2(x, -line.y)])
			for c in [0, 2, 1, 0, 3, 2]:
				st.set_uv(corners[c][1])
				st.add_vertex(corners[c][0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Curtain"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	var shader := Shader.new()
	shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("streaks", ImageTexture.create_from_image(noise.get_seamless_image(128, 128)))
	mat.set_shader_parameter("tall", drop())
	mi.material_override = mat
	add_child(mi)

func _spray() -> void:
	var tall := drop()
	var mist := CPUParticles3D.new()
	mist.name = "Spray"
	mist.amount = 90
	mist.lifetime = 2.6
	mist.preprocess = 2.6
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(float(spec.half), 0.3, 2.5)
	mist.direction = Vector3(0, 1, 0.7)
	mist.spread = 35.0
	mist.initial_velocity_min = 1.0
	mist.initial_velocity_max = 2.0 + sqrt(tall) * 0.7
	mist.gravity = Vector3(0, -1.2, 0)
	mist.scale_amount_min = 0.7
	mist.scale_amount_max = 1.5 + tall * 0.05
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color(1, 1, 1, 0.34))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	mist.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2(3.2, 3.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.93, 0.97, 1.0)
	mat.roughness = 1.0
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	mat.albedo_texture = soft
	puff.material = mat
	mist.mesh = puff
	mist.position = Vector3(0, -tall + 0.6, _line(1.0, 0.0).x)
	mist.visibility_range_end = 700.0
	add_child(mist)
