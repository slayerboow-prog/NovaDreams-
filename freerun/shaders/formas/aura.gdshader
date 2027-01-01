shader_type spatial;
// Neblina de energía detrás del cuerpo: recorta la silueta. Va siempre por detrás (se aleja de la cámara), así nunca tapa la cara.
render_mode unshaded, fog_disabled, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fuerza = 0.0;
uniform float oscura = 0.0;
uniform float dominado = 0.0;
uniform float nova = 0.0;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	c.xyz *= 1.0 + 0.55 / max(length(c.xyz), 0.5);
	c.xy += (UV - 0.5) * vec2(1.0, -1.0) * mix(3.6, 4.6, dominado);
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p * vec2(1.25, 0.92));
	float w = texture(ruido, p * 0.30 + vec2(0.0, TIME * 0.05)).r;
	float n = texture(ruido, p * 0.55 + vec2(w * 0.5, TIME * 0.11 + w * 0.3)).r;
	float n2 = texture(ruido, p * 1.5 + vec2(-w * 0.4, TIME * 0.17)).r;
	float nube = smoothstep(0.34, 0.74, n * 0.65 + n2 * 0.35);
	float cae = pow(max(1.0 - r, 0.0), 1.6);
	float hebra = exp(-pow(abs(n - 0.5) * 34.0, 2.0)) * smoothstep(0.42, 0.62, n2);
	vec3 a = vec3(0.80, 0.34, 0.055) * cae * (0.14 + 0.34 * nube) + vec3(0.95, 0.52, 0.16) * hebra * cae * 0.28;
	vec3 o = vec3(0.36, 0.07, 0.98) * cae * (0.14 + 0.72 * nube) + vec3(0.78, 0.44, 1.0) * hebra * cae * 0.50;
	a = mix(a, mix(a * 0.75, o * 0.42, smoothstep(0.42, 0.60, w + p.x * 0.10)), nova);
	ALBEDO = mix(a, o, oscura) * fuerza * mix(mix(1.25, 0.95, oscura), mix(2.1, 1.35, oscura), dominado);
	ALPHA = 1.0;
}
