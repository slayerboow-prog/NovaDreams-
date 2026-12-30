shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// El cuerpo que asoma por los rotos: una capa de piel separada de la tela. Solo se dibuja alrededor de los agujeros abiertos.
uniform float roto = 0.0;
uniform sampler2D mapa_roto : hint_default_white, filter_linear_mipmap;
uniform sampler2D mugre : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 carne : source_color = vec3(0.615, 0.445, 0.365);
void fragment() {
	if (roto < 0.05) discard;
	float ro = min(roto, 0.97);
	// penumbra bajo la tela: el borde de arriba tapa más luz que el de abajo
	float hueco = 0.0;
	for (int i = 0; i < 5; i++) hueco += smoothstep(-0.02, 0.05, ro - textureLod(mapa_roto, UV + vec2(float(i - 2) * 0.0022, -0.0007 * float(3 - abs(i - 2))), 1.0).r) * 0.2;
	float g = texture(mugre, UV * 5.0).r, p = texture(mugre, UV * 26.0).g;
	float surco = COLOR.r;      // hondura entre músculos: algo más oscura y rojiza
	ALBEDO = mix(vec3(1.0), vec3(0.50, 0.38, 0.34), smoothstep(0.22, 0.85, surco)) * carne * mix(vec3(0.66, 0.58, 0.55), vec3(1.0), hueco) * (0.90 + 0.14 * g + 0.10 * p) * mix(vec3(1.0), vec3(1.05, 0.94, 0.92), g);
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	AO = 1.0 - 0.45 * surco; AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.52; SPECULAR = 0.35 * hueco;
}
