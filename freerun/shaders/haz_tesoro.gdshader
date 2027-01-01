shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Haz de luz del tesoro: más vivo en el suelo, se deshace hacia arriba y en los bordes
void fragment() {
	float al = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);      // (el costado del cilindro ocupa media hoja)
	float borde = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 4.5);
	float hilos = 0.75 + 0.25 * sin(UV.x * 44.0 + TIME * 0.7) * sin(UV.x * 27.0 - TIME * 0.5);
	float lejos = smoothstep(3.5, 10.0, length(CAMERA_POSITION_WORLD - NODE_POSITION_WORLD));      // de cerca se ve el cofre, no el haz
	ALBEDO = vec3(1.0, 0.72, 0.30) * pow(1.0 - al, 2.0) * borde * hilos * (0.85 + 0.15 * sin(TIME * 1.8)) * 0.8 * lejos * smoothstep(0.03, 0.13, al);      // nace por encima del cofre, sin taparlo
}
