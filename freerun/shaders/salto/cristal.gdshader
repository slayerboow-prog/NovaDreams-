shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always;
// Esquirlas: cada trozo sabe su centro (CUSTOM0.xyz) y su suerte (CUSTOM0.w); UV.x = lo cerca del filo, UV.y = 0 clavado, 1 suelto
uniform float t0 = -1.0;
uniform float abre = 1.0;
uniform float golpe = 0.0;
uniform float talla = 1.0;            // tamaño del portal: cuánto vuelan los trozos
varying vec3 n;
varying vec3 w;
varying float s;
varying vec3 lc;
mat3 gira(vec3 e, float a) { float c = cos(a); float q = sin(a); float o = 1.0 - c;
	return mat3(vec3(o * e.x * e.x + c, o * e.x * e.y + e.z * q, o * e.z * e.x - e.y * q), vec3(o * e.x * e.y - e.z * q, o * e.y * e.y + c, o * e.y * e.z + e.x * q), vec3(o * e.z * e.x + e.y * q, o * e.y * e.z - e.x * q, o * e.z * e.z + c)); }
void vertex() {
	float t = t0 >= 0.0 ? t0 : TIME;
	vec3 c = CUSTOM0.xyz; s = CUSTOM0.w;
	vec3 r = VERTEX - c;
	vec3 e = normalize(vec3(sin(s * 91.0), cos(s * 47.0), sin(s * 23.0) + 0.2));
	float a = UV.y > 0.5 ? t * (0.25 + 0.5 * fract(s * 7.0)) * (fract(s * 13.0) > 0.5 ? 1.0 : -1.0) + golpe * 5.0 : golpe * 0.25 * sin(s * 40.0);
	mat3 m = gira(e, a);
	float fu = UV.y > 0.5 ? 1.0 + golpe * (0.7 + fract(s * 5.0)) : 1.0 + golpe * 0.10;
	vec3 f = c * abre * fu;
	if (UV.y > 0.5) { f += vec3(sin(t * 0.7 + s * 30.0), sin(t * 0.9 + s * 60.0) , cos(t * 0.6 + s * 20.0)) * 0.035 * talla; f.z += golpe * (0.4 + fract(s * 3.0)) * 1.1 * talla; f.y -= golpe * golpe * 0.35 * talla; }
	VERTEX = f + m * r * smoothstep(0.02, 0.35, abre);
	n = (MODEL_MATRIX * vec4(m * NORMAL, 0.0)).xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lc = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}
void fragment() {
	vec3 N = normalize(n); vec3 V = normalize(CAMERA_POSITION_WORLD - w);
	vec3 R = reflect(-V, N);
	float fr = pow(1.0 - max(dot(N, V), 0.0), 3.0);
	// lo que refleja: una sala oscura con franjas de luz fría y el resplandor del portal
	float fra = smoothstep(0.74, 0.96, sin(R.x * 5.0 + R.y * 3.0 + s * 9.0)) + smoothstep(0.90, 1.0, sin(R.y * 8.0 - R.x * 2.0 + s * 21.0)) * 0.8;
	vec3 L = normalize(lc - w + vec3(0.0, 0.0, -0.5));
	float por = max(dot(R, L), 0.0);
	vec3 c = mix(vec3(0.055, 0.045, 0.21), vec3(0.19, 0.16, 0.56), 0.5 + 0.5 * N.y);
	c += vec3(0.42, 0.16, 1.0) * (0.55 * pow(por, 3.0) + 0.42 * max(dot(-N, L) * 0.5 + 0.5, 0.0) * exp(-length(lc - w) * 0.55));
	c += vec3(0.62, 0.72, 1.0) * fra * mix(0.45, 1.0, fract(s * 31.0));
	c += vec3(0.55, 0.60, 1.0) * fr * 0.55;
	c += mix(vec3(0.25, 0.85, 1.0), vec3(1.0, 0.35, 0.80), fract(s * 11.0 + R.x * 0.6)) * fra * fr * 0.7;       // irisado en los cantos
	c += vec3(0.86, 0.91, 1.0) * smoothstep(0.86, 1.0, UV.x) * mix(0.25, 0.95, fract(s * 17.0));                                                 // filo
	ALBEDO = c;
	ALPHA = clamp(0.62 + fr * 0.3 + fra * 0.3 + smoothstep(0.86, 1.0, UV.x) * 0.5, 0.0, 1.0);
}
