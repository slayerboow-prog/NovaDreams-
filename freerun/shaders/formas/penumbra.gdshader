shader_type spatial;
// La fusión apaga el mundo: todo se oscurece menos lo que rodea al que se transforma
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform float fuerza = 0.0;
uniform vec3 tinte = vec3(0.02, 0.012, 0.006);
uniform vec2 a = vec2(0.5);                // cabeza y pies en la pantalla
uniform vec2 b = vec2(0.5);
uniform float radio = 0.14;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0); }
void fragment() {
	float asp = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec2 p = SCREEN_UV * vec2(asp, 1.0), q = a * vec2(asp, 1.0), s = b * vec2(asp, 1.0) - q;
	float h = clamp(dot(p - q, s) / max(dot(s, s), 1e-5), 0.0, 1.0);
	float d = length(p - q - s * h);
	ALBEDO = tinte;
	ALPHA = fuerza * mix(0.18, 0.93, smoothstep(radio * 0.35, radio * 2.6, d));
}
