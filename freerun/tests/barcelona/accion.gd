extends "res://tests/barcelona/atleta.gd"
## Fotos del atleta jugando (con --fixed-fps 60)
var o := "/tmp"
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): o = a.substr(6)
	super._ready()
func foto(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(o + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false
func camara(c: Vector3, m: Vector3) -> void:
	var k := Camera3D.new(); k.fov = 62; k.far = 600; add_child(k); k.look_at_from_position(c, m); k.make_current()
func balanceo() -> void:
	g.ui.visible = false
	var l := calles().filter(func(q): return Vector2(q[0], q[2]).length() < 110.0)
	for q in l:
		var w := Vector3(q[4], 0, q[5]); var d := w.cross(Vector3.UP).normalized()
		await pon(suelo_en([q[0] - d.x * 3.4, q[1], q[2] - d.z * 3.4]) + Vector3.UP * 0.05, d)
		var piv := Vector3(q[0], q[1], q[2])
		if not await corre(func(i, f): i.move = Vector2(0, 1); i.jump_pressed = f > 5 and (piv - p.global_position).dot(d) < 1.75 and p.state == ST.GROUND; i.jump_held = p.state == ST.AIR; i.grab_pressed = p.state == ST.AIR and f % 4 == 0, 110, func(): return p.state == ST.HANG and p.hang.get("bar", false)): continue
		await corre(func(i, _f2): i.move = Vector2(0, 1), 240, func(): return absf(float(p.hang.get("phi", 0.0))) > 0.7)
		camara(p.global_position + w * 3.6 - d * 2.6 + Vector3.UP * 1.3, p.global_position + Vector3.UP * 1.2)
		await foto("a1_cable"); return
func cristal() -> void:
	g.ui.visible = false
	_oye()
	for a in abiertas(false).filter(func(z): return z[5] <= 2.0):
		var nn := Vector3(a[3], 0, a[4]); var c := Vector3(a[0], a[1], a[2])
		await pon(c - nn * 3.4 + Vector3.UP * 0.05, nn)
		if not p.sensor.ray(c - nn * 3.6 + Vector3.UP, c + nn * 7.0 + Vector3.UP * 1.4).is_empty(): continue
		var k0 := cristales
		await corre(func(i, _f2): i.move = Vector2(0, 1); i.sprint = true; i.jump_pressed = (p.global_position - c).dot(nn) > -0.7 and p.state == ST.GROUND; i.jump_held = p.state == ST.AIR, 90, func(): return (p.global_position - c).dot(nn) > 0.75)
		if cristales == k0 or (p.global_position - c).dot(nn) < 0.7: continue
		var t := nn.cross(Vector3.UP)
		camara(p.global_position + nn * 4.2 + t * 2.4 + Vector3.UP * 0.7, p.global_position + Vector3.UP * 1.0 - nn * 0.4)
		await foto("a2_cristal"); return
