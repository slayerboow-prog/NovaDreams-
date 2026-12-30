class_name MeteoritoRun
extends SaltoRun
## ORIGINS · LA NOCHE DEL METEORITO. La primera noche de la historia: Máximo y Sebas entrenan por las azoteas del Eixample,
## un meteorito cruza Barcelona y cae a cuatro terrados de ellos. En el cráter no hay una piedra: hay un cubo.
## Usa la base de las misiones de la historia (SaltoRun): cámara de cine, compañero, rótulos y puntos de control.

const REG_M := "origins_meteorito"

func _init() -> void:
	id = "meteorito"
	phase = "meteorito"

func _reg() -> String:
	return REG_M

func _nombre() -> String:
	return "LA NOCHE DEL METEORITO"

func _texto() -> String:
	return MeteoritoGuion.texto()

func _mundos() -> Array[String]:
	var out: Array[String] = ["azoteas"]
	return out

func _crea(_k: String) -> Dimension:
	return DimAzoteas.new()

func _primera() -> String:
	return "m_azotea"

func _premio() -> Vector2i:
	return Vector2i(120, 200)

func _despedida() -> Array:
	return ["EL CUBO", "Continúa en «El salto entre universos»"]

static func entrar(g: Node) -> SaltoRun:
	return SaltoRun.empieza(g, MeteoritoRun.new())

static func resumen() -> String:
	return SaltoRun.resumen_de(REG_M)
