class_name Waypoint
extends Node
## Destino marcado en el mapa (estilo GTA): un haz de luz morado en el mundo y, en pantalla, una
## flecha con la distancia (y un pin encima del destino cuando se ve). Al llegar se quita solo.

signal changed

const REACH := 6.0                  # m (en horizontal) para darlo por alcanzado
const PURPLE := Color("c79bff")

var game: Node
var target: Variant = null          # Vector3 o null
var beacon: MeshInstance3D
var hud: WaypointHud

func setup(g: Node) -> void:
	game = g
	beacon = MeshInstance3D.new()
	beacon.name = "WaypointBeacon"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 0.8
	cyl.height = 80.0
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.45, 1.0, 0.33)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material = m
	beacon.mesh = cyl
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.visible = false
	g.add_child(beacon)
	hud = WaypointHud.new()
	hud.name = "WaypointHud"
	hud.wp = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.ui.add_child(hud)

func set_target(p: Vector3) -> void:
	target = p
	beacon.global_position = p + Vector3.UP * 40.0
	beacon.visible = true
	changed.emit()

func clear() -> void:
	target = null
	beacon.visible = false
	changed.emit()

func has_target() -> bool:
	return target != null

## Distancia horizontal del jugador al destino (INF sin destino).
func distance() -> float:
	if target == null or game.player == null:
		return INF
	var p: Vector3 = game.player.global_position
	var t: Vector3 = target
	return Vector2(p.x - t.x, p.z - t.z).length()

func _process(_dt: float) -> void:
	hud.visible = target != null and not game.in_menu
	if target == null or game.in_menu:
		return
	hud.queue_redraw()
	if distance() < REACH:
		clear()
		if game.ui:
			game.ui.popup("Destino alcanzado", PURPLE)


## Flecha de destino arriba en el centro (apunta hacia él según la cámara) con la distancia, y pin
## sobre el destino cuando está delante de la cámara.
class WaypointHud extends Control:
	var wp: Waypoint

	func _draw() -> void:
		if wp == null or wp.target == null:
			return
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var s := clampf(size.y / 720.0, 0.6, 2.5)
		var t: Vector3 = wp.target
		var col := Waypoint.PURPLE
		# Pin sobre el destino si se ve
		var top := t + Vector3.UP * 2.6
		if not cam.is_position_behind(top):
			var q := cam.unproject_position(top)
			if Rect2(Vector2.ZERO, size).grow(-10).has_point(q):
				draw_colored_polygon(PackedVector2Array([q + Vector2(0, 12) * s, q + Vector2(-9, -4) * s, q + Vector2(9, -4) * s]), col)
				draw_circle(q + Vector2(0, -8) * s, 9 * s, col)
				draw_circle(q + Vector2(0, -8) * s, 4 * s, Color(0.05, 0.02, 0.12))
		# Flecha y distancia arriba en el centro (si está el minimapa, la flecha guía es la suya)
		if wp.game.minimapa and wp.game.minimapa.visible:
			return
		var fwd := -cam.global_basis.z
		fwd.y = 0.0
		var to := t - cam.global_position
		to.y = 0.0
		if fwd.length() < 0.01 or to.length() < 0.01:
			return
		var ang := fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)   # + = a la izquierda
		var c := Vector2(size.x * 0.5, 74 * s)
		draw_circle(c, 22 * s, Color(0.05, 0.02, 0.12, 0.82))
		draw_arc(c, 22 * s, 0, TAU, 28, col, 2.0 * s, true)
		var arrow := PackedVector2Array([Vector2(0, -14), Vector2(9, 8), Vector2(0, 3), Vector2(-9, 8)])
		var pts := PackedVector2Array()
		for v in arrow:
			pts.append(c + (v * s).rotated(-ang))
		draw_colored_polygon(pts, col)
		var d := wp.distance()
		var txt := "%d m" % roundi(d) if d < 1000.0 else "%.1f km" % (d / 1000.0)
		var f := get_theme_default_font()
		var fs := int(18 * s)
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(c.x - tw * 0.5, c.y + 44 * s), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
