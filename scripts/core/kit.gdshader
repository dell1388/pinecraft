shader_type spatial;
// What Greeble's shapes are made of. Every face says what it is (CUSTOM0.z),
// how big it is (CUSTOM0.xy, half its width and height) and has its own seed;
// UV is metres from the face's middle, V along the grain. From that: grain and
// boards, worn paint, steel, stone, cloth, iron sheet, and edges that catch
// the light as if they were rounded, with no more triangles than before.
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D canvas_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;

varying flat vec4 face;
varying vec3 at;

void vertex() {
	face = CUSTOM0;
	at = VERTEX;
}

float grey(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

void fragment() {
	// Colours are picked by eye, on a screen: read as such.
	vec3 c = pow(COLOR.rgb, vec3(1.85));
	int stuff = int(face.z + 0.5);
	vec2 uv = UV;
	vec2 shift = vec2(fract(face.w * 7.31), fract(face.w * 3.77)) * 5.0;
	vec2 bump = vec2(0.0);
	float rough = 0.85;
	float metal = 0.0;
	float spec = 0.4;
	float edge_wear = 0.0;
	vec3 worn = c;
	float px = max(length(dFdx(uv)), length(dFdy(uv)));

	if (stuff == 1) {
		// Wood; a broad face is boards, laid side by side.
		vec2 p = uv + shift;
		float gap = 0.0;
		if (min(face.x, face.y) > 0.24) {
			float wide = face.x * 2.0 / max(1.0, round(face.x * 2.0 / 0.21));
			float across = (uv.x + face.x) / wide;
			float board = floor(across);
			float in_board = (fract(across) - 0.5) * wide;
			float k = fract(sin((board + face.w * 97.0) * 78.233) * 43758.5453);
			p = vec2(uv.x + board * 0.73, uv.y + k * 9.0) + shift;
			float side = wide * 0.5 - abs(in_board);
			float show = 1.0 - smoothstep(0.01, 0.05, px);
			gap = (1.0 - smoothstep(0.004, 0.012 + px, side)) * show;
			bump.x += sign(in_board) * (1.0 - smoothstep(0.0, 0.022, side)) * 0.6 * show;
			c *= mix(0.80, 1.16, k);
			// A nail at each end of a board.
			vec2 nail = vec2(abs(in_board) - wide * 0.28, face.y - abs(uv.y) - 0.05);
			c *= mix(1.0, 0.35, (1.0 - smoothstep(0.004, 0.009 + px, length(nail))) * show);
		}
		vec3 t = texture(wood, p / vec2(0.9, 1.3)).rgb;
		c *= mix(1.0, grey(t) / 0.40, 0.85);
		c *= 1.0 - gap * 0.8;
		bump += (texture(wood_n, p / vec2(0.9, 1.3)).rg * 2.0 - 1.0) * vec2(0.9, 0.5);
		worn = c * 1.55 + 0.02;
		edge_wear = 0.55;
		rough = 0.84;
		spec = 0.25;
	} else if (stuff == 8) {
		// Sawn ends: rings round a heart that is off to one side.
		float r = length(uv - (shift - 2.5) * 0.02) + texture(wood, uv + shift).g * 0.012;
		c *= 1.12 + 0.16 * sin(r * 330.0) * (1.0 - smoothstep(0.003, 0.010, px));
		rough = 0.9;
		spec = 0.2;
	} else if (stuff == 2) {
		vec2 p = (uv + shift) / 1.1;
		vec3 t = texture(iron, p).rgb;
		float rust = smoothstep(0.02, 0.10, t.r - t.b);
		c = mix(c * mix(0.72, 1.15, smoothstep(0.03, 0.10, grey(t))), vec3(0.17, 0.062, 0.025), rust * 0.55);
		bump = (texture(iron_n, p).rg * 2.0 - 1.0) * 0.5;
		metal = mix(0.65, 0.1, rust);
		rough = mix(0.46, 0.85, rust);
		spec = 0.5;
		worn = c * 1.7 + 0.03;
		edge_wear = 0.8;
	} else if (stuff == 3 || stuff == 7) {
		// Painted steel, chipped to rust here and there and bare at the edges.
		vec2 p = (uv + shift) / 1.7;
		vec3 t = texture(paint, p).rgb;
		float chip = smoothstep(0.05, 0.16, t.r - t.b);
		float dirt = texture(rock, (uv + shift) / 2.9).g;
		// Only in places, a few metres apart.
		chip *= smoothstep(0.20, 0.34, texture(rock, uv.yx / 8.3 + shift).g);
		c *= mix(0.78, 1.10, smoothstep(0.05, 0.40, dirt));
		if (stuff == 7) {
			// Corrugated sheet, ridges running down the slope.
			float show = 1.0 - smoothstep(0.012, 0.045, px);
			float a = uv.x * 6.2832 / 0.115;
			bump.x += -cos(a) * 0.75 * show;
			c *= 1.0 + 0.20 * sin(a) * show;
			// Sheets lap every so often, with rust below the lap.
			float lap = fract((uv.x + face.x) / 0.92);
			c *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.02, lap)) * show;
			chip = max(chip * 1.3, smoothstep(0.42, 0.10, dirt) * 0.35);
		}
		c = mix(c, vec3(0.16, 0.065, 0.030), clamp(chip, 0.0, 1.0) * 0.62);
		rough = mix(0.52, 0.88, chip);
		spec = 0.5;
		worn = mix(c * 1.5 + 0.02, vec3(0.20, 0.17, 0.15), 0.45);
		edge_wear = 0.75;
	} else if (stuff == 4) {
		vec2 p = (uv + shift) / 2.4;
		vec3 t = texture(rock, p).rgb;
		c *= mix(0.62, 1.42, smoothstep(0.08, 0.42, grey(t)));
		bump = (texture(rock_n, p).rg * 2.0 - 1.0) * 0.9;
		worn = c * 1.35;
		edge_wear = 0.7;
		rough = 0.93;
		spec = 0.25;
	} else if (stuff == 5) {
		bump = (texture(canvas_n, (uv + shift) / 0.8).rg * 2.0 - 1.0) * 0.8;
		// Hanging in soft folds.
		c *= 0.92 + 0.12 * sin(uv.x * 9.0 + sin(uv.y * 2.0));
		rough = 0.95;
		spec = 0.15;
	} else if (stuff == 6) {
		c *= 0.9 + 0.3 * texture(iron, (uv + shift) / 0.9).g;
		bump = (texture(canvas_n, (uv + shift) / 0.5).rg * 2.0 - 1.0) * 0.35;
		rough = 0.72;
		worn = c * 1.6 + 0.01;
		edge_wear = 0.5;
	} else if (stuff == 9) {
		// Moss, turf and leaves.
		float t = texture(rock, (uv + shift) / 0.9).g;
		c *= mix(0.55, 1.35, smoothstep(0.05, 0.40, t));
		bump = (texture(rock_n, (uv + shift) / 0.7).rg * 2.0 - 1.0);
		rough = 1.0;
		spec = 0.1;
	} else if (stuff == 10) {
		// Window glass, dark inside, with the sky across it.
		c = mix(vec3(0.012, 0.016, 0.02), vec3(0.10, 0.13, 0.15), smoothstep(-0.6, 0.8, sin((uv.x + uv.y) * 2.2 + shift.x)));
		rough = 0.06;
		spec = 0.9;
	}

	vec3 N = normalize(NORMAL);
	// The face's own directions, from how UV runs across the screen.
	vec3 dp1 = dFdx(VERTEX);
	vec3 dp2 = dFdy(VERTEX);
	vec2 du1 = dFdx(UV);
	vec2 du2 = dFdy(UV);
	float det = du1.x * du2.y - du2.x * du1.y;
	if (stuff > 0 && abs(det) > 1e-14) {
		vec3 T = normalize((dp1 * du2.y - dp2 * du1.y) * sign(det));
		vec3 B = normalize((dp2 * du1.x - dp1 * du2.x) * sign(det));
		// Edges: turned a little outward and rubbed lighter.
		if (min(face.x, face.y) > 0.0) {
			float w = clamp(min(face.x, face.y) * 0.22, 0.003, stuff == 4 ? 0.07 : 0.022);
			vec2 in_from = face.xy - abs(uv);
			vec2 e = 1.0 - smoothstep(vec2(0.0), vec2(w), in_from);
			float seen = 1.0 - smoothstep(w * 0.5, w * 2.5, px);
			bump += sign(uv) * e * 0.85 * seen;
			float rub = max(e.x, e.y) * smoothstep(0.10, 0.42, texture(rock, (uv + shift) / 0.55).g + 0.08);
			c = mix(c, worn, rub * edge_wear * seen);
		}
		NORMAL = normalize(N + T * bump.x * 0.8 + B * bump.y * 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
}
