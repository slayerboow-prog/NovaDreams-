shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, diffuse_lambert_wrap;
// Mata de hierba: briznas de dos triángulos que mueve el viento. UV.x: altura en la brizna · INSTANCE_CUSTOM: tono y seco
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float lejos = 40.0;
varying vec3 tono;
varying float al;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	al = UV.x;
	float k = textureLod(ruido, w.xz * 0.018 + TIME * vec2(0.045, 0.02), 0.0).r - 0.45;
	VERTEX.xz += (vec2(k, k * 0.6) * 0.55 + 0.03 * sin(TIME * 3.0 + w.x * 3.0)) * al * al * VERTEX.y * 1.6;
	VERTEX *= 1.0 - smoothstep(lejos * 0.72, lejos, distance(w, CAMERA_POSITION_WORLD));      // a lo lejos encoge: no salta
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + NORMAL * 0.25);
	tono = mix(mix(vec3(0.25, 0.36, 0.07), vec3(0.42, 0.49, 0.13), INSTANCE_CUSTOM.r), vec3(0.52, 0.45, 0.20), INSTANCE_CUSTOM.g);
}
void fragment() {
	vec3 c = tono * mix(0.50, 1.35, al);
	ALBEDO = c;
	BACKLIGHT = c * 0.45;
	EMISSION = c * vec3(0.50, 0.58, 0.66);
	ROUGHNESS = 1.0;
}
