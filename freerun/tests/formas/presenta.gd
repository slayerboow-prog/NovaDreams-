extends Node
## Presentación de una fusión en el santuario, en un solo plano: normal → base → dominado.
##   --forma=1|2 --out=DIR --cada=N [--sebas] (usar con --fixed-fps 60)
var out := "user://f"; var cada := 1; var hasta := 99999; var cara := -99.0; var forma := 1
var cam_p: Array = CAM
const BASE := 1.3
const DOM := 5.0
const FIN := 9.0
## t, azimut, distancia, altura de la cámara, altura a la que mira, campo de visión
const CAM := [[0.0, 30.0, 2.9, 1.00, 1.02, 40.0], [1.6, 17.0, 2.50, 0.58, 0.98, 48.0], [3.4, -15.0, 2.30, 0.60, 1.00, 49.0], [5.1, 4.0, 2.40, 0.30, 1.02, 52.0], [7.0, 18.0, 1.95, 0.16, 1.08, 62.0], [9.2, 30.0, 2.05, 0.16, 1.12, 62.0]]
const CAM_N := [[0.0, -26.0, 2.9, 0.95, 1.05, 42.0], [1.6, -10.0, 2.6, 0.75, 1.20, 46.0], [3.4, 2.0, 1.45, 1.92, 1.98, 42.0], [4.8, 8.0, 1.40, 1.95, 2.00, 42.0], [6.8, -4.0, 2.05, 0.95, 1.46, 58.0], [9.2, -24.0, 2.15, 0.75, 1.47, 58.0]]
func _ready() -> void:
	SaveData.reset_progress_for_tests()
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		match p[0]:
			"out": out = p[1]
			"cada": cada = int(p[1])
			"cara": cara = float(p[1])                     # primer plano de la cabeza, a esos grados
			"hasta": hasta = int(p[1])
			"forma": forma = int(p[1])
			"sebas": HumanModel.modelo = HumanModel.SEBAS
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().msaa_3d = Viewport.MSAA_4X
	RenderingServer.render_loop_enabled = false            # solo se dibuja lo que se guarda: necesita --fixed-fps
	var game: Node = load("res://scenes/main.tscn").instantiate(); add_child(game)
	for i in 80: await get_tree().process_frame
	for c in game.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	for l in game.find_children("*", "DirectionalLight3D", true, false): (l as Node3D).visible = false
	for n: Node in game.find_children("*", "VisualInstance3D", true, false):
		if not game.rig.is_ancestor_of(n): (n as Node3D).visible = false
	var sk: Skeleton3D = game.rig.human.skeleton
	var fr := (sk.global_transform.basis * Vector3.BACK); fr.y = 0; fr = fr.normalized()
	var pie := sk.global_position
	var san := SantuarioPoder.new(); add_child(san); san.construye(forma == 2, forma == 2, forma == 3)
	if forma == 3: cam_p = CAM_N
	san.global_position = pie; san.rotation.y = atan2(fr.x, fr.z)
	san.cielo.set_shader_parameter("astro", -fr.rotated(Vector3.UP, deg_to_rad(-18.0 if forma != 3 else -26.0)) + Vector3.UP * (0.55 if forma != 3 else 0.80))
	(game.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment = san.entorno
	var cam := Camera3D.new(); add_child(cam)
	var po := PosePoder.pon(game); po.oscura = 1.0 if forma == 2 else 0.0
	var f := FormaPoder.pon(game)

	var hecho := 0
	var n := 0
	while n < mini(int(FIN * 60.0), hasta):
		var t := n / 60.0
		if hecho == 0 and t >= BASE: hecho = 1; f.transforma(forma); TituloFusion.pon(self, forma, false, 3.3 if forma != 3 else 6.5)
		if hecho == 1 and forma != 3 and t >= DOM: hecho = 2; f.domina(); TituloFusion.pon(self, forma, true, 3.8)
		po.w = smoothstep(0.35, 1.5, t)
		po.nova = smoothstep(BASE, BASE + 1.9, t) if forma == 3 else 0.0
		var v: Array = []
		for j in 5: v.append(_suave(t, j + 1))
		var golpe := 0.0
		for q: float in ([BASE, DOM] if forma != 3 else [BASE]):
			if t > q: golpe += exp(-(t - q) * 5.5) * sin((t - q) * 46.0) * 0.016
		cam.global_position = pie + fr.rotated(Vector3.UP, deg_to_rad(v[0])) * v[1] + Vector3.UP * (v[2] + golpe)
		cam.fov = v[4]
		cam.look_at(pie + Vector3.UP * (v[3] + golpe * 0.5)); cam.make_current()
		if cara > -90.0:
			var hb := sk.find_bone("Head"); var ca := (sk.global_transform * sk.get_bone_global_pose(hb)).origin + Vector3.UP * 0.07
			cam.global_position = ca + fr.rotated(Vector3.UP, deg_to_rad(cara)) * 1.15 + Vector3.UP * 0.02; cam.fov = 34.0; cam.look_at(ca)
		RenderingServer.render_loop_enabled = n % cada == cada - 1 or cada == 1
		await get_tree().process_frame
		if n % cada == cada - 1:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out, n], 0.95)
		n += 1
	print("FIN")
	get_tree().quit()
## Curva suave que pasa por los puntos, sin frenazos
func _suave(t: float, j: int) -> float:
	var i := 0
	while i < cam_p.size() - 2 and t > float(cam_p[i + 1][0]): i += 1
	var a: Array = cam_p[i]; var b: Array = cam_p[i + 1]
	var z: Array = cam_p[maxi(i - 1, 0)]; var d: Array = cam_p[mini(i + 2, cam_p.size() - 1)]
	var h := float(b[0]) - float(a[0]); var u := clampf((t - float(a[0])) / h, 0.0, 1.0)
	var m0: float = (float(b[j]) - float(z[j])) / maxf(float(b[0]) - float(z[0]), 0.01) * h if i > 0 else 0.0
	var m1: float = (float(d[j]) - float(a[j])) / maxf(float(d[0]) - float(a[0]), 0.01) * h
	var u2 := u * u; var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * float(a[j]) + (u3 - 2.0 * u2 + u) * m0 + (-2.0 * u3 + 3.0 * u2) * float(b[j]) + (u3 - u2) * m1
