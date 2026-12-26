extends SceneTree
## Measures what it costs to draw many people at once, all of them running.
##   godot --path . --disable-vsync -s res://tests/bench/people_bench.gd -- --people=100
## Prints the average frame time with still figures and with every figure redrawn
## each frame, which is the worst case.

const WARM_UP := 30
const FRAMES := 240


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var count := 100
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--people="):
			count = int(arg.get_slice("=", 1))
	var figures: Array[PersonFigure] = []
	var actors := ["drwal_m", "drwal_k", "topornik_m", "ciesla_k", "lucznik_m", "lucznik_k", "zboj_m", "rozbojnik_k"]
	for i in count:
		var f := PersonFigure.new()
		f.dress(actors[i % actors.size()], "t%02d" % (1 + i % 72))
		f.position = Vector2(60 + (i % 20) * 75, 130 + (i / 20) * 110)
		f.scale = Vector2.ONE * PersonView.FIGURE_SCALE
		root.add_child(f)
		figures.append(f)
	var still := await _measure(figures, false)
	var moving := await _measure(figures, true)
	print("%d people: still %.2f ms, all redrawn %.2f ms per frame -> %.1f us per redraw" % [
		count, still, moving, (moving - still) * 1000.0 / count])
	quit()


func _measure(figures: Array[PersonFigure], redraw: bool) -> float:
	var started := 0
	for i in WARM_UP + FRAMES:
		if i == WARM_UP:
			started = Time.get_ticks_usec()
		if redraw:
			for k in figures.size():
				figures[k].show_pose("Run", k % 8, fmod((i + k) * 0.5 + 0.25, 16.0))
		await process_frame
	return (Time.get_ticks_usec() - started) / 1000.0 / FRAMES
