shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Energía que se queda atrás: plasma con corazón blanco y halo suave, que se deshilacha en hebras al apagarse.
// UV.x: metros a lo largo; UV2.x: cuánto corazón tiene; UV2.y: 1 = rayo o resplandor liso; COLOR.a: lo viva que está.
float az(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ru(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(az(i), az(i + vec2(1, 0)), f.x), mix(az(i + vec2(0, 1)), az(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float b = 1.0 - abs(UV.y * 2.0 - 1.0);
	float v = COLOR.a;
	float n = ru(vec2(UV.x * 3.2 + TIME * 5.0, UV.y * 5.0)) * 0.62 + ru(vec2(UV.x * 8.0 + TIME * 9.0, UV.y * 11.0)) * 0.38;
	float q = b * 1.25 - (1.0 - v) * 0.95 - n * 0.62;                  // lo que queda de llama
	float llama = smoothstep(-0.10, 0.75, q);
	float hebra = pow(1.0 - abs(ru(vec2(UV.x * 2.3 + TIME * 3.0, UV.y * 9.0)) * 2.0 - 1.0), 5.0) * smoothstep(0.0, 0.5, q);
	float cor = smoothstep(0.42, 0.95, q) * UV2.x;
	vec3 c = COLOR.rgb * (llama * llama * 0.85 + hebra * 0.55 + 0.10 * b * b) + vec3(1.35) * cor;
	float liso = b * b;
	vec3 r = COLOR.rgb * liso + vec3(1.5) * smoothstep(0.45, 0.8, b) * UV2.x;
	ALBEDO = mix(c, r, UV2.y);
	ALPHA = mix(smoothstep(0.0, 0.25, v), v, UV2.y);
}
