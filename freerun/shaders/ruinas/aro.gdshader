shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Aro de luz de las placas: se enciende con el peso o se vacía con el tiempo que queda.
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.3);
uniform float luz = 0.3;
uniform float resto = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = fract(atan(p.x, -p.y) / 6.28318 + 1.0);
	float aro = smoothstep(0.045, 0.02, abs(r - 0.82)) * step(a, resto);
	float halo = smoothstep(0.25, 0.0, abs(r - 0.82)) * 0.22 * step(a, resto);
	float marcas = smoothstep(0.03, 0.012, abs(r - 0.66)) * step(0.55, fract(a * 12.0)) * 0.5;
	ALBEDO = color * (aro * 1.6 + halo + marcas) * luz;
}
