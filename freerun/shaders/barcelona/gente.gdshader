shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Peatones: malla repetida (MultiMesh) con sus huesos leídos de una textura, un fotograma por fila. INSTANCE_CUSTOM: primera fila, cuántas,
// fase 0-1 y cuánto se queda quieto (mezcla con «esperar»). COLOR de la instancia: tinte de la ropa.
#include "luces.gdshaderinc"
uniform sampler2D ta : source_color, filter_linear_mipmap;
uniform sampler2D huesos : filter_nearest, repeat_disable, hint_default_black;
varying vec3 tinte;
varying float ropa;
varying vec3 wp; varying vec3 wn;
mat4 hueso(int fila, int b) {
	vec4 x = texelFetch(huesos, ivec2(b * 3, fila), 0), y = texelFetch(huesos, ivec2(b * 3 + 1, fila), 0), z = texelFetch(huesos, ivec2(b * 3 + 2, fila), 0);
	return mat4(vec4(x.x, y.x, z.x, 0.0), vec4(x.y, y.y, z.y, 0.0), vec4(x.z, y.z, z.z, 0.0), vec4(x.w, y.w, z.w, 1.0));
}
void vertex() {
	ivec4 b = ivec4(CUSTOM0 * 255.0 + 0.5);
	float f = INSTANCE_CUSTOM.z * INSTANCE_CUSTOM.y; int n = int(INSTANCE_CUSTOM.y + 0.5), i = int(f) % n, s = int(INSTANCE_CUSTOM.x + 0.5);
	int fa = s + i, fb = s + (i + 1) % n; float k = fract(f);
	float fq = INSTANCE_CUSTOM.z * 32.0; int fe = 64 + int(fq) % 32;
	mat4 m = mat4(0.0);
	for (int j = 0; j < 3; j++) {
		float w = CUSTOM1[j] / max(CUSTOM1.x + CUSTOM1.y + CUSTOM1.z, 0.01);
		if (w > 0.02) {
			mat4 a = hueso(fa, b[j]) * (1.0 - k) + hueso(fb, b[j]) * k;
			if (INSTANCE_CUSTOM.w > 0.01) a = a * (1.0 - INSTANCE_CUSTOM.w) + hueso(fe, b[j]) * INSTANCE_CUSTOM.w;
			m += a * w;
		}
	}
	VERTEX = (m * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize(mat3(m) * NORMAL);
	ropa = COLOR.a > 0.75 && b.x > 13 ? 0.0 : COLOR.a;      // el tinte, de cintura para arriba
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); v_sol = sol_fijo > 0.5 ? sol_en(wp, wn * 0.2).x : 1.0;
	 tinte = COLOR.rgb;
}
void fragment() {
	vec4 t = texture(ta, UV);
	if (t.a < 0.42) discard;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	float g = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = ropa > 0.75 ? mix(t.rgb, tinte * tinte * (0.35 + g * 1.3), 0.7) : t.rgb;
	EMISSION = ALBEDO * farolas(wp, wn * 0.3); v_f0 = 0.0144;
	ROUGHNESS = 0.78; SPECULAR = 0.3;
}
