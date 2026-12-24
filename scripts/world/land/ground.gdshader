shader_type spatial;
// The ground: painted earth over the land's own plates. The plates stay as
// they are (you stand on what you see); only the light is worked out from the
// smooth lie of the land, so the seams between them do not show.
#include "res://scripts/world/land/ground.gdshaderinc"

uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_red : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D snow_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
// 1 for a road's own strip: UV.x is then metres off its middle.
uniform float road = 0.0;
uniform float road_half = 4.8;

varying vec3 w;
varying vec3 flat_n;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	flat_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Over and over at several sizes, the small one fading with distance, and one
// of them turned, so that the tiling does not show from near or far.
vec3 two(sampler2D t, vec2 p, float far) {
	const mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec3 near = mix(texture(t, p).rgb, texture(t, turn * p * 0.37 + 0.21).rgb, 0.45);
	if (far <= 0.0) {
		return near;
	}
	vec3 wide = mix(near, texture(t, turn * p * 0.083 + 0.4).rgb * 0.55 + textureLod(t, p * 0.02, 5.0).rgb * 0.45, min(far, 1.0) * 0.92);
	// From a hilltop or the air even the widest pattern shows as a grid: only
	// its colour is left there, and the land's own drifts do the rest.
	return far <= 1.0 ? wide : mix(wide, textureLod(t, vec2(0.5), 12.0).rgb, (far - 1.0) * 0.9);
}

// Rock on the ground's three faces, `size` metres a tile.
vec3 faces(sampler2D t, vec3 tw, float size, float far) {
	vec3 near = texture(t, w.zy / size).rgb * tw.x + texture(t, w.xz / size).rgb * tw.y + texture(t, w.xy / size).rgb * tw.z;
	if (far <= 0.0) {
		return near;
	}
	const mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float wide = size * 7.3;
	vec3 big = texture(t, turn * w.zy / wide).rgb * tw.x + texture(t, turn * w.xz / wide).rgb * tw.y + texture(t, turn * w.xy / wide).rgb * tw.z;
	vec3 plain = textureLod(t, vec2(0.5), 12.0).rgb;
	float patches = 0.72 + 0.56 * textureLod(drift, w.xz / 137.0 + w.y / 90.0, 0.0).r;
	return mix(near, mix(big, plain, 0.45 + 0.45 * max(far - 1.0, 0.0)) * patches, min(far, 1.0) * 0.9);
}

vec3 smooth_normal(vec2 p) {
	vec2 e = vec2(cell, 0.0);
	float l = textureLod(heights, map_uv(p - e.xy), 0.0).r;
	float r = textureLod(heights, map_uv(p + e.xy), 0.0).r;
	float d = textureLod(heights, map_uv(p - e.yx), 0.0).r;
	float u = textureLod(heights, map_uv(p + e.yx), 0.0).r;
	return normalize(vec3(l - r, 2.0 * cell, d - u));
}

