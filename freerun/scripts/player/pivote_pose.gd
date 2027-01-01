class_name PivotePose
extends RefCounted
## Cuerpo del pivotaje (Pivote): cadera baja, tronco que se resiste al giro, brazos abiertos y pies clavados en el mundo.

var n := -1
var ini := {}            # de dónde sale cada pie
var ult := {}
var sono := {}

const SALE_BAJO := 0.17        # m: la primera zancada sale agachada, como un velocista, y el cuerpo sube poco a poco ya corriendo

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
		if rig.human and rig.human.skeleton:      # corriendo, la zancada la mueve la malla: se sale del pie que se ve
			var sk := rig.human.skeleton
			for s: String in ini: ini[s][1] = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + s))).origin - Vector3.UP * (PIE_MALLA - BodyRig.SOLE)
		var d := "l" if p.lado > 0.0 else "r"
		p.venia(((ini[d][1] as Vector3) - (ini["r" if d == "l" else "l"][1] as Vector3)).dot(p.d0) < 0.0)
		if not p.derrape:
			d = "l" if p.lado > 0.0 else "r"
			var cual := "fuera" if p.uno else "dentro"
			var pie: Vector3 = ini[("r" if d == "l" else "l") if p.uno else d][1]
			if pie.y - p.origen.y < BodyRig.SOLE + 0.06 and (pie - p.origen).dot(p.d0) > (0.10 if p.uno else -0.25):
				p.clavado = {cual: pie}
				p._planta()
			elif not p.uno and pie.y - p.origen.y > 0.25:      # viene arriba: el otro aguanta clavado un poco más y este baja con tiempo
				p.tarda = 0.06
				p._tiempos()
				p._planta()
				ini["r" if d == "l" else "l"][0] = 0.05
	if p.derrape: return _derrapa(p, o, t)
	var f := clampf(p.v0 / 8.0, 0.7, 1.1)
	var b := _campana(x, lerpf(0.42, 0.52, p.k))
	var ca := p.cadera(t)
	var ho := p.hombros(t)
	var giro := clampf(ho - ca, -0.62, 0.62)
	var cab := clampf(p.mirada(t) - ca - giro, -1.05, 1.05)
	var sale := smoothstep(0.62, 1.0, x)
	# Primero se echa atrás para frenar, con los pies por delante; después se vuelca hacia el rumbo nuevo
	var frena := smoothstep(0.0, 0.10, x) * (1.0 - smoothstep(lerpf(0.26, 0.40, p.k), lerpf(0.55, 0.68, p.k), x))
	var corte := 1.0 - p.k      # recorte de ~90°: tronco volcado sobre la cadera, bajo y hacia dentro
	o.pelvis = Vector3(lerpf(-0.16 - 0.12 * b - 0.10 * sale, -0.10, frena) - 0.14 * corte * b, 0, p.lado * (0.06 * b + 0.16 * frena))
	o.spine = Vector3(lerpf(-0.10 - 0.24 * b * f, -0.32, frena) - 0.20 * corte * b, giro, p.lado * (-0.10 * b - 0.10 * frena))
	o.neck = Vector3(lerpf(0.16 + 0.12 * b - 0.30 * sale, 0.10, frena) + 0.26 * corte * b, cab, 0)
	# Brazos: se abren para equilibrar; al salir, el de fuera delante y el de dentro atrás (contrarios a las piernas)
	var de := "l" if p.lado > 0.0 else "r"
	var fu := "r" if p.lado > 0.0 else "l"
	var sg := {"l": -1.0, "r": 1.0}
	var abre := 0.16 + lerpf(0.40, 0.80, p.k) * sin(PI * clampf(x * 1.06, 0.0, 1.0))
	o["shoulder_" + fu] = Vector3(lerpf(lerpf(-0.25, 0.20, smoothstep(0.1, 0.6, x)), 1.12, sale), 0, sg[fu] * abre)
	o["shoulder_" + de] = Vector3(lerpf(lerpf(0.20, -0.35, smoothstep(0.0, 0.5, x)), lerpf(-0.62, -1.25, p.k), sale), 0, sg[de] * lerpf(abre * 0.9, maxf(abre * 0.9, 0.42), sale))      # codo atrás junto a la cadera: el hombro no llega por encima de la espalda
	o["elbow_" + fu] = Vector3(lerpf(lerpf(1.35, 1.10, b), 1.75, sale), 0, 0)
	o["elbow_" + de] = Vector3(lerpf(lerpf(1.35, 1.00, b), 1.60, sale), 0, 0)
	for s in ["l", "r"]:                      # base de las piernas: luego mandan los apoyos
		o["hip_" + s] = Vector3(0.55, 0, sg[s] * 0.12)
		o["knee_" + s] = Vector3(-0.95, 0, 0)
	# El cuerpo se echa hacia donde acelera: atrás al frenar, hacia el rumbo nuevo al empujar
	var ac := p.acel(t)
	var hacia := rig.global_basis.orthonormalized().inverse() * ac
	hacia.y = 0.0
	var inc := minf(ac.length() / 9.81 * lerpf(0.17, 0.22, frena) * (1.0 + 0.25 * corte), lerpf(0.46, 0.56, frena)) * smoothstep(0.0, 0.13, x) * (1.0 - 0.35 * sale)
	var til := Basis()
	if hacia.length() > 0.1:
		til = Basis(Vector3.UP.cross(hacia.normalized()).normalized(), inc)
	return [lerpf(0.42, 0.25, p.k) * b * f * (1.0 - 0.10 * frena) * (1.0 - 0.45 * smoothstep(0.66, 1.0, x)) + 0.05 * x, til]          # frenando, piernas casi estiradas: baja al clavar

