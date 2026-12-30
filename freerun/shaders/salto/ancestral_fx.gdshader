shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Las luces de un Ancestral. modo 0: haz de luz · 1: galaxia que gira · 2: velo
uniform int modo = 0;
uniform vec4 tono : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float fuerza = 1.0;

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float a = 0.0;
	vec3 c = tono.rgb;
	if (modo == 0) {
		float x = 1.0 - abs(uv.x * 2.0 - 1.0);
		a = x * x * x * pow(1.0 - uv.y, 1.6);
	} else if (modo == 1) {
		vec2 p = uv * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x) + TIME * 0.12;
		float brazos = 0.5 + 0.5 * cos(2.0 * ang - 8.0 * log(r + 0.06));
		float nucleo = exp(-r * r * 26.0);
		float disco = exp(-r * 2.6) * smoothstep(1.0, 0.7, r);
		vec2 q = vec2(cos(ang), sin(ang)) * r;
		float est = step(0.965, azar(floor(q * 46.0))) * smoothstep(1.0, 0.3, r);
		a = nucleo * 2.4 + disco * (0.18 + pow(brazos, 2.2) * 1.5) + est * 0.8 * (0.4 + brazos);
		c = mix(tono.rgb, vec3(0.55, 0.62, 1.0), smoothstep(0.12, 0.8, r) * 0.75);
		c = mix(c, vec3(1.0, 0.96, 0.88), clamp(nucleo * 1.6, 0.0, 1.0));
	} else {
		float hilos = 0.5 + 0.5 * sin(uv.x * 17.0 + sin(uv.y * 4.0 + TIME * 0.3) * 2.6 + sin(uv.y * 11.0) * 0.8);
		float fino = 0.5 + 0.5 * sin(uv.x * 61.0 + uv.y * 3.0);
		a = pow(sin(uv.y * 3.14159), 0.6) * sin(uv.x * 3.14159) * (0.30 + 0.45 * hilos * hilos + 0.25 * fino * hilos);
	}
	ALBEDO = c * fuerza;
	ALPHA = clamp(a, 0.0, 1.0) * tono.a;
}
