extends SceneTree
## Benchmark for all layouts: idle, no enemies, fixed viewport.
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await process_frame
	root.get_node("App").intro_seen = true
	root.get_node("App").data["muted"] = true
	root.size = Vector2i(1280,720)
	var screen: Node = (load("res://scenes/game_screen.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	await process_frame
	screen.set_physics_process(false)
	var metrics: Array[Dictionary] = []
	for index: int in range(4):
		screen.start_new_game()
		screen.game.round_index = index
		screen.game._begin_round()
		screen.game.world.spawning_enabled = false
		screen.game.world.stasis_enabled = false
		var started: int = Time.get_ticks_usec()
		for tick: int in range(3600): screen.game.step()
		var simulation_ms: float = float(Time.get_ticks_usec()-started)/1000.0
		var times: Array[float] = []
		for frame: int in range(100):
			started = Time.get_ticks_usec()
			screen.view.queue_redraw()
			await RenderingServer.frame_post_draw
			times.append(float(Time.get_ticks_usec()-started)/1000.0)
			await process_frame
		times.sort()
		metrics.append({"round":index+1,"simulation_3600_idle_steps_ms":simulation_ms,"draw_wait_p50_ms":times[50],"draw_wait_p95_ms":times[95],"memory_bytes":OS.get_static_memory_usage()})
	var result: Dictionary = {"display":DisplayServer.get_name(),"gpu":RenderingServer.get_video_adapter_name(),"viewport":"1280x720","workload":"3600 idle ticks, no enemies; 100 redraw waits per round. Draw wait is not a guaranteed frame time.","metrics":metrics}
	var output: FileAccess = FileAccess.open(OS.get_environment("AP_GRAPHICS_STATE_DIR").path_join("benchmark.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify(result,"\t")+"\n")
	print(JSON.stringify(result))
	quit()
