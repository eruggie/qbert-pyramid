extends RefCounted
const Oracle = preload("res://tests/fixtures/baseline_color_board.gd")
var runner: SceneTree

func run(tree: SceneTree) -> void:
	runner = tree
	_test_colors()
	_test_graphs()
	_test_replays()
	_test_transactions()
	_test_enemies()
	_test_input_and_storage()
	_test_projection()
	_test_stasis_crossing_before_switch()
	await _test_inclined_input_bridge()

func _check(value: bool, message: String) -> void:
	runner._check(value,message)

func _test_colors() -> void:
	runner._begin_test("escher_frozen_baseline_color_equivalence")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17112026
	for mode: int in range(3):
		for round_index: int in range(4):
			var original: RefCounted = Oracle.new()
			var current: PyramidBoard = PyramidBoard.new()
			var layout: EscherLayout = EscherLayout.new()
			layout.configure(round_index)
			original.reset(mode)
			current.reset(mode)
			for event_index: int in range(1500):
				var cell: Vector2i = current.cells()[rng.randi_range(0,27)]
				if event_index % 5 == 0:
					_check(original.apply_sabotage(cell) == current.apply_sabotage(cell),"Sabotage event matches frozen base.")
				else:
					_check(original.apply_landing(cell) == current.apply_landing(cell),"Landing event matches frozen base.")
				if event_index % 17 == 0: layout.land(EscherLayout.SWITCHES[event_index % 2])
				_check(original.get_snapshot() == current.get_snapshot(),"All states, count and completion match independently of geometry/palette.")

func _test_graphs() -> void:
	for round_index: int in range(4):
		runner._begin_test("escher_all_graph_states_and_return_R%d" % [round_index+1])
		var layout: EscherLayout = EscherLayout.new()
		layout.configure(round_index)
		var count: int = 1 << layout.module_count()
		var graph: Dictionary = {}
		var inverse: Dictionary = {}
		for bits: int in range(count):
			for cell: Vector2i in PyramidBoard.new().cells():
				var id: int = _id(cell,bits)
				graph[id] = []
				inverse[id] = []
		for bits: int in range(count):
			for cell: Vector2i in PyramidBoard.new().cells():
				for direction: int in range(4):
					layout.modules = bits
					var target: Vector2i = layout.destination(cell,direction)
					if target == cell or not PyramidBoard.is_valid_cell(target): continue
					_check(layout.destination(cell,direction) == target,"Unique deterministic action resolver.")
					layout.land(target)
					var dest: int = _id(target,layout.modules)
					graph[_id(cell,bits)].append(dest)
					inverse[dest].append(_id(cell,bits))
		_check(_reachable(graph,0).size() == graph.size(),"Every target and module state reachable from initial spawn.")
		_check(_reachable(inverse,0).size() == graph.size(),"Every target/state can return to spawn without consumables.")

func _id(cell: Vector2i, bits: int) -> int:
	return bits*28 + cell.x*(cell.x+1)/2 + cell.y

func _reachable(graph: Dictionary, start: int) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[int] = [start]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		for target: int in graph[current]:
			if not seen.has(target):
				seen[target] = true
				queue.append(target)
	return seen

func _new_game(index: int) -> PyramidGame:
	var game: PyramidGame = PyramidGame.new()
	game.world.seed(1)
	game.round_index = index
	game._begin_round()
	game.world.spawning_enabled = false
	game.world.stasis_enabled = false
	return game

