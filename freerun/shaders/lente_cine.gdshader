shader_type canvas_item;
render_mode blend_mul, unshaded;
// LENTE DE CINE: lo que hace un objetivo de verdad y no hace una cámara de juego. Caída de luz hacia las esquinas
// (viñeteado óptico, cos⁴), un punto de calidez en las luces y frío en los bordes, y grano fino que respira.
// Multiplica la imagen: no lee la pantalla, así que en móvil cuesta lo que un rectángulo.
uniform float fuerza = 1.0;        // 0..1 todo el efecto
uniform float bandas = 0.0;        // 0..1 bandas de cine (2,39:1) en los planos épicos
uniform float aspecto = 1.78;
uniform float grano = 0.035;

float azar(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = (uv - vec2(0.5, 0.5)) * vec2(1.0, 1.0 / aspecto) * 2.0;      // círculo de imagen del objetivo
	float r2 = dot(d, d);
	float c = 1.0 / (1.0 + r2 * 0.42);
	float vin = mix(1.0, c * c, 0.62 * fuerza);                            // cos⁴ suavizado: esquinas ~-0,6 EV
	vec3 tinte = mix(vec3(1.0), vec3(0.965, 0.985, 1.02), smoothstep(0.25, 1.1, r2) * fuerza);   // bordes un punto fríos
	float g = azar(floor(FRAGCOORD.xy * 0.75) + floor(TIME * 24.0) * 17.0) - 0.5;
	vec3 col = tinte * vin * (1.0 + g * grano * fuerza);
	// bandas: alto visible = ancho / 2,39
	float visible = clamp(aspecto / 2.39, 0.0, 1.0);
	float borde = (1.0 - visible) * 0.5 * bandas;
	float dentro = smoothstep(borde - 0.002, borde + 0.002, min(uv.y, 1.0 - uv.y));
	COLOR = vec4(min(col, vec3(1.0)) * dentro, 1.0);
}
