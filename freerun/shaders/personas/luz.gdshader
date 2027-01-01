shader_type spatial;
// La insignia azul de los hombros: respira muy despacio.
void fragment() {
	float p = 0.85 + 0.15 * sin(TIME * 1.4);
	ALBEDO = vec3(0.05, 0.25, 0.55);
	ROUGHNESS = 0.12;
	EMISSION = vec3(0.10, 0.52, 1.0) * p * (0.55 + 0.9 * pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0));
}
