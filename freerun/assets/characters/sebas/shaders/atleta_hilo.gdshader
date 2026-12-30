shader_type spatial;
render_mode cull_disabled, diffuse_burley, shadows_disabled;
// Hilos sueltos de los rotos. NORMAL = dirección del hilo · UV.x lado y grosor · UV.y a lo largo (negativo: cruza el agujero) · UV2 desde y hasta qué rotura se ve
uniform float roto = 0.0;
uniform float viento = 0.0;
uniform float ola = 0.0;
uniform vec3 tiron = vec3(0.0);       // inercia de la tela, en el mundo
uniform float ancho = 0.00055;
uniform vec3 color : source_color = vec3(0.4);
void vertex() {
	float a = abs(UV.y);
	float ver = smoothstep(UV2.x, UV2.x + 0.05, roto * 0.97) * (1.0 - step(UV2.y, roto * 0.97));
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL + vec3(0.0001));
	vec3 l = normalize(cross(t, v));
	float suelto = UV.y > 0.0 ? a * a : 4.0 * a * (1.0 - a) * 0.35;
	float fa = UV2.x * 91.0 + ola * 1.6 + TIME * 1.3;
	v += (l * sin(fa) + vec3(0.0, 0.0, 1.0) * cos(fa * 0.8)) * suelto * (0.0012 + 0.009 * viento);
	v += mat3(VIEW_MATRIX) * tiron * suelto * (UV.y > 0.0 ? 0.012 : 0.004);
	float g = max(ancho, -v.z * 0.00042);                      // de lejos no baja de un píxel fino
	v += l * UV.x * g * mix(1.0, UV.y > 0.0 ? 0.35 : 1.0, a) * ver + vec3(0.0, 0.0, 0.003);
	POSITION = ver > 0.01 ? PROJECTION_MATRIX * vec4(v, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
	NORMAL = normalize(-v) ;
}
void fragment() {
	NORMAL = normalize(VIEW + vec3(0.0, 0.35, 0.0));
	ALBEDO = color * (0.75 + 0.4 * abs(fract(UV.y * 23.0 + UV.x) - 0.5) * 2.0);
	ROUGHNESS = 0.9; SPECULAR = 0.05;
}
