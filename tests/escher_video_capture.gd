extends SceneTree
## Optional native Movie Maker recording; all movement uses the live game model.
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
	var screen: GameScreen = (load("res://scenes/game_screen.tscn") as PackedScene).instantiate() as GameScreen
	root.add_child(screen)
	await process_frame
	screen.set_physics_process(false)
	screen.game.round_index = 3
	screen.game._begin_round()
	screen.game.world.seed(1)
	screen.game.world.spawning_enabled = false
	screen.game.world.stasis_enabled = false
	screen.game.simulation.reset(0,Vector2i(5,2))
	var sequence: Array[int] = [2,3,1,1,0,0,2,0,1,2,1,3]
	for frame: int in range(360):
		if frame >= 20 and (frame-20)%25 == 0:
			var index: int = (frame-20)/25
			if index < sequence.size(): screen.game.step([{"type":"press","direction":sequence[index]}])
		elif frame >= 21 and (frame-21)%25 == 0:
			var index: int = (frame-21)/25
			if index < sequence.size(): screen.game.step([{"type":"release","direction":sequence[index]}])
		else: screen.game.step()
		screen.game.step()
		screen._refresh_ui()
		await process_frame
	print("QBERTESCHE_NATIVE_MOVIE_COMPLETE")
	quit()
