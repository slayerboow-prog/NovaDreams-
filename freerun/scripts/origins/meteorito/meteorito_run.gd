class_name MeteoritoRun
extends SaltoRun
## ORIGINS · MISIÓN 1 · LA CAÍDA DE LA TARDE. La primera noche de la historia: Máximo y Sebas corren a la antena por las azoteas
## del Eixample, hablan en lo más alto y una estrella fugaz no pasa: viene. En el cráter hay un cubo escrito y un libro, y hay
## que volver a casa antes de que los encuentre el helicóptero.
## Usa la base de las misiones de la historia (SaltoRun): cámara de cine, compañero, rótulos y puntos de control.

const REG_M := "origins_meteorito"

func _init() -> void:
	id = "meteorito"
	phase = "meteorito"

func _reg() -> String:
	return REG_M

func _nombre() -> String:
	return "LA CAÍDA DE LA TARDE"

func _texto() -> String:
	return MeteoritoGuion.texto()

func _mundos() -> Array[String]:
	var out: Array[String] = ["azoteas"]
	return out

func _crea(_k: String) -> Dimension:
	return DimAzoteas.new()

func _capitulo() -> Array:
	return ["CAPÍTULO 1", "LA CAÍDA DE LA TARDE", ""]

func _con_prologo() -> bool:
	return true

func _primera() -> String:
	return "k_01"

func _premio() -> Vector2i:
	return Vector2i(120, 200)

func _despedida() -> Array:
	return ["A SALVO", "Continúa en «El salto entre universos»"]

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, MeteoritoRun.new())

static func resumen() -> String:
	return SaltoRun.resumen_de(REG_M)
