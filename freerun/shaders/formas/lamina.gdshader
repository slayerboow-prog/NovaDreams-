shader_type spatial;
// Láminas de la cabeza de la súper nova: pétalos de obsidiana ámbar con los cantos encendidos
render_mode unshaded, fog_disabled, blend_premul_alpha, cull_disabled, depth_draw_opaque, shadows_disabled;
uniform float fuerza = 1.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying float az;
void vertex() {
	az = COLOR.r;
	float u = UV.x;
	VERTEX += vec3(sin(TIME * 2.1 + az * 20.0), 0.0, cos(TIME * 1.8 + az * 17.0)) * 0.016 * u * u;
}
void fragment() {
	vec3 N = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	float u = UV.x, v = abs(UV.y - 0.5) * 2.0;
	vec3 arr = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float vol = pow(clamp(dot(N, normalize(vec3(-0.6, 0.0, 0.6) + arr * 0.6)), 0.0, 1.0), 1.3), fr = pow(1.0 - abs(dot(N, VIEW)), 2.0);
	float n = texture(ruido, vec2(u * 0.9 - TIME * 0.20 + az, UV.y * 0.5 + az * 3.0)).r;
	float fw = max(fwidth(UV.y) * 2.0, 1e-4);
	float canto = exp(-pow((1.0 - v) / max(0.055, fw * 1.1), 2.0) * 1.2), canto2 = exp(-pow((v - 0.66) / max(0.030, fw * 0.8), 2.0)) * smoothstep(0.15, 0.5, u) * smoothstep(0.95, 0.6, u);
	float nervio = exp(-pow((v - 0.10 - 0.25 * (n - 0.5)) / max(0.045, fw * 0.8), 2.0)) * smoothstep(0.0, 0.25, u) * smoothstep(0.85, 0.35, u);
	vec3 oro = vec3(0.84, 0.33, 0.035), cal = vec3(1.0, 0.66, 0.27);
	vec3 c = mix(vec3(0.010, 0.003, 0.002), vec3(0.170, 0.064, 0.010), vol) * (0.55 + 0.9 * n) + vec3(0.62, 0.30, 0.045) * (fr * 0.22 + 0.24 * smoothstep(0.55, 0.0, u) + 0.13 * smoothstep(0.45, 0.72, n))
		+ cal * (canto * 1.25 + canto2 * 0.60 + nervio * 0.50) + oro * exp(-(1.0 - v) * 7.0) * 0.55;
	float dest = step(abs(az - 0.0), 0.001) + step(abs(az - 0.31), 0.001);
	c += cal * dest * exp(-pow((u - 0.17) * 8.5, 2.0)) * (0.25 + exp(-v * v * 14.0) * 1.9);
	float a = smoothstep(1.0, 0.90, u) * fuerza;
	ALBEDO = c * a; ALPHA = a * mix(0.97, 0.80, u);
}
