shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;
// Mar mediterráneo: turquesa en lo poco profundo, azul oscuro en lo profundo (la profundidad va
// en el color de vértice: R = 0 orilla .. 1 profundo; G = espuma de orilla). Oleaje suave en el
// vértice, ondas finas en la normal, reflejo de cielo por fresnel y algo de transparencia.

uniform vec4 shallow : source_color = vec4(0.18, 0.78, 0.78, 1.0);
uniform vec4 deep : source_color = vec4(0.04, 0.22, 0.42, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.7, 0.82, 0.95, 1.0);
uniform float wave_height = 0.12;
uniform float alpha_shallow = 0.55;
uniform float alpha_deep = 0.93;
uniform float depth_override = -1.0;   // >= 0: profundidad fija y sin espuma (pozas sin color de vértice)

varying vec3 wpos;
varying float depth01;
varying float foam;

float h2(vec2 p) {
	return sin(p.x * 0.35 + TIME * 0.9) * 0.5 + sin(p.y * 0.27 - TIME * 0.7) * 0.35 + sin((p.x + p.y) * 0.6 + TIME * 1.6) * 0.15;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	depth01 = depth_override >= 0.0 ? depth_override : COLOR.r;
	foam = depth_override >= 0.0 ? 0.0 : COLOR.g;
	VERTEX.y += h2(wpos.xz) * wave_height * (0.35 + 0.65 * depth01);
}

void fragment() {
	vec2 p = wpos.xz;
	// Normal de ondas finas (derivada analítica de unas pocas sinusoides)
	float t = TIME;
	vec2 g = vec2(cos(p.x * 1.3 + t * 1.7) * 0.6 + cos((p.x + p.y) * 2.1 + t * 2.3) * 0.4,
		cos(p.y * 1.1 - t * 1.4) * 0.6 + cos((p.x - p.y) * 1.7 - t * 1.9) * 0.4) * 0.06;
	vec3 nw = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 base = mix(shallow.rgb, deep.rgb, smoothstep(0.0, 1.0, depth01));
	// Manchas grandes de color (corrientes, fondos distintos) y oleaje ancho que se ve de lejos
	float patch = sin(p.x * 0.013 + sin(p.y * 0.011) * 2.0) * 0.5 + sin(p.y * 0.017 - p.x * 0.006 + 1.7) * 0.5;
	base *= 0.88 + 0.16 * patch;
	base = mix(base, base * vec3(0.85, 1.05, 1.08), smoothstep(-0.4, 0.8, patch) * 0.35 * depth01);
	float swell = sin(p.x * 0.09 + p.y * 0.05 + t * 0.8) * 0.5 + 0.5;
	base *= 0.94 + 0.08 * swell;
	// Más saturado y profundo hacia el horizonte (el agua lejana no se ve blanquecina)
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	base = mix(base, vec3(0.03, 0.2, 0.45), smoothstep(80.0, 600.0, dist) * 0.55 * depth01);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 c = mix(base, sky_tint.rgb, fres * 0.42);
	// Espuma en la orilla: bandas que van y vienen
	float wob = sin(t * 1.1 + p.x * 0.37 + sin(p.y * 0.29 + t * 0.6) * 2.0) * 0.5 + 0.5;
	float fm = smoothstep(0.55, 1.0, foam * (0.75 + 0.25 * wob));
	c = mix(c, vec3(0.95, 0.97, 0.98), fm * 0.8);
	ALBEDO = c;
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = mix(alpha_shallow, alpha_deep, smoothstep(0.0, 0.7, depth01)) + fm * 0.3;
}
