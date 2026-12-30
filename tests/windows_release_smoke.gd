extends SceneTree
## External runner for the exported Windows PCK. It is not included in runtime.
var failures: int = 0
var checks: int = 0
var output_dir: String = ""
var fixture_path: String = ""
var captured: Array[String] = []

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--evidence="): output_dir = argument.trim_prefix("--evidence=")
		if argument.begins_with("--solutions="): fixture_path = argument.trim_prefix("--solutions=")
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",message)

func _run() -> void:
	if output_dir.is_empty() or fixture_path.is_empty() or OS.get_name() != "Windows":
		quit(2)
		return
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await process_frame
	var app: Node = root.get_node("App")
	app.intro_seen = true
	app.data["muted"] = true
	var fixture: Variant = JSON.parse_string(FileAccess.get_file_as_string(fixture_path))
	if not fixture is Dictionary:
		quit(3)
		return
	var completed: Array[String] = []
	for level: int in range(3):
		for round_index: int in range(4):
			var game: RefCounted = load("res://scripts/core/pyramid_game.gd").new()
			game.round_index = level*4+round_index
			game._begin_round()
			game.world.seed(1)
			game.world.spawning_enabled = false
			game.world.stasis_enabled = false
			for pass_index: int in range(2 if level == 1 else 1):
				for value: float in fixture["rounds"][round_index]["excursions"]:
					if game.state != 0: break
					game.step([{"type":"press","direction":int(value)}])
					game.step([{"type":"release","direction":int(value)}])
					for tick: int in range(300):
						if game.state != 0 or (game.accepts_movement and not game.simulation.is_airborne and not game.simulation.is_recovering): break
						game.step()
			check(game.state == 2 and game.simulation.board.all_complete,"Windows real-jump solution L%d R%d" % [level+1,round_index+1])
			check(game.score.lives == 3,"Windows solution without deaths")
			completed.append("L%d/R%d" % [level+1,round_index+1])
			var previous: int = game.round_index
			for tick: int in range(180): game.step()
			check(game.round_index == previous+1,"Windows continuous progression")
	# Real graphical execution from the extracted runtime, with injected mapped input.
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		var screen: Node = (load("res://scenes/game_screen.tscn") as PackedScene).instantiate()
		root.add_child(screen)
		await process_frame
		screen.set_physics_process(false)
		for index: int in range(4):
			screen.start_new_game()
			screen.game.round_index = index
			screen.game._begin_round()
			screen.game.world.spawning_enabled = false
			screen.game.world.stasis_enabled = false
			var press: InputEventKey = InputEventKey.new()
			press.keycode = KEY_RIGHT
			press.pressed = true
			root.push_input(press)
			screen.advance_one_tick()
			var release: InputEventKey = press.duplicate() as InputEventKey
			release.pressed = false
			root.push_input(release)
			for tick: int in range(20): screen.advance_one_tick()
			check(screen.game.simulation.cell == Vector2i(1,1),"Windows viewport arrow reaches the SE cell")
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var name: String = "windows_R%d.png" % [index+1]
			check(root.get_texture().get_image().save_png(output_dir.path_join(name)) == OK,"Windows rendered capture saved")
			captured.append(name)
		app.toggle_fullscreen()
		await process_frame
		check(root.mode == Window.MODE_FULLSCREEN,"Windows fullscreen API")
		app.toggle_fullscreen()
		await process_frame
		check(root.mode == Window.MODE_WINDOWED,"Windows windowed restore")
	var report: Dictionary = {"os":OS.get_name(),"version":OS.get_version(),"engine":Engine.get_version_info()["string"],"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"checks":checks,"failures":failures,"completed_rounds":completed,"captures":captured,"runtime_path":OS.get_executable_path(),"user_data_path":OS.get_user_data_dir(),"manual_acceptance":"NOT PERFORMED: automated execution and injected input only"}
	var file: FileAccess = FileAccess.open(output_dir.path_join("windows-%s-report.json" % DisplayServer.get_name()),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	print("QBERTESCHE_WINDOWS_SMOKE ",JSON.stringify(report))
	app.stop_effects()
	await create_timer(.15).timeout
	quit(0 if failures == 0 else 1)
