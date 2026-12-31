shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "luces.gdshaderinc"
#include "reflejo.gdshaderinc"
// Pintura metalizada con laca. El color lo da cada coche (color de la instancia)
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	if (!FRONT_FACING) { ALBEDO = vec3(0.012); ROUGHNESS = 1.0; SPECULAR = 0.0; }
	else {
		vec3 n = normalize(wn); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); float nv = clamp(dot(n, v), 0.20, 1.0); vec3 r = reflect(-v, n);
		vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)); vec3 li = farolas(wp, n * 0.4);
		float fr = 0.075 + 0.925 * pow(1.0 - nv, 4.0);
		vec3 amb = aire * mix(0.30, 1.0, n.y * 0.5 + 0.5);
		ALBEDO = c * 0.75; ROUGHNESS = 0.34; METALLIC = 0.35; SPECULAR = 0.6;
		EMISSION = c * amb * 0.45 + c * entorno(r, 5.0) * 0.75 * mix(0.6, 1.0, nv) + entorno(r, 0.6) * fr * 1.15 + li * (c * 0.9 + 0.02 + fr * 0.4);
	}
	EMISSION = clamp(EMISSION, vec3(0.0), vec3(6.0));      // en los bordes suavizados las variables se salen de la pieza: sin esto, puntos blancos
}
void light() {
	vec3 h = normalize(LIGHT + VIEW); float nh = clamp(dot(NORMAL, h), 0.0, 1.0); float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	SPECULAR_LIGHT += (pow(nh, 1400.0) * 9.0 + ALBEDO * pow(nh, 24.0) * 0.5) * nl * ATTENUATION * LIGHT_COLOR;
}