## DERRAPE en cinco tiempos que se funden: clava el pie de fuera y resbala abierto (`abre`), la mano baja, se comprime mirando ya a
## la salida (`carga`) y se dispara (`sale`). Todo se mide con la velocidad y el ángulo de verdad (Pivote.hondo).
static func agacha(p: Pivote, t: float) -> float:
	return smoothstep(-p.tb * 0.06, p.tb * 0.34, t) * lerpf(0.86, 1.0, smoothstep(p.tb * 0.30, p.ts, t)) * (1.0 - smoothstep(p.ts + 0.01, p.ts + 0.24, t))      # al dispararse la cadera sube ya: si se queda abajo mientras las piernas se estiran, acaba en espagat
static func carga(p: Pivote, t: float) -> float:
	return smoothstep(p.tb * 0.40, p.ts, t) * (1.0 - smoothstep(p.ts, p.ts + 0.20, t))
static func abre(p: Pivote, t: float) -> float:
	return smoothstep(0.0, p.tb * 0.34, t) * (1.0 - smoothstep(p.tb * 0.58, p.ts, t))

func _derrapa(p: Pivote, o: Dictionary, t: float) -> Array:
	var h := lerpf(0.55, 1.0, p.hondo)
	var b := agacha(p, t) * h
	var c := carga(p, t) * h
	var a := abre(p, t) * h
	var sale := smoothstep(p.ts, p.dur, t)
	var ca := p.cadera(t)
	var giro := clampf(p.hombros(t) - ca, -0.5, 0.5)
	var cab := clampf(p.mirada(t) - ca - giro, -1.0, 1.0)
	var de := "l" if p.lado > 0.0 else "r"                 # la mano y la pierna de dentro
	var fu := "r" if p.lado > 0.0 else "l"
	var sg := {"l": -1.0, "r": 1.0}
	var tira := smoothstep(p.ts, p.ts + 0.12, t) * (1.0 - 0.12 * smoothstep(p.ts + 0.28, p.dur, t))        # el disparo: tronco tendido hacia delante
	o.pelvis = Vector3(-0.10 - 0.50 * b - 0.24 * c - 0.68 * tira, 0, sg[de] * -0.24 * a)
	o.spine = Vector3(-0.08 - 0.30 * b - 0.66 * c - 0.26 * tira, giro + sg[fu] * (0.56 * a + 0.40 * c), sg[de] * (-0.24 * a - 0.12 * c))
	o.neck = Vector3(0.06 + 0.42 * b + 0.54 * c + 0.78 * tira, cab - sg[fu] * (0.46 * a + 0.34 * c), 0)      # la cabeza arriba, mirando a donde va
	# la mano de dentro baja al suelo con el codo blando y, al salir, sube a la frente mientras la otra tira atrás
	var mano := smoothstep(p.tb * 0.12, p.tb * 0.42, t) * (1.0 - smoothstep(p.ts, p.ts + 0.16, t)) * p.hondo
	var atras := smoothstep(p.ts, p.ts + 0.17, t)
	o["shoulder_" + de] = Vector3(lerpf(lerpf(0.45, 1.55, mano), 1.15, atras), 0, sg[de] * lerpf(lerpf(0.62, 0.30, mano), 0.34, atras))
	o["elbow_" + de] = Vector3(lerpf(lerpf(0.9, 0.75, mano), 1.75, atras), 0, 0)
	# el otro equilibra abierto al costado (un hombro no llega por encima de la espalda) y, al cargar, baja junto a la cadera con el
	# codo doblado detrás, como en unos tacos de salida
	var abierto := smoothstep(0.0, p.tb * 0.4, t)
	var junto := maxf(atras, smoothstep(0.15, 0.75, c))
	o["shoulder_" + fu] = Vector3(lerpf(lerpf(0.1, -0.20, abierto), -0.80, junto), 0, sg[fu] * lerpf(lerpf(0.45, 1.05, a / h), 0.30, junto))
	o["elbow_" + fu] = Vector3(lerpf(lerpf(1.2, 1.0, a / h), 1.60, junto), 0, 0)
	for s in ["l", "r"]:
		o["hip_" + s] = Vector3(1.2 if s == de else 0.2, 0, sg[s] * 0.16)
		o["knee_" + s] = Vector3(-1.7 if s == de else -0.6, 0, 0)
	# se tumba contra la marcha: al principio hacia atrás y, según gira la cadera, hacia el interior de la curva
	var fr := smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(p.tb * 0.70, p.tb, t)) * h
	var hacia := Basis(Vector3.UP, -ca) * Vector3.BACK      # (en el marco del cuerpo: contra la marcha)
	var til := Basis(Vector3.UP.cross(hacia).normalized(), 0.44 * fr)
	return [0.485 * b + lerpf(0.16, -0.19, smoothstep(0.35, 0.8, p.hondo)) * c * smoothstep(p.tb * 0.62, p.ts, t) + 0.03 * tira * h + 0.07 * sale + SALE_BAJO * h * smoothstep(p.ts + 0.02, p.ts + 0.18, t), til]      # al cargar la cadera sube, como en unos tacos; más baja, la rodilla de atrás topa con el suelo y todo el cuerpo (pies incluidos) sube 14 cm

