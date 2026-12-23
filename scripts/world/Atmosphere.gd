extends RefCounted

## The sky with shaders on: a sky that follows the sun round the day instead
## of two flat colours - deep blue overhead fading to pale at the horizon by
## day; at sunrise and sunset a glowing orange band low down on the sun's side
## and purple-blue on the other, a bright disc and halo round the sun itself;
## drifting clouds lit by it (white by day, gold and pink edges at either end
## of the day, dark by night); and at night stars, gently twinkling, and the
## moon. World sets the uniforms from the sun's place (see `paint`).
##
## No class_name: World preloads it as `Atmosphere`, so it works before the
## editor has rescanned the project for new class names.

const SKY := """
shader_type sky;

uniform vec3 sun_dir = vec3(0.0, 0.6, -0.8);
uniform vec3 moon_dir = vec3(0.0, 0.6, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.9);
uniform float day : hint_range(0.0, 1.0) = 1.0;
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform vec3 haze_color : source_color = vec3(0.62, 0.78, 0.92);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.42;
uniform vec2 cloud_offset = vec2(0.0);
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float puffs(vec2 p) {
	return texture(clouds, p * 0.11).r * 0.7 + texture(clouds, p * 0.31 + 0.4).r * 0.3;
}

// The sky's own colour in direction d, before sun, clouds and stars: deep
// blue overhead, down through a clear blue to a band of warm haze, which is
// widest with the sun low.
vec3 base_sky(vec3 d, vec3 s) {
	float up = clamp(d.y, 0.0, 1.0);
	vec2 dh = normalize(d.xz + vec2(1e-5, 0.0));
	vec2 sh = normalize(s.xz + vec2(1e-5, 0.0));
	// Clamped: a hair below 0 from rounding, and pow() of it is NaN on some
	// graphics cards - a column of NaN pixels the bloom turned into balls.
	float toward = clamp(dot(dh, sh) * 0.5 + 0.5, 0.0, 1.0);

	vec3 top = mix(vec3(0.07, 0.19, 0.47), vec3(0.09, 0.16, 0.38), dusk);
	vec3 mid = mix(vec3(0.27, 0.45, 0.72), vec3(0.42, 0.44, 0.62), dusk);
	vec3 hor = mix(vec3(0.90, 0.78, 0.59), mix(vec3(0.72, 0.50, 0.50), vec3(1.0, 0.56, 0.24), pow(toward, 2.0)), dusk);
	top = mix(vec3(0.006, 0.010, 0.030), top, day);
	mid = mix(vec3(0.012, 0.020, 0.050), mid, day);
	hor = mix(vec3(0.025, 0.040, 0.085), hor, day);
	vec3 col = mix(hor, mid, smoothstep(0.0, mix(0.13, 0.24, dusk), up));
	col = mix(col, top, smoothstep(0.06, 0.50, up));
	// The glowing band low on the sun's side at either end of the day.
	col += vec3(1.0, 0.32, 0.06) * exp(-up * 12.0) * pow(toward, 6.0) * dusk * mix(0.3, 0.5, day);
	return col;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 s = normalize(sun_dir);
	vec3 col = base_sky(d, s);

	// Below the horizon there is only haze (the land covers the rest).
	if (d.y < 0.0) {
		col = mix(col, haze_color, clamp(-d.y * 6.0, 0.0, 1.0));
	}

	float above = smoothstep(-0.02, 0.02, d.y);
	float cs = dot(d, s);
	float sun_up = smoothstep(-0.12, 0.02, s.y);
	// The halo round the sun, wider and warmer when it is low.
	float halo = pow(max(cs, 0.0), mix(18.0, 11.0, dusk)) * mix(0.18, 0.32, dusk) + pow(max(cs, 0.0), 300.0) * 0.9;
	col += sun_color * halo * sun_up;

	if (!AT_CUBEMAP_PASS) {
		// Stars, twinkling, only once it is dark.
		if (night > 0.01 && d.y > 0.0) {
			vec3 sp = d * 260.0;
			vec3 cell = floor(sp);
			float h = hash3(cell);
			if (h > 0.9968) {
				vec3 centre = cell + 0.5 + (vec3(hash3(cell + 1.3), hash3(cell + 2.7), hash3(cell + 4.1)) - 0.5) * 0.5;
				float star = 1.0 - smoothstep(0.0, 0.32, length(sp - centre));
				float bright = (h - 0.9968) / 0.0032;
				// Each star its own brightness (no TIME here: a sky that uses it is
				// redrawn into the reflections every frame).
				float twinkle = 0.55 + 0.45 * fract(h * 7919.0);
				col += vec3(1.0, 0.94, 0.86) * star * (0.4 + 1.6 * bright) * twinkle * night * smoothstep(0.0, 0.25, d.y);
			}
		}
		// The moon: a pale disc with darker seas on it.
		vec3 m = normalize(moon_dir);
		float cm = dot(d, m);
		float moon = smoothstep(0.99955, 0.99972, cm);
		if (moon > 0.0) {
			vec3 side = normalize(cross(m, vec3(0.0, 1.0, 0.0)));
			vec3 upv = cross(side, m);
			vec2 mp = vec2(dot(d - m, side), dot(d - m, upv)) * 400.0;
			float seas = smoothstep(0.45, 0.75, texture(clouds, mp * 0.02).r) * 0.35;
			col = mix(col, vec3(0.92, 0.94, 1.0) * (1.6 - seas), moon * night * above);
		}
		col += vec3(0.5, 0.6, 0.9) * pow(max(cm, 0.0), 80.0) * 0.12 * night;
		// The sun itself, far brighter than anything else in the sky.
		float disc = smoothstep(0.99986, 0.99993, cs);
		// Bright, but not so bright that the bloom blows it up into a ball.
		col += sun_color * disc * 6.0 * sun_up * above;
	}

	// Heaped clouds on a dome overhead, drifting, lit from the sun's side.
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.16) * 1.25 + 4.3 + cloud_offset * 6.0;
		float n = puffs(p);
		float density = smoothstep(0.65 - cloud_cover * 0.20, 0.82 - cloud_cover * 0.16, n) * smoothstep(0.02, 0.14, d.y);
		if (density > 0.001) {
			vec2 off = normalize(s.xz + vec2(1e-5, 0.0)) * 0.30;
			float lit = smoothstep(-0.07, 0.10, n - puffs(p + off));
			float high = smoothstep(0.0, 0.6, d.y);
			vec3 light = mix(mix(vec3(1.0, 0.86, 0.68), vec3(1.0, 0.62, 0.42), dusk), mix(vec3(1.05, 1.0, 0.92), vec3(1.0, 0.76, 0.62), dusk), high);
			vec3 shade = mix(mix(vec3(0.74, 0.66, 0.62), vec3(0.58, 0.38, 0.42), dusk), mix(vec3(0.62, 0.66, 0.76), vec3(0.36, 0.33, 0.46), dusk), high);
			light = mix(vec3(0.045, 0.055, 0.085), light, day);
			shade = mix(vec3(0.018, 0.022, 0.040), shade, day);
			vec3 cloud = mix(shade, light, lit) + sun_color * pow(max(cs, 0.0), 8.0) * 0.25 * sun_up;
			col = mix(col, cloud, density * 0.88);
		}
	}
	// The reflections never see anything brighter than white: a hot spot
	// there flares off every shiny surface into a ball in the bloom.
	if (AT_CUBEMAP_PASS) {
		col = min(col, vec3(1.0));
	}
	COLOR = col;
}
"""

