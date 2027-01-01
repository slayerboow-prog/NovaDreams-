class_name Codice
## EL CÓDICE: lo que se ha encontrado, con su historia. Cada apartado es una función que devuelve fichas {titulo, sub, texto, cita}.
## Las secciones vacías no se enseñan (criaturas, armas…): aparecen con el primer hallazgo.

static func secciones() -> Array:
	var l := [["DOCUMENTOS", documentos()], ["LUGARES", lugares()], ["CRIATURAS", criaturas()]]
	return l.filter(func(s: Array) -> bool: return not (s[1] as Array).is_empty())

static func documentos() -> Array:
	var l := []
	for k: String in Artefactos.TEXTOS:
		if Artefactos.leido(k):
			var t: Dictionary = Artefactos.TEXTOS[k]
			l.append({"titulo": t.t, "sub": "%s · %s" % [t.clase, t.donde], "cita": "\n".join(t.dice), "texto": t.nota})
	return l

static func lugares() -> Array:
	var l := []
	var s := Memoria.sitios("ruinas")
	for n: String in s:
		var que := ""
		for q: Array in RuinasRun.LUGARES:
			if q[2] == n: que = q[3]
		l.append({"titulo": n, "sub": "Ruinas Olvidadas", "cita": "", "texto": que})
	return l

## Las especies vistas: las apunta cada criatura al dejarse ver (Memoria "especie.<id>"). Aún no hay ninguna en el juego
static func criaturas() -> Array:
	return []

## Lo que se lleva encima: [nombre, qué fue, cómo se usa, si se tiene, si está despierto]
static func piezas() -> Array:
	var l := []
	for k: String in Artefactos.ORDEN:
		var c: Dictionary = Artefactos.CAT[k]
		if Artefactos.tiene(k):
			l.append({"titulo": c.n, "sub": "DESPIERTO" if Artefactos.despierto(k) else "ARTEFACTO", "cita": "", "texto": "%s\n\n%s" % [c.que, c.uso2 if Artefactos.despierto(k) else c.uso]})
		elif Artefactos.leido(c.texto):
			l.append({"titulo": c.n, "sub": "EN EL ALTAR · %d PRECURSORES" % Artefactos.precio(k), "cita": "", "texto": c.que, "falta": true})
	if CascadaRun.despierta():
		l.append({"titulo": "DESPERTAR ANCESTRAL", "sub": "TRANSFORMACIÓN", "cita": "", "texto": "La última llama te reconoció detrás del agua."})
	return l