## Altura del suelo de verdad bajo un punto (rampas, bordillos); si ahí no hay suelo cercano, la del cuerpo
func _suelo(rig: BodyRig, q: Vector3, tope: float) -> float:
	var y := rig.player.sensor.ground_below(Vector3(q.x, rig.ground_y + 0.6, q.z))
	return y if absf(y - rig.ground_y) < tope else INF

## Pies del derrape: el de fuera se clava y barre abierto; al comprimir se recoge detrás, como en unos tacos. En la salida el de
## dentro empuja hasta estirarse y el de fuera pasa con la rodilla arriba y da el primer paso.
const PIE_MALLA := 0.092                 # tobillo de la malla con la suela plana en el suelo
func _pies_derrape(rig: BodyRig, p: Pivote, t: float) -> void:
	var de := "l" if p.lado > 0.0 else "r"
	var h := lerpf(0.55, 1.0, p.hondo)
	var ab := abre(p, t)
	for s: String in ["l", "r"]:
		var c := "f" + s
		var tq := minf(t, p.ts)
		var f := p.rumbo(tq)
		var la := f.cross(Vector3.UP) * (1.0 if s == "r" else -1.0)
		var b := smoothstep(0.0, p.tb * 0.40, t) * h
		var tf := p.tb * 0.88      # resbalan los dos con el cuerpo, que sigue yéndose por inercia; solo el final queda clavado
		var q := p.sitio(tq) if tq <= tf else p.sitio(tf).lerp(p.sitio(tq), 0.35)
		if s == de:
			var bola := _bola_dentro(p, tq, s, h)
			if tq > tf: bola = _bola_dentro(p, tf, s, h).lerp(bola, 0.35)
			q = bola - p.rumbo(tq) * BodyRig.PIE_PLANTA * (1.0 - 0.95 * 0.45 * carga(p, tq) * h)
		else: q += -f * lerpf(0.26, lerpf(0.88, 0.42, ab), b) + la * lerpf(0.13, lerpf(0.24, 0.76, ab), b)      # recogido: cerca, sobre la puntera, como en unos tacos (más lejos la tibia se tumbaba en el suelo)
		var gy := _suelo(rig, q, 0.30)
		var base: float = (gy if gy != INF else rig.ground_y) + BodyRig.SOLE
		var y := 0.0
		# agachado del todo el tobillo no da más: los dos talones suben y las punteras se quedan en el suelo
		var emp := 0.45 * carga(p, t) * h if s == de else 0.85 * b * (1.0 - ab)                 # abierto resbala con la suela; recogido, con la puntera
		var rum := p.cadera(tq) + (0.0 if s == de else (-1.0 if s == "r" else 1.0) * lerpf(0.30, 0.62, ab) * b)
		var pisa := true
		var clava := 1.0
		var entra := 0.12 if s != de else 0.17
		if t < entra:
			var u := t / entra
			var p0: Vector3 = ini[s][1]
			y = lerpf(maxf(p0.y - base, 0.0), 0.0, u) + 0.05 * sin(PI * u)
			q = p0.lerp(q, smoothstep(0.0, 1.0, u))
			pisa = u > 0.97
			clava = smoothstep(0.0, 0.5, u)
		if t > p.ts:
			var cu := p.sitio(t)
			var vue := clampf((t - p.ts) / (p.dur - 0.03 - p.ts), 0.0, 1.0)
			if s == de:      # empuja hasta estirarse y se queda atrás, larga, mientras el cuerpo vuela a ras de suelo; al caer, el talón ya sube
				emp = maxf(emp, smoothstep(p.ts + 0.02, p.ts + 0.13, t))
				var va := smoothstep(p.ts + 0.12, p.ts + 0.22, t)
				if va > 0.0:
					var rec := smoothstep(0.62, 1.0, vue)
					q = q.lerp(cu - p.d1 * lerpf(0.84, 0.52, rec) + la * 0.10, va)
					y = lerpf(0.13, 0.31, rec) * va
					clava = 1.0 - va
					pisa = false
			else:            # la rodilla sube con el cuerpo y el pie busca el suelo lejos
				var rel := q - p.sitio(p.ts)
				var pone := p.sitio(p.dur - 0.03) + p.d1 * 0.24 + la * 0.10
				var aire := cu + rel.lerp(p.d1 * 0.50 + la * 0.11, smoothstep(0.0, 0.62, vue)) + la * 0.05 * sin(PI * minf(vue * 1.6, 1.0))
				q = aire.lerp(pone, smoothstep(0.60, 1.0, vue))
				y = 0.36 * sin(PI * pow(vue, 0.72))
				emp *= 1.0 - smoothstep(0.0, 0.3, vue)
				rum = lerpf(rum, p.ang, vue)
				if rig.human: rig.human.pie_vuela[s] = [p.d1, 0.34 * (1.0 - smoothstep(0.72, 1.0, vue)), smoothstep(0.10, 0.42, vue)]
				pisa = vue <= 0.0 or vue >= 1.0
				clava = maxf(1.0 - smoothstep(0.0, 0.2, vue), smoothstep(0.8, 1.0, vue))
		y += 0.115 * emp + 0.024 * smoothstep(0.0, 0.25, emp)
		if pisa and not sono.has(s + str(t > p.ts)):
			sono[s + str(t > p.ts)] = true
			rig.footstep.emit(1.0)
		ult[s] = {"p": Vector3(q.x, y, q.z), "pisa": pisa}
		rig.contact_w[c] = 1.0 if pisa else 0.0
		rig.plants[c] = Vector3(q.x, base + y, q.z)
		rig._limb_ik(c, rig.plants[c], 1.0)
		if rig.human:
			rig.human.media_planta[s] = smoothstep(0.0, 0.2, emp) if pisa or (t > p.ts and s == de) else 0.0
			rig.human.pie_clava[s] = [rig.plants[c] + Vector3.UP * (PIE_MALLA - BodyRig.SOLE), clava]
			rig.human.pie_rumbo[s] = [p.d0.rotated(Vector3.UP, rum + (0.10 if s == "l" else -0.10)), smoothstep(0.0, 0.10, t)]      # entra poco a poco: el pie que venía arriba se torcía de golpe
	# la mano de dentro se apoya por delante y al lado, donde de verdad hay suelo, y resbala con él; en giros abiertos no baja
	var w := smoothstep(p.tb * 0.24, p.tb * 0.42, t) * (1.0 - smoothstep(p.ts + 0.02, p.ts + 0.13, t)) * smoothstep(0.35, 0.75, p.hondo)
	if w > 0.0 and rig.human:
		var tq := minf(t, p.ts)
		var f := p.rumbo(tq)
		var la := f.cross(Vector3.UP) * (1.0 if de == "r" else -1.0)
		var m := p.sitio(tq) + f * lerpf(0.46, 0.38, ab) + la * lerpf(0.20, 0.36, ab)
		var gy := _suelo(rig, m, 0.22)
		if gy == INF: return                                  # un hueco o un escalón alto: se queda en el aire, equilibrando
		m.y = gy + 0.050
		rig.human.hand_goals[de] = [rig.limb_end("h" + de).lerp(m, w), (la * 0.8 - f * 0.4 + Vector3.UP * 0.2).normalized(), (f * 0.75 + la * 0.65).normalized(), Vector3.DOWN, w]