func _jump(game: PyramidGame, direction: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for tick: int in range(300):
		if game.accepts_movement and not game.simulation.is_airborne and not game.simulation.is_recovering: break
		game.step()
	result.append_array(game.step([{"type":"press","direction":direction}]))
	result.append_array(game.step([{"type":"release","direction":direction}]))
	for tick: int in range(300):
		if game.state != PyramidGame.State.PLAYING or (game.accepts_movement and not game.simulation.is_airborne and not game.simulation.is_recovering): break
		result.append_array(game.step())
	return result

func _test_replays() -> void:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/escher_solutions.json"))
	for level: int in range(3):
		for round_index: int in range(4):
			for bits: int in range(1 << (2 if round_index == 3 else 1 if round_index == 2 else 0)):
				runner._begin_test("escher_real_jump_solution_L%d_R%d_bits%d" % [level+1,round_index+1,bits])
				var game: PyramidGame = _new_game(level*4+round_index)
				game.simulation.layout.modules = bits
				var route: Array = fixture["rounds"][round_index]["excursions"]
				var jumps: int = 0
				var landings: int = 0
				var flat_visits: int = 0
				for pass_index: int in range(2 if level == 1 else 1):
					for value: float in route:
						if game.state != PyramidGame.State.PLAYING: break
						var direction: int = int(value)
						var target: Vector2i = game.simulation.layout.destination(game.simulation.cell,direction)
						var events: Array[Dictionary] = _jump(game,direction)
						for event: Dictionary in events:
							if event["type"] == "jump_started": jumps += 1
							if event["type"] == "jump_landed":
								landings += 1
								_check(event["to"] == target,"Preview equals committed arrival.")
								if game.simulation.layout.is_flat(event["to"]): flat_visits += 1
						_check(game.score.lives == 3 and not game.simulation.fallen,"Replay never needs death or rescue.")
				_check(jumps == landings and jumps > 0,"Exactly one color landing per actual jump.")
				_check(game.state == PyramidGame.State.ROUND_END and game.simulation.board.all_complete,"Real completion predicate reached with baseline chromatic rules.")
				_check(game.score.points == (1120 if level == 1 else 700)+mini(1000+250*game.round_index,5000)+100,"Identical milestone credits and round/disc bonuses.")
				if round_index == 3: _check(flat_visits > 0,"Solution actually traverses Cycle targets.")
				var before_index: int = game.round_index
				for tick: int in range(180): game.step()
				_check(game.round_index == before_index+1 and game.round_number == (round_index+1)%4+1,"Four rounds advance continuously, including the next level.")

func _test_transactions() -> void:
	runner._begin_test("escher_atomic_flip_wait_pause_respawn_color_identity")
	var game: PyramidGame = _new_game(2)
	game.simulation.reset(2,Vector2i(2,1))
	game.world.actors.append({"id":91,"kind":0,"cell":Vector2i(5,5),"from":Vector2i(5,5),"to":Vector2i(6,6),"moving":true,"start":0,"end":24,"next":9999})
	game.step([{"type":"press","direction":2}])
	game.step([{"type":"release","direction":2}])
	for tick: int in range(17): game.step()
	_check(game.geometry_pending == Vector2i(3,1) and game.geometry_wait == 0 and game.simulation.layout.modules == 0,"Flip waits for the enemy's in-flight hop.")
	for tick: int in range(5): game.step()
	_check(game.geometry_wait == 18 and game.world.actors[0]["cell"] == Vector2i(6,6),"All actors supported before transition begins.")
	var colors: Dictionary = game.simulation.board.get_snapshot()
	var world_tick: int = game.world.tick
	var sim_tick: int = game.simulation.tick
	game.set_paused(true)
	var snap: Dictionary = game.snapshot()
	for tick: int in range(30): game.step()
	_check(game.snapshot() == snap,"Pause freezes the full transition transaction.")
	game.set_paused(false)
	for tick: int in range(18): game.step()
	_check(game.simulation.layout.modules == 1 and game.simulation.layout.revision == 1,"One toggle for one new entry.")
	_check(game.simulation.board.get_snapshot() == colors and game.world.tick == world_tick and game.simulation.tick == sim_tick,"Flip changes no colors, points or actor clocks.")
	_jump(game,1)
	_jump(game,2)
	_check(game.simulation.layout.modules == 0 and game.simulation.layout.revision == 2,"Returning to the marked switch reverses the module.")
	game.simulation.respawn()
	_check(game.simulation.layout.revision == 2,"Respawn does not activate switches.")
	game.simulation.cell = Vector2i(3,1)
	for tick: int in range(60): game.step()
	_check(game.simulation.layout.revision == 2,"Standing on switch does not toggle continuously.")

func _test_enemies() -> void:
	runner._begin_test("escher_monk_graph_edges_and_cycle_exit_grace")
	for index: int in [2,3]:
		var game: PyramidGame = _new_game(index)
		for bits: int in range(1 << game.simulation.layout.module_count()):
			game.simulation.layout.modules = bits
			for cell: Vector2i in game.simulation.board.cells():
				if game.simulation.layout.is_flat(cell): continue
				var destination: Vector2i = game.world._destination({"cell":cell,"kind":1},Vector2i(6,3))
				_check(not game.simulation.layout.is_flat(destination),"Monk cannot enter Cycle.")
				var allowed: bool = destination == cell
				for direction: int in range(4): allowed = allowed or game.simulation.layout.destination(cell,direction,true) == destination
				_check(allowed,"Monk moves along one currently permitted edge.")
	var game: PyramidGame = _new_game(3)
	game.simulation.reset(0,Vector2i(6,4))
	game.world.actors.append({"id":92,"kind":1,"cell":Vector2i(5,4),"from":Vector2i(5,4),"to":Vector2i(5,4),"moving":false,"start":0,"end":0,"next":9999})
	_jump(game,1)
	_check(game.score.lives == 3 and game.simulation.cell == Vector2i(5,4) and game.protection_ticks > 0,"Cycle exit gives one enemy-hop of contact grace.")

func _test_input_and_storage() -> void:
	runner._begin_test("escher_input_map_unchanged_and_separate_profile")
	var source: String = FileAccess.get_file_as_string("res://project.godot")
	var input_section: String = source.split("[input]\n")[1].split("[rendering]")[0]
	_check(input_section == FileAccess.get_file_as_string("res://tests/fixtures/baseline_input.txt"),"Every physical binding is identical to baseline, including UI and fullscreen.")
	_check(ProjectSettings.get_setting("application/config/custom_user_dir_name") == "QBERTESCHE","Scores have their own namespace.")
	_check(runner.root.get_node("App").store.legacy_path.is_empty(),"No incompatible legacy scores are imported.")


func _test_projection() -> void:
	runner._begin_test("escher_projection_compactness_and_visual_input_directions")
	var view: PyramidView = PyramidView.new()
	var simulation: PyramidSimulation = PyramidSimulation.new()
	view.simulation = simulation
	for viewport: Vector2 in [Vector2(900,440),Vector2(1280,580),Vector2(1920,900)]:
		view.size = viewport
		simulation.layout.round_number = 0
		var envelope: Rect2 = Rect2(view.cell_to_canvas(Vector2i.ZERO),Vector2.ZERO)
		for cell: Vector2i in simulation.board.cells():
			for point: Vector2 in view.cell_polygon(cell): envelope = envelope.expand(point)
		var width: float = view._tile_width()
		envelope = envelope.expand(view.cell_to_canvas(Vector2i(6,0))+Vector2(0,width*.8))
		envelope = envelope.expand(view.cell_to_canvas(Vector2i(6,6))+Vector2(0,width*.8))
		var tolerance: Rect2 = envelope.grow_individual(envelope.size.x*.1,envelope.size.y*.1,envelope.size.x*.1,envelope.size.y*.1)
		for index: int in range(4):
			simulation.layout.configure(index)
			for bits: int in range(1 << simulation.layout.module_count()):
				simulation.layout.modules = bits
				for cell: Vector2i in simulation.board.cells():
					for point: Vector2 in view.cell_polygon(cell): _check(tolerance.has_point(point),"Every target stays within the unchanged camera envelope plus 10%.")
					for direction: int in range(4):
						var target: Vector2i = simulation.layout.destination(cell,direction)
						if target == cell or not PyramidBoard.is_valid_cell(target): continue
						var delta: Vector2 = view.cell_to_canvas(target)-view.cell_to_canvas(cell)
						_check(delta.x < 0 if direction in [0,2] else delta.x > 0,"No silent horizontal control inversion.")
						_check(delta.y < 0 if direction < 2 else delta.y > 0,"No silent vertical control inversion.")
	view.free()


func _test_stasis_crossing_before_switch() -> void:
	for index: int in [2,3]:
		for mode: int in range(3):
			runner._begin_test("escher_collected_airborne_stasis_cannot_deadlock_R%d_mode%d" % [index+1,mode])
			var game: PyramidGame = _new_game(index)
			var switch_cell: Vector2i = Vector2i(3,1) if index == 2 else Vector2i(4,3)
			var start: Vector2i = switch_cell+Vector2i(1,0)
			game.simulation.reset(mode,start)
			game.world.stasis_available = true
			game.world.stasis_spawned = true
			game.world.stasis_cell = switch_cell
			game.world.stasis_motion = {"from":switch_cell,"to":start,"moving":true,"start":0,"end":24,"next":99999}
			var events: Array[Dictionary] = _jump(game,1)
			_check(events.any(func(event: Dictionary) -> bool: return event["type"] == "stasis_collected"),"Real opposite-edge crossing collects green in flight.")
			_check(game.simulation.cell == switch_cell and game.score.lives == 3,"Player lands on switch safely.")
			_check(game.simulation.layout.revision == 1 and game.accepts_movement,"Collected green cannot keep the flip waiting forever.")
			_check(game.world.stasis_motion.is_empty(),"Removed green has no pending trajectory.")
			_jump(game,1)
			_check(game.simulation.cell == PyramidBoard.neighbor(switch_cell,1),"Directions work after crossing and completed flip.")

func _key_event(code: int, pressed: bool) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event

func _screen_fixture(screen: GameScreen, index: int, cell: Vector2i) -> void:
	screen.start_new_game()
	screen.game.round_index = index
	screen.game._begin_round()
	screen.game.world.spawning_enabled = false
	screen.game.world.stasis_enabled = false
	screen.game.simulation.reset(0,cell)
	screen._sync_input_context()

func _test_inclined_input_bridge() -> void:
	runner._begin_test("escher_inclined_letters_arrows_keypad_through_viewport_R1_R2_R3")
	runner.change_scene_to_file("res://scenes/game_screen.tscn")
	await runner.process_frame
	await runner.process_frame
	var screen: GameScreen = runner.current_scene as GameScreen
	screen.set_physics_process(false)
	var bindings: Array = [[KEY_Q,KEY_LEFT,KEY_KP_7],[KEY_E,KEY_UP,KEY_KP_9],[KEY_Z,KEY_DOWN,KEY_KP_1],[KEY_C,KEY_RIGHT,KEY_KP_3]]
	for index: int in range(3):
		for cell: Vector2i in [Vector2i(3,1),Vector2i(4,3),Vector2i(4,1)]:
			for direction: int in range(4):
				for key: int in bindings[direction]:
					_screen_fixture(screen,index,cell)
					var target: Vector2i = screen.game.simulation.layout.destination(cell,direction)
					runner.root.push_input(_key_event(key,true))
					screen.advance_one_tick()
					runner.root.push_input(_key_event(key,false))
					for tick: int in range(65): screen.advance_one_tick()
					_check(screen.game.simulation.cell == target,"Every source reaches resolved target on inclined cells R%d cell%s key%d" % [index+1,cell,key])
					_check(screen.game.accepts_movement,"Input bridge remains active after inclined landing/flip.")
	# Hold Down through a switch: temporary animation is not a focus/pause event.
	runner._begin_test("escher_held_down_and_mixed_sources_survive_flip")
	_screen_fixture(screen,2,Vector2i(2,1))
	runner.root.push_input(_key_event(KEY_DOWN,true))
	for tick: int in range(50): screen.advance_one_tick()
	runner.root.push_input(_key_event(KEY_DOWN,false))
	for tick: int in range(22): screen.advance_one_tick()
	_check(screen.game.simulation.cell == Vector2i(4,1),"Held Down resumes after one flip, without release/repress.")
	_check(screen.game.simulation.layout.revision == 1,"Held key does not toggle a stationary switch repeatedly.")
	_screen_fixture(screen,2,Vector2i(2,1))
	var first_jump_id: int = screen.game.simulation.get_snapshot()["last_jump_id"]
	runner.root.push_input(_key_event(KEY_DOWN,true))
	screen.advance_one_tick()
	runner.root.push_input(_key_event(KEY_DOWN,false))
	for tick: int in range(20): screen.advance_one_tick()
	_check(screen.game.geometry_wait > 0,"Fixture reaches live flip animation.")
	runner.root.push_input(_key_event(KEY_DOWN,true))
	runner.root.push_input(_key_event(KEY_Z,true))
	runner.root.push_input(_key_event(KEY_DOWN,false))
	runner.root.push_input(_key_event(KEY_Z,false))
	for tick: int in range(60): screen.advance_one_tick()
	_check(screen.game.simulation.cell == Vector2i(4,1) and screen.game.simulation.jump_id == first_jump_id+2,"Mixed-source tap during flip is buffered as one jump.")
	_screen_fixture(screen,2,Vector2i(4,1))
	runner.root.push_input(_key_event(KEY_RIGHT,true))
	screen.advance_one_tick()
	runner.root.push_input(_key_event(KEY_RIGHT,false))
	_check((screen.get_node("%StateLabel") as Label).text.contains("Passaggio chiuso"),"Closed puzzle edge gives explicit feedback instead of a silent ignored arrow.")
	runner.root.push_input(_key_event(KEY_DOWN,true))
	screen.advance_one_tick()
	runner.root.push_input(_key_event(KEY_DOWN,false))
	for tick: int in range(22): screen.advance_one_tick()
	_check(screen.game.simulation.cell == Vector2i(5,1),"A closed edge never disables other arrows.")

	runner._begin_test("escher_flip_focus_loss_still_requires_fresh_input")
	_screen_fixture(screen,2,Vector2i(2,1))
	runner.root.push_input(_key_event(KEY_DOWN,true))
	for tick: int in range(21): screen.advance_one_tick()
	_check(screen.game.geometry_wait > 0,"Focus-loss fixture is inside a real flip.")
	screen.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	runner.root.push_input(_key_event(KEY_DOWN,false))
	var frozen: Dictionary = screen.game.snapshot()
	for tick: int in range(25): screen.advance_one_tick()
	_check(screen.game.snapshot() == frozen,"Focus loss freezes geometry and movement together.")
	screen.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	screen.set_game_paused(false)
	for tick: int in range(60): screen.advance_one_tick()
	_check(screen.game.simulation.cell == Vector2i(3,1),"No old held key replays after focus loss.")
	runner.root.push_input(_key_event(KEY_DOWN,true))
	screen.advance_one_tick()
	runner.root.push_input(_key_event(KEY_DOWN,false))
	for tick: int in range(22): screen.advance_one_tick()
	_check(screen.game.simulation.cell == Vector2i(4,1),"Fresh arrow works after explicit resume.")
	screen.app.stop_effects()
	await runner.create_timer(.15).timeout
	runner.change_scene_to_file("res://scenes/main_menu.tscn")
	await runner.process_frame
	await runner.process_frame
	await runner.create_timer(.15).timeout
