extends RefCounted
var runner: SceneTree

func run(tree: SceneTree) -> void:
	runner = tree
	_test_scheduler()
	_test_central_pocket()
	_test_rolling_actor_routes()
	_test_collections_and_completion()
	await _test_hub()

func _check(value: bool,message: String) -> void:
	runner._check(value,message)

func _actor(id: int,kind: int,cell: Vector2i) -> Dictionary:
	return {"id":id,"kind":kind,"cell":cell,"from":cell,"to":cell,"moving":false,"start":0,"end":0,"next":1}

func _game(index: int) -> PyramidGame:
	var game: PyramidGame = PyramidGame.new()
	game.round_index = index
	game._begin_round()
	game.world.spawning_enabled = false
	game.world.stasis_enabled = false
	return game

func _test_scheduler() -> void:
	runner._begin_test("202_monk_never_spawns_on_cycle_and_no_zero_distance_hops")
	var game: PyramidGame = _game(3)
	game.world.spawning_enabled = true
	for tick: int in range(500): game.step()
	var monks: Array[Dictionary] = []
	for actor: Dictionary in game.world.actors:
		if actor["kind"] == 1: monks.append(actor)
	_check(not monks.is_empty(),"Actual R4 scheduler creates a monk.")
	for monk: Dictionary in monks:
		_check(not game.simulation.layout.is_flat(monk["cell"]) and not game.simulation.layout.is_flat(monk["to"]),"Spawn and chase stay outside planar targets.")
	game = _game(3)
	var waiting: Dictionary = _actor(91,1,Vector2i(5,2))
	game.world.actors.append(waiting)
	for tick: int in range(500):
		game.world.tick = tick
		game.world.depart_and_spawn(Vector2i(6,2),false)
		_check(not waiting["moving"],"Monk waiting at a Cycle exit never schedules a same-cell jump.")
	game = _game(2)
	var saboteur: Dictionary = _actor(92,3,Vector2i(4,1))
	game.world.actors.append(saboteur)
	for tick: int in range(25):
		game.world.tick = tick
		game.world.depart_and_spawn(Vector2i.ZERO,false)
		if saboteur["moving"]:
			_check(saboteur["from"] != saboteur["to"],"Blocked descending actors cannot fabricate sabotage landings.")
			break

func _test_central_pocket() -> void:
	runner._begin_test("r4_red_ball_exits_central_pocket_with_switch_a_flipped")
	var game: PyramidGame = _game(3)
	game.simulation.layout.modules = 1
	var pocket: Vector2i = Vector2i(4, 2)
	_check(game.simulation.layout.blocked(pocket, PyramidBoard.Direction.SW)
		and game.simulation.layout.blocked(pocket, PyramidBoard.Direction.SE),
		"The screenshot configuration closes both downhill connections.")
	var ball: Dictionary = _actor(92, 0, pocket)
	game.world.actors.append(ball)
	game.step()
	_check(ball["moving"] and ball["to"] != pocket, "The red ball must leave the pocket when its hop is due.")
	for tick: int in range(900):
		game.step()
		if game.world.actors.is_empty():
			break
	_check(game.world.actors.is_empty(), "The ball falls off the board without waiting for a switch or hitting the player.")


	runner._begin_test("r4_flip_during_ball_hop_replans_without_discarding_its_landing")
	game = _game(3)
	game.simulation.reset(0, Vector2i(2, 1))
	game.protection_ticks = 1000
	ball = _actor(92, 0, Vector2i(3, 2))
	ball.merge({"to": pocket, "moving": true, "end": PyramidWorld.HOP, "next": 72}, true)
	game.world.actors.append(ball)
	game.step([{"type": "press", "direction": PyramidBoard.Direction.SW}])
	game.step([{"type": "release", "direction": PyramidBoard.Direction.SW}])
	for tick: int in range(17):
		game.step()
	_check(ball["moving"] and game.simulation.layout.modules == 0
		and game.geometry_pending == Vector2i(3, 1), "The switch waits for the ball already in flight.")
	for tick: int in range(24):
		game.step()
	_check(game.simulation.layout.modules == 1 and ball["cell"] == pocket,
		"The ball has landed on the now-closed pocket before its next scheduled hop.")
	for tick: int in range(900):
		game.step()
		if game.world.actors.is_empty():
			break
	_check(game.world.actors.is_empty() and game.accepts_movement, "The ball leaves after the flip and player control remains available.")


func _test_rolling_actor_routes() -> void:
	runner._begin_test("rolling_actors_leave_every_tile_in_all_round_and_switch_states")
	for round_index: int in range(4):
		var game: PyramidGame = _game(round_index)
		for mask: int in range(1 << game.simulation.layout.module_count()):
			for cell: Vector2i in game.simulation.board.cells():
				for kind: int in [0, 3, PyramidWorld.STASIS_KIND]:
					for random_seed: int in [1, 17, 99]:
						game._begin_round()
						game.simulation.layout.modules = mask
						game.world.seed(random_seed)
						_check(_rolling_actor_escapes(game.world, _actor(92, kind, cell)),
							"Round %d mask %d cell %s actor %d seed %d: leaves through open edges without a loop."
							% [round_index + 1, mask, cell, kind, random_seed])


