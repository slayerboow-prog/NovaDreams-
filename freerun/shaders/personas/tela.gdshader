shader_type spatial;
render_mode cull_disabled;
// Lino, cuero y metal viejo, en una sola lámina: el metal se reconoce por el canal azul.
uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap;
uniform float claridad = 1.2;
void fragment() {
	vec3 o = texture(orm, UV).rgb;
	ALBEDO = texture(color, UV).rgb * claridad;
	NORMAL_MAP = texture(relieve, UV).rgb;
	AO = o.r;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = o.g;
	METALLIC = o.b * 0.65;
	SPECULAR = 0.4;
	if (!FRONT_FACING) ALBEDO *= 0.55;
}
