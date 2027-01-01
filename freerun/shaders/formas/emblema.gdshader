shader_type canvas_item;
// Emblema de las fusiones: cristal encendido por dentro, con el canto de luz y su resplandor
render_mode blend_premul_alpha;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float oscura = 0.0;
uniform float nova = 0.0;                  // súper nova: media de oro y media violeta
uniform float k = 1.0;                     // 0..1 se enciende desde la punta de la espada hacia las alas
uniform float vis = 1.0;                   // se apaga sin volverse gris
uniform float apagado = 0.0;               // 1 = en gris (botón sin energía)
varying vec4 md;
void vertex() { md = COLOR; }
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float n = texture(ruido, UV * 0.55 + vec2(TIME * 0.03, -TIME * 0.05)).r;
	float n2 = texture(ruido, UV * 1.7 - vec2(TIME * 0.05, TIME * 0.02)).r;
	float frente = k * 1.35 - distance(UV, vec2(0.5, 0.86)) - (n - 0.5) * 0.25;
	float m = smoothstep(0.0, 0.06, frente), q = m * (1.0 - smoothstep(0.06, 0.22, frente)) * step(k, 0.999);
	float veta = exp(-pow(abs(n2 - 0.5) * 26.0, 2.0));
	float raya = pow(0.5 + 0.5 * sin((UV.x + UV.y * 0.6) * 9.0 - TIME * 2.6), 22.0);
	float os = mix(oscura, smoothstep(0.47, 0.53, UV.x + (n - 0.5) * 0.06), nova);
	vec3 a = mix(vec3(1.0, 0.70, 0.30), vec3(1.0, 0.97, 0.88), t.g * 0.85 + veta * 0.3);
	vec3 o = mix(vec3(0.28, 0.06, 0.78), vec3(0.80, 0.42, 1.0), t.g * 0.9 + veta * 0.35 - 0.15);
	vec3 c = mix(a, o, os) + mix(vec3(1.0, 0.95, 0.8), vec3(1.0, 0.72, 1.0), os) * (t.r * 0.9 + raya * 0.5 + q * 1.5);
	vec3 h = mix(vec3(1.0, 0.52, 0.12), vec3(0.48, 0.10, 1.0), os) * t.b * (0.55 + 0.25 * n) * (1.0 - t.a);
	c = mix(c, vec3(dot(c, vec3(0.3))) * 0.45, apagado); h *= 1.0 - apagado;
	COLOR = vec4((c * t.a + h) * m, t.a * m) * md.a * vis;
}
