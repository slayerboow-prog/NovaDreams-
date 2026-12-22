class_name PerfMeter
extends RefCounted
## Medidor de rendimiento para el dispositivo real (Ajustes → «Medir rendimiento»).
##
## Mide durante N segundos de juego con el reloj real (no con el delta del juego, que la cámara
## lenta altera) y al final resume: FPS medios, mínimos y del 1 % peor, tiempo de fotograma
## (mediana, p95, p99, peor), tirones (> 33 ms y > 50 ms), objetos dibujados y primitivas por
## fotograma, memoria, calidad, escala de render y si la calidad adaptable cambió durante la
## prueba. Es la herramienta para tomar medidas de antes/después en el iPhone del autor.

const DURATION := 60.0
const HITCH_MS := 33.4             # un fotograma que tarda más que dos a 60 Hz se nota
const BIG_HITCH_MS := 50.0

var active := false
var duration := DURATION
var elapsed := 0.0
var dts := PackedFloat32Array()    # milisegundos reales de cada fotograma
var dc_sum := 0.0
var dc_max := 0
var prim_sum := 0.0
var prim_max := 0
var obj_sum := 0.0
var scale_min := 9.0
var scale_max := 0.0
var target_start := 60
var target_end := 60
var zones := {}                    # nombre → segundos
var start_info := {}
var _last_us := 0

func start(info := {}, secs := DURATION) -> void:
	active = true
	duration = secs
	elapsed = 0.0
	dts = PackedFloat32Array()
	dc_sum = 0.0
	dc_max = 0
	prim_sum = 0.0
	prim_max = 0
	obj_sum = 0.0
	scale_min = 9.0
	scale_max = 0.0
	zones = {}
	start_info = info.duplicate()
	target_start = int(info.get("fps_target", 60))
	target_end = target_start
	_last_us = 0

## Se llama una vez por fotograma de juego. Devuelve true cuando termina la medición.
## `ms` < 0: se usa el reloj real (lo normal); las pruebas pasan su propio valor.
func tick(ms: float = -1.0, sample := {}) -> bool:
	if not active:
		return false
	if ms < 0.0:
		var now := Time.get_ticks_usec()
		if _last_us == 0:
			_last_us = now
			return false
		ms = float(now - _last_us) / 1000.0
		_last_us = now
	if ms > 1000.0:                  # pausa, pestaña en segundo plano...: no es un fotograma
		return false
	dts.append(ms)
	elapsed += ms / 1000.0
	var dc := int(sample.get("draw_calls", 0))
	var pr := int(sample.get("primitives", 0))
	dc_sum += dc
	dc_max = maxi(dc_max, dc)
	prim_sum += pr
	prim_max = maxi(prim_max, pr)
	obj_sum += float(sample.get("objects", 0))
	var sc := float(sample.get("scale", 1.0))
	scale_min = minf(scale_min, sc)
	scale_max = maxf(scale_max, sc)
	target_end = int(sample.get("fps_target", target_end))
	var z := String(sample.get("zone", ""))
	if z != "":
		zones[z] = float(zones.get(z, 0.0)) + ms / 1000.0
	if elapsed >= duration:
		active = false
		return true
	return false

## Pausa (menú de pausa, mapa...): el siguiente fotograma vuelve a empezar a contar.
func hold() -> void:
	_last_us = 0

func progress() -> float:
	return clampf(elapsed / maxf(duration, 0.01), 0.0, 1.0)

## Estadísticas de una lista de tiempos de fotograma (ms). Estática para poder probarla.
static func summarize(ms_list: PackedFloat32Array) -> Dictionary:
	var n := ms_list.size()
	if n == 0:
		return {"frames": 0}
	var total := 0.0
	for v in ms_list:
		total += v
	var s := ms_list.duplicate()
	s.sort()
	var worst_n := maxi(1, int(ceil(n * 0.01)))
	var worst_sum := 0.0
	for i in worst_n:
		worst_sum += s[n - 1 - i]
	var hitch := 0
	var big := 0
	var ok60 := 0
	for v in ms_list:
		if v > HITCH_MS:
			hitch += 1
		if v > BIG_HITCH_MS:
			big += 1
		if v <= 17.5:
			ok60 += 1
	return {
		"frames": n,
		"seconds": total / 1000.0,
		"fps_avg": 1000.0 * n / total,
		"fps_low1": 1000.0 / (worst_sum / worst_n),
		"fps_min": 1000.0 / s[n - 1],
		"ms_avg": total / n,
		"ms_p50": s[int(n * 0.5)],
		"ms_p95": s[mini(n - 1, int(n * 0.95))],
		"ms_p99": s[mini(n - 1, int(n * 0.99))],
		"ms_max": s[n - 1],
		"hitches": hitch,
		"big_hitches": big,
		"pct_60": 100.0 * ok60 / n,
	}

