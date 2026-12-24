class_name EventSky
extends Node3D

## How the weather of the world events looks to this machine's player: fog and
## its colour, a dimmed sun, snow, rain, sand or ash coming down round them,
## lightning and the northern lights. It reads EventEffects.zones and works
## after World has set the light for the frame. Out of the weather, and
## underground, it leaves everything as it was.

## Heat, fog, sand, ash, the aurora: weather with nothing standing in the world.
class Weather extends EventScene:
	func choose(places: EventPlaces) -> bool:
		match String(def.get("where", "")):
			"map":
				return true
			"low":
				return true
		# Weather for one kind of country needs some of it on this map.
		var spot := places.open_spot(def.get("biomes", []), 0.0, 4000.0, 8.0, Vector3.INF, 0.8)
		if spot.is_empty():
			return false
		d["seen"] = arr(spot.at)
		return true

	func begin() -> void:
		if def.has("shake"):
			events.sky.shake = float(def.shake)

const FALLS := {
	"snow": {"n": 520, "size": 0.075, "speed": 5.5, "wind": Vector3(5.5, 0, 1.5), "life": 2.6, "color": Color(1, 1, 1, 0.92)},
	"flurry": {"n": 150, "size": 0.06, "speed": 1.8, "wind": Vector3(0.7, 0, 0.3), "life": 7.0, "color": Color(1, 1, 1, 0.9)},
	"rain": {"n": 620, "size": 0.02, "speed": 24.0, "wind": Vector3(3.0, 0, 1.0), "life": 0.75, "color": Color(0.72, 0.80, 0.90, 0.42), "long": 0.9},
	"sand": {"n": 420, "size": 0.05, "speed": 1.2, "wind": Vector3(17.0, 0, 4.0), "life": 1.8, "color": Color(0.88, 0.68, 0.42, 0.75)},
	"ash": {"n": 340, "size": 0.075, "speed": 1.5, "wind": Vector3(1.0, 0, 0.5), "life": 8.0, "color": Color(0.20, 0.19, 0.19, 0.95)},
	"leaves": {"n": 90, "size": 0.13, "speed": 2.0, "wind": Vector3(13.0, 0, 3.0), "life": 2.4, "color": Color(0.55, 0.50, 0.18, 1.0)},
}

var world: World
## The ground shaking, 0 to 1, dying away.
var shake: float = 0.0
var felt: float = 0.0
var flash: float = 0.0
var _fall: CPUParticles3D
var _fall_kind: String = ""
var _lights: MeshInstance3D
var _wait: float = 4.0
var _was: bool = false
var _spirits: Array[OmniLight3D] = []
var _spirit_wait: float = 0.0
static var _puff: Mesh

## A soft round puff for smoke, dust and flame.
static func puff() -> Mesh:
	if _puff != null:
		return _puff
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.add_point(0.45, Color(1, 1, 1, 0.55))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	mat.albedo_texture = tex
	quad.material = mat
	_puff = quad
	return _puff

func _ready() -> void:
	# After World has lit the frame.
	process_priority = 50

func _process(delta: float) -> void:
	if world.player == null or world.player.camera == null or world.environment == null:
		return
	var eye := world.player.camera.global_position
	var out := 1.0 - world.underground
	var most := 0.0
	var at: Dictionary = {}
	var aurora := 0.0
	var storm := 0.0
	for z in EventEffects.zones:
		var s := EventEffects.strength(z, eye) * out
		if z.has("fog") and s > most:
			most = s
			at = z
		aurora = maxf(aurora, float(z.get("aurora", 0.0)) * s)
		storm = maxf(storm, float(z.get("lightning", 0.0)) * s)
	felt = most
	_air(at, most)
	_falling(at, most, eye)
	_northern(aurora * world.night, eye)
	_spirit_light(aurora * world.night, eye, delta)
	_thunder(storm, delta)
	if shake > 0.0:
		world.player._shake = maxf(world.player._shake, shake * 0.8)
		shake = maxf(0.0, shake - delta * 0.35)

func _air(z: Dictionary, s: float) -> void:
	var env := world.environment
	if s <= 0.001:
		if _was:
			_was = false
			_plain()
		return
	_was = true
	_plain()
	var fog: Array = z.fog
	# The near and far of the haze come in quickly, so half way into a storm
	# is already half blind.
	env.fog_depth_begin = lerpf(env.fog_depth_begin, minf(env.fog_depth_begin, float(fog[0])), s)
	env.fog_depth_end = lerpf(env.fog_depth_end, minf(env.fog_depth_end, float(fog[1])), sqrt(s))
	var c: Array = z.color
	var lit := lerpf(0.07, 1.0, world.daylight)
	var tint := Color(float(c[0]) * lit, float(c[1]) * lit, float(c[2]) * lit)
	env.fog_light_color = env.fog_light_color.lerp(tint, s)
	# The sky goes with it: no blue over a blizzard.
	env.fog_sky_affect = s * clampf(1.15 - float(fog[1]) / 520.0, 0.0, 1.0)
	env.fog_sun_scatter = lerpf(env.fog_sun_scatter, 0.05, s)
	var dim := float(z.get("dim", 0.0)) * s
	world.sun.light_energy *= 1.0 - dim * 0.9
	env.ambient_light_energy *= 1.0 - dim * 0.25 + flash * 3.0
	if flash > 0.0:
		env.fog_light_color = env.fog_light_color.lerp(Color(0.86, 0.90, 1.0), flash * 0.7)

func _plain() -> void:
	var reach := float(Settings.value(&"view_distance"))
	world.environment.fog_depth_begin = reach * (0.18 if Settings.flag(&"shaders") else 0.6)
	world.environment.fog_depth_end = reach * 0.98
	world.environment.fog_sky_affect = 0.0

