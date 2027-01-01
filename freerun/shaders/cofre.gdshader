shader_type spatial;
// Cofre: madera y hierro cocidos en una sola hoja. `herraje` cambia el color de los adornos dorados según la clase del botín.
uniform sampler2D color_t : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_t : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_t : hint_default_white, filter_linear_mipmap_anisotropic;      // oclusión, aspereza, metal
uniform vec3 herraje : source_color = vec3(1.0, 0.78, 0.42);
uniform float tinte = 0.0;
uniform float brasa = 0.0;                    // luz de dentro al abrirse (solo en las monedas)

void fragment() {
	vec3 c = texture(color_t, UV).rgb;
	vec3 o = texture(orm_t, UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float oro = o.b * smoothstep(0.45, 0.68, (mx - c.b) / max(mx, 0.001)) * smoothstep(0.16, 0.34, mx);
	c = mix(c, herraje * mx * 1.15, oro * tinte);
	ALBEDO = c;
	NORMAL_MAP = texture(normal_t, UV).rgb;
	AO = o.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = o.g;
	METALLIC = o.b * 0.86;                    // (sin reflejos de sala, un metal puro se queda negro en interiores)
	EMISSION = c * brasa * o.b;
}
