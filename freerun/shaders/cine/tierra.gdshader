shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// La Tierra desde el espacio, con el mapa de verdad: de noche, las luces de las ciudades; hacia poniente, el día; nubes finas
// y el aire azul en el borde. El mapa cubre del Atlántico a Oriente Medio y del ecuador al Ártico; lo demás es mar.
uniform sampler2D noche : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D dia : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform vec3 sol = vec3(-0.917, -0.391, -0.08);           // hacia el sol, en las medidas del planeta (está poniéndose por el Atlántico)
uniform float destello = 0.0;                             // el fogonazo donde entra el meteorito
uniform vec3 destello_en = vec3(0.0, 1.0, 0.0);
varying vec3 ln;
varying vec3 wn;
varying vec3 wp;

void vertex() {
	ln = normalize(VERTEX);
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(ln);
	float lat = degrees(asin(clamp(n.y, -1.0, 1.0)));
	float lon = degrees(atan(n.x, n.z));
	vec2 uv = vec2((lon + 70.0) / 120.0, (70.0 - lat) / 75.0);
	float dentro = smoothstep(0.0, 0.03, uv.x) * smoothstep(1.0, 0.97, uv.x) * smoothstep(0.0, 0.03, uv.y) * smoothstep(1.0, 0.97, uv.y);
	vec3 de_noche = mix(vec3(0.004, 0.006, 0.02), texture(noche, uv).rgb, dentro);
	vec3 de_dia = mix(vec3(0.02, 0.07, 0.19), texture(dia, uv).rgb, dentro);
	float luz = smoothstep(-0.10, 0.24, dot(n, normalize(sol)));
	// de noche: las luces, más vivas y parpadeando apenas; y la tierra, que se adivina a la luz de la luna
	float vivo = 0.9 + 0.1 * sin(TIME * 3.0 + lon * 9.0 + lat * 7.0);
	vec3 c = de_noche * vec3(2.6, 2.1, 1.6) * vivo + de_dia * vec3(0.07, 0.10, 0.16);       // (la tierra, azulada, a la luz de la luna)
	c = mix(c, de_dia * 1.05, luz);
	float nube = smoothstep(0.50, 0.78, texture(ruido, vec2(lon, lat) * 0.021 + vec2(TIME * 0.0012, 0.0)).b * 0.7 + texture(ruido, vec2(lon, lat) * 0.07).r * 0.3);
	c = mix(c, vec3(0.75, 0.8, 0.9) * (0.035 + 0.95 * luz), nube * 0.55);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float borde = pow(1.0 - clamp(dot(normalize(wn), v), 0.0, 1.0), 2.4);
	c += vec3(0.18, 0.42, 1.0) * borde * (0.60 + 1.9 * luz);
	c += vec3(1.0, 0.72, 0.42) * destello * smoothstep(0.9990, 0.99995, dot(n, normalize(destello_en))) * 3.0;
	ALBEDO = c;
}
