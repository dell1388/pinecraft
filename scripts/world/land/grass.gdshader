shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Tufts of grass, dry stalks and wild flowers: crossed cards, stood on the
// ground by the chunk's own little picture of it (see GrassField.gd). They are
// the ground's: its colour at the root and most of the way up, and its light
// all over (the smooth lie of the land, front and back of a card alike), so
// that a meadow is one thing with the earth under it and thins into it.
#include "res://scripts/world/land/ground.gdshaderinc"

uniform sampler2D ground : filter_linear, repeat_disable;
uniform sampler2D tint : source_color, filter_linear, repeat_disable;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D gust : filter_linear_mipmap, repeat_enable;
uniform sampler2D tuft : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D dry : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D flowers : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 origin;
uniform float chunk = 16.0;
uniform float lattice = 8.0;
uniform vec3 thin = vec3(13.0, 25.0, 41.0);
uniform vec2 gone = vec2(47.0, 60.0);
uniform float wind = 1.0;
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform vec3 pusher = vec3(0.0, -10000.0, 0.0);

varying vec3 v_ground;
varying vec3 v_up;
varying float v_shade;
varying float v_tip;
varying float v_far;
varying flat int v_kind;

float keep(float d) {
	if (d <= thin.x) return 1.0;
	if (d <= thin.y) return mix(1.0, 0.5, (d - thin.x) / (thin.y - thin.x));
	if (d <= thin.z) return mix(0.5, 0.25, (d - thin.y) / (thin.z - thin.y));
	return 0.25;
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec2 local = clamp((base.xz - origin.xz) / chunk, 0.0, 1.0);
	vec4 g = textureLod(ground, (local * lattice + 0.5) / (lattice + 1.0), 0.0);
	// Rooted a little under, so no card shows its cut-off foot.
	vec3 root = vec3(base.x, g.r - 0.05, base.z);
	bool flower = INSTANCE_CUSTOM.b > 0.5;
	float want = flower ? g.b : g.g;
	// None on the painted sand of a bank, less where the earth is worn.
	vec3 paint = textureLod(painted, map_uv(base.xz), 0.0).rgb;
	want *= (1.0 - smoothstep(0.05, 0.40, paint.r)) * (1.0 - 0.8 * smoothstep(0.2, 0.6, paint.g));
	float d = distance(root, CAMERA_POSITION_WORLD);
	float s = step(INSTANCE_CUSTOM.r, want) * step(INSTANCE_CUSTOM.a, keep(d)) * (1.0 - smoothstep(gone.x, gone.y, d));
	// A little shorter where the ground is only just grassy; and the fewer
	// that are drawn further off, the bigger, so the meadow stays as full.
	s *= mix(0.30, 1.0, smoothstep(0.0, 0.8, want)) * (1.0 + min(d, 40.0) / 55.0);
	// Lush in some places, cropped in others.
	s *= mix(0.72, 1.22, textureLod(drift, base.xz / 23.0, 0.0).r);
	float gold = dryness(base.xz);
	bool is_dry = !flower && INSTANCE_CUSTOM.g < gold * 0.85;
	v_kind = flower ? 2 : (is_dry ? 1 : 0);
	vec3 rel = (VERTEX - base) * s;
	if (is_dry) {
		rel *= vec3(1.0, 1.45, 1.0);
	}
	float tip = clamp(1.0 - UV.y, 0.0, 1.0);
	float blow = textureLod(gust, base.xz * 0.012 - wind_dir * TIME * 0.035, 0.0).r;
	float sway = wind * (sin(TIME * 2.3 + dot(base.xz, vec2(0.37, 0.23)) + INSTANCE_CUSTOM.r * 6.28) * 0.18
		+ (blow - 0.35) * 1.1);
	rel.xz += wind_dir * sway * tip * tip * 0.22 * s;
	// Trodden down round whoever walks through.
	vec2 away = base.xz - pusher.xz;
	float press = (1.0 - smoothstep(0.25, 1.2, length(away))) * step(abs(pusher.y - g.r), 1.8);
	rel.xz += normalize(away + vec2(0.0001)) * press * tip * 0.30 * s;
	rel.y *= 1.0 - press * 0.6;
	VERTEX = root + rel;
	// Lit as the ground is there.
	vec2 e = vec2(cell, 0.0);
	v_up = normalize(vec3(textureLod(heights, map_uv(base.xz - e.xy), 0.0).r - textureLod(heights, map_uv(base.xz + e.xy), 0.0).r,
		2.0 * cell, textureLod(heights, map_uv(base.xz - e.yx), 0.0).r - textureLod(heights, map_uv(base.xz + e.yx), 0.0).r));
	NORMAL = v_up;
	if (wind > 0.5) {
		// The spot's own colour near to, the turf's average further off, or
		// each far tuft would be a patch of its own.
		vec4 land = country(base.xz);
		v_ground = turf(textureLod(grass, base.xz / 3.1, mix(5.0, 9.0, smoothstep(8.0, 35.0, d))).rgb, meadow_tint(base.xz, land), gold, land.a);
	} else {
		// Shaders off: the ground is its plates' plain colours.
		v_ground = textureLod(tint, (local * lattice + 0.5) / (lattice + 1.0), 0.0).rgb;
	}
	v_shade = 1.0 + (INSTANCE_CUSTOM.g - 0.5) * 0.16 * (1.0 - smoothstep(15.0, 45.0, d));
	v_tip = tip;
	v_far = d;
}

void fragment() {
	vec4 c;
	if (v_kind == 0) {
		c = texture(tuft, UV);
	} else if (v_kind == 1) {
		c = texture(dry, UV);
	} else {
		c = texture(flowers, UV);
	}
	// Fuller further off, where the blades are thinner than a pixel.
	ALPHA = clamp(c.a * (1.0 + v_far * 0.03), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	// Blade from blade near to; further off they run together into the turf.
	float close = 1.0 - smoothstep(8.0, 38.0, v_far);
	float up = smoothstep(0.0, 0.85, v_tip);
	float blade = mix(1.0, clamp(lum(c.rgb) / 0.13, 0.55, 1.6), 0.45 * close);
	vec3 green = v_ground * v_shade * blade * mix(mix(1.0, 0.86, close), mix(1.0, 1.28, close), up);
	if (v_kind == 0) {
		ALBEDO = green;
	} else {
		// Stalks and flowers come up out of the green.
		ALBEDO = mix(green, c.rgb * (v_kind == 1 ? 1.15 : 1.4), smoothstep(0.05, 0.6, v_tip) * (v_kind == 1 ? 0.75 : 1.0));
	}
	// Both faces of a card stand in the same light.
	NORMAL = normalize((VIEW_MATRIX * vec4(v_up, 0.0)).xyz);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2 * close;
	BACKLIGHT = ALBEDO * 0.5 * v_tip * close;
}
