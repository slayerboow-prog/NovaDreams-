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
	float canto = exp(-pow((0.93 - v) / max(0.075, fw * 1.4), 2.0) * 1.2), canto2 = exp(-pow((v - 0.66) / max(0.030, fw * 0.8), 2.0)) * smoothstep(0.15, 0.5, u) * smoothstep(0.95, 0.6, u);
	float nervio = exp(-pow((v - 0.10 - 0.25 * (n - 0.5)) / max(0.045, fw * 0.8), 2.0)) * smoothstep(0.0, 0.25, u) * smoothstep(0.85, 0.35, u);
	vec3 oro = vec3(0.78, 0.31, 0.045), cal = vec3(1.0, 0.72, 0.36), osc = vec3(0.060, 0.022, 0.007);
	// cristal de ámbar oscuro: el filo encendido y dos contornos que siguen la forma de la pluma; por dentro, apenas brasa
	float raiz = smoothstep(0.55, 0.0, u), punta = smoothstep(0.45, 1.0, u);
	float vs = (UV.y - 0.5) * 2.0;                               // un solo contorno en S por dentro, como un pliegue
	float lin = exp(-pow((vs - 0.42 * sin(u * 4.2 + az * 9.0) + 0.10) / max(0.040, fw), 2.0)) * smoothstep(0.02, 0.20, u) * smoothstep(0.95, 0.45, u), lin2 = 0.0;
	float corre = pow(0.5 + 0.5 * sin(u * 8.0 - TIME * 2.6 + az * 30.0), 4.0);
	vec3 c = mix(vec3(0.016, 0.006, 0.003), vec3(0.260, 0.098, 0.018), vol * (0.5 + 0.9 * n)) + oro * (fr * 0.22 + raiz * raiz * 0.22 * n + exp(-(1.0 - v) * 7.0) * 0.70) + cal * (canto * (1.25 + 0.7 * corre) + lin * (0.34 + 0.4 * corre) + lin2 * 0.26) + oro * punta * 0.10;
	float dest = step(abs(az - 0.0), 0.001) + step(abs(az - 0.31), 0.001);
	c += cal * dest * (exp(-pow((u - 0.17) * 9.0, 2.0)) * exp(-v * v * 9.0) * 0.55 + exp(-pow((u - 0.17) * 18.0, 2.0)) * exp(-v * v * 26.0) * 1.5);
	float aa = smoothstep(1.0, 1.0 - max(fw * 1.6, 0.04), v);              // el borde se funde: no se ve recortado
	float a = smoothstep(1.0, 0.72, u) * aa * fuerza;
	ALBEDO = c * a; ALPHA = a * mix(0.98, 0.55, punta);
}
