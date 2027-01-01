shader_type spatial;
// Las plumas de la cabeza de la súper nova: superficies macizas con las líneas calcadas encima (R línea · G resplandor · B brasa)
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_opaque, shadows_disabled;      // maciza: nada se ve a través
uniform float fuerza = 1.0;
uniform sampler2D calco : filter_linear_mipmap, repeat_disable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 t = texture(calco, UV).rgb;
	vec3 N = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 arr = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float vol = clamp(dot(N, normalize(vec3(-0.5, 0.1, 0.7) + arr * 0.5)), 0.0, 1.0), fl = 1.0 - abs(dot(N, VIEW));
	float n = texture(ruido, UV * vec2(1.6, 1.1) + vec2(TIME * 0.02, -TIME * 0.06)).r, m = texture(ruido, UV * vec2(5.0, 2.2) + vec2(n * 0.3, -TIME * 0.05)).r;
	float fib = exp(-pow((m - 0.5) / max(0.022, fwidth(m)), 2.0));
	float late = 0.82 + 0.30 * smoothstep(0.35, 0.70, texture(ruido, vec2(UV.x * 0.5 + TIME * 0.10, UV.y * 0.6)).r);
	vec3 c = mix(vec3(0.020, 0.008, 0.004), vec3(0.090, 0.034, 0.010), vol) * (0.55 + 0.8 * n) + vec3(0.86, 0.345, 0.055) * (t.b * 2.0 * (0.30 + 0.55 * n) + t.g * 0.50) * late
		+ vec3(1.0, 0.56, 0.20) * fib * (0.05 + 0.30 * t.b) + vec3(1.0, 0.84, 0.56) * t.r * 1.5 * late + vec3(0.70, 0.30, 0.06) * pow(fl, 3.0) * 0.25;
	ALBEDO = c * fuerza;
}
