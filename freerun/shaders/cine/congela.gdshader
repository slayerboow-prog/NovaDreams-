shader_type canvas_item;
// Imagen congelada de presentación: lo que hay en pantalla pierde el color y gana contraste, con los bordes oscuros
uniform sampler2D pantalla : hint_screen_texture, filter_linear, repeat_disable;
uniform float fuerza = 0.0;

void fragment() {
	vec3 c = texture(pantalla, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 g = vec3(l) * vec3(1.05, 1.0, 0.92);
	g = clamp((g - 0.5) * 1.22 + 0.5, 0.0, 1.0);
	vec2 q = SCREEN_UV - 0.5;
	g *= 1.0 - dot(q, q) * 1.25;
	COLOR = vec4(mix(c, g, fuerza), 1.0);
}
