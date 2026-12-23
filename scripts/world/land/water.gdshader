shader_type spatial;
render_mode cull_disabled, depth_draw_always;
// Water: clear over the shallows, deep green-blue further out, a line of foam
// where it meets the land, and the sky in it.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D ripple : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep : source_color = vec3(0.04, 0.17, 0.24);
uniform vec3 shallow : source_color = vec3(0.22, 0.42, 0.38);

varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float far = smoothstep(40.0, 400.0, length(VERTEX));
	vec2 a = texture(ripple, w.xz / 7.0 + vec2(TIME * 0.020, 0.0)).rg * 2.0 - 1.0;
	vec2 b = texture(ripple, w.zx / 2.9 - vec2(0.0, TIME * 0.030)).rg * 2.0 - 1.0;
	vec2 long_swell = texture(ripple, w.xz / 46.0 + vec2(TIME * 0.006, TIME * 0.004)).rg * 2.0 - 1.0;
	vec3 n = normalize(vec3((a + b * 0.7) * mix(0.11, 0.03, far) + long_swell * 0.07, 1.0)).xzy;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float raw = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float z = max(0.0, VERTEX.z - v.z / v.w);
	vec2 uv = SCREEN_UV + n.xz * 0.03 * clamp(z, 0.0, 1.0);
	// Not what stands in front of the water.
	vec4 v2 = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	if (v2.z / v2.w > VERTEX.z) {
		uv = SCREEN_UV;
	}
	vec3 under = textureLod(screen_tex, uv, 0.0).rgb;
	float k = 1.0 - exp(-z * 0.55);
	vec3 c = mix(shallow, deep, clamp(z / 5.0, 0.0, 1.0));
	float foam = smoothstep(0.30, 0.0, z + a.x * 0.22) * 0.5 * (1.0 - far);
	ALBEDO = mix(c * k, vec3(0.85, 0.86, 0.80), foam);
	EMISSION = under * (1.0 - k) * (1.0 - foam) * 0.85;
	ROUGHNESS = mix(0.07, 0.22, far);
	SPECULAR = 0.6;
}
