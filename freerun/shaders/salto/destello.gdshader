shader_type canvas_item;
// Al atravesar un portal: los bordes de la pantalla estallan en luz violeta y cristal, y el centro queda limpio
uniform float fuerza = 0.0;
uniform float calido = 0.0;           // 0: violeta de portal · 1: naranja de fuego
uniform float lleno = 0.0;            // 1: toda la pantalla (cuando el portal te traga)
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void fragment() {
	vec2 u = (UV - 0.5) * 2.0;
	float l = length(u * vec2(0.9, 1.0));
	float a = atan(u.y, u.x);
	float fac = h(vec2(floor(a * 9.0), 3.0));                       // facetas, como mirar por un cristal roto
	float borde = smoothstep(0.55 - fuerza * 0.35 - fac * 0.18, 1.25 - fuerza * 0.25, l);
	float k = clamp(max(borde * fuerza * 1.5, lleno), 0.0, 1.0);
	vec3 c = mix(mix(vec3(0.42, 0.20, 1.0), vec3(1.0, 0.46, 0.14), calido), mix(vec3(0.93, 0.90, 1.0), vec3(1.0, 0.95, 0.82), calido), clamp(k * (0.6 + 0.6 * fac) + lleno * 0.5, 0.0, 1.0));
	COLOR = vec4(c, k);
}
