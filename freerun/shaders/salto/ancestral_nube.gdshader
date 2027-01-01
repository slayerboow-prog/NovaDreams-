shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// La tormenta que tapa al Ancestral. modo 0: banco de nubes que avanza y se deshace · 1: un rayo
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform int modo = 0;
uniform vec3 oscuro : source_color = vec3(0.16, 0.13, 0.22);
uniform vec3 claro : source_color = vec3(0.95, 0.66, 0.50);
uniform float corre = 0.012;
uniform float semilla = 0.0;
uniform float espesa = 1.0;
uniform float rayo = 0.0;          // 0..1: fogonazo de un relámpago

float nube(vec2 p) {
	float a = texture(ruido, p).r * 0.55 + texture(ruido, p * 2.1 + 0.3).r * 0.28 + texture(ruido, p * 4.3 + 0.7).r * 0.17;
	return a;
}

void fragment() {
	if (modo == 1) {
		// el rayo: una línea quebrada de arriba abajo, con una rama
		float y = UV.y;
		float x = 0.5 + (textureLod(ruido, vec2(y * 1.7 + semilla, semilla * 3.1), 0.0).r - 0.5) * 0.55 + (textureLod(ruido, vec2(y * 9.0 + semilla, 0.37), 0.0).r - 0.5) * 0.07;
		float d = abs(UV.x - x);
		float x2 = x + (y - 0.45) * 0.6;
		float d2 = (y > 0.45) ? abs(UV.x - x2) : 1.0;
		float l = smoothstep(0.012, 0.0, d) + smoothstep(0.10, 0.0, d) * 0.25 + smoothstep(0.008, 0.0, d2) * 0.6;
		ALBEDO = vec3(0.85, 0.9, 1.0) * 3.0;
		ALPHA = clamp(l, 0.0, 1.0) * rayo;
	} else {
		vec2 p = UV * vec2(0.85, 0.55) + vec2(TIME * corre + semilla, sin(TIME * 0.05 + semilla) * 0.04);
		float n = nube(p);
		float n2 = nube(p * 0.5 + vec2(-TIME * corre * 0.6, 0.2));
		float cuerpo = n * 0.65 + n2 * 0.5;
		float a = smoothstep(0.40, 0.60, cuerpo) * espesa;
		// se deshace hacia los bordes del banco
		a *= smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x) * smoothstep(0.0, 0.42, UV.y) * smoothstep(1.0, 0.5, UV.y);
		// volumen: lo espeso, oscuro por abajo; los bordes y lo alto de cada masa, encendidos por la luz
		float borde = smoothstep(0.58, 0.36, cuerpo);
		float luz = clamp(smoothstep(0.35, 0.9, n) * (1.1 - UV.y) + borde * 0.55, 0.0, 1.0);
		vec3 c = mix(oscuro * (0.7 + 0.5 * n2), claro, luz * 0.6);
		c += vec3(0.75, 0.82, 1.0) * rayo * (0.5 + n);
		ALBEDO = c;
		ALPHA = clamp(a, 0.0, 0.985);
	}
}
