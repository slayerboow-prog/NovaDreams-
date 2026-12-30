shader_type spatial;
// Ojos del atleta: cada globo gira sobre su centro hacia donde mira (AtletaMirada).
uniform sampler2D color : source_color, filter_linear_mipmap;
uniform vec3 tono : source_color = vec3(0.80, 0.77, 0.76);
uniform mat4 a_reposo = mat4(1.0);
uniform mat4 de_reposo = mat4(1.0);
uniform float hay_cara = 0.0;
uniform vec2 mirada = vec2(0.0);      // m sobre el ojo: x a su izquierda · y arriba
uniform float cruce = 0.0;
void vertex() {
	if (hay_cara > 0.5) {
		vec3 o = (a_reposo * vec4(VERTEX, 1.0)).xyz, n = mat3(a_reposo) * NORMAL;
		bool izq = o.x > 0.0;
		vec3 c = vec3(izq ? 0.0312 : -0.0312, 1.8281, 0.1372), r = o - c;
		float gy = clamp((mirada.x + (izq ? -cruce : cruce)) / 0.0125, -0.55, 0.55), gx = clamp(-mirada.y / 0.0125, -0.40, 0.40);
		float cy = cos(gy), sy = sin(gy), cx = cos(gx), sn = sin(gx);
		r = vec3(r.x * cy + r.z * sy, r.y, -r.x * sy + r.z * cy); n = vec3(n.x * cy + n.z * sy, n.y, -n.x * sy + n.z * cy);
		r = vec3(r.x, r.y * cx - r.z * sn, r.y * sn + r.z * cx); n = vec3(n.x, n.y * cx - n.z * sn, n.y * sn + n.z * cx);
		VERTEX = (de_reposo * vec4(c + r, 1.0)).xyz; NORMAL = mat3(de_reposo) * n;
	}
}
void fragment() {
	vec4 t = texture(color, UV);
	ALBEDO = t.rgb * tono;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
