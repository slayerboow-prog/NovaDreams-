class_name ArrancadaPose
extends RefCounted
## Cuerpo de la arrancada: se agacha sobre el pie que empuja, el tronco cae hacia delante de una pieza, el brazo contrario
## tira fuerte y las rodillas suben sin talones altos. Los pies van clavados a los apoyos de Arrancada.

const DELANTE := 0.12             # zancada de salida: cuánto va cada pie por delante o por detrás del cuerpo, y hacia su lado
const ATRAS := -0.40            # la rodilla de atrás queda casi rozando el suelo
const ANCHO := 0.16
var n := -1
var ini := {}
var ini_m := {}
var ult := {}
var sono := {}
var libre := "r"          # da el primer paso
var empuja := "l"

func tiempo(p: Arrancada) -> float:
	return minf(p.t + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, p.dur)

## +1 = pierna libre delante · −1 = la otra
func _ciclo(p: Arrancada, t: float) -> float:
	var c := p.carga
	var ks := [[0.0, 0.0], [c * 0.8, -0.35], [c + 0.23, 1.0], [c + 0.30, 0.95], [c + 0.43, -1.0], [c + 0.48, -0.95], [c + 0.61, 1.0], [c + 0.66, 0.97]]
	for i in range(1, ks.size()):
		if t <= ks[i][0]:
			return lerpf(ks[i - 1][1], ks[i][1], smoothstep(0.0, 1.0, (t - ks[i - 1][0]) / (ks[i][0] - ks[i - 1][0])))
	return 1.0

## Pie que empuja (1 derecho, −1 izquierdo): el de delante; el de atrás da el primer paso.
func elige(rig: BodyRig, d: Vector3) -> int:
	return -1 if (rig.limb_end("fr") - rig.limb_end("fl")).dot(d) < 0.03 else 1

func pose(rig: BodyRig, p: Arrancada, o: Dictionary) -> float:
	var t := tiempo(p)
	if n != p.n:
		n = p.n
		sono = {}
		ini = {"l": rig.limb_end("fl"), "r": rig.limb_end("fr")}
		ini_m = {}
		empuja = "r" if p.empuja > 0 else "l"
		libre = "l" if empuja == "r" else "r"
	var c := p.carga
	var cae := smoothstep(0.0, c + 0.13, t)                    # el tronco cae mientras empuja
	var agacha := smoothstep(0.0, c, t) * (1.0 - smoothstep(c + 0.02, c + 0.24, t))
	var sube := smoothstep(c + 0.30, p.dur, t)                 # tras el primer empuje el tronco se va levantando
	var inc := lerpf(0.05, deg_to_rad(lerpf(62.0, 47.0, sube)) - BodyRig.TRONCO_BASE, cae)
	var s := _ciclo(p, t)
	var sg := {"l": -1.0, "r": 1.0}
	var ll: float = sg[libre]
	var gir := ll * s * 0.10                                   # cadera poco, hombros al contrario
	o.pelvis = Vector3(-(inc - 0.05), gir, 0)
	o.spine = Vector3(-0.05 - 0.10 * agacha, -gir * 2.0, 0)
	o.neck = Vector3(lerpf(lerpf(inc * 0.4, -0.20, cae), inc * 0.62, sube), gir, 0)      # barbilla recogida, mirando al suelo
	# Brazos: contrarios a las piernas, desde el hombro, codo entre 80° y 100°
	for sd in ["l", "r"]:
		var q := s if sd == empuja else -s                      # el brazo del lado que empuja va delante con la pierna libre
		var fza := smoothstep(0.0, c, t)
		var ade := maxf(q, 0.0)
		var atr := maxf(-q, 0.0)
		o["shoulder_" + sd] = Vector3((lerpf(1.55, 1.12, sube) * ade - lerpf(1.50, 1.12, sube) * atr + 0.18 * inc) * fza, -sg[sd] * 0.20 * fza, sg[sd] * (0.12 + 0.10 * atr))
		o["elbow_" + sd] = Vector3(lerpf(0.35, 1.55 + 0.42 * ade - lerpf(0.85, 0.25, sube) * atr, fza), 0, 0)
		var ql := s if sd == libre else -s
		o["hip_" + sd] = Vector3(0.35 + 0.85 * maxf(ql, 0.0) + inc * 0.5, 0, sg[sd] * 0.08)
		o["knee_" + sd] = Vector3(-0.5 - 0.8 * maxf(ql, 0.0), 0, 0)
	return 0.13 * agacha + lerpf(0.115, 0.055, sube) * smoothstep(c, c + 0.2, t)

