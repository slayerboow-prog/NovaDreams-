class_name PivotePose
extends RefCounted
## Cuerpo del pivotaje (Pivote): cadera baja, tronco que se resiste al giro, brazos abiertos y pies clavados en el mundo.

var n := -1
var ini := {}            # de dónde sale cada pie
var ult := {}
var sono := {}

static func _campana(x: float, pico: float) -> float:
	return smoothstep(0.0, pico, x) * (1.0 - 0.36 * smoothstep(pico, 1.0, x))

func tiempo(p: Pivote) -> float:
	return minf(p.t + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, p.dur)

## Devuelve [cuánto baja el cuerpo, inclinación]
func pose(rig: BodyRig, p: Pivote, o: Dictionary) -> Array:
	var t := tiempo(p)
	var x := t / p.dur
	if n != p.n:
		n = p.n
		sono = {}
		ini = {"l": [0.0, rig.limb_end("fl"), 0.0], "r": [0.0, rig.limb_end("fr"), 0.0]}
		var d := "l" if p.lado > 0.0 else "r"
		p.venia(((ini[d][1] as Vector3) - (ini["r" if d == "l" else "l"][1] as Vector3)).dot(p.d0) < 0.0)
	var f := clampf(p.v0 / 8.0, 0.7, 1.1)
	var b := _campana(x, lerpf(0.42, 0.52, p.k))
	var ca := p.cadera(t)
	var ho := p.hombros(t)
	var giro := clampf(ho - ca, -0.62, 0.62)
	var cab := clampf(p.mirada(t) - ca - giro, -1.05, 1.05)
	var sale := smoothstep(0.62, 1.0, x)
	# Primero se echa atrás para frenar, con los pies por delante; después se vuelca hacia el rumbo nuevo
	var frena := smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(lerpf(0.26, 0.40, p.k), lerpf(0.55, 0.68, p.k), x))
	o.pelvis = Vector3(lerpf(-0.16 - 0.12 * b - 0.10 * sale, 0.10, frena), 0, p.lado * 0.06 * b)
	o.spine = Vector3(lerpf(-0.10 - 0.24 * b * f, -0.02, frena), giro, p.lado * -0.10 * b)
	o.neck = Vector3(lerpf(0.16 + 0.12 * b - 0.30 * sale, -0.10, frena), cab, 0)
	# Brazos: se abren para equilibrar; al salir, el de fuera delante y el de dentro atrás (contrarios a las piernas)
	var de := "l" if p.lado > 0.0 else "r"
	var fu := "r" if p.lado > 0.0 else "l"
	var sg := {"l": -1.0, "r": 1.0}
	var abre := 0.16 + lerpf(0.72, 0.92, p.k) * sin(PI * clampf(x * 1.06, 0.0, 1.0))
	o["shoulder_" + fu] = Vector3(lerpf(lerpf(-0.25, 0.42, smoothstep(0.1, 0.6, x)), 1.12, sale), 0, sg[fu] * abre)
	o["shoulder_" + de] = Vector3(lerpf(lerpf(0.35, 0.10, smoothstep(0.0, 0.5, x)), -1.25, sale), 0, sg[de] * abre * 0.9)
	o["elbow_" + fu] = Vector3(lerpf(lerpf(1.35, 0.70, b), 1.75, sale), 0, 0)
	o["elbow_" + de] = Vector3(lerpf(lerpf(1.35, 0.60, b), 1.60, sale), 0, 0)
	for s in ["l", "r"]:                      # base de las piernas: luego mandan los apoyos
		o["hip_" + s] = Vector3(0.55, 0, sg[s] * 0.12)
		o["knee_" + s] = Vector3(-0.95, 0, 0)
	# El cuerpo se echa hacia donde acelera: atrás al frenar, hacia el rumbo nuevo al empujar
	var ac := p.acel(t)
	var hacia := rig.global_basis.orthonormalized().inverse() * ac
	hacia.y = 0.0
	var inc := minf(ac.length() / 9.81 * lerpf(0.17, 0.22, frena), lerpf(0.46, 0.56, frena)) * smoothstep(0.0, 0.13, x) * (1.0 - 0.35 * sale)
	var til := Basis()
	if hacia.length() > 0.1:
		til = Basis(Vector3.UP.cross(hacia.normalized()).normalized(), inc)
	return [lerpf(0.17, 0.23, p.k) * b * f * (1.0 - 0.75 * frena) + 0.05 * x, til]          # frenando, piernas casi estiradas: baja al clavar

