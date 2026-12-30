shader_type spatial;
#include "luces.gdshaderinc"
// Pintura de coche: color de la instancia, laca y polvo abajo. modo 1 = cristal, 2 = goma, 3 = cromo
uniform int modo = 0;
varying vec3 wp; varying vec3 wn; varying float yl;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); yl = VERTEX.y; }
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.0)); vec3 li = farolas(wp, wn * 0.4); float fr = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 5.0);
	if (modo == 0) { ALBEDO = mix(c, c * 0.55 + vec3(0.03, 0.026, 0.02), smoothstep(0.55, 0.15, yl) * 0.8); ROUGHNESS = 0.22; METALLIC = 0.15; SPECULAR = 0.7; CLEARCOAT = 0.8; CLEARCOAT_ROUGHNESS = 0.05; EMISSION = c * li * 0.9 + li * (0.03 + fr * 0.5); }
	else if (modo == 1) { ALBEDO = vec3(0.012, 0.015, 0.018); ROUGHNESS = 0.05; SPECULAR = 0.9; EMISSION = li * (0.03 + fr * 0.6); }
	else if (modo == 2) { ALBEDO = vec3(0.022); ROUGHNESS = 0.85; EMISSION = ALBEDO * li; }
	else { ALBEDO = vec3(0.55, 0.55, 0.54); ROUGHNESS = 0.25; METALLIC = 0.8; EMISSION = vec3(0.5) * li * 0.5; }
	EMISSION = clamp(EMISSION, vec3(0.0), vec3(6.0));      // en los bordes suavizados las variables se salen de la pieza: sin esto, puntos blancos
}
