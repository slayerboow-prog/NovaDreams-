shader_type spatial;
// Piel y cresta: escamas húmedas. La luz entra un poco por los bordes finos y el perfil recoge el cielo.
uniform sampler2D color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relieve : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap;
uniform float fuerza = 1.0;
varying vec3 alb;
void fragment() {
	vec3 o = texture(orm, UV).rgb;
	alb = texture(color, UV).rgb;
	ALBEDO = alb;
	NORMAL_MAP = texture(relieve, UV).rgb;
	NORMAL_MAP_DEPTH = fuerza;
	AO = o.r;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = clamp(o.g * 0.95, 0.16, 1.0);
	SPECULAR = 0.55;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	RIM = 0.25 * f;
	RIM_TINT = 0.4;
	BACKLIGHT = alb * vec3(0.55, 0.30, 0.25) * 0.5;
}