## Braceo de la salida (−1 atrás · 1 delante): cada brazo llega a su extremo cuando el pie contrario acaba de despegar.
func braceo(p: Arrancada) -> Dictionary:
	var t := tiempo(p)
	var ks := [[0.0, 0.0], [p.retraso() + Arrancada.SUELTA_EMPUJA + 0.03, 1.0], [float(p.pasos[0][1]) + 0.03, -1.0], [float(p.pasos[1][1]) + 0.03, 1.0]]
	for i in range(1, ks.size()):
		if t <= ks[i][0] or i == ks.size() - 1:
			var s := lerpf(ks[i - 1][1], ks[i][1], clampf((t - ks[i - 1][0]) / (ks[i][0] - ks[i - 1][0]), 0.0, 1.0))
			return {empuja: s, libre: -s}
	return {}

func pies(rig: BodyRig, p: Arrancada) -> void:
	var t := tiempo(p)
	var gy := rig.player.sensor.ground_below(rig.player.global_position + Vector3.UP * 0.5)
	rig.ground_y = gy if gy != -INF else rig.player.global_position.y
	var der := p.d.cross(Vector3.UP)
	for s: String in [libre, empuja]:
		var c := "f" + s
		var base: float = rig.ground_y + BodyRig.SOLE + rig._talon(c)
		var ancho := (0.10 if s == "r" else -0.10)
		var ap := []                                            # apoyos de este pie: el del suelo donde estaba y los que le tocan
		var p0: Vector3 = ini[s]
		ap.append([0.0, p.retraso() + (Arrancada.SUELTA_LIBRE if s == libre else Arrancada.SUELTA_EMPUJA), p0, 0.0])
		for i in 3:
			if (i % 2 == 0) == (s == libre):
				ap.append([p.pasos[i][0], p.pasos[i][1], p.origen + p.d * p.pasos[i][2] + der * ancho, p.ang])
		# Zancada de salida: el pie que empuja se planta delante y el otro atrás, de puntillas, con las piernas separadas
		var abre := smoothstep(0.0, 0.14, p.en_clip(t)) if s == libre else smoothstep(0.05, 0.18, p.en_clip(t))
		var hueco := (1.0 - smoothstep(1.2, 2.2, absf(p.ang)))
		var listo := p.origen + p.d * (ATRAS if s == libre else DELANTE) + der * (ANCHO if s == "r" else -ANCHO)
		if s == empuja:                      # este no se mueve de donde está: solo el otro da un paso atrás, limpio
			listo = p0 + der * ((ANCHO if s == "r" else -ANCHO) - (p0 - p.origen).dot(der)) * 0.6
		listo.y = p0.y
		ap[0][2] = p0.lerp(listo, abre * hueco)
		if rig.human and rig.human.capa_ancla.has(s):            # la malla (captura) pisa en los mismos sitios
			if not ini_m.has(s): ini_m[s] = rig.human.capa_ancla[s][0]
			rig.human.capa_ancla[s][0] = (ini_m[s] as Vector3).lerp(listo, abre * hueco)
		var alza := (0.10 if s == libre else 0.015) * sin(PI * abre) * hueco
		var pos := p0
		var y := 0.0
		var rum := 0.0
		var pisa := false
		var emp := 0.0
		var r_pisa := 0.0
		for i in ap.size():
			var e: Array = ap[i]
			if t >= e[0]:
				pos = e[2]
				rum = e[3] if i > 0 else p.giro(t) * 0.8                 # el pie gira sobre la media planta con la cadera
				pisa = t < e[1]
				r_pisa = e[3]
				var fin := minf(e[1], 9.0)
				emp = smoothstep(0.35, 1.0, (t - e[0]) / (fin - e[0])) if e[1] < 9.0 else 0.0
				if i == 0 and s == libre: emp = maxf(emp, 0.8 * abre * hueco)      # el de atrás empuja desde la punta
				y = 0.15 * emp + (alza if i == 0 else 0.0)
				if i > 0 and not sono.has("%s%d" % [s, i]):
					sono["%s%d" % [s, i]] = true
					rig.footstep.emit(1.0)
				if not pisa:
					var h0 := y
					var sig: Array = ap[i + 1] if i + 1 < ap.size() else [e[1] + 0.22, INF, p.sitio(p.dur) + p.d * 0.45 + der * ancho, p.ang]
					var u := clampf((t - e[1]) / (sig[0] - e[1]), 0.0, 1.0)
					var g1 := p.giro(float(e[1]))
					var sale := (e[2] as Vector3) + BodyRig.sobre_planta(p.cara0, e[3], clampf(e[3], g1 - 0.7, g1 + 0.7), 1.0)
					pos = sale.lerp(sig[2], lerpf(u, smoothstep(0.0, 1.0, u), 0.7))
					y = lerpf(h0, 0.0, u * u) + (0.24 + 0.05 * i) * sin(PI * pow(u, 0.85))      # pie bajo al principio; sube más en cada paso
					rum = lerpf(rum, p.ang, u)
		var gi := p.giro(t)
		rum = clampf(rum, gi - 0.7, gi + 0.7)
		if pisa:
			pos += BodyRig.sobre_planta(p.cara0, r_pisa, rum, emp)
		ult[s] = {"p": pos, "pisa": pisa}
		rig.contact_w[c] = 1.0 if pisa else 0.0
		rig.plants[c] = Vector3(pos.x, base + y, pos.z)
		rig._limb_ik(c, rig.plants[c], 1.0)
		if rig.human:
			rig.human.media_planta[s] = emp if pisa else 0.0            # empuja con la punta, talón arriba
			rig.human.pie_rumbo[s] = [p.cara0.rotated(Vector3.UP, rum + (0.08 if s == "l" else -0.08)), smoothstep(0.0, 0.08, t)]

	_muelle(rig, p, t)
	_tres_apoyos(rig, p, t)

