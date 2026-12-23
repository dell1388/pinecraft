shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
// Tufts of grass, dry stalks and wild flowers: crossed cards, stood on the
// ground by the chunk's own little picture of it (see GrassField.gd).
#include "res://scripts/world/land/ground.gdshaderinc"

uniform sampler2D ground : filter_linear, repeat_disable;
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

varying vec3 v_tint;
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
	vec3 root = vec3(base.x, g.r, base.z);
	bool flower = INSTANCE_CUSTOM.b > 0.5;
	float want = flower ? g.b : g.g;
	float d = distance(root, CAMERA_POSITION_WORLD);
	float s = step(INSTANCE_CUSTOM.r, want) * step(INSTANCE_CUSTOM.a, keep(d)) * (1.0 - smoothstep(gone.x, gone.y, d));
	// A little shorter where the ground is only just grassy; and the fewer
	// that are drawn further off, the bigger, so the meadow stays as full.
	s *= mix(0.55, 1.0, smoothstep(0.0, 0.6, want)) * (1.0 + d / 55.0);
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
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_tint = is_dry ? vec3(1.05, 1.0, 0.92) : meadow_tint(base.xz, country(base.xz)) * mix(0.9, 1.1, INSTANCE_CUSTOM.g);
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
	// Dark down among the roots.
	ALBEDO = c.rgb * v_tint * mix(0.72, 1.55, smoothstep(0.0, 0.8, v_tip));
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	BACKLIGHT = (v_kind == 1 ? vec3(0.42, 0.30, 0.12) : vec3(0.20, 0.24, 0.06)) * v_tip;
}