func _falling(z: Dictionary, s: float, eye: Vector3) -> void:
	var kind := String(z.get("fall", "")) if s > 0.15 else ""
	if kind != _fall_kind:
		_fall_kind = kind
		if _fall != null:
			_fall.queue_free()
			_fall = null
		if kind != "":
			_fall = _make_fall(FALLS[kind])
			add_child(_fall)
	if _fall != null:
		var f: Dictionary = FALLS[kind]
		# Upwind and above, so it blows through where the player looks.
		_fall.global_position = eye + Vector3(0, 7.0 if float(f.speed) > 1.5 else 2.0, 0) - (f.wind as Vector3) * float(f.life) * 0.5

func _make_fall(f: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(f.n)
	p.lifetime = float(f.life)
	p.preprocess = float(f.life)
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(20, 6, 20)
	var way: Vector3 = (f.wind as Vector3) + Vector3(0, -float(f.speed), 0)
	p.direction = way.normalized()
	p.spread = 7.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = way.length() * 0.8
	p.initial_velocity_max = way.length() * 1.2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = f.color
	mat.disable_fog = true
	if f.has("long"):
		var rod := BoxMesh.new()
		rod.size = Vector3(float(f.size), float(f.long), float(f.size))
		rod.material = mat
		p.mesh = rod
		p.particle_flag_align_y = true
	else:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * float(f.size)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		quad.material = mat
		p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

const CURTAIN := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float amount = 0.0;
void vertex() {
	float a = UV.x * 26.0;
	VERTEX.xz *= 1.0 + 0.045 * sin(a + TIME * 0.21) + 0.03 * sin(a * 2.3 - TIME * 0.17);
	VERTEX.y += 9.0 * sin(a * 0.7 + TIME * 0.13);
}
void fragment() {
	float rays = 0.55 + 0.25 * sin(UV.x * 210.0 + TIME * 0.5) * sin(UV.x * 67.0 - TIME * 0.31) + 0.2 * sin(UV.x * 23.0 + TIME * 0.2);
	float ends = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float up = 1.0 - UV.y;
	float body = smoothstep(0.0, 0.10, up) * pow(1.0 - up, 1.5);
	vec3 low = vec3(0.16, 0.95, 0.55);
	vec3 high = vec3(0.42, 0.22, 0.85);
	ALBEDO = mix(low, high, smoothstep(0.15, 0.85, up)) * rays * body * ends * amount * 1.5;
}"

## Curtains of light standing round the northern sky.
func _northern(amount: float, eye: Vector3) -> void:
	if amount <= 0.01:
		if _lights != null:
			_lights.visible = false
		return
	if _lights == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for band in 3:
			var r := 1.0 + 0.13 * float(band)
			var from := -2.1 + 0.42 * float(band)
			var n := 60
			for i in n:
				var pts: Array = []
				for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var u := (float(i) + float(c[0])) / float(n)
					var a := from + u * 2.5
					pts.append([Vector3(sin(a) * r, 0.2 + 0.07 * float(band) + float(c[1]) * 0.42, -cos(a) * r), Vector2(u, 1.0 - float(c[1]))])
				for k in [0, 1, 2, 0, 2, 3]:
					st.set_uv(pts[k][1])
					st.add_vertex(pts[k][0])
		_lights = MeshInstance3D.new()
		_lights.name = "Aurora"
		_lights.mesh = st.commit()
		_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lights.extra_cull_margin = 400.0
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = CURTAIN
		_lights.material_override = mat
		add_child(_lights)
	_lights.visible = true
	_lights.global_position = eye
	_lights.scale = Vector3.ONE * minf(world.player.camera.far * 0.62, 420.0)
	(_lights.material_override as ShaderMaterial).set_shader_parameter(&"amount", amount)

## On an aurora night the spirit trees nearest you shine.
func _spirit_light(amount: float, eye: Vector3, delta: float) -> void:
	if amount <= 0.01:
		for l in _spirits:
			l.visible = false
		return
	_spirit_wait -= delta
	if _spirit_wait <= 0.0:
		_spirit_wait = 1.5
		var near: Array[ChoppableTree] = []
		for tree in _trees():
			if tree.wood_item == &"wood_spirit" and tree.global_position.distance_to(eye) < 130.0:
				near.append(tree)
		near.sort_custom(func(a: ChoppableTree, b: ChoppableTree) -> bool:
			return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
		while _spirits.size() < 8:
			var l := OmniLight3D.new()
			l.light_color = Color(0.45, 1.0, 0.86)
			l.omni_range = 11.0
			l.shadow_enabled = false
			add_child(l)
			_spirits.append(l)
		for k in _spirits.size():
			_spirits[k].visible = k < near.size()
			if k < near.size():
				_spirits[k].global_position = near[k].global_position + Vector3(0, near[k].trunk_height * 0.75, 0)
	for l in _spirits:
		l.light_energy = amount * (2.6 + 0.5 * sin(Time.get_ticks_msec() * 0.0012 + l.global_position.x))

func _trees() -> Array[ChoppableTree]:
	if not Net.is_client():
		return world.trees()
	var out: Array[ChoppableTree] = []
	for n in world.find_children("*", "ChoppableTree", true, false):
		out.append(n as ChoppableTree)
	return out

func _thunder(storm: float, delta: float) -> void:
	flash = maxf(0.0, flash - delta * 3.2)
	if storm < 0.3:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(6.0, 15.0)
		flash = randf_range(0.45, 0.9)
		Sfx.play(&"boom", null, -10.0, randf_range(0.35, 0.6))