## Veredicto en palabras (sin adornos: lo que dicen los números).
static func verdict(st: Dictionary) -> String:
	if int(st.get("frames", 0)) == 0:
		return "Sin datos"
	var avg: float = st.fps_avg
	var low: float = st.fps_low1
	if avg >= 57.0 and low >= 45.0:
		return "60 FPS estables"
	if avg >= 55.0:
		return "Casi 60 FPS, con tirones"
	if avg >= 45.0:
		return "Entre 45 y 55 FPS"
	if avg >= 29.0 and low >= 24.0:
		return "30 FPS estables"
	return "Por debajo de 30 FPS"

func report() -> Dictionary:
	var st := summarize(dts)
	var n := maxi(dts.size(), 1)
	st["verdict"] = verdict(st)
	st["draw_calls_avg"] = dc_sum / n
	st["draw_calls_max"] = dc_max
	st["primitives_avg"] = prim_sum / n
	st["primitives_max"] = prim_max
	st["objects_avg"] = obj_sum / n
	st["scale_min"] = scale_min if scale_min < 9.0 else 0.0
	st["scale_max"] = scale_max
	st["fps_target_start"] = target_start
	st["fps_target_end"] = target_end
	var zl: Array = zones.keys()
	zl.sort_custom(func(a, b): return float(zones[a]) > float(zones[b]))
	st["zones"] = zl
	for k in start_info:
		if not st.has(k):
			st[k] = start_info[k]
	return st

## Texto del informe (lo que se ve en pantalla y se copia para enviarlo).
static func report_text(r: Dictionary) -> String:
	if int(r.get("frames", 0)) == 0:
		return "Sin datos"
	var L: Array = []
	L.append("PROJECT FREERUN · INFORME DE RENDIMIENTO")
	L.append("Versión %s · %s" % [r.get("version", "?"), r.get("date", "")])
	L.append("Dispositivo: %s" % r.get("device", "?"))
	L.append("Modo: %s · Zona: %s" % [r.get("mode", "?"), ", ".join(r.get("zones", []).slice(0, 3)) if not r.get("zones", []).is_empty() else "?"])
	L.append("Calidad: %s · Pantalla %s · Escala 3D %d–%d %%" % [r.get("quality", "?"), r.get("screen", "?"), int(round(float(r.scale_min) * 100)), int(round(float(r.scale_max) * 100))])
	L.append("Duración: %.0f s · %d fotogramas" % [r.seconds, r.frames])
	L.append("")
	L.append("RESULTADO: %s" % r.verdict)
	L.append("FPS medios %.1f · 1 %% peor %.1f · mínimo %.1f" % [r.fps_avg, r.fps_low1, r.fps_min])
	L.append("Fotograma: mediana %.1f ms · p95 %.1f · p99 %.1f · peor %.0f ms" % [r.ms_p50, r.ms_p95, r.ms_p99, r.ms_max])
	L.append("A 60 FPS (≤17,5 ms): %.0f %% de los fotogramas" % r.pct_60)
	L.append("Tirones: %d de >33 ms · %d de >50 ms" % [r.hitches, r.big_hitches])
	L.append("Dibujado: %.0f llamadas (máx %d) · %s primitivas (máx %s) · %.0f objetos" % [r.draw_calls_avg, r.draw_calls_max, _k(r.primitives_avg), _k(r.primitives_max), r.objects_avg])
	L.append("Memoria: %s MB · vídeo %s MB" % [r.get("mem_mb", "?"), r.get("vmem_mb", "?")])
	if int(r.fps_target_start) != int(r.fps_target_end):
		L.append("AVISO: la calidad adaptable bajó el objetivo de %d a %d FPS durante la prueba" % [r.fps_target_start, r.fps_target_end])
	return "\n".join(L)

static func _k(v: float) -> String:
	return ("%.1f M" % (v / 1000000.0)) if v >= 1000000.0 else ("%.0f k" % (v / 1000.0))
