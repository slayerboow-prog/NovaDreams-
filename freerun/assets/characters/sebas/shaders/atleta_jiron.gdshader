shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Bordes y jirones de los rotos: tiras de malla cosidas al contorno. El borde se abre con la rotura y la tela que sobra cuelga y se balancea.
// NORMAL hacia dentro del agujero · TANGENT normal de la tela · COLOR.r recorrido del borde, .g cuánto cuelga, .b fase, .a 1 = jirón largo · UV la de la prenda · UV2 entre qué roturas se abre
uniform float roto = 0.0;
uniform float viento = 0.0;
uniform float ola = 0.0;
uniform vec3 tiron = vec3(0.0);       // inercia de la tela, en el mundo (muelle de AtletaTela)
uniform vec3 tinte : source_color = vec3(0.14, 0.16, 0.215);
uniform vec3 hebra_rota : source_color = vec3(0.34, 0.38, 0.50);
uniform float sol = 0.4;
uniform float repite = 9.0;
uniform sampler2D trama : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D mapa_tierra : hint_default_black, filter_linear_mipmap;
uniform vec3 mancha = vec3(0.0);
uniform vec3 polvos[3] : source_color;
uniform float mojado = 0.0;
varying float punta;
varying float tapa;
void vertex() {
	float ab = clamp((roto * 0.97 - UV2.x) / max(UV2.y - UV2.x, 0.01), 0.0, 1.0);
	mat3 mv = mat3(MODELVIEW_MATRIX);
	vec3 dn = normalize(mv * NORMAL), nr = normalize(mv * TANGENT.xyz);
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz + dn * COLOR.r * 0.12 * (1.0 - ab);
	float L = COLOR.g * 0.07 - 0.01, a = COLOR.a, fa = COLOR.b * 6.283;
	vec3 abajo = normalize(mat3(VIEW_MATRIX) * (vec3(0.0, -1.0, 0.0) + tiron * mix(0.35, 1.0, a)));
	abajo = normalize(abajo - nr * min(dot(abajo, nr), 0.0) * 1.0);       // nunca hacia dentro del cuerpo
	vec3 h = L > 0.0 ? normalize(mix(-dn * 0.55 + nr * 0.80 + abajo * 0.35, abajo + nr * 0.16, a)) * L * smoothstep(0.0, 0.35, ab) : dn * L;
	float bal = max(L, 0.0) * (0.10 + 0.75 * viento) * mix(0.4, 1.0, a);
	h += (nr * (0.5 + 0.5 * sin(fa + ola * 1.5 + TIME * 1.1)) + cross(abajo, nr) * sin(fa * 1.7 + ola + TIME * 0.8)) * bal;
	v += h + nr * (L > 0.0 ? 0.0016 : 0.0007);
	punta = clamp(L / 0.02, 0.0, 1.0);
	NORMAL = nr; 
	POSITION = ab > 0.02 ? PROJECTION_MATRIX * vec4(v, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
	VERTEX = v;
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n *= dot(n, VIEW) < 0.0 ? -1.0 : 1.0;
	NORMAL = normalize(mix(NORMAL, n, 0.65));
	vec3 t = texture(trama, UV * repite + punta * vec2(0.3, 0.7)).rgb;
	vec3 c = tinte * mix(1.0, t.b * 2.0, 0.8);
	c = mix(c, hebra_rota, smoothstep(0.25, 1.0, punta) * 0.30);
	vec4 tz = texture(mapa_tierra, UV);
	vec3 pz = tz.rgb * mancha + vec3(0.0001);
	vec3 pc = (polvos[0] * pz.x + polvos[1] * pz.y + polvos[2] * pz.z) / (pz.x + pz.y + pz.z);
	float q = tz.a - (1.0 - 0.445 * clamp(dot(tz.rgb, mancha), 0.0, 1.0));
	tapa = 0.42 * smoothstep(-0.26, 0.12, q) + 0.40 * smoothstep(-0.05, 0.42, q);
	c = mix(c, pc * mix(0.85, 1.25, t.b), tapa);
	ALBEDO = c * mix(1.0, 0.5, mojado) * (FRONT_FACING ? 1.0 : 0.8);
	ROUGHNESS = 0.92; SPECULAR = 0.05;
}
void light() { DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * mix(sol, 0.85, tapa * 0.75); }
