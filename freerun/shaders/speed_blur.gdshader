shader_type canvas_item;
// Desenfoque de velocidad (alternativa al motion blur, que el renderizador Compatibility no
// tiene): desenfoque radial solo en los bordes de la pantalla. Alrededor del atleta queda una
// zona nítida, así que nunca se tapan sus animaciones. Barato: 6 muestras y solo se dibuja
// cuando hay velocidad (si no, el nodo está oculto y no copia la pantalla).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0;            // 0..1
uniform vec2 center = vec2(0.5, 0.45); // atleta en la pantalla (0..1)
uniform float aspect = 1.78;
uniform float clear_radius = 0.20;     // radio nítido alrededor del atleta
uniform int samples = 6;               // móvil: 4 (cada muestra lee toda la pantalla)

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	vec2 da = vec2(d.x * aspect, d.y);
	float m = smoothstep(clear_radius, clear_radius + 0.45, length(da)) * amount;
	if (m < 0.004) {
		COLOR = vec4(0.0);
	} else {
		float n = float(samples);
		vec2 step_uv = d * 0.075 * m / (n - 1.0);
		vec3 c = vec3(0.0);
		for (int i = 0; i < samples; i++) {
			c += texture(screen_tex, uv - step_uv * float(i)).rgb;
		}
		COLOR = vec4(c / n, 1.0);
	}
}
