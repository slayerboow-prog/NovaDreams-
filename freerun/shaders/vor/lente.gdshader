shader_type canvas_item;
// Distorsión del espacio sobre la imagen terminada. Solo existe mientras VOR se manifiesta (copiar la pantalla cuesta).
uniform sampler2D pantalla : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 centro = vec2(0.5);         // en pantalla, 0..1
uniform float radio = 0.6;               // en altos de pantalla
uniform float aspecto = 1.78;
uniform float fuerza = 0.0;
uniform float reloj = 0.0;
void fragment() {
	vec2 q = (SCREEN_UV - centro) * vec2(aspecto, 1.0) / radio; float d = length(q); float m = smoothstep(1.0, 0.35, d);
	float o = sin(d * 22.0 - reloj * 3.0) * 0.5 + sin(d * 9.0 - reloj * 1.7 + atan(q.y, q.x) * 3.0) * 0.5;
	vec2 g = q / max(d, 0.001) * smoothstep(0.0, 0.30, d) * (o * 0.013 - 0.045 * exp(-d * d * 7.0)) * fuerza * m; g.x /= aspecto;
	COLOR = vec4(texture(pantalla, SCREEN_UV + g * 1.15).r, texture(pantalla, SCREEN_UV + g).g, texture(pantalla, SCREEN_UV + g * 0.85).b, 1.0);
}
