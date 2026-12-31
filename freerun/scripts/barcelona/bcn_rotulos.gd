class_name BcnRotulos
extends Node3D
## Rótulos que orientan: bajo tierra, la salida y el metro más cercanos con flecha y metros; en la calle, el nombre de cada estación.
## Los sitios vienen del manifiesto (man.carteles: x, y, z, normal x, normal z, tipo, texto, metros, lado de la flecha)

const TINTA := {"salida": Color(0.55, 1.0, 0.66), "metro": Color(0.62, 0.80, 1.0), "puerta": Color(1.0, 0.80, 0.50), "boca": Color(1.0, 0.97, 0.90)}

func monta(run: BcnRun) -> void:
	name = "Rotulos"
	for c: Array in run.distrito.man.get("carteles", []):
		var l := Label3D.new()
		var t := String(c[6])
		var libre := absf(float(c[3])) + absf(float(c[4])) < 0.1
		if int(c[7]) > 0:
			t = ("←  %s  %d m" if int(c[8]) < 0 else "%s  %d m  →") % [t, int(c[7])]
		l.text = t
		l.font = KitUI.fi(700)
		l.font_size = 64
		l.outline_size = 0
		l.modulate = TINTA.get(String(c[5]), Color.WHITE)
		l.shaded = false
		l.double_sided = libre
		l.pixel_size = 0.0044 if not libre else 0.0065
		l.width = 2.7 / l.pixel_size
		var ancho := t.length() * 34.0 * l.pixel_size      # un nombre largo se encoge para no salirse del cartel
		if not libre and ancho > 2.6:
			l.pixel_size *= 2.6 / ancho
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.position = Vector3(c[0], c[1], c[2])
		if libre:
			l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			l.outline_size = 14
			l.outline_modulate = Color(0.05, 0.05, 0.06, 0.9)
		else:
			var n := Vector3(c[3], 0, c[4])
			l.position += n * 0.05
			l.rotation.y = atan2(n.x, n.z)
		l.visibility_range_end = 60.0 if String(c[5]) == "boca" else 24.0
		add_child(l)