## Dónde cae la bola del pie de dentro si fuera con el cuerpo en el instante tq
func _bola_dentro(p: Pivote, tq: float, s: String, h: float) -> Vector3:
	var f := p.rumbo(tq)
	var la := f.cross(Vector3.UP) * (1.0 if s == "r" else -1.0)
	var b := smoothstep(0.0, p.tb * 0.40, tq) * h
	return p.sitio(tq) + f * (lerpf(0.10, 0.14, b) + BodyRig.PIE_PLANTA) + la * lerpf(0.13, 0.17, b)

## Pies: cada uno va de apoyo en apoyo; apoyado no se mueve, y al empujar levanta el talón
func pies(rig: BodyRig, p: Pivote) -> void:
	var t := tiempo(p)
	var gy := rig.player.sensor.ground_below(rig.player.global_position + Vector3.UP * 0.5)
	rig.ground_y = gy if gy != -INF else rig.player.global_position.y
	if rig.human: rig.human.pivotando = true
	if p.derrape:
		_pies_derrape(rig, p, t)
		return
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
		var clava := 0.0
		for e in p.pies[q[0]]:
			if t < a0:                                # todavía empuja donde estaba
				y = maxf(p0.y - base, 0.0)
				clava = 1.0
				break
			if t < e[0]:                              # en el aire hacia el siguiente apoyo
				var u := clampf((t - a0) / maxf(e[0] - a0, 0.02), 0.0, 1.0)
				var h0 := maxf(p0.y - base, 0.0)
				pos = p0.lerp(e[2], smoothstep(0.0, 1.0, u))
				y = lerpf(h0, 0.0, u * u) + 0.17 * sin(PI * u) * minf((e[0] - a0) / 0.14, 1.0)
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
				clava = smoothstep(0.0, 0.5, u) if a0 <= 0.06 else maxf(smoothstep(0.25, 0.95, u), 1.0 - smoothstep(0.0, 0.3, u))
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
			clava = 1.0 - u2
		var ca := p.cadera(t)                         # la pierna no se retuerce: el pie gira sobre la media planta si la cadera se va
		rum = clampf(rum, ca - 0.75, ca + 0.75)
		if pisa:
			pos += BodyRig.sobre_planta(p.d0, r_pisa, rum, emp)
		ult[s] = {"p": Vector3(pos.x, y, pos.z), "pisa": pisa}
		rig.contact_w[c] = 1.0 if pisa else 0.0
		rig.plants[c] = Vector3(pos.x, base + y, pos.z)
		rig._limb_ik(c, rig.plants[c], w)
		if rig.human:
			rig.human.media_planta[s] = emp if pisa else 0.0
			rig.human.pie_clava[s] = [rig.plants[c] + Vector3.UP * (PIE_MALLA - BodyRig.SOLE), 1.0 if pisa else clava]
			rig.human.pie_rumbo[s] = [p.d0.rotated(Vector3.UP, rum + (0.10 if s == "l" else -0.10)), smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.05, 0.20, y))]      # en alto el pie va con su pierna: orientarlo en planta lo retorcía

