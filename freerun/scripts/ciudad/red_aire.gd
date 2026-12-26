class_name RedAire
extends RefCounted
## Comprueba que la ciudad se recorre por el aire: une los apoyos (CiudadVieja.nodos) con lo que el atleta alcanza de
## verdad y mira, calle por calle, si se llega de un extremo al otro sin pisar el suelo NI los tejados.
##   salto en carrera: 4,2 m de hueco, hasta 0,9 m más arriba o 3,2 más abajo · de pie a colgarse: 1,3 m y 2,5 más arriba
##   barra: se coge entre 1,6 y 2,5 m por encima de los pies y se suelta a 3,6 m, por debajo

static func pasa(a: Array, b: Array) -> bool:
	var d := Vector2(a[0].x - b[0].x, a[0].z - b[0].z).length()
	var y: float = b[0].y - a[0].y
	if a[1] == "barra":
		return d < 3.6 and (y < -0.9 and y > -4.6 or (b[1] == "barra" and absf(y) < 0.4))
	if b[1] == "barra":
		return d < 2.6 and y > 1.5 and y < 2.6
	if a[1] == "imposta" and b[1] == "imposta" and d < 1.75 and absf(y) < 0.05:
		return true
	return (d < 4.2 and y < 0.9 and y > -3.2) or (d < 1.4 and y <= 2.5 and y > 0.0)

static func mira(c: CiudadVieja, sin_imposta := false) -> Dictionary:
	var n: Array = c.nodos.filter(func(q): return q[1] != "tejado" and not (sin_imposta and q[1] == "imposta"))
	var rej := {}
	for i in n.size():
		var k := Vector2i(floori(n[i][0].x / 4.2), floori(n[i][0].z / 4.2))
		if not rej.has(k): rej[k] = []
		rej[k].append(i)
	var g := []
	for i in n.size():
		var l := []
		var k := Vector2i(floori(n[i][0].x / 4.2), floori(n[i][0].z / 4.2))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for j in rej.get(k + Vector2i(dx, dz), []):
					if j != i and pasa(n[i], n[j]): l.append(j)
		g.append(l)
	# grupo más grande al que se llega
	var com := []
	com.resize(n.size()); com.fill(-1)
	var tam := []
	for i in n.size():
		if com[i] >= 0: continue
		var id := tam.size()
		var pila := [i]; com[i] = id
		var m := 0
		while not pila.is_empty():
			var a: int = pila.pop_back(); m += 1
			for b in g[a]:
				if com[b] < 0 and a in g[b]:
					com[b] = id; pila.append(b)
		tam.append(m)
	var gr: int = tam.find(tam.max())
	var malas := []
	var tramos := 0
	for s in c.calles:
		var t: float = s[2]
		while t <= s[3]:
			var p := Vector3(s[1], 0, t) if s[0] == 1 else Vector3(t, 0, s[1])
			var ok := false
			for i in n.size():
				if com[i] == gr and Vector2(n[i][0].x - p.x, n[i][0].z - p.z).length() < 3.2: ok = true; break
			tramos += 1
			if not ok: malas.append(p)
			t += 3.0
	return {"apoyos": n.size(), "unidos": tam.max(), "tramos": tramos, "malos": malas}