func _rolling_actor_escapes(world: PyramidWorld, motion: Dictionary) -> bool:
	var off_board: Dictionary = {"cell": PyramidBoard.INVALID_CELL, "is_airborne": false}
	var green: bool = motion["kind"] == PyramidWorld.STASIS_KIND
	if green:
		world.stasis_available = true
		world.stasis_spawned = true
		world.stasis_cell = motion["cell"]
		world.stasis_motion = motion
	else:
		world.actors.append(motion)
	for hop: int in range(PyramidBoard.CELL_COUNT):
		# Skip idle ticks, but run the real scheduler and collision/landing pipeline.
		world.tick = int(motion["next"]) - 1
		world.advance(off_board, off_board, true)
		world.depart_and_spawn(PyramidBoard.INVALID_CELL, false)
		var origin: Vector2i = motion["from"]
		var destination: Vector2i = motion["to"]
		var uses_open_edge: bool = false
		for direction: int in range(4):
			if world.layout.destination(origin, direction) == destination:
				uses_open_edge = true
		if not motion["moving"] or origin == destination or not uses_open_edge:
			return false
		world.tick = int(motion["end"]) - 1
		var resolved: Dictionary = world.advance(off_board, off_board, true)
		if (resolved["stasis_fallen"] if green else not resolved["escaped"].is_empty()):
			return true
	return false


func _test_collections_and_completion() -> void:
	for index: int in [2,3]:
		for mode: int in range(3):
			runner._begin_test("202_last_target_and_collections_R%d_mode%d" % [index+1,mode])
			var game: PyramidGame = _game(index)
			game.simulation.reset(mode,Vector2i(2,1))
			var last: Vector2i = Vector2i(3,1)
			for cell: Vector2i in game.simulation.board.cells():
				while not game.simulation.board.is_target(cell): game.simulation.board.apply_landing(cell)
			game.simulation.board.apply_sabotage(last)
			game.world.actors.append(_actor(90,3,last))
			game.world.actors[0]["next"] = 9999
			game.world.stasis_available = true
			game.world.stasis_spawned = true
			game.world.stasis_cell = last
			game.world.stasis_motion = {"moving":false,"from":last,"to":last,"start":0,"end":0,"next":9999}
			game.step([{"type":"press","direction":2}])
			game.step([{"type":"release","direction":2}])
			for tick: int in range(17): game.step()
			_check(game.simulation.board.all_complete and game.simulation.board.remaining_cells().is_empty(),"True board predicate is complete after the real last landing.")
			_check(game.state == PyramidGame.State.ROUND_END,"Last switch target plus green and saboteur collection ends the round.")
			_check(game.world.actors.is_empty() and not game.world.stasis_available,"Collections remove both objects.")
			for tick: int in range(180): game.step()
			_check(game.state == PyramidGame.State.PLAYING and game.round_index == index+1 and game.accepts_movement,"Next round is playable, not left locked by an end-of-round switch.")
	# Many real jumps with live adversaries and controlled protection: liveness, not victory proof.
	runner._begin_test("202_live_actor_collection_and_flip_liveness_seeded")
	var fixtures: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/escher_solutions.json"))
	for index: int in [2,3]:
		for seed_value: int in [1,17,99]:
			var game: PyramidGame = _game(index)
			game.world.seed(seed_value)
			game.world.spawning_enabled = true
			game.world.stasis_enabled = true
			game.protection_ticks = 100000
			for value: float in fixtures["rounds"][index]["excursions"]:
				if game.state != PyramidGame.State.PLAYING: break
				game.step([{"type":"press","direction":int(value)}])
				game.step([{"type":"release","direction":int(value)}])
				var wait_ticks: int = 0
				while game.state == PyramidGame.State.PLAYING and (not game.accepts_movement or game.simulation.is_airborne or game.simulation.is_recovering) and wait_ticks < 80:
					game.step()
					wait_ticks += 1
				_check(wait_ticks < 80,"Live scheduler cannot leave a jump/flip stuck beyond its bounded duration.")

