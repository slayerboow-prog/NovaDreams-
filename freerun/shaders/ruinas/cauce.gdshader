shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
// Agua que avanza por un cauce: UV.y va de la fuente al final; llega = hasta dónde ha llegado.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float llega = 0.0;
uniform float largo = 5.0;
uniform float salto = 0.0;
void fragment() {
	float y = UV.y * largo;
	float a = texture(ruido, vec2(UV.x * 0.4, y * 0.16 - TIME * (0.35 + salto * 0.6))).b;
	float b = texture(ruido, vec2(UV.x * 0.9 + 0.4, y * 0.3 - TIME * (0.5 + salto * 0.7))).g;
	float s = smoothstep(0.5, 0.8, a * 0.6 + b * 0.5);
	float frente = llega * largo - y + (a - 0.5) * 0.8;
	if (frente < 0.0) { discard; }
	float esp = max(s * mix(0.35, 0.9, salto), smoothstep(0.7, 0.0, frente) * 0.9);
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(mix(vec3(0.02, 0.17, 0.2), vec3(0.3, 0.5, 0.52), salto * 0.7), vec3(0.88, 0.95, 0.96), esp);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((a - 0.5) * 0.5, 0.0, (b - 0.5) * 0.5, 0.0)).xyz * (1.0 - salto));
	ROUGHNESS = mix(0.08, 0.6, esp);
	SPECULAR = 0.6;
	float lado = smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	ALPHA = clamp(0.72 + f * 0.25 + esp * 0.3, 0.0, 0.96) * mix(1.0, lado * (0.5 + 0.5 * s), salto);
}
