shader_type spatial;
// Flechas que avanzan (aceleradores y cintas). `run` lo mueve el reloj del mapa: si la pieza está
// apagada las flechas se paran y se atenúan. UV.y = largo de la pieza en metros.
uniform vec4 base : source_color = vec4(0.04, 0.07, 0.14, 1.0);
uniform vec4 arrow : source_color = vec4(0.1, 0.7, 1.0, 1.0);
uniform float run = 0.0;
uniform float glow = 0.45;
uniform vec2 dims = vec2(2.0, 3.0);
uniform float pitch = 0.8;
void fragment() {
	vec2 p = (UV - 0.5) * dims;
	float v = (p.y + abs(p.x) * 0.75 + run) / pitch;
	float w = fwidth(v) + 0.001;
	float f = fract(v);
	float a = smoothstep(0.0, w, f) * (1.0 - smoothstep(0.45, 0.45 + w, f));
	a *= 1.0 - smoothstep(dims.x * 0.5 - 0.16, dims.x * 0.5 - 0.12, abs(p.x));
	ALBEDO = mix(base.rgb, arrow.rgb, a);
	EMISSION = arrow.rgb * a * glow;
	ROUGHNESS = 0.55;
}
