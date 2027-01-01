shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;
// Cortina de agua que cae por una pared: tres capas de hilos a distinta velocidad, que se deshacen hacia abajo. UV.y: de arriba (0) a abajo (1).
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float alto = 22.0;
uniform float ancho = 9.0;
uniform float fuerza = 1.0;          // 0 no cae · 1 a pleno caudal
uniform vec3 agua : source_color = vec3(0.16, 0.34, 0.38);
uniform vec3 espuma : source_color = vec3(0.86, 0.93, 0.95);
uniform float luz = 0.0;             // luz propia (dentro de la roca)
void vertex() {
	float k = texture(ruido, vec2(UV.x * 0.7, UV.y * 0.5 - TIME * 0.35)).r - 0.5;
	VERTEX += NORMAL * k * 0.55 * UV.y;
}
void fragment() {
	float x = UV.x * ancho;
	float caida = UV.y * alto;
	float y = sqrt(caida + 0.4) * 2.2;                                  // los hilos se alargan al coger velocidad
	float a = texture(ruido, vec2(x * 0.30, y * 0.20 - TIME * 0.55)).r;
	float b = texture(ruido, vec2(x * 0.85 + 0.37, y * 0.34 - TIME * 0.85)).g;
	float c = texture(ruido, vec2(x * 0.11 + 0.71, y * 0.10 - TIME * 0.30)).b;
	float hilo = smoothstep(0.36, 0.72, a * 0.55 + b * 0.55);
	float roto = mix(1.0, smoothstep(0.30, 0.62, c + a * 0.25), smoothstep(0.15, 1.0, UV.y) * 0.75);
	float lado = smoothstep(0.0, 0.16, UV.x + (a - 0.5) * 0.12) * smoothstep(1.0, 0.84, UV.x + (b - 0.5) * 0.12);
	float pie = smoothstep(0.86, 1.0, UV.y);
	float esp = clamp(hilo * 0.75 + pie * 0.6, 0.0, 1.0);
	ALBEDO = mix(agua, espuma, esp);
	EMISSION = mix(agua, espuma, esp) * luz;
	ROUGHNESS = mix(0.12, 0.7, esp);
	SPECULAR = 0.5;
	ALPHA = clamp((0.34 + hilo * 0.56 + pie * 0.25) * lado * roto, 0.0, 0.94) * smoothstep(0.0, 0.25, fuerza - (1.0 - lado) * 0.3);
}
