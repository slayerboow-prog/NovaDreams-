// Las láminas del mirador ya vienen reveladas: aquí se deshace la curva ACES del motor para que salgan a pantalla tal cual se pintaron.
uniform float exposicion = 1.0;
vec3 sin_tono(vec3 o) {
	// en el modo compatible los colores entran y salen del sombreado en sRGB
	o = pow(min(max(o, vec3(0.0)), vec3(0.985)), vec3(2.2));
	const float TA = 0.0245786; const float TB = 0.000090537; const float TC = 0.983729; const float TD = 0.432951; const float TE = 0.238081;
	float w = 6.0 * 1.8;
	o *= (w * (w + TA) - TB) / (w * (TC * w + TD) + TE);
	const mat3 odt = mat3(vec3(1.60475, -0.53108, -0.07367), vec3(-0.10208, 1.10813, -0.00605), vec3(-0.00327, -0.07276, 1.07602));
	const mat3 rrt = mat3(vec3(0.59719, 0.35458, 0.04823), vec3(0.07600, 0.90834, 0.01566), vec3(0.02840, 0.13383, 0.83777));
	vec3 y = clamp(o * inverse(odt), vec3(0.0), vec3(0.985));
	vec3 a = 1.0 - y * TC; vec3 b = TA - y * TD; vec3 c = -(TB + y * TE);
	vec3 x = (-b + sqrt(max(b * b - 4.0 * a * c, vec3(0.0)))) / (2.0 * a);
	x = max(x * inverse(rrt), vec3(0.0)) / (1.8 * exposicion);
	return max(1.055 * pow(x, vec3(0.4166667)) - 0.055, vec3(0.0));
}
