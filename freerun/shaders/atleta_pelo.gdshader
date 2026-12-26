shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Pelo en mechones de cintas finas, con vaivén (AtletaVaiven mueve las puntas). El tono depende de lo hondo que esté cada punto en la
// melena, no de cada cinta: si cada una va de raíz oscura a punta clara, se ven escamas. Brillo alargado a lo largo de la hebra, en dos bandas.
uniform vec3 raiz : source_color = vec3(0.165, 0.116, 0.088);
uniform vec3 punta : source_color = vec3(0.385, 0.275, 0.20);
uniform sampler2D hebras : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;    // R luz · G alfa · B largo
// movimiento, en metros del modelo: dos muelles, retraso al girar y centro de la cabeza
uniform vec3 suelto = vec3(0.0);
uniform vec3 firme = vec3(0.0);
uniform vec3 giro = vec3(0.0);
uniform vec3 centro = vec3(0.0, 1.815, 0.018);
// El pelo deja pasar y rebota mucha luz: a la sombra se siguen viendo los mechones. Se sube la ambiente y el sol se compensa.
uniform float sombra_viva = 1.8;
varying float ao;
varying vec3 hebra;
varying float suerte;
varying float azar;
uniform float con_barba = 0.0;
varying float barba;
varying float brillo;
void vertex() {
	ao = COLOR.r;
	suerte = COLOR.g;
	azar = COLOR.b;
	barba = COLOR.a * (1.0 - suerte) * con_barba;      // las hebras de la barba: castaño oscuro con alguna cana
	vec3 d = mix(suelto, firme, azar) + cross(giro, VERTEX - centro);
	float hacia = dot(d, NORMAL);
	d -= NORMAL * min(hacia, 0.0) * 0.9;              // hacia la cabeza no puede ir: resbala por encima
	VERTEX += d * COLOR.a * suerte;
}
varying float fina_v;
void fragment() {
	vec3 h = texture(hebras, UV).rgb;
	float lejos = clamp(length(fwidth(UV)) * 60.0, 0.0, 1.0);
	float a = h.g * (1.0 + lejos * 0.7);              // de lejos no se deshace
	ALPHA = mix(1.0, clamp(a, 0.0, 1.0), suerte);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(hebras, 0));
	float hondo = mix(ao, 0.80, lejos * 0.6);      // de lejos, menos contraste entre mechones: si no, se ve moteado
	float largo = clamp(UV.y, 0.0, 1.0);       // 0 raíz · 1 punta
	float fina = mix(0.38 + 0.80 * h.r, 0.92, lejos * 0.8);
	fina = mix(0.8, fina, suerte);
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);      // las cintas no tienen revés
	ALBEDO = mix(raiz, punta, hondo * hondo * (0.70 + 0.30 * largo)) * mix(0.30, 1.0, hondo) * fina * (0.90 + 0.20 * azar) * sombra_viva;
	ALBEDO = mix(ALBEDO, vec3(0.034, 0.029, 0.026) * (0.7 + 0.9 * azar) * sombra_viva, barba);
	ALBEDO = mix(ALBEDO, vec3(0.30, 0.28, 0.265), barba * smoothstep(0.86, 0.92, azar) * smoothstep(0.1, 0.6, largo));
	hebra = normalize(BINORMAL + NORMAL * (h.r - 0.7) * 0.45);
	fina_v = h.r;
	brillo = 1.0 - 0.65 * lejos;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	AO = hondo;
	AO_LIGHT_AFFECT = 0.25;
}
void light() {
	float nl = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI / (sombra_viva * 1.05);
	vec3 h = normalize(LIGHT + VIEW);
	float t1 = dot(normalize(hebra + NORMAL * 0.10), h), t2 = dot(normalize(hebra - NORMAL * 0.16), h);
	float s1 = pow(sqrt(max(0.0, 1.0 - t1 * t1)), 110.0), s2 = pow(sqrt(max(0.0, 1.0 - t2 * t2)), 26.0);
	// el brillo es del color del pelo: una banda gris parecía una calva
	SPECULAR_LIGHT += (ALBEDO / sombra_viva * (0.9 * s1 + 0.5 * s2) + vec3(0.30, 0.31, 0.33) * (s1 + 0.32 * s2) * smoothstep(0.45, 0.95, fina_v)) * brillo * suerte * nl * ATTENUATION * LIGHT_COLOR;
}
