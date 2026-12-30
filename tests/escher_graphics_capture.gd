extends SceneTree
## Scripted captures of actual game rendering; not a manual playtest.
var failures: int = 0
var captures: Array[String] = []
var metrics: Array[Dictionary] = []
var directory: String

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	directory = OS.get_environment("AP_GRAPHICS_STATE_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless":
		quit(1)
		return
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await process_frame
	root.get_node("App").intro_seen = true
	root.get_node("App").data["muted"] = true
	var packed: PackedScene = load("res://scenes/game_screen.tscn")
	var screen: GameScreen = packed.instantiate() as GameScreen
	root.add_child(screen)
	await process_frame
	screen.set_physics_process(false)
	for dimensions: Vector2i in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dimensions
		await process_frame
		for index: int in range(4):
			screen.start_new_game()
			screen.game.round_index = index
			screen.game._begin_round()
			screen.game.world.seed(1)
			# Capture real movement state with an active pursuer from the scheduler.
			for tick: int in range(360): screen.advance_one_tick()
			screen.game.simulation.cell = Vector2i(3,1) if index == 2 else Vector2i(6,3) if index == 3 else Vector2i(2,1)
			screen.game.simulation.jump_from = screen.game.simulation.cell
			screen.game.simulation.jump_to = screen.game.simulation.cell
			screen.game.simulation.board.apply_landing(screen.game.simulation.cell)
			screen._refresh_ui()
			await _capture("R%d_%dx%d.png" % [index+1,dimensions.x,dimensions.y])
			var bounds: Rect2 = root.get_visible_rect().grow(1)
			for path: String in ["%GameTitleLabel","%LevelLabel","%ProgressLabel","%StateLabel","%InputLegendLabel","%PauseButton","%BackButton"]:
				var control: Control = screen.get_node(path)
				if not bounds.encloses(control.get_global_rect()) or control.get_combined_minimum_size().x > control.size.x+1:
					failures += 1
					printerr("Layout outside bounds: ",path," at ",dimensions)
	# Record an actual body -> mosaic -> body sequence using the normal step API.
	root.size = Vector2i(1280,720)
	screen.game.round_index = 3
	screen.game._begin_round()
	screen.game.world.spawning_enabled = false
	screen.game.world.stasis_enabled = false
	screen.game.simulation.reset(0,Vector2i(5,2))
	for direction: int in [2,3,1,1]:
		screen.game.step([{"type":"press","direction":direction}])
		screen.game.step([{"type":"release","direction":direction}])
		for tick: int in range(19): screen.game.step()
		screen._refresh_ui()
		await _capture("cycle_step_%d.png" % screen.game.simulation.jump_id)
	# Exercise flip animation at a real in-between frame.
	screen.game.round_index = 2
	screen.game._begin_round()
	screen.game.world.spawning_enabled = false
	screen.game.world.stasis_enabled = false
	screen.game.simulation.reset(0,Vector2i(2,1))
	screen.game.step([{"type":"press","direction":2}])
	screen.game.step([{"type":"release","direction":2}])
	for tick: int in range(25): screen.game.step()
	screen._refresh_ui()
	await _capture("R3_flip_midpoint.png")
	for tick: int in range(14): screen.game.step()
	screen._refresh_ui()
	await _capture("R3_concave.png")
	for index: int in range(4):
		screen.start_new_game()
		screen.game.round_index = index
		screen.game._begin_round()
		var started: int = Time.get_ticks_usec()
		for tick: int in range(3600): screen.game.step()
		var simulation_ms: float = float(Time.get_ticks_usec()-started)/1000.0
		var frame_times: Array[float] = []
		for frame: int in range(90):
			started = Time.get_ticks_usec()
			screen.view.queue_redraw()
			await RenderingServer.frame_post_draw
			frame_times.append(float(Time.get_ticks_usec()-started)/1000.0)
			await process_frame
		frame_times.sort()
		metrics.append({"round":index+1,"simulation_3600_steps_ms":simulation_ms,"frame_wait_p50_ms":frame_times[45],"frame_wait_p95_ms":frame_times[85],"static_memory":OS.get_static_memory_usage()})
	# Native debug overlay: fixed-camera classic hull and 10% tolerance.
	var classic: PyramidView = PyramidView.new()
	classic.simulation = PyramidSimulation.new()
	classic.size = screen.view.size
	var vertices: PackedVector2Array = PackedVector2Array()
	for cell: Vector2i in classic.simulation.board.cells():
		for point: Vector2 in classic.cell_polygon(cell): vertices.append(screen.view.get_global_transform()*point)
		vertices.append(screen.view.get_global_transform()*(classic.cell_to_canvas(cell)+Vector2(0,classic._tile_width()*.8)))
	var hull: PackedVector2Array = Geometry2D.convex_hull(vertices)
	var overlay: Control = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(func() -> void:
		overlay.draw_polyline(hull,Color("f7d16b"),1.5,true)
		var tolerance: PackedVector2Array = PackedVector2Array()
		var center: Vector2 = screen.view.get_global_rect().get_center()
		for point: Vector2 in hull: tolerance.append(center+(point-center)*1.1)
		overlay.draw_polyline(tolerance,Color("91caca"),1.0,true)
		overlay.draw_string(ThemeDB.fallback_font,Vector2(20,130),"Hull classico / tolleranza 10%",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("f7d16b")))
	root.add_child(overlay)
	await _capture("compactness_overlay.png")
	overlay.queue_free()
	classic.free()
	# Toggle actual window fullscreen and return; not a physical F11 key test.
	root.get_node("App").toggle_fullscreen()
	await process_frame
	root.get_node("App").toggle_fullscreen()
	await process_frame
	screen.queue_free()
	await process_frame
	var menu: MainMenu = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await _capture("menu.png")
	menu.show_instructions()
	await _capture("instructions.png")
	var report: Dictionary = {"platform":OS.get_name(),"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"gpu":RenderingServer.get_video_adapter_name(),"failures":failures,"captures":captures,"metrics":metrics,"method":"Scripted real rendering; R1-R4 compositions position player explicitly. Cycle/flip captures use actual jumps. No manual keyboard or Windows certification."}
	var output: FileAccess = FileAccess.open(directory.path_join("graphics-report.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify(report,"\t")+"\n")
	print(JSON.stringify(report))
	quit(0 if failures == 0 else 1)

func _capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(directory.path_join(name)) != OK: failures += 1
	else: captures.append(name)
