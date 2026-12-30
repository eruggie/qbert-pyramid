extends SceneTree
var directory: String
var failures: int = 0
var captures: Array[String] = []
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	directory = OS.get_environment("AP_GRAPHICS_STATE_DIR")
	if directory.is_empty() or DisplayServer.get_name() == "headless": quit(1); return
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
		await process_frame
	root.get_node("App").intro_seen = true
	root.get_node("App").data["debug_enabled"] = true
	root.get_node("App").data["muted"] = true
	for dimensions: Vector2i in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = dimensions
		change_scene_to_file("res://scenes/escher_test_hub.tscn")
		await process_frame
		await process_frame
		var hub: EscherTestHub = current_scene as EscherTestHub
		hub.round_picker.select(3)
		hub.refresh_preview()
		await _capture("hub_%dx%d.png" % [dimensions.x,dimensions.y])
		for option: Control in [hub.round_picker,hub.color_picker,hub.seed_value,hub.enemies,hub.shield]:
			if not root.get_visible_rect().grow(1).encloses(option.get_global_rect()): failures += 1
		hub.start_test()
		await process_frame
		await process_frame
		var screen: GameScreen = current_scene as GameScreen
		screen.set_physics_process(false)
		screen._test_action("Incrocio stasi")
		for tick: int in range(65): screen.advance_one_tick()
		await _capture("practice_stasis_%dx%d.png" % [dimensions.x,dimensions.y])
		if not screen.game.accepts_movement: failures += 1
		screen._test_action("Ripeti prova")
		screen._test_action("Ingresso Cycle")
		screen._test_action("ID / percorsi")
		await _capture("practice_cycle_%dx%d.png" % [dimensions.x,dimensions.y])
		for control: Control in [screen.test_toolbar,screen.test_diagnostics,screen.get_node("%StateLabel")]:
			if not root.get_visible_rect().grow(1).encloses(control.get_global_rect()): failures += 1
		# Real last landing in the sandbox triggers the actual predicate.
		screen._test_action("Ultima tessera")
		var last: Vector2i = screen.game.simulation.board.remaining_cells()[0]
		var direction: int = -1
		for action: int in range(4):
			if screen.game.simulation.layout.destination(screen.game.simulation.cell,action) == last: direction = action
		screen.game.step([{"type":"press","direction":direction}])
		screen.game.step([{"type":"release","direction":direction}])
		for tick: int in range(17): screen.game.step()
		screen._refresh_ui()
		if screen.game.state != PyramidGame.State.ROUND_END: failures += 1
		await _capture("practice_completed_%dx%d.png" % [dimensions.x,dimensions.y])
	root.get_node("App").test_configuration.clear()
	var report: Dictionary = {"display":DisplayServer.get_name(),"failures":failures,"captures":captures,"method":"Actual public hub, collection fixture, Cycle navigation and last target completion; scripted rendering, not human acceptance"}
	var file: FileAccess = FileAccess.open(directory.path_join("revision202-report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	print(JSON.stringify(report))
	quit(0 if failures == 0 else 1)
func _capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(directory.path_join(name)) != OK: failures += 1
	else: captures.append(name)
