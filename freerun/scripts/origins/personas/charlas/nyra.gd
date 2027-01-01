## Lo que dice Nyra. (Frases propuestas: Sebastián las prueba en el juego y decide.)
const NOMBRE := "NYRA · ARQUEÓLOGA"
const N := "NYRA"
const T := "TÚ"
const GUION := {
	"hola": {"d": [[N, "«No pises ahí. Esa losa lleva un nombre.»", "alerta", "idle_listening"]],
		"op": [["«¿Puedes leerlo?»", "leer", ""], ["«Aquí no hay nada escrito.»", "nada", ""]]},
	"leer": {"d": [[N, "«Lo que queda, sí. Lo que falta lo quitaron a golpes. Y eso dice más que el nombre.»", "atenta", "habla_explica"]], "sigue": "quien"},
	"nada": {"d": [[N, "«Eso dicen todos. Por eso sigue aquí: nadie roba lo que no sabe ver.»", "calma", "habla_explica"]], "sigue": "quien"},
	"quien": {"d": [[N, "«Has bajado del mirador sin cuerda y sabías por dónde. ¿Quién te guía?»", "atenta", "idle_foldarms"]],
		"op": [["«Un amigo. Me oye por radio.»", "verdad", "verdad"], ["«Nadie. Voy por mi cuenta.»", "mentira", "mentira"], ["(No contestar)", "calla", "calla"]]},
	"verdad": {"d": [[N, "«Entonces que oiga esto también: aquí abajo las paredes contestan.»", "alegre", "habla_explica"], [N, "«Gracias por no mentirme. No es lo normal en este sitio.»", "calma", "idle_listening"]], "sigue": "fin"},
	"mentira": {"d": [[N, "«Llevas en la oreja algo que habla. Lo oigo desde aquí.»", "furia", "idle_foldarms"], [N, "«No te he preguntado si venías solo. Te he preguntado quién te guía.»", "alerta", ""]], "sigue": "fin"},
	"calla": {"d": [[N, "«Bien. Callar también es una respuesta. Me la apunto.»", "calma", "idle_listening"]], "sigue": "fin"},
	"fin": {"d": [[N, "«Soy Nyra. Busco la sala que hay debajo de todo esto.»", "calma", "idle_listening"], [N, "«Si la encuentras antes que yo, no toques nada que respire.»", "miedo", ""]]},
	"vuelve_verdad": {"d": [[N, "«¿Qué dice tu amigo de estos signos?»", "alegre", "idle_listening"], [T, "«Que no se ponen de acuerdo entre ellos.»"], [N, "«Porque no son un texto. Son una discusión. Alguien escribió, y otro le contestó encima.»", "atenta", "habla_explica"]]},
	"vuelve_mentira": {"d": [[N, "«He seguido tus huellas hasta el mirador. Son de una sola persona.»", "alerta", "idle_foldarms"], [N, "«En eso no mentías. En lo otro, sí.»", "furia", ""]]},
	"vuelve_calla": {"d": [[N, "«Sigues sin decirme quién te guía. Yo sigo sin decirte qué pone aquí.»", "calma", "idle_foldarms"]]},
	"agua": {"d": [[N, "«¿Has sido tú? El agua ha vuelto a sonar.»", "alerta", "idle_listening"], [T, "«He girado la rueda. Nada más.»"], [N, "«Nada más. Hay quien nació y murió aquí sin oírla.»", "triste", "habla_explica"], [N, "«Y si la oigo yo, la oye cualquiera que tenga sed.»", "miedo", ""]]}}

## Por dónde empieza ahora: según lo que se le contestó y lo que se ha hecho en las Ruinas.
static func toca(m: Dictionary, run) -> String:
	var o: Array = m.get("oidas", [])
	if not "hola" in o: return "hola"
	if not "agua" in o and run != null and 330 in (RuinasRun.hecho().get("palancas", []) as Array).map(func(x): return int(x)): return "agua"
	var k := "vuelve_" + String(m.get("quien", "calla"))
	return "" if k in o else k
