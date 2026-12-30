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
#include "res://assets/characters/sebas/shaders/atleta_gesto.gdshaderinc"
varying float ao;
varying vec3 hebra;
varying float suerte;
varying float azar;
varying float barba;
varying float brillo;
varying float hebra_sola;
varying float oculta;                // pelo que sobra de lejos: se quita la hebra entera, nunca medio triángulo
uniform float grueso = 0.00016;      // media anchura de una hebra (m)
void vertex() {
	ao = COLOR.r; oculta = 0.0;
	suerte = COLOR.g;
	azar = COLOR.b;
	barba = COLOR.a * (1.0 - suerte);      // las hebras de la barba: castaño oscuro con alguna cana
	vec3 d = mix(suelto, firme, azar) + cross(giro, VERTEX - centro);
	float hacia = dot(d, NORMAL);
	d -= NORMAL * min(hacia, 0.0) * 0.9;              // hacia la cabeza no puede ir: resbala por encima
	VERTEX += d * COLOR.a * suerte;
	hebra_sola = step(1.5, UV.x) * step(0.5, suerte);
	if (hebra_sola > 0.5) {
		// cada hebra mira a la cámara y nunca es más fina que medio píxel: de lejos no parpadea
		vec3 ojo = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - VERTEX;
		vec3 dir = cross(NORMAL, TANGENT);
		float px = PROJECTION_MATRIX[3][3] > 0.5 ? 0.0 : length(ojo) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);      // en la sombra no: se ensanchaba y tapaba el sol
		VERTEX += normalize(cross(dir, ojo)) * (UV.x - 2.5) * 2.0 * max(grueso * (1.0 - 0.55 * UV.y), 0.5 * px);
	}
	if (suerte < 0.05) {
		if (abs(VERTEX.x + 0.0017) < 0.0235 && VERTEX.z > 0.14) {      // riendo, ningún pelo cruza por delante de los dientes: se quedan sobre su labio
			float ri = smoothstep(0.30, 0.80, pomulo);
			if (ri > 0.4 && (UV.x < 0.5 ? VERTEX.y < 1.7490 : VERTEX.y > 1.7400 && VERTEX.y < 1.7520)) { oculta = 1.0; }
		}
		VERTEX = gesto(VERTEX, UV.x);                  // la barba va con la cara (UV.x: mandíbula)
		// de lejos las hebras son más finas que un píxel y salpican el contorno: quedan las justas y el resto lo pinta la piel
		float lejos_b = length((MODELVIEW_MATRIX * vec4(centro, 1.0)).xyz) / abs(PROJECTION_MATRIX[1][1]);
		if (azar > 0.999 - 0.8 * smoothstep(0.22, 1.6, lejos_b)) { oculta = 1.0; }
	}
}
varying float fina_v;
void fragment() {
	if (oculta > 0.5) { discard; }
	vec3 h = texture(hebras, UV).rgb;
	float lejos = clamp(length(fwidth(UV)) * 60.0, 0.0, 1.0);
	h = mix(h, vec3(0.45 + 0.5 * azar, 1.0, 0.5), hebra_sola);
	if (hebra_sola > 0.5) { lejos = 0.0; }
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
	ALBEDO = mix(ALBEDO, vec3(0.088, 0.068, 0.056) * (0.7 + 0.9 * azar) * sombra_viva, barba);
	ALBEDO = mix(ALBEDO, vec3(0.30, 0.28, 0.265), barba * smoothstep(0.86, 0.92, azar) * smoothstep(0.1, 0.6, largo));
	ALBEDO = mix(ALBEDO, mix(vec3(0.026, 0.0235, 0.0245), vec3(0.098, 0.089, 0.090), hondo) * (0.55 + 0.9 * azar) * sombra_viva, hebra_sola);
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
	float s1 = pow(sqrt(max(0.0, 1.0 - t1 * t1)), 70.0), s2 = pow(sqrt(max(0.0, 1.0 - t2 * t2)), 14.0);
	// el brillo es del color del pelo: una banda gris parecía una calva
	SPECULAR_LIGHT += (ALBEDO / sombra_viva * (1.1 * s1 + 0.8 * s2) + vec3(0.085, 0.082, 0.082) * (1.0 - 0.72 * hebra_sola) * (s1 + 0.30 * s2) * smoothstep(0.5, 0.98, fina_v)) * brillo * suerte * nl * ATTENUATION * LIGHT_COLOR;
}
