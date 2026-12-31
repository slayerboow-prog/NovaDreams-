extends Node3D
## Capturas del salto entre universos desde cámaras fijas.   -- --out=<dir> --solo=a,b
var game: Node
var run: SaltoRun
## nombre: [mundo (cuántos portales cruzados), cámara (en las medidas del mundo), mira]
const V := {
	"casa": [0, Vector3(1.6, 1.7, 4.6), Vector3(-0.3, 1.1, -2.4)], "casa2": [0, Vector3(-2.2, 1.5, 0.6), Vector3(0.4, 1.2, -2.4)], "balcon": [0, Vector3(0.5, 1.7, 1.5), Vector3(0, 1.3, 7)],
	"soles": [2, Vector3(1.5, 0.2, 6.0), Vector3(0, 0.5, -30)], "soles_izq": [2, Vector3(1.0, -0.6, 7.5), Vector3(-30, 12, -70)], "soles_dch": [2, Vector3(-1.0, -0.6, 7.5), Vector3(26, 22, -60)], "huecos": [2, Vector3(3.0, 0.4, -28.0), Vector3(0, -2, -46)], "pilares": [2, Vector3(2.5, 2.4, -74.0), Vector3(0, 2.4, -118)], "soles_aire": [2, Vector3(0, 70, 160), Vector3(0, 70, -400)], "anc_izq": [2, Vector3(0, 1.7, -30), Vector3(-270, 60, -470)], "anc_dch": [2, Vector3(0, 1.7, -50), Vector3(285, 70, -520)], "anc_fondo": [2, Vector3(0, 1.7, -100), Vector3(0, 110, -570)], "anc_inicio": [2, Vector3(1.2, 1.9, 9.0), Vector3(0, 55, -570)],
	"hielo": [4, Vector3(1.0, -2.2, 5.0), Vector3(0, -8, -50)], "puerta_lejos": [4, Vector3(0.6, -8.4, -50.0), Vector3(0, -9.0, -66)], "puerta": [4, Vector3(1.4, -10.2, -57.0), Vector3(0, -10.6, -70)], "coloso": [4, Vector3(-2, -10.5, -40.0), Vector3(40, 30, -80)], "final": [4, Vector3(2, -18.6, -130.0), Vector3(0, -17, -157)],
	"col": [2, Vector3(-4, 3, -16.0), Vector3(-12.5, 9, -22)], "col2": [2, Vector3(-4, 30, -16.0), Vector3(-12.5, 22, -22)],
	"entre": [1, Vector3(3, 2, 6), Vector3(0, -30, -8)], "entre2": [1, Vector3(2, -120, 2), Vector3(0, -170, -10)], "entre3": [1, Vector3(6, -60, 8), Vector3(-10, -50, -30)],
	"puente": [3, Vector3(2.5, 2.2, 5), Vector3(0, 0.5, -30)], "puente2": [3, Vector3(9, 5, -18), Vector3(-2, 0, -45)],
	"t_torre": [1, Vector3(9, -9, 6), Vector3(0, -17, -8)], "t_arcada": [1, Vector3(14, -28, -24), Vector3(2, -36, -44)], "t_plaza": [1, Vector3(12, -54, -66), Vector3(-5, -62, -80)], "t_sofa": [1, Vector3(-10, -60, -76), Vector3(-18.4, -62, -80)], "t_claustro": [1, Vector3(14, -58, -100), Vector3(2, -66, -114)], "t_lejos": [1, Vector3(2, -30, 10), Vector3(0, -70, -80)],
	"sebas": [0, Vector3(0.6, 1.45, -2.7), Vector3(0.55, 1.05, 0.2)], "sebas2": [0, Vector3(1.4, 1.6, -1.2), Vector3(1.0, 1.45, 0.4)],
	"vuelta": [5, Vector3(1.6, 1.7, 4.6), Vector3(-0.3, 0.9, -2.4)]}
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=")
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	for i in 3: await get_tree().process_frame
	var t := Time.get_ticks_msec()
	SaltoRun.fuerza = Array(String(a.get("entres", "entre,puente")).split(","))
	Prologo.sin_presentacion = true                  # la presentación tiene su prueba: tests/prologo
	run = SaltoRun.entrar(game)
	var tr := 0
	for d in run.dims: tr += d.tris
	print("MONTAR ms ", Time.get_ticks_msec() - t, " tris ", tr)
	run.charla._cola.clear()
	run.hud._layer.visible = false; game.ui.visible = false
	var c := Camera3D.new(); add_child(c); c.fov = 54; c.far = 1400
	for k: String in (a.solo.split(",") if a.has("solo") else V.keys()):
		while run.cruces < int(V[k][0]): run._cruza()
		if run.portal and not run.portal.abierto: run.portal.abrir()
		var b: Vector3 = run.act.position
		game.place_player_at(b + (run.act.controles[0][0] as Vector3), Vector3.FORWARD)
		if String(k).begins_with("t_"): game.mode = null       # que el mundo no devuelva la imagen a la cámara del juego
		c.look_at_from_position(b + V[k][1], b + V[k][2]); c.make_current()
		if String(k).begins_with("sebas"):                        # de frente a los dos
			var pj: Vector3 = b + (run.act.controles[0][0] as Vector3)
			c.look_at_from_position(pj + (V[k][1] as Vector3), pj + (V[k][2] as Vector3))
		RenderingServer.render_loop_enabled = false      # sin GPU: no dibuja mientras espera (pide --fixed-fps 60)
		for i in 150:
			if run.portal: run.portal.ve = 1.0
			await get_tree().physics_frame
		RenderingServer.render_loop_enabled = true
		for i in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a.out, k], 0.92)
		print(k, " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
