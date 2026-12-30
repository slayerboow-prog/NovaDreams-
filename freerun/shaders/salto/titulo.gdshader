shader_type canvas_item;
// Letras de título de cine: metal claro de arriba abajo, con un brillo que las recorre una vez
uniform float alto = 80.0;            // altura del rótulo en píxeles
uniform float paso = -1.0;            // 0..1: por dónde va el brillo (fuera de ese margen, no hay)
uniform float abre = 2.0;              // 0..1: cuánto del rótulo se ve, del centro hacia fuera (más de 1,1: entero)
uniform float medio = 0.0;             // el centro del rótulo y media anchura, en píxeles del nodo
uniform float semi = 1.0;
varying vec2 lugar;
void vertex() { lugar = VERTEX; }
void fragment() {
	float y = clamp((lugar.y / alto - 0.20) / 0.62, 0.0, 1.0);                 // 0 en lo alto de las letras, 1 en la base
	// cromado: blanco arriba, plata, un horizonte marcado a media altura, acero debajo y un reflejo claro en la base
	vec3 metal = mix(vec3(1.0), vec3(0.93, 0.94, 0.97), smoothstep(0.0, 0.50, y));
	metal = mix(metal, vec3(0.60, 0.63, 0.70), smoothstep(0.48, 0.56, y));
	metal = mix(metal, vec3(0.84, 0.86, 0.91), smoothstep(0.60, 1.0, y));
	float b = exp(-pow((lugar.x / max(alto, 1.0) * 0.12 - paso * 2.2 + 0.4 + y * 0.08) * 9.0, 2.0));
	COLOR.rgb *= metal + vec3(0.9, 0.95, 1.0) * b * 0.7;
	// se abre desde el centro: lo de fuera aún no está, y el borde por donde avanza va encendido
	float d = abs(lugar.x - medio) / semi + y * 0.03;
	COLOR.a *= smoothstep(abre, abre - 0.04, d);
	float filo = smoothstep(abre - 0.16, abre - 0.02, d) * step(abre, 1.13);
	COLOR.rgb = mix(COLOR.rgb, vec3(0.86, 0.94, 1.0), filo * 0.85 * step(0.5, COLOR.r + COLOR.g));
}
