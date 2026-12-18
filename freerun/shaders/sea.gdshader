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

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Altura de olas finas: cuatro octavas de ruido en direcciones giradas y desplazándose con el
// viento (sin rejilla de senos que se repita); su gradiente da la normal.
float wav(vec2 p, float t) {
	float h = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 q = p * 0.35;
	for (int k = 0; k < 4; k++) {
		h += vn(q + vec2(t * 0.35, t * 0.22) * (1.0 + float(k) * 0.4)) * amp;
		q = rot * q * 2.03;
		amp *= 0.5;
	}
	return h;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	// Normal por diferencias del ruido; se suaviza con la distancia para que no centellee
	float e = 0.15;
	float h0 = wav(p, t);
	vec2 g = vec2(wav(p + vec2(e, 0.0), t) - h0, wav(p + vec2(0.0, e), t) - h0) / e;
	g += vec2(cos(p.x * 0.09 + p.y * 0.05 + t * 0.8), cos(p.y * 0.07 - t * 0.6)) * 0.08;
	g *= 0.32 * mix(1.0, 0.35, smoothstep(30.0, 260.0, dist));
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
	base *= 0.93 + 0.12 * vn(p * 0.045 + vec2(t * 0.01, 0.0));
	base = mix(base, vec3(0.03, 0.2, 0.45), smoothstep(80.0, 600.0, dist) * 0.55 * depth01);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 c = mix(base, sky_tint.rgb, fres * 0.5);
	// Crestas claras dispersas (borreguitos) en mar abierto
	c = mix(c, vec3(0.9, 0.95, 1.0), smoothstep(0.86, 0.97, h0) * 0.35 * depth01 * (1.0 - smoothstep(60.0, 220.0, dist)));
	// Espuma en la orilla: bandas que van y vienen
	float wob = sin(t * 1.1 + p.x * 0.37 + sin(p.y * 0.29 + t * 0.6) * 2.0) * 0.5 + 0.5;
	float fm = smoothstep(0.55, 1.0, foam * (0.75 + 0.25 * wob));
	c = mix(c, vec3(0.95, 0.97, 0.98), fm * 0.8);
	ALBEDO = c;
	ROUGHNESS = mix(0.04, 0.16, smoothstep(40.0, 400.0, dist));
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = mix(alpha_shallow, alpha_deep, smoothstep(0.0, 0.7, depth01)) + fm * 0.3;
}