## Pies: cada uno va de apoyo en apoyo; apoyado no se mueve, y al empujar levanta el talón
func pies(rig: BodyRig, p: Pivote) -> void:
	var t := tiempo(p)
	var gy := rig.player.sensor.ground_below(rig.player.global_position + Vector3.UP * 0.5)
	rig.ground_y = gy if gy != -INF else rig.player.global_position.y
	for q in [["dentro", "l" if p.lado > 0.0 else "r"], ["fuera", "r" if p.lado > 0.0 else "l"]]:
		var s: String = q[1]
		var c := "f" + s
		var base: float = rig.ground_y + BodyRig.SOLE + rig._talon(c)
		var de: Array = ini[s]
		var a0: float = de[0]
		var p0: Vector3 = de[1]
		var r0: float = de[2]
		var y := 0.0
		var pos := p0
		var rum := r0
		var w := 1.0
		var pisa := false
		var emp := 0.0
		var r_pisa := 0.0
		for e in p.pies[q[0]]:
			if t < e[0]:                              # en el aire hacia el siguiente apoyo
				var u := clampf((t - a0) / maxf(e[0] - a0, 0.02), 0.0, 1.0)
				var h0 := maxf(p0.y - base, 0.0)
				pos = p0.lerp(e[2], smoothstep(0.0, 1.0, u))
				y = lerpf(h0, 0.0, u * u) + 0.13 * sin(PI * u) * minf((e[0] - a0) / 0.14, 1.0)
				var largo := smoothstep(0.12, 0.24, float(e[0]) - a0)
				if largo > 0.0:                     # vuelo largo: la rodilla dobla y el pie pasa recogido por debajo de la cadera
					var tm: float = lerpf(a0, e[0], 0.42)
					var medio := p.sitio(tm) - p.rumbo(tm) * 0.16 + p.rumbo(tm).cross(Vector3.UP) * (0.11 if s == "r" else -0.11)
					var ctl := (medio - p0 * 0.3364 - (e[2] as Vector3) * 0.1764) / 0.4872
					var cur := p0 * (1.0 - u) * (1.0 - u) + ctl * 2.0 * u * (1.0 - u) + (e[2] as Vector3) * u * u
					pos = pos.lerp(cur, largo)
					y = lerpf(y, lerpf(h0, 0.0, u) + 0.23 * sin(PI * pow(u, 0.8)), largo)
				rum = lerpf(r0, e[3], u)
				pisa = false
				break
			pos = e[2]
			rum = e[3]
			pisa = t < e[1]
			r_pisa = e[3]
			emp = smoothstep(0.45, 1.0, (t - e[0]) / maxf(minf(e[1], 9.0) - e[0], 0.05)) if e[1] < 9.0 else 0.0
			y = 0.10 * emp
			if not sono.has("%s%.3f" % [s, e[0]]):
				sono["%s%.3f" % [s, e[0]]] = true
				rig.footstep.emit(clampf(p.v0 / 8.0, 0.4, 1.0))
			a0 = minf(e[1], 9.0)
			var ce := p.cadera(minf(t, a0))
			p0 = Vector3(pos.x, base + y, pos.z) + BodyRig.sobre_planta(p.d0, e[3], clampf(rum, ce - 0.75, ce + 0.75), emp)
			r0 = rum
		if not pisa and t >= a0 and p.pies[q[0]][-1][0] <= t:          # ya ha empujado: recoge hacia delante
			var u2 := clampf((t - a0) / 0.10, 0.0, 1.0)
			pos = p0.lerp(p.sitio(t) - p.d1 * 0.34, u2)
			y = 0.10 + 0.26 * u2
		var ca := p.cadera(t)                         # la pierna no se retuerce: el pie gira sobre la media planta si la cadera se va
		rum = clampf(rum, ca - 0.75, ca + 0.75)
		if pisa:
			pos += BodyRig.sobre_planta(p.d0, r_pisa, rum, emp)
		ult[s] = {"p": pos, "pisa": pisa}
		rig.contact_w[c] = 1.0 if pisa else 0.0
		rig.plants[c] = Vector3(pos.x, base + y, pos.z)
		rig._limb_ik(c, rig.plants[c], w)
		if rig.human:
			rig.human.media_planta[s] = emp if pisa else 0.0
			rig.human.pie_rumbo[s] = [p.d0.rotated(Vector3.UP, rum + (0.10 if s == "l" else -0.10)), 1.0]

## Al terminar, la carrera sigue por el pie que acaba de pisar
func entrega(rig: BodyRig, p: Pivote) -> void:
	var de := "l" if p.lado > 0.0 else "r"
	var fu := "r" if p.lado > 0.0 else "l"
	var fw := -rig.global_basis.orthonormalized().z
	for s in [de, fu]:
		if not ult.has(s): return
		var cad := (rig.joints["hip_" + s] as Node3D).global_position
		rig._pisa[s] = {"d": ((ult[s].p as Vector3) - cad).dot(fw), "w": 1.0, "on": s == de and p.fin_n == p.n, "p": ult[s].p, "t": p.solape if s == de else 0.0}
	rig._pisa_ult = de
	rig._fase_en(de, 0.05 + p.solape)
	rig._tronco_m = lerpf(9.0, 0.0, p.k)