## Al terminar, la carrera sigue por el pie que acaba de pisar
func entrega(rig: BodyRig, p: Pivote) -> void:
	var de := "l" if p.lado > 0.0 else "r"
	var fu := "r" if p.lado > 0.0 else "l"
	if p.derrape:                             # aquí el primer paso lo da el de fuera
		var x := de
		de = fu
		fu = x
	var fw := -rig.global_basis.orthonormalized().z
	for s in [de, fu]:
		if not ult.has(s): return
		var cad := (rig.joints["hip_" + s] as Node3D).global_position
		rig._pisa[s] = {"d": ((ult[s].p as Vector3) - cad).dot(fw), "w": 1.0, "on": s == de and p.fin_n == p.n, "p": ult[s].p, "t": p.solape if s == de else 0.0, "malla": s == de, "alto": 0.0 if s == de else maxf((ult[s].p as Vector3).y, 0.0)}
	rig._pisa_ult = de
	var hace := 0.03 if p.derrape else p.solape      # lo que lleva pisando `de`: el siguiente en pisar es el otro
	rig._zanc_gr = lerpf(0.5, 1.0, p.hondo) if p.derrape else 0.0
	rig._fase_pisa(de, hace)
	if not p.derrape and rig.human:      # el brazo contrario al pie que pisa va delante
		rig.human.braceo = {"l": 1.0, "r": -1.0} if de == "r" else {"l": -1.0, "r": 1.0}
		rig._brazo_suave = 0.36
		rig.human.limit_t = 0.36
	rig._tronco_m = lerpf(9.0, 0.0, p.k)
	rig._sale_bajo = SALE_BAJO * lerpf(0.55, 1.0, p.hondo) if p.derrape else 0.0
