shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Agua del canal: ondas, transparencia hacia la orilla, reflejo del cielo y espuma. COLOR.r = distancia a la orilla.
uniform sampler2D ondas : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	vec2 a = texture(ondas, p * 0.16 + TIME * vec2(0.030, 0.008)).xy + texture(ondas, p.yx * 0.31 - TIME * vec2(0.021, 0.028)).xy - 1.0;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float d = COLOR.r;
	vec3 c = mix(vec3(0.03, 0.30, 0.27), vec3(0.005, 0.135, 0.16), smoothstep(0.1, 0.9, d));
	float es = texture(ruido, p * 0.6 + TIME * 0.02).b;
	float espuma = smoothstep(0.75, 0.95, es * 0.7 + (1.0 - smoothstep(0.0, 0.05, d)) * 0.5) * (1.0 - smoothstep(0.02, 0.07, d)) * 0.6 + smoothstep(0.55, 1.1, COLOR.g + (es - 0.5) * 0.9) * 0.8;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(a.x * 0.13, 1.0, a.y * 0.13)), 0.0)).xyz);
	ALBEDO = mix(c, vec3(0.85, 0.92, 0.92), clamp(espuma, 0.0, 1.0) * 0.75);
	ROUGHNESS = mix(0.09, 0.8, clamp(espuma, 0.0, 1.0));
	SPECULAR = 0.55;
	ALPHA = clamp(mix(0.55, 0.86, smoothstep(0.05, 0.7, d)) + f * 0.4 + espuma * 0.4, 0.0, 1.0);
}
