shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
// Espuma de la orilla: encaje blanco que avanza y se retira, más denso junto a la arena
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float ola = 0.5 + 0.5 * sin(TIME * 0.55 + (wp.x + wp.z) * 0.045); float a = texture(ruido, wp.xz * 0.23 + vec2(TIME * 0.012, -TIME * 0.009)).r; float b = texture(ruido, wp.zx * 0.71 - vec2(TIME * 0.02, 0.0)).g;
	float e = smoothstep(0.50, 0.74, a * 0.55 + b * 0.45 + 0.16 * ola); ALBEDO = vec3(0.86, 0.90, 0.91); ROUGHNESS = 0.8; ALPHA = e * 0.72 * smoothstep(0.0, 1.0, COLOR.r);
}
