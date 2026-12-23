shader_type spatial;
// Standing rocks and crags: their own colour, with the ground's stone on it.
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 w;
varying vec3 wn;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 N = normalize(wn);
	vec3 tw = pow(abs(N), vec3(4.0));
	tw /= tw.x + tw.y + tw.z;
	vec3 r = texture(rock, w.zy / 6.0).rgb * tw.x + texture(rock, w.xz / 6.0).rgb * tw.y + texture(rock, w.xy / 6.0).rgb * tw.z;
	r *= 0.86 + 0.28 * smoothstep(-0.4, 0.4, sin(w.y * 1.7) * 0.5 + sin(w.y * 0.63 + 2.0));
	vec2 at = tw.x > 0.5 ? w.zy : tw.z > 0.5 ? w.xy : w.xz;
	vec2 bump = texture(rock_n, at / 6.0).rg * 2.0 - 1.0;
	vec3 t = normalize(cross(N, abs(N.y) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0)));
	vec3 q = normalize(N - t * bump.x * 0.8 + cross(N, t) * bump.y * 0.8);
	NORMAL = normalize((VIEW_MATRIX * vec4(q, 0.0)).xyz);
	ALBEDO = r * mix(vec3(0.5), COLOR.rgb, 0.8) * 2.7;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
