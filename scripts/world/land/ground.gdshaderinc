// The land's look, shared by the ground, the roads and the grass, so that a
// tuft and the earth it stands on always agree. Everything is read from the
// map's own grids (see LandLook.gd): heights, biomes and a painted map of
// shore, worn earth and scorched ground.
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D biomes : filter_nearest, repeat_disable;
uniform sampler2D painted : filter_linear, repeat_disable;
uniform sampler2D drift : filter_linear_mipmap, repeat_enable;
uniform float map_half = 2400.0;
uniform float cell = 6.0;
uniform float points = 801.0;

vec2 map_uv(vec2 p) {
	return ((p + map_half) / cell + 0.5) / points;
}

// Sand, snow, cool country (taiga and mountain), marsh. What is left is meadow.
vec4 one_country(ivec2 at) {
	int b = int(texelFetch(biomes, clamp(at, ivec2(0), ivec2(int(points) - 1)), 0).r * 255.0 + 0.5);
	return vec4(b == 2 ? 1.0 : 0.0, (b == 5 || b == 6) ? 1.0 : 0.0, (b == 3 || b == 4) ? 1.0 : 0.0, b == 1 ? 1.0 : 0.0);
}

vec4 country(vec2 p) {
	// Wandering borders rather than the grid's.
	vec2 wander = vec2(textureLod(drift, p / 90.0, 0.0).r, textureLod(drift, p.yx / 90.0 + 0.4, 0.0).r) - 0.5;
	vec2 g = (p + map_half) / cell + wander * 3.0;
	ivec2 i = ivec2(floor(g));
	vec2 f = smoothstep(0.0, 1.0, fract(g));
	return mix(mix(one_country(i), one_country(i + ivec2(1, 0)), f.x),
		mix(one_country(i + ivec2(0, 1)), one_country(i + ivec2(1, 1)), f.x), f.y);
}

// How much of the ground there is sheet ice, 0 to 1.
float one_frozen(ivec2 at) {
	return int(texelFetch(biomes, clamp(at, ivec2(0), ivec2(int(points) - 1)), 0).r * 255.0 + 0.5) == 6 ? 1.0 : 0.0;
}

float frozen(vec2 p) {
	vec2 wander = vec2(textureLod(drift, p / 90.0, 0.0).r, textureLod(drift, p.yx / 90.0 + 0.4, 0.0).r) - 0.5;
	vec2 g = (p + map_half) / cell + wander * 3.0;
	ivec2 i = ivec2(floor(g));
	vec2 f = smoothstep(0.0, 1.0, fract(g));
	return mix(mix(one_frozen(i), one_frozen(i + ivec2(1, 0)), f.x),
		mix(one_frozen(i + ivec2(0, 1)), one_frozen(i + ivec2(1, 1)), f.x), f.y);
}

// How far a spot has dried to gold, 0 to 1: long drifts across a meadow.
float dryness(vec2 p) {
	float wide = textureLod(drift, p / 170.0, 0.0).r;
	float near = textureLod(drift, p / 37.0 + 0.3, 0.0).r;
	return smoothstep(0.54, 0.74, wide * 0.62 + near * 0.38);
}

float lum(vec3 c) {
	return dot(c, vec3(0.3, 0.6, 0.1));
}

// The turf's own colour, from its painted texture: what the ground is under
// the grass, and so what the grass on it is coloured by.
vec3 turf(vec3 painted_grass, vec3 tint, float gold, float marsh) {
	vec3 g = painted_grass * tint * 0.95;
	return mix(g, vec3(lum(g)) * vec3(1.95, 1.42, 0.55), gold * 0.55 * (1.0 - marsh));
}

// What the grass is tinted by, there: sunny and shaded green, gold where dry,
// bluer in the cold country, browner in the marsh.
vec3 meadow_tint(vec2 p, vec4 land) {
	float a = textureLod(drift, p / 61.0 + 0.17, 0.0).r;
	vec3 t = mix(vec3(1.06, 1.0, 0.74), vec3(0.82, 0.98, 0.80), smoothstep(0.3, 0.7, a));
	t = mix(t, t * vec3(0.74, 0.88, 0.92), land.b);
	return mix(t, t * vec3(0.86, 0.78, 0.62), land.a);
}
