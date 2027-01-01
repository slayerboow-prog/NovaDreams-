class_name Universo
## LOS MUNDOS, en orden: mundo → regiones. Aquí están solo los que ya se pueden pisar; un mundo nuevo se añade a MUNDOS y el Atlas, el
## diario y los viajes lo cogen de ahí. Lo que no se ha descubierto no sale ni como hueco: `estado` dice desde cuándo se sabe de él.

enum { NADA, RUMOR, VISTO, PISADO, ENTERO }
const NOMBRES := ["", "RUMOR", "VISTO", "VISITADO", "COMPLETO"]

## sitio: dónde flota en el mapa (0..1) · tam: radio · piel: colores de la esfera (ver shaders/universo/planeta)
const MUNDOS := {
	"tierra": {"nombre": "LA TIERRA", "lema": "Barcelona, donde empieza todo", "sitio": Vector2(0.19, 0.62), "tam": 0.20,
		"que": "Tejados, patios y calles que os sabéis de memoria. La ciudad sigue con su vida: turistas, ladrones y alguien que no es de aquí.",
		"piel": [Color("0d2a4a"), Color("2f5a3c"), Color("c9b98a"), Color("7fc4ff")], "nubes": 0.75, "anillo": 0.0,
		"regiones": ["barcelona"]},
	"ruinas": {"nombre": "RUINAS OLVIDADAS", "lema": "El planeta de los que se fueron", "sitio": Vector2(0.60, 0.42), "tam": 0.29,
		"que": "Una isla verde y partida alrededor de una ciudad que alguien vació. El agua es lo único que despierta la piedra.",
		"piel": [Color("5a2416"), Color("b25a30"), Color("e8c08a"), Color("ffb36b")], "nubes": 0.18, "anillo": 0.0,
		"regiones": ["foro", "sala1", "cascada"]},
	"soles": {"nombre": "DOS SOLES", "lema": "Una calzada que se cae detrás de ti", "sitio": Vector2(0.28, 0.17), "tam": 0.095,
		"que": "Nunca es de noche. Alguien levantó una calzada en el aire y dejó de cuidarla.",
		"piel": [Color("6b3a1a"), Color("d08a3c"), Color("ffe2a0"), Color("ffd27a")], "nubes": 0.35, "anillo": 0.0,
		"regiones": []},
	"hielo": {"nombre": "EL HIELO", "lema": "Un río helado entre puertas enterradas", "sitio": Vector2(0.86, 0.76), "tam": 0.12,
		"que": "Las puertas asoman solo hasta el dintel. Lo demás lleva siglos bajo el hielo.",
		"piel": [Color("2b5f86"), Color("8fc6e0"), Color("f2fbff"), Color("a9e4ff")], "nubes": 0.5, "anillo": 1.0,
		"regiones": []}}

const REGIONES := {
	"barcelona": {"nombre": "BARCELONA", "que": "Ciudad abierta."},
	"foro": {"nombre": "LAS RUINAS", "que": "El Campo de Pilares, el Palacio Caído, el Anfiteatro y el Foro."},
	"sala1": {"nombre": "LA SALA DEL SALTO", "que": "La primera del Templo, al fondo del Tajo."},
	"cascada": {"nombre": "DETRÁS DEL AGUA", "que": "No está en ningún plano."}}

## Lo que se ve en el mapa pintado de cada mundo: nombre, sitio en la imagen (0..1), clase y qué es. `de`: la zona de las Ruinas que lo
## abre; los que no la tienen aún no se pueden pisar: se ven de lejos, y el mapa lo dice
const MAPA := {"ruinas": {
	"palacio": {"nombre": "PALACIO CAÍDO", "en": Vector2(0.2903, 0.190), "clase": "ruina", "de": "PALACIO CAÍDO", "que": "Cayó hacia dentro. Nadie lo empujó desde fuera."},
	"anfiteatro": {"nombre": "ANFITEATRO", "en": Vector2(0.2937, 0.385), "clase": "ruina", "de": "ANFITEATRO", "que": "No hay puertas para el público. Solo una para los que iban a hablar."},
	"foro": {"nombre": "EL FORO", "en": Vector2(0.420, 0.468), "clase": "principal", "de": "EL FORO", "que": "Tres aguas llegaban aquí."},
	"templo": {"nombre": "TEMPLO ANCESTRAL", "en": Vector2(0.5007, 0.155), "clase": "principal", "de": "", "que": "Se ve desde toda la isla. La luz no se apaga nunca."},
	"antiguas": {"nombre": "RUINAS ANTIGUAS", "en": Vector2(0.2005, 0.545), "clase": "ruina", "de": "", "que": "Una ciudad entera, calle por calle."},
	"lago": {"nombre": "LAGO SAGRADO", "en": Vector2(0.5054, 0.580), "clase": "natural", "de": "", "que": "Todo lo que cae de la montaña acaba aquí."},
	"desierto": {"nombre": "DESIERTO SULFÚRICO", "en": Vector2(0.7463, 0.545), "clase": "natural", "de": "", "que": "La arena quema aunque no haya sol."},
	"cuevas": {"nombre": "CUEVAS DEL ORIGEN", "en": Vector2(0.7565, 0.175), "clase": "anomalia", "de": "", "que": "La roca brilla por dentro."}}}

