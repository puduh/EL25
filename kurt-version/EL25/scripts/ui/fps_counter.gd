extends CanvasLayer
## Contador de rendimiento (tecla F4 o  -- --fps). Solo mide y muestra; no cambia nada del juego.
##   FPS promedio del último segundo · FPS del peor 1 % de los últimos 10 s (los "tirones") · ms por cuadro
##   · calidad gráfica actual (F3) · resolución
##   · GPU ms (lo que tarda la tarjeta de video) y CPU ms (lo que tarda el procesador en preparar el cuadro):
##     el más alto de los dos es el que limita los FPS.
##   · llamadas de dibujo, objetos y triángulos por cuadro.
## Para reportar rendimiento: juega 1 minuto en cada calidad y anota los números.

const WINDOW := 1.0  # segundos que se promedian para el FPS
const WORST_WINDOW := 10.0  # segundos para el "peor 1 %" (con 1 s salía muy ruidoso)

## Modo medición:  -- --autoplay --bench   juega 6 s para calentar, mide 6 s, imprime el promedio y cierra.
const BENCH_WARMUP := 6.0
const BENCH_TIME := 6.0

var _label: Label
var _bench_t := 0.0
var _bench := {"n": 0, "dt": 0.0, "gpu": 0.0, "cpu": 0.0, "draws": 0.0}
var _frames: Array[float] = []
var _acc := 0.0
var _long: Array[float] = []
var _long_acc := 0.0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS  # sigue midiendo aunque el juego esté en pausa
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.6))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 5)
	_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_label.position = Vector2(12, -122)
	add_child(_label)
	visible = GameManager.show_fps or GameManager.options.has("fps") or GameManager.options.has("bench")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	add_to_group(&"fps_counter")


## Lo llama el menú de Opciones.
func set_shown(on: bool) -> void:
	visible = on


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fps_toggle"):
		visible = not visible
		GameManager.show_fps = visible
		GameManager.save_settings()


func _process(delta: float) -> void:
	if not visible:
		return
	var real := delta / maxf(Engine.time_scale, 0.001)  # tiempo real, aunque el juego vaya en cámara lenta
	_frames.append(real)
	_acc += real
	while _acc > WINDOW and _frames.size() > 1:
		_acc -= _frames.pop_front()
	_long.append(real)
	_long_acc += real
	while _long_acc > WORST_WINDOW and _long.size() > 1:
		_long_acc -= _long.pop_front()
	var n := _frames.size()
	var avg := _acc / n
	var sorted: Array[float] = _long.duplicate()
	sorted.sort()
	var worst: float = sorted[maxi(sorted.size() - 1 - sorted.size() / 100, 0)]  # el peor 1 % (últimos 10 s)
	var res := DisplayServer.window_get_size()  # tamaño real de la ventana / pantalla
	var vp := get_viewport().get_viewport_rid()
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp) \
			+ RenderingServer.get_frame_setup_time_cpu()
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	if GameManager.options.has("bench"):
		_bench_step(real, gpu, cpu, draws)
	var objs := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var tris := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_label.text = ("FPS %d   (peor 1%%: %d)   %.1f ms\nGPU %.1f ms · CPU %.1f ms · %d dibujos · %d objetos · %dk triángulos"
			+ "\nGráficos: %s   ·   %dx%d   ·   %s") % [
		roundi(1.0 / avg), roundi(1.0 / worst), avg * 1000.0,
		gpu, cpu, draws, objs, tris / 1000,
		GameManager.QUALITY_NAMES[GameManager.graphics_quality], res.x, res.y, RenderingServer.get_video_adapter_name()]


func _bench_step(real: float, gpu: float, cpu: float, draws: float) -> void:
	_bench_t += real
	if _bench_t < BENCH_WARMUP:
		return
	_bench.n += 1
	_bench.dt += real
	_bench.gpu += gpu
	_bench.cpu += cpu
	_bench.draws += draws
	if _bench_t >= BENCH_WARMUP + BENCH_TIME:
		var n := float(_bench.n)
		print("BENCH calidad=%s fps=%.1f ms=%.2f gpu=%.2f cpu=%.2f dibujos=%d" % [
			GameManager.QUALITY_NAMES[GameManager.graphics_quality], n / _bench.dt, _bench.dt / n * 1000.0,
			_bench.gpu / n, _bench.cpu / n, roundi(_bench.draws / n)])
		get_tree().quit()
