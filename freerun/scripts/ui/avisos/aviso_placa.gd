class_name AvisoPlaca
extends ColorRect
## Placa de cristal y metal con esquinas recortadas. El rect es el cuerpo; sombra y halo salen fuera.

const M := 28.0
var mat: ShaderMaterial
var cuerpo := Rect2():
	set(v):
		cuerpo = v
		position = v.position - Vector2(M, M)
		size = v.size + Vector2(M, M) * 2.0
		if mat:
			mat.set_shader_parameter("tam", v.size)
var abre := 1.0:
	set(v): abre = v; _p("abre", v)
var barrido := -1.0:
	set(v): barrido = v; _p("barrido", v)
var opaco := 1.0:
	set(v): opaco = v; _p("opaco", v)
var halo := 0.35:
	set(v): halo = v; _p("halo", v)

static func nueva(en: Control, r: Rect2, acento: Color, corte := Vector4(16, 4, 16, 4), franja := 0.0) -> AvisoPlaca:
	var p := AvisoPlaca.new()
	p.mat = AvisoTema.material("placa")
	p.material = p.mat
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._p("margen", M)
	p._p("corte", corte)
	p._p("acento", acento)
	p._p("franja", franja)
	p.cuerpo = r
	en.add_child(p)
	return p

func _p(n: String, v) -> void:
	if mat:
		mat.set_shader_parameter(n, v)

func acento(c: Color) -> void:
	_p("acento", c)

## Capa para los rótulos: coordenadas desde la esquina del cuerpo
func dentro() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(M, M)
	add_child(c)
	return c
