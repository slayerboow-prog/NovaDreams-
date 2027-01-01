shader_type spatial;
render_mode blend_mix, depth_draw_opaque;
// Agua quieta al pie de la cascada: se riza en anillos desde donde cae y se vuelve espuma cerca.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec2 cae = vec2(0.5, 0.2);
uniform float radio = 8.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0 * radio;
	float d = length((UV - cae) * 2.0 * radio * vec2(0.55, 1.0));
	float n1 = texture(ruido, p * 0.10 + vec2(TIME * 0.02, -TIME * 0.035)).r;
	float n2 = texture(ruido, p * 0.23 - vec2(TIME * 0.03, TIME * 0.05)).g;
	float ola = sin(d * 3.2 - TIME * 5.0 + n1 * 5.0) * exp(-d * 0.28);
	float esp = clamp(smoothstep(3.4, 0.6, d + (n1 - 0.5) * 3.0) + smoothstep(0.66, 0.84, n1 * 0.6 + n2 * 0.5) * 0.25, 0.0, 1.0);
	float orilla = smoothstep(1.0, 0.86, length(p) / radio + (n2 - 0.5) * 0.12);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.015, 0.085, 0.085), vec3(0.82, 0.90, 0.91), esp);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4((n1 - 0.5) * 0.30 + ola * 0.14, 0.0, (n2 - 0.5) * 0.30 + ola * 0.14, 0.0)).xyz);
	ROUGHNESS = mix(0.05, 0.75, esp);
	SPECULAR = 0.6;
	ALPHA = orilla * clamp(0.82 + f * 0.2 + esp * 0.2, 0.0, 1.0);
}