void fragment() {
	vec2 p = w.xz;
	float dist = length(VERTEX);
	// 0 close by, 1 a way off, 2 from the air.
	float far = smoothstep(30.0, 140.0, dist) + smoothstep(250.0, 900.0, dist);
	vec3 fn = normalize(flat_n);
	vec3 sn = smooth_normal(p);
	// Crags keep some of their facets; soft ground keeps none.
	vec3 N = normalize(mix(sn, fn, road > 0.5 ? 0.3 : 0.10 + 0.22 * smoothstep(0.9, 0.6, fn.y)));
	vec4 land = country(p);
	vec3 paint = texture(painted, map_uv(p)).rgb;
	float rough = mix(texture(dirt, p / 19.0 + 0.3).g, textureLod(dirt, vec2(0.5), 12.0).g, min(far, 1.0) * 0.8);

	vec3 tint = meadow_tint(p, land);
	vec3 g = turf(two(grass, p / 3.1, far), tint, dryness(p), land.a);
	vec3 d = two(dirt, p / 2.7, far);
	vec3 s = two(sand, p / 4.2, far) * 0.88;
	vec3 white = two(snow, p / 5.0, far) * vec3(0.64, 0.68, 0.74);

	vec3 tw = pow(abs(N), vec3(4.0));
	tw /= tw.x + tw.y + tw.z;
	vec3 r = faces(rock, tw, 6.0, far);
	vec3 rr = faces(rock_red, tw, 7.0, far);
	r = mix(r, rr, land.r);
	// Beds in the rock, wavering.
	r *= 0.82 + 0.36 * smoothstep(-0.4, 0.4, sin(w.y * 1.7 + rough * 9.0) * 0.5 + sin(w.y * 0.63 + textureLod(drift, p / 60.0, 0.0).r * 7.0));

	float hs = max(land.r, paint.r * (1.0 - land.g)) + (lum(s) - 0.55) * 0.32;
	float hn = land.g + (lum(white) - 0.7) * 0.16;
	float is_sand = smoothstep(0.42, 0.58, hs);
	float is_snow = smoothstep(0.42, 0.58, hn);
	vec3 c = mix(g, s, is_sand);
	vec3 nm = mix(texture(grass_n, p / 3.1).rgb, texture(sand_n, p / 4.2).rgb, is_sand);
	// Sheet ice: blue and glassy, clear and cloudy by turns, cracked, with snow
	// blown over it here and there.
	float ice = 0.0;
	if (is_snow > 0.0 && road < 0.5) {
		float cloud = textureLod(drift, p / 47.0 + 0.13, 0.0).r;
		float blown = smoothstep(0.60, 0.72, textureLod(drift, p / 83.0 + 0.6, 0.0).r + (lum(white) - 0.55) * 0.3);
		ice = smoothstep(0.42, 0.58, frozen(p) + (lum(white) - 0.55) * 0.16) * (1.0 - blown * 0.75);
		float crack = max(1.0 - smoothstep(0.0, 0.010, abs(textureLod(drift, p / 31.0, 0.0).r - 0.5)),
			1.0 - smoothstep(0.0, 0.007, abs(textureLod(drift, p.yx / 19.0 + 0.37, 0.0).r - 0.46)));
		vec3 sheet = mix(vec3(0.16, 0.36, 0.50), vec3(0.36, 0.56, 0.68), smoothstep(0.3, 0.7, cloud));
		sheet = mix(sheet, vec3(0.62, 0.74, 0.82), crack * 0.6 * (1.0 - min(far, 1.0) * 0.8));
		white = mix(white, sheet, ice);
	}
	c = mix(c, white, is_snow);
	nm = mix(nm, mix(texture(snow_n, p / 5.0).rgb, vec3(0.5, 0.5, 1.0), ice * 0.9), is_snow);

	// Worn earth: yards, and the roads with a pair of ruts.
	float wear = smoothstep(0.38, 0.62, paint.g + (lum(d) - 0.22) * 0.9 + (rough - 0.22) * 1.2 - 0.05) * (1.0 - is_sand * 0.6);
	float rut = 0.0;
	if (road > 0.5) {
		float off = abs(UV.x);
		wear = 1.0 - smoothstep(road_half - 0.6, road_half + 0.9, off + (rough - 0.22) * 4.0 + (lum(d) - 0.25) * 2.0);
		rut = exp(-pow((off - road_half * 0.42) / 0.38, 2.0));
	}
	vec3 dd = d * mix(vec3(1.0), vec3(1.25, 1.02, 0.78), is_sand) * mix(1.0, 0.68, rut);
	dd = mix(dd, white * 0.86 + dd * 0.10, is_snow * 0.75 * (1.0 - rut * 0.55));
	if (road > 0.5) {
		// Green down the middle of it, here and there.
		float middle = 1.0 - smoothstep(0.1, 0.8, abs(UV.x) + (rough - 0.22) * 2.0);
		dd = mix(dd, mix(g, s, is_sand), middle * 0.5 * (1.0 - is_snow) * smoothstep(0.45, 0.6, textureLod(drift, p / 43.0, 0.0).r));
	}
	c = mix(c, dd, wear);
	nm = mix(nm, texture(dirt_n, p / 2.7).rgb, wear);

	// Bare rock where it is steep.
	float steep = smoothstep(0.80, 0.66, N.y + (lum(r) - 0.25) * 0.35 + (rough - 0.22) * 0.3) * (1.0 - road);
	c = mix(c, r, steep);
	nm = mix(nm, texture(rock_n, (tw.x > 0.5 ? w.zy : tw.z > 0.5 ? w.xy : w.xz) / 6.0).rgb, steep);
	// Scorched ground, black glass and cinders.
	c = mix(c, r * vec3(0.34, 0.29, 0.30), paint.b * (1.0 - is_snow));

	float wet = smoothstep(0.65, 0.0, w.y) * (1.0 - is_snow) * step(0.02, paint.r + step(w.y, 0.0));
	c *= mix(1.0, 0.58, wet);

	vec3 t = normalize(cross(N, vec3(0.0, 0.0, 1.0)));
	vec3 b = cross(N, t);
	vec2 bump = (nm.xy * 2.0 - 1.0) * mix(0.85, 0.12, min(far, 1.0));
	vec3 q = normalize(-t * bump.x + b * bump.y + N);
	NORMAL = normalize((VIEW_MATRIX * vec4(q, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.94, 0.62, is_snow * (1.0 - steep)), 0.5, wet * 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.16, ice * is_snow * (1.0 - steep));
	SPECULAR = mix(0.3, 0.6, ice * is_snow);
}