static func pisado(m: String, l: String) -> bool:
	var de := String(MAPA[m][l].de)
	return de != "" and Memoria.sitios(m).has(de)

static func estado(m: String) -> int:
	match m:
		"tierra":
			return ENTERO if CapitulosCiudad.siguiente().is_empty() else PISADO
		"ruinas":
			if RuinasRun.hecho().is_empty(): return VISTO
			return ENTERO if progreso(m) >= 1.0 else PISADO
		"soles", "hielo":
			return ENTERO if bool(SaltoRun.hecho_de(SaltoRun.REG).get("done", false)) else NADA
	return NADA

static func estado_region(r: String) -> int:
	match r:
		"barcelona": return PISADO
		"foro": return VISTO if RuinasRun.hecho().is_empty() else (ENTERO if bool(RuinasRun.hecho().get("done", false)) else PISADO)
		"sala1":
			var s: Dictionary = RuinasRun.hecho().get("sala1", {})
			return ENTERO if s.has("sello") else (PISADO if not s.is_empty() else NADA)
		"cascada":
			var h := SaltoRun.hecho_de(CascadaRun.REG_C)
			return ENTERO if CascadaRun.despierta() else (PISADO if not h.is_empty() else NADA)
	return NADA

static func conocidos() -> Array:
	return MUNDOS.keys().filter(func(m: String) -> bool: return estado(m) != NADA)

static func regiones(m: String) -> Array:
	return (MUNDOS[m].regiones as Array).filter(func(r: String) -> bool: return estado_region(r) != NADA)

## Lo hecho en un mundo: [lo que se cuenta, cuánto, de cuánto]. Lo escondido no entra hasta que se ha encontrado
static func cuentas(m: String) -> Array:
	match m:
		"tierra":
			var n := CapitulosCiudad.LISTA.filter(func(c: Dictionary) -> bool: return CapitulosCiudad.hecho(c)).size()
			return [["Capítulos", n, CapitulosCiudad.LISTA.size()]]
		"ruinas":
			var h := RuinasRun.hecho()
			var l := [["Aguas devueltas", (h.get("palancas", []) as Array).size(), 3],
				["Textos leídos", Artefactos.TEXTOS.keys().filter(func(k: String) -> bool: return Artefactos.leido(k)).size(), Artefactos.TEXTOS.size()],
				["Precursores", (h.get("precursores", []) as Array).size(), Precursores.total()],
				["Sellos del Templo", int((h.get("sala1", {}) as Dictionary).has("sello")), 1]]
			if estado_region("cascada") != NADA:
				l.append(["Detrás del agua", int(CascadaRun.despierta()), 1])
			return l
	return []

static func progreso(m: String) -> float:
	var l := cuentas(m)
	if l.is_empty():
		return 1.0 if estado(m) == ENTERO else 0.0
	var s := 0.0
	for c: Array in l: s += minf(float(c[1]) / maxf(float(c[2]), 1.0), 1.0)
	return s / l.size()

# ------------------------------------------------------------------ viajar

## Por qué no se puede ir ahora ("" si se puede)
static func pega(m: String) -> String:
	if m in ["soles", "hielo"]:
		return "Solo se llega cayendo por un portal"
	if m == "ruinas" and (OriginsRun.active is RuinasRun or OriginsRun.active is MiradorRun):
		return "Estás aquí"
	if m == "tierra" and OriginsRun.active is BcnRun:
		return "Estás aquí"
	return ""

static var yendo := false
## Viaja a un mundo: lo que se deja se suelta entero antes de levantar lo siguiente (en el móvil no caben dos a la vez)
static func viaja(g: Node, m: String) -> bool:
	if yendo or pega(m) != "":
		return false
	yendo = true
	var ok := false
	match m:
		"ruinas":
			Companero.suelta()
			if await RuinasPaquete.traer(g.ui):
				MiradorRun.entrar(g)                       # se llega por la cornisa: de ahí, por la puerta, a las Ruinas
				ok = true
			else:
				g.ui.popup("No se han podido descargar las Ruinas. Revisa la conexión y vuelve a intentarlo.", HudEstilo.ORO)
		"tierra":
			ok = await CapitulosCiudad.a_la_ciudad(g) != null
	if ok:
		Memoria.suma("viaje." + m)
	yendo = false
	return ok
