shader_type spatial;
render_mode cull_back;
// Piedra que solo existe a la vista donde le da la llama: el resto se deshace en motas.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 llama = vec3(0.0);
uniform vec3 pies = vec3(0.0);
uniform float radio = 8.0;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	vec3 a = abs(wn);
	vec2 q = a.y > 0.6 ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	float n = texture(ruido, q * 0.9).r;
	float d = min(distance(wp, llama) / radio, distance(wp, pies) / 2.6);
	float v = 1.0 - smoothstep(0.55, 1.0, d + (n - 0.5) * 0.35);
	if (v < n * 0.9 + 0.02) { discard; }
	float filo = smoothstep(0.30, 0.0, v - n * 0.9);
	ALBEDO = texture(tex, q * 0.35).rgb * vec3(0.62, 0.52, 0.42);
	EMISSION = vec3(1.0, 0.55, 0.16) * (filo * 2.2 + pow(v, 3.0) * 0.05);
	ROUGHNESS = 0.85;
}