## A sky material made from SKY.
static func sky_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = SKY
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter(&"clouds", LandLook.tex("cloud"))
	return mat

## Where the sun is, as a direction towards it, for an elevation and an
## azimuth in degrees (the same way round as the sun light is turned).
static func direction(elevation: float, azimuth: float) -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(-elevation), deg_to_rad(azimuth), 0.0)).z

## The sunlight's colour for the sun's height (sin of its elevation): deep
## orange at the horizon, gold for most of the day, palest at noon.
static func sun_colour(h: float) -> Color:
	var low := Color(1.0, 0.42, 0.16)
	var gold := Color(1.0, 0.72, 0.42)
	var noon := Color(1.0, 0.92, 0.86)
	if h < 0.12:
		return low.lerp(gold, clampf(h / 0.12, 0.0, 1.0))
	return gold.lerp(noon, smoothstep(0.3, 0.75, h))

## How golden the hour is: strongest with the sun on the horizon, gone by
## mid-morning and once it is properly dark.
static func dusk_amount(h: float) -> float:
	return clampf(1.0 - smoothstep(0.0, 0.32, h), 0.0, 1.0) * smoothstep(-0.22, -0.04, h)

## The horizon's colour all round (what the haze takes), matching the sky.
static func horizon_colour(day: float, dusk: float) -> Color:
	var hor_day := Color(0.72, 0.64, 0.51)
	var hor_dusk := Color(0.86, 0.56, 0.40)
	var hor_night := Color(0.025, 0.040, 0.085)
	return hor_night.lerp(hor_day.lerp(hor_dusk, dusk), day)
