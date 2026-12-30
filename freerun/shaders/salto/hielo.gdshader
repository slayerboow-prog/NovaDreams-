shader_type spatial;
// Hielo y nieve: azul hondo y limpio, con lo de dentro moviéndose al mirar, grietas finas de escarcha, estrías en las paredes,
// brillo de espejo y nieve pegada donde mira hacia arriba.
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 hondo = vec3(0.030, 0.150, 0.290);
uniform vec3 claro = vec3(0.420, 0.720, 0.880);
uniform float nieve = 0.0;            // cuánta nieve lleva encima
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 a = abs(wn);
	bool arriba = a.y > 0.6;
	vec2 q = arriba ? wp.xz : (a.x > a.z ? wp.zy : wp.xy);
	vec3 V = normalize(CAMERA_POSITION_WORLD - wp);
	vec2 par = (arriba ? V.xz : (a.x > a.z ? V.zy : V.xy)) / max(dot(V, wn), 0.35);
	float g1 = texture(ruido, q * 0.045).r;
	float g2 = texture(ruido, q * 0.17 + 0.5).g;
	float g3 = texture(ruido, q * 0.9 + 0.2).b;
	float dentro = texture(ruido, (q - par * 1.6) * 0.06 + 0.3).b;                 // lo que hay más abajo
	vec3 c = mix(hondo, claro, clamp(0.34 + (dentro - 0.5) * 0.55 + (g1 - 0.5) * 0.30, 0.0, 1.0));
	if (!arriba) {                                                                 // estrías: el glaciar baja a capas
		float es = texture(ruido, q * vec2(0.55, 0.03)).r * 0.7 + texture(ruido, q * vec2(1.7, 0.08) + 0.4).g * 0.3;
		c = mix(c, claro * 1.08, smoothstep(0.42, 0.75, es) * 0.55);
	}
	float veta = smoothstep(0.010, 0.0, abs(g2 - 0.5)) * 0.55 + smoothstep(0.006, 0.0, abs(g1 - 0.48)) * 0.45;
	c += vec3(0.75, 0.92, 1.0) * veta * 0.45;
	float chispa = step(0.985, fract(sin(dot(floor(q * 26.0), vec2(12.9, 78.2))) * 43758.5)) * smoothstep(0.55, 0.9, g3);
	float nv = clamp(smoothstep(0.62 - nieve * 0.5, 0.78 - nieve * 0.3, g1 * 0.55 + g2 * 0.45) * (0.35 + nieve * 1.1), 0.0, 1.0) * smoothstep(0.35, 0.85, wn.y);
	nv = max(nv, nieve * smoothstep(0.75, 1.0, nieve));
	c = mix(c, vec3(0.84, 0.90, 0.97) * (0.86 + 0.14 * g2), nv);
	float fr = pow(1.0 - max(dot(normalize(wn), V), 0.0), 4.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.07, 0.85, nv) + g3 * 0.05;
	SPECULAR = 0.7;
	EMISSION = (claro * (fr * 0.20 + veta * 0.05) + hondo * 0.30 + vec3(0.8, 0.95, 1.0) * chispa * 0.6) * (1.0 - nv);
	vec2 e = vec2(texture(ruido, q * 0.6).r, texture(ruido, q * 0.6 + 0.37).r) - 0.5;
	vec3 T = arriba ? vec3(1.0, 0.0, 0.0) : (a.x > a.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
	vec3 B = arriba ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wn + (T * e.x + B * e.y) * mix(0.10, 0.5, nv)), 0.0)).xyz);
}
