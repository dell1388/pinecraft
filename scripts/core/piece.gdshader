shader_type spatial;
render_mode cull_disabled;
// Things with no layout of their own, given a real surface by where each point
// is in the model: loose lumber, metal and stone, ore's host rock, cave walls,
// gravel yards. Kinds: 0 stone, 1 sawn wood, 2 metal, 3 earth, 4 cloth,
// 5 leather, 6 hair, 7 plaid cloth, 8 plain (skin).
uniform vec4 color : source_color = vec4(1.0);
uniform int kind = 0;
// Vertex colours come in linear light (ore) or as picked (caves).
uniform bool screen_colors = false;
uniform float scale = 1.0;
uniform float shine = 0.0;
uniform float glow = 0.0;
// Half the size of a box whose edges are to be worn, or nothing.
uniform vec3 half_size = vec3(0.0);
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D canvas_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leather_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 at;
varying vec3 mn;

void vertex() {
	at = VERTEX;
	mn = NORMAL;
}

void fragment() {
	vec3 c = color.rgb * (screen_colors ? pow(COLOR.rgb, vec3(1.7)) : COLOR.rgb);
	vec3 n = normalize(mn);
	vec3 a = abs(n);
	// The face it mostly looks along, and the two ways across that.
	int ax = a.x > a.y && a.x > a.z ? 0 : (a.y > a.z ? 1 : 2);
	vec2 uv = ax == 0 ? at.zy : (ax == 1 ? at.xz : at.xy);
	vec3 T = ax == 0 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 B = ax == 1 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	uv *= scale;
	vec2 bump = vec2(0.0);
	float rough = 0.9;
	float metal = 0.0;
	float spec = 0.3;
	if (kind == 0) {
		float t = texture(rock, uv / 1.9).g;
		c *= mix(0.55, 1.40, smoothstep(0.06, 0.42, t));
		bump = (texture(rock_n, uv / 1.9).rg * 2.0 - 1.0) * 0.9;
	} else if (kind == 1) {
		// Grain along the longest side.
		int long_ax = half_size.x > half_size.y && half_size.x > half_size.z ? 0 : (half_size.y > half_size.z ? 1 : 2);
		if (ax == long_ax) {
			float r = length(uv - vec2(0.013, -0.02)) + texture(wood, uv * 2.0).g * 0.01;
			c *= 0.92 + 0.13 * sin(r * 300.0) * (1.0 - smoothstep(0.003, 0.010, length(dx) + length(dy)));
		} else {
			vec2 p = (ax == 0 && long_ax == 2) || (ax == 1 && long_ax == 0) || (ax == 2 && long_ax == 0) ? uv.yx : uv;
			vec2 q = p / vec2(0.8, 1.2) + float(ax) * 0.37;
			c *= mix(0.62, 1.22, smoothstep(0.18, 0.62, texture(wood, q).g));
			vec2 m = (texture(wood_n, q).rg * 2.0 - 1.0) * 0.8;
			bump = p == uv ? m : m.yx;
		}
		rough = 0.8;
	} else if (kind == 2) {
		float t = texture(iron, uv / 0.7).g;
		c *= mix(0.80, 1.15, smoothstep(0.03, 0.10, t));
		bump = (texture(iron_n, uv / 0.7).rg * 2.0 - 1.0) * 0.4;
		metal = 0.8;
		rough = 0.42;
		spec = 0.6;
	} else if (kind == 3) {
		c *= texture(dirt, uv / 2.3).rgb / vec3(0.30, 0.22, 0.15) * 0.9;
		bump = texture(rock_n, uv / 1.4).rg * 2.0 - 1.0;
		rough = 1.0;
	} else if (kind == 4 || kind == 7) {
		if (kind == 7) {
			// Buffalo check: dark bands both ways, darkest where they cross.
			vec2 s = step(0.5, fract(uv / 0.115 + 0.1));
			c *= mix(1.15, 0.16, (s.x + s.y) * 0.5);
		}
		bump = (texture(canvas_n, uv / 0.22).rg * 2.0 - 1.0) * 0.9;
		c *= mix(0.80, 1.12, smoothstep(0.08, 0.40, texture(rock, uv / 0.7).g));
		rough = 0.95;
		spec = 0.15;
	} else if (kind == 5) {
		bump = (texture(leather_n, uv / 0.35).rg * 2.0 - 1.0) * 0.8;
		c *= mix(0.70, 1.20, smoothstep(0.08, 0.40, texture(rock, uv / 0.5).g));
		rough = 0.55;
		spec = 0.45;
	} else if (kind == 6) {
		vec2 q = uv / vec2(0.10, 0.45);
		c *= mix(0.55, 1.35, smoothstep(0.15, 0.62, texture(wood, q).g));
		bump = (texture(wood_n, q).rg * 2.0 - 1.0) * 1.2;
		rough = 0.75;
	} else {
		c *= mix(0.92, 1.05, smoothstep(0.08, 0.40, texture(rock, uv / 0.4).g));
		rough = 0.62;
		spec = 0.4;
	}
	if (half_size.x > 0.0) {
		float w = clamp(min(half_size.x, min(half_size.y, half_size.z)) * 0.2, 0.003, 0.02);
		vec3 e = 1.0 - smoothstep(vec3(0.0), vec3(w), half_size - abs(at));
		e[ax] = 0.0;
		float px = length(fwidth(at));
		float seen = 1.0 - smoothstep(w * 0.5, w * 2.5, px);
		n = normalize(n + sign(at) * e * 0.7 * seen);
		c *= 1.0 + 0.35 * max(e.x, max(e.y, e.z)) * seen;
	}
	n = normalize(n + (T * bump.x + B * bump.y) * 0.7 * (1.0 - shine * 0.8));
	NORMAL = normalize(MODEL_NORMAL_MATRIX * n);
	NORMAL = normalize(mat3(VIEW_MATRIX) * NORMAL);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.10, shine);
	METALLIC = metal;
	SPECULAR = mix(spec, 0.7, shine);
	EMISSION = c * glow;
}