func _test_hub() -> void:
	runner._begin_test("202_public_test_platform_menu_selection_and_record_isolation")
	runner.change_scene_to_file("res://scenes/main_menu.tscn")
	await runner.process_frame
	await runner.process_frame
	var menu: MainMenu = runner.current_scene as MainMenu
	var app: Node = runner.root.get_node("App")
	var original_profile: Dictionary = app.data.duplicate(true)
	var original_digest: String = app.debug_password_digest
	var test_password: String = "settings-test"
	app.debug_password_digest = test_password.sha256_text()
	var legacy: Dictionary = original_profile.duplicate(true)
	legacy.erase("debug_enabled")
	_check(PlayerProfile.validate(legacy).get("debug_enabled") == false, "Older profiles migrate with debug OFF.")
	var entry: Button = menu.get_node("%TestButton")
	_check(not entry.visible and entry.disabled and entry.focus_mode == Control.FOCUS_NONE, "OFF removes scenario entry and its keyboard focus.")
	menu.show_test_hub()
	await runner.process_frame
	_check(runner.current_scene == menu, "OFF guards direct menu invocation too.")
	menu.show_settings()
	var settings: SettingsPanel = menu.settings_panel
	var toggle: Button = settings.find_child("DebugMode", true, false)
	toggle.pressed.emit()
	var password: LineEdit = settings.find_child("DebugPassword", true, false)
	_check(password.secret and password.is_visible_in_tree(), "Settings prompts for a masked password.")
	password.text_submitted.emit("errata")
	_check(not app.data["debug_enabled"] and not entry.visible, "Wrong password cannot enable debug.")
	password.text_submitted.emit(test_password)
	_check(entry.visible and not entry.disabled, "Correct password makes the menu entry available immediately.")
	settings.close_panel()
	_check(app.store.load_profile()["debug_enabled"], "Debug ON persists in the profile.")
	var profile: Dictionary = app.data.duplicate(true)
	menu.get_node("%TestButton").pressed.emit()
	await runner.process_frame
	await runner.process_frame
	var hub: EscherTestHub = runner.current_scene as EscherTestHub
	_check(hub != null,"Menu opens actual scenario selector.")
	for index: int in range(4):
		hub.round_picker.select(index)
		hub.color_picker.select(index%3)
		hub.refresh_preview()
		_check(hub.preview_game.round_number == index+1 and hub.preview_game.simulation.board.color_mode == index%3,"Preview matches selected layout and colour rule.")
	hub.round_picker.select(3)
	hub.color_picker.select(1)
	hub.seed_value.value = 17
	hub.start_test()
	await runner.process_frame
	await runner.process_frame
	var screen: GameScreen = runner.current_scene as GameScreen
	screen.set_physics_process(false)
	_check(screen.test_mode and screen.game.round_number == 4 and screen.game.simulation.board.color_mode == 1,"Test starts R4 with the chosen two-step baseline rule.")
	for title: String in ["Pillola verde","Sabotatore"]:
		screen._test_action(title)
		screen.advance_one_tick()
	_check(screen.game.score.points == 400 and app.data == profile,"Actual collections award practice points without writing records.")
	for title: String in ["Incrocio stasi","Incrocio sabo"]:
		screen._test_action(title)
		for tick: int in range(65): screen.advance_one_tick()
		_check(screen.game.accepts_movement and screen.game.geometry_pending == PyramidBoard.INVALID_CELL,"Public airborne collection fixture completes its flip without deadlock.")
		_check(app.data == profile,"Airborne collection tests also leave records untouched.")
	screen._test_action("Ultima tessera")
	_check(screen.game.simulation.board.remaining_cells().size() == 1,"Diagnostic fixture uses the real colour engine and leaves exactly one target.")
	screen._test_action("Ripeti prova")
	screen._test_action("Ingresso Cycle")
	_check(screen.game.simulation.cell == Vector2i(5,2),"Test can enter the real Cycle route directly.")
	for direction: int in EscherLayout.CYCLE_DIRECTIONS:
		screen.game.step([{"type":"press","direction":direction}])
		screen.game.step([{"type":"release","direction":direction}])
		for tick: int in range(20): screen.advance_one_tick()
	_check(screen.game.simulation.cell == Vector2i(5,4), "The displayed route leads through all three mosaic tiles to the exit.")
	_check(screen.get_node("%ProgressLabel").text.contains("Cycle 0/3"), "One visit per tile in two-step mode does not count as complete.")
	screen.game.simulation.board.apply_landing(EscherLayout.CYCLE[0])
	screen._refresh_ui()
	_check(screen.get_node("%ProgressLabel").text.contains("Cycle 1/3"), "Cycle counts only tiles at the target colour.")
	screen.return_to_menu(true)
	await runner.process_frame
	await runner.process_frame
	_check(app.data == profile,"Leaving practice does not save scores.")
	menu = runner.current_scene as MainMenu
	menu.show_settings()
	settings = menu.settings_panel
	toggle = settings.find_child("DebugMode", true, false)
	toggle.pressed.emit()
	password = settings.find_child("DebugPassword", true, false)
	password.text_submitted.emit("errata")
	_check(app.data["debug_enabled"], "Wrong password cannot turn debug off.")
	password.text_submitted.emit(test_password)
	app.debug_password_digest = original_digest
	_check(not menu.get_node("%TestButton").visible, "OFF hides the menu entry immediately.")
	settings.close_panel()
	_check(not app.store.load_profile()["debug_enabled"], "Debug OFF persists in the profile.")
	menu.show_game()
	await runner.process_frame
	await runner.process_frame
	_check(not (runner.current_scene as GameScreen).test_mode and app.test_configuration.is_empty(),"Normal new game exits practice completely.")
	runner.current_scene.set_physics_process(false)
	app.stop_effects()
	await runner.create_timer(.2).timeout
	runner.change_scene_to_file("res://scenes/main_menu.tscn")
	await runner.process_frame
	await runner.create_timer(.2).timeout