## El cuerpo es un muelle: no para de bajar hasta el instante en que dispara, se estira entero y cede un poco en cada apoyo.
func _muelle(rig: BodyRig, p: Arrancada, t: float) -> void:
	if rig.human == null: return
	var x := p.en_clip(t)
	var hueco := 1.0 - smoothstep(1.2, 2.2, absf(p.ang))
	var baja := pow(clampf(x / 0.27, 0.0, 1.0), 0.8) * (1.0 - smoothstep(0.25, 0.37, x)) * hueco
	var cede := 0.0
	for i in 3:
		var u := (t - float(p.pasos[i][0]) + 0.02) / 0.17
		if u > 0.0 and u < 1.0: cede += sin(PI * u) * [1.0, 0.8, 0.5][i]
	var la := 1.0 if libre == "l" else -1.0
	rig.human.muelle = {"baja": 0.21 * baja + 0.055 * cede, "atras": 0.0, "detras": 0.16, "apoya": smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(0.24, 0.44, x)) * hueco, "curva": 0.50 * baja + 0.05 * cede,
		"gira": -la * 0.30 * baja, "mira": 0.55 * baja,
		"planta": {libre: smoothstep(0.12, 0.17, x) * (1.0 - smoothstep(0.25, 0.30, x)) * hueco, empuja: smoothstep(0.0, 0.06, x) * (1.0 - smoothstep(0.42, 0.47, x)) * hueco}}

## Tres apoyos: encogido sobre las piernas, la mano contraria al pie que empuja toca el suelo delante y mira al frente; de ahí sale.
func _tres_apoyos(rig: BodyRig, p: Arrancada, t: float) -> void:
	if rig.human == null: return
	var x := p.en_clip(t)
	var w := smoothstep(0.06, 0.19, x) * (1.0 - smoothstep(0.31, 0.42, x)) * (1.0 - smoothstep(1.2, 2.2, absf(p.ang)))
	if w <= 0.0: return
	var la := p.d.cross(Vector3.UP) * (1.0 if libre == "r" else -1.0)
	var m := p.origen + p.d * 0.40 + la * 0.22
	m.y = rig.ground_y + 0.155                 # apoya las yemas, como un velocista
	# baja y se despega con el codo doblado: la mano sube y se recoge hacia la cadera, el brazo nunca se queda recto
	var solt := smoothstep(0.24, 0.40, x)
	m += Vector3.UP * (0.20 * (1.0 - smoothstep(0.06, 0.20, x)) + 0.19 * solt) - p.d * 0.04 * solt + la * 0.12 * solt
	rig.human.mano_salida[libre] = [m, (la * 0.9 - p.d * 0.3 + Vector3.UP * 0.2).normalized(), (p.d * 0.30 + la * 0.25 + Vector3.DOWN).normalized(), -p.d, w, w]

func entrega(rig: BodyRig, p: Arrancada) -> void:
	if not ult.has(libre) or p.fin_n != p.n:
		rig._tronco_m = 1.0
		return
	var fw := -rig.global_basis.orthonormalized().z
	for s: String in [libre, empuja]:
		var cad := (rig.joints["hip_" + s] as Node3D).global_position
		rig._pisa[s] = {"d": ((ult[s].p as Vector3) - cad).dot(fw), "w": 1.0, "on": s == libre, "p": ult[s].p, "t": 0.0}
	rig._pisa_ult = libre
	rig._fase_pisa(libre, 0.01)
	rig._tronco_m = 2.0
