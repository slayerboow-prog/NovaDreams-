class_name Diario
## EL DIARIO: qué se está haciendo y qué se ha averiguado. No guarda nada suyo: lo lee de cada misión y de la Memoria, así que nunca
## puede decir una cosa distinta de la partida. Cada entrada: {id, clase, titulo, donde, hecha, pasos: [[texto, hecho]], nota}

const PRINCIPAL := "PRINCIPAL"
const SECUNDARIA := "SECUNDARIA"
const APUNTE := "APUNTE"

static func _pon(l: Array, id: String, clase: String, titulo: String, donde: String, hecha: bool, pasos := [], nota := "") -> void:
	l.append({"id": id, "clase": clase, "titulo": titulo, "donde": donde, "hecha": hecha, "pasos": pasos, "nota": nota})

static func entradas() -> Array:
	var l := []
	var sig := CapitulosCiudad.siguiente()
	for c: Dictionary in CapitulosCiudad.LISTA:                 # los hechos y el que toca: lo de después no se sabe
		var h := CapitulosCiudad.hecho(c)
		if h or c == sig:
			_pon(l, "cap%d" % int(c.n), PRINCIPAL, c.nombre, "Barcelona · capítulo %d" % int(c.n), h, [], String(c.donde) + ".")
	var r := RuinasRun.hecho()
	if not r.is_empty():
		var p: Array = (r.get("palancas", []) as Array).map(func(x: Variant) -> int: return int(x))
		_pon(l, "aguas", PRINCIPAL, "LAS TRES AGUAS", "Ruinas Olvidadas", p.size() >= 3,
			[["El agua del sur", 304 in p], ["El agua del tiempo", 314 in p], ["El Castillo de Agua", 330 in p]], "El Obelisco del Foro está seco. Tres aguas lo despiertan.")
		if bool(r.get("done", false)):
			var s: Dictionary = r.get("sala1", {})
			_pon(l, "sello1", PRINCIPAL, "EL PRIMER SELLO", "Ruinas Olvidadas · el Tajo", s.has("sello"),
				[["Primera firma", s.has("firma1")], ["Segunda firma", s.has("firma2")], ["Tercera firma", s.has("firma3")], ["El Sello", s.has("sello")]],
				"Al norte del Foro, entre los fuegos, hay una puerta tallada en la roca.")
	var leidos := Artefactos.TEXTOS.keys().filter(func(k: String) -> bool: return Artefactos.leido(k))
	if not leidos.is_empty():
		_pon(l, "seis", SECUNDARIA, "LA NOCHE QUE FALTA", "Ruinas Olvidadas", leidos.size() == Artefactos.TEXTOS.size(),
			leidos.map(func(k: String) -> Array: return [Artefactos.TEXTOS[k].t, true]), "Lo que dejaron escrito no cuadra. Cada texto cambia lo que decía el anterior.")
	var at := Memoria.cuantos("ladron.atrapados"); var es := Memoria.cuantos("ladron.escapados")
	if at + es > 0:
		_pon(l, "ladron", SECUNDARIA, "MANOS LARGAS", "Barcelona", at > 0, [["Atrapar a un ladrón", at > 0]],
			"Ladrones atrapados: %d. Se han escapado: %d." % [at, es])
	if bool(r.get("signos", false)):
		_pon(l, "signos", APUNTE, "LA PIEDRA DEL RINCÓN", "Ruinas Olvidadas · el Palacio Caído", CascadaRun.despierta(), [],
			"«Cuando el mundo olvide a sus creadores, la última llama seguirá esperando a quien sea digno de encontrarla».\n\nFalta un trozo. Sebas dice que «llama» está escrito con el signo del agua.")
	return l

## La que toca ahora: la primera principal sin acabar
static func actual() -> Dictionary:
	for e: Dictionary in entradas():
		if e.clase == PRINCIPAL and not e.hecha:
			return e
	return {}
