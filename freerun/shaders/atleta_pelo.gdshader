shader_type spatial;
render_mode cull_disabled;
// Pelo en mechones, con vaivén (AtletaVaiven mueve las puntas): brillo alargado a lo largo de la hebra (dos bandas), puntas más claras y raíces en sombra.
uniform vec3 raiz : source_color = vec3(0.17, 0.125, 0.10);
uniform vec3 punta : source_color = vec3(0.42, 0.31, 0.24);
uniform sampler2D hebras : hint_default_white, filter_linear_mipmap_anisotropic;    // R luz · G alfa · B largo
uniform bool casquete_opaco = true;
// movimiento, en metros del modelo: dos muelles, retraso al girar y centro de la cabeza
uniform vec3 suelto = vec3(0.0);
uniform vec3 firme = vec3(0.0);
uniform vec3 giro = vec3(0.0);
uniform vec3 centro = vec3(0.0, 1.815, 0.018);
varying float ao;
varying vec3 hebra;
varying float suerte;
varying float azar;
void vertex() {
	ao = COLOR.r;
	suerte = COLOR.g;
	azar = COLOR.b;
	vec3 d = mix(suelto, firme, azar) + cross(giro, VERTEX - centro);
	float hacia = dot(d, NORMAL);
	d -= NORMAL * min(hacia, 0.0) * 0.9;              // hacia la cabeza no puede ir: resbala por encima
	VERTEX += d * COLOR.a * suerte;
}
void fragment() {
	vec3 h = texture(hebras, UV).rgb;
	float a = h.g * (1.0 + clamp(length(fwidth(UV)) * 60.0, 0.0, 1.0) * 0.6);      // de lejos no se deshace
	ALPHA = mix(1.0, a, suerte);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float largo = clamp(UV.y, 0.0, 1.0);       // 0 raíz · 1 punta
	ALBEDO = mix(raiz, punta, smoothstep(0.15, 1.0, largo) * h.r) * mix(0.35, 1.0, ao) * (0.75 + 0.4 * h.r) * (0.82 + 0.36 * azar);
	hebra = normalize(BINORMAL + NORMAL * (h.r - 0.5) * 0.35);
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
}
void light() {
	float nl = clamp((dot(NORMAL, LIGHT) + 0.3) / 1.3, 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float t1 = dot(normalize(hebra + NORMAL * 0.10), h), t2 = dot(normalize(hebra - NORMAL * 0.16), h);
	float s1 = pow(sqrt(max(0.0, 1.0 - t1 * t1)), 130.0), s2 = pow(sqrt(max(0.0, 1.0 - t2 * t2)), 34.0);
	// el brillo es del color del pelo y se rompe de un mechón a otro: una banda gris parecía una calva
	SPECULAR_LIGHT += ALBEDO * (0.32 * s1 + 0.30 * s2) * (0.35 + 1.1 * azar) * suerte * nl * ATTENUATION * LIGHT_COLOR;
}
