class_name GameScreen
extends Control

@onready var app: Node = get_node("/root/App")
## Input/view bridge only. Session rules live in PyramidGame.

const GAME_OVER_SECONDS: float = 30.0
const PROGRESSION_INFO: String = "Livelli: illimitati · Round/livello: 4 · Round totali: illimitati"
const Records = preload("res://scripts/ui/records_panel.gd")
const AudioCues = preload("res://scripts/presentation/game_audio_cues.gd")
const Game = preload("res://scripts/core/pyramid_game.gd")
const Adapter = preload("res://scripts/input/directional_input_adapter.gd")
const CONFIG = preload("res://data/initial_rounds.tres")

var settings_panel: SettingsPanel
var records_panel: RecordsPanel
var game_over_banner: PanelContainer
var game_over_label: Label
var records_button: Button
var game_over_elapsed: float = 0.0
var records_opened: bool = false
var ending_suspended: bool = false
var blocked_hint_until: int = -1
var test_mode: bool = false
var test_toolbar: HFlowContainer
var test_diagnostics: Label

var game: Game = Game.new()
var input_adapter: Adapter = Adapter.new()

@onready var view: PyramidView = %PyramidView
@onready var pause_button: Button = %PauseButton
@onready var new_game_button: Button = %NewGameButton


func _ready() -> void:
	test_mode = app.data["debug_enabled"] and not app.test_configuration.is_empty()
	%GameTitleLabel.text = "Q*BERTESCHE\nQBERT Pyramid Rel 2.0 - v%s" % ProjectSettings.get_setting("application/config/version")
	_create_game_over_banner()
	if test_mode: _create_test_toolbar()
	%InputLegendLabel.text += "\n" + PROGRESSION_INFO
	%SettingsButton.pressed.connect(show_settings)
	app.stop_effects()
	pause_button.pressed.connect(_toggle_pause)
	new_game_button.pressed.connect(start_new_game)
	%BackButton.pressed.connect(return_to_menu)
	game.world.rng.randomize()
	start_new_game()
	_focus_pause.call_deferred()


func _focus_pause() -> void:
	if is_inside_tree():
		pause_button.grab_focus()


func start_new_game() -> void:
	if is_instance_valid(records_panel):
		records_panel.queue_free()
		records_panel = null
	records_opened = false
	game_over_elapsed = 0.0
	ending_suspended = false
	blocked_hint_until = -1
	if not test_mode: app.observe_score(game.score.points, game.level_number, game.round_number)
	if not game.start_new_game(CONFIG.color_modes, CONFIG.progression_settings()):
		push_error("Configurazione dei round o della progressione non valida.")
		return
	if test_mode:
		var config: Dictionary = app.test_configuration.duplicate()
		game.round_index = int(config["mode"])*4+int(config["round"])
		game._begin_round()
		game.world.seed(int(config["seed"]))
		game.world.spawning_enabled = config["enemies"]
		game.world.stasis_enabled = config["enemies"]
	app.stop_effects()
	app.set_audio_paused(false)
	input_adapter.flush_require_fresh()
	view.simulation = game.simulation
	view.game = game
	_sync_input_context()
	_refresh_ui()


func _physics_process(_delta: float) -> void:
	advance_one_tick()


func advance_one_tick() -> Array[Dictionary]:
	if test_mode and app.test_configuration.get("shield",false): game.protection_ticks = 120
	var before: Dictionary = AudioCues.before_step(game)
	var previous_state: int = game.state
	var events: Array[Dictionary] = game.step(input_adapter.drain_events())
	for event: Dictionary in events:
		if event["type"] == "jump_blocked":
			blocked_hint_until = game.active_ticks+90
		elif event["type"] in ["jump_started","round_started","respawn","rescue_started"]:
			blocked_hint_until = -1
	if not test_mode: app.observe_score(game.score.points, game.level_number, game.round_number)
	for cue: String in AudioCues.resolve(before, game, events):
		app.play_effect(cue)
	_sync_input_context()
	_refresh_ui()
	if previous_state != game.state and game.state in [Game.State.GAME_OVER, Game.State.COMPLETED]:
		game_over_elapsed = 0.0
		game_over_label.show()
		records_button.grab_focus()
	return events


func _input(event: InputEvent) -> void:
	# Preserve the viewport before Esc can remove the current scene.
	var viewport: Viewport = get_viewport()
	if handle_input_event(event):
		viewport.set_input_as_handled()


func handle_input_event(event: InputEvent) -> bool:
	if is_instance_valid(records_panel):
		if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
			records_panel.request_continue()
			return true
		if event.is_action_pressed(&"toggle_fullscreen") and not event.is_echo():
			app.toggle_fullscreen()
			return true
		return false # LineEdit and GUI handle typing, correction, Tab and Enter.
	if test_mode and game.state == Game.State.GAME_OVER and event.is_action_pressed("ui_accept"):
		start_new_game()
		return true
	if game.state == Game.State.GAME_OVER and not event.is_echo() and event.is_pressed() and (event.is_action_pressed(&"ui_accept") or _is_game_key(event)):
		if not test_mode: show_records()
		return true
	if game.state == Game.State.GAME_OVER and event.is_action_pressed(&"ui_cancel"):
		return true
	if is_instance_valid(settings_panel):
		return settings_panel.handle_input(event)
	if not event.is_echo():
		if event.is_action_pressed(&"ui_cancel"):
			return_to_menu()
			return true
		if event.is_action_pressed(&"lab_pause"):
			_toggle_pause()
			return true
		if event.is_action_pressed(&"toggle_fullscreen"):
			app.toggle_fullscreen()
			return true
	var recognized: bool = input_adapter.feed_event(event)
	return recognized and game.state == Game.State.PLAYING and not game.paused


func set_game_paused(value: bool) -> void:
	game.set_paused(value)
	app.set_audio_paused(game.paused)
	_sync_input_context()
	_refresh_ui()


func _toggle_pause() -> void:
	set_game_paused(not game.paused)


func _sync_input_context() -> void:
	var suspended: bool = not game.accepts_directional_input
	if input_adapter.is_suspended != suspended:
		input_adapter.set_suspended(suspended)


func return_to_menu(skip_records: bool = false) -> void:
	if game.state == Game.State.GAME_OVER and not skip_records and not test_mode:
		show_records()
		return
	if not test_mode: app.observe_score(game.score.points, game.level_number, game.round_number)
	if not test_mode: app.flush()
	app.stop_effects()
	game.set_paused(true)
	input_adapter.set_suspended(true)
	var error: Error = get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	if error != OK:
		push_error("Impossibile aprire il menu: %s" % error_string(error))


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		ending_suspended = true
		set_game_paused(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		ending_suspended = false
		input_adapter.reconcile_focus()


func _refresh_ui() -> void:
	%HudLabel.text = "COLLAUDO\nPunti %d - non salvati" % game.score.points if test_mode else "Punti %d\nRecord %d" % [game.score.points, app.data["record"]]
	%LevelLabel.text = "Livello %d\nRound %d" % [game.level_number, game.round_number]
	%ProgressLabel.text = "Celle %d/%d · Vite %d · Prossima vita %d · Dischi %d · Stasi %.1f s" % [game.simulation.board.completed_count(), game.simulation.board.cells().size(), game.score.lives, game.score.next_extra, int(game.platforms[0]) + int(game.platforms[1]), game.world.stasis_remaining / 60.0]
	pause_button.text = "Riprendi · P" if game.paused else "Pausa · P"
	pause_button.disabled = game.state in [Game.State.GAME_OVER, Game.State.COMPLETED]
	new_game_button.disabled = game.state == Game.State.GAME_OVER or (not game.paused and game.state != Game.State.COMPLETED)
	%SettingsButton.disabled = game.state == Game.State.GAME_OVER
	%BackButton.disabled = game.state == Game.State.GAME_OVER
	game_over_banner.visible = game.state == Game.State.GAME_OVER and not records_opened
	var tips: Array[String] = ["Due terrazze · Le tracce ciano anticipano il salto.", "Tre terrazze · I tasti mantengono la direzione sullo schermo.", "Snodo ciano: entra per ribaltare. Rientra per tornare.", "Snodi reversibili · Cycle: corpo → mosaico → corpo."]
	var text: String = tips[game.round_number-1]
	if game.geometry_pending != PyramidBoard.INVALID_CELL:
		text = "RIBALTAMENTO · Attendi il raccordo delle superfici."
	match game.state:
		Game.State.DYING:
			text = ("CADUTA" if game.simulation.fallen else "CONTATTO") + " · %s fra %.1f s" % ["Game Over" if game.score.lives == 0 else "ritorno in cima", game.remaining_ticks / 60.0]
		Game.State.ROUND_END:
			text = "ROUND COMPLETATO · Bonus %d + dischi %d · %.1f s" % [game.last_bonus, game.last_platform_bonus, game.remaining_ticks / 60.0]
		Game.State.GAME_OVER:
			text = "Partita conclusa · %d punti · Classifica" % game.score.points
		Game.State.COMPLETED:
			text = "12 ROUND COMPLETATI · %d punti · Nuova partita o Menu" % game.score.points
	if game.state == Game.State.PLAYING and game.rescue_remaining > 0:
		text = "SALVATAGGIO · Ritorno in cima: %.1f s" % (game.rescue_remaining / 60.0)
	if game.state == Game.State.PLAYING and game.protection_ticks > 0:
		text = "Protezione contatti: %.1f s · Le cadute restano letali" % (game.protection_ticks / 60.0)
	if game.state == Game.State.PLAYING and game.world.stasis_remaining > 0:
		text = "STASI %.1f s · Contatti innocui, nemici fermi. Tu puoi muoverti; cadute letali." % (game.world.stasis_remaining / 60.0)
	if game.state == Game.State.PLAYING and game.geometry_pending == PyramidBoard.INVALID_CELL and game.active_ticks < blocked_hint_until:
		text = "Passaggio chiuso · Segui le tracce ciano o rientra nello snodo."
	if game.paused:
		text = "IN PAUSA · " + text
	if not app.save_message.is_empty():
		text += " · " + app.save_message
	%StateLabel.text = text
	if game.simulation.layout.round_number == 4:
		var complete: int = 0
		for cell: Vector2i in EscherLayout.CYCLE:
			if game.simulation.board.is_target(cell): complete += 1
		%ProgressLabel.text += " · Cycle %d/%d" % [complete, EscherLayout.CYCLE.size()]
	if test_mode and test_diagnostics != null:
		test_diagnostics.text = "Prova R%d · seed %d · mancanti %d · attesa %d · stasi %.1fs" % [game.round_number,app.test_configuration.get("seed", 0),game.simulation.board.remaining_cells().size(),game.geometry_wait,game.world.stasis_remaining/60.0]
	view.queue_redraw()


func show_settings() -> void:
	if game.state == Game.State.GAME_OVER:
		return
	if is_instance_valid(settings_panel):
		return
	set_game_paused(true)
	settings_panel = SettingsPanel.new()
	settings_panel.closed.connect(func() -> void:
		settings_panel = null
		if test_mode and not app.data["debug_enabled"]:
			return_to_menu.call_deferred(true)
			return
		input_adapter.flush_require_fresh()
		pause_button.grab_focus())
	add_child(settings_panel)


func _create_game_over_banner() -> void:
	game_over_banner = PanelContainer.new()
	game_over_banner.name = "GameOverBanner"
	game_over_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	game_over_banner.offset_left = -220
	game_over_banner.offset_right = 220
	game_over_banner.offset_top = -65
	game_over_banner.offset_bottom = 65
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("0b0b16")
	style.border_color = Color("ffe276")
	style.set_border_width_all(3)
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	game_over_banner.add_theme_stylebox_override("panel", style)
	view.add_child(game_over_banner)
	var box: VBoxContainer = VBoxContainer.new()
	game_over_banner.add_child(box)
	game_over_label = Label.new()
	game_over_label.text = "GAME OVER"
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_label.add_theme_font_override("font", load("res://assets/arcade/arcade_font.fnt") as Font)
	game_over_label.add_theme_font_size_override("font_size", 38)
	box.add_child(game_over_label)
	records_button = Button.new()
	records_button.text = "Classifica · Tasto di gioco o Invio"
	records_button.pressed.connect(show_records)
	box.add_child(records_button)
	game_over_banner.hide()

func _process(delta: float) -> void:
	if game.state != Game.State.GAME_OVER or records_opened or ending_suspended:
		return
	game_over_elapsed += delta
	# Gentle color pulse; no rapid flash or changes to simulation ticks.
	game_over_label.visible = fmod(game_over_elapsed, 1.0) < .5
	if game_over_elapsed >= GAME_OVER_SECONDS:
		show_records()

func show_records() -> void:
	if test_mode: return
	if game.state != Game.State.GAME_OVER or records_opened:
		return
	records_opened = true
	game_over_banner.hide()
	input_adapter.set_suspended(true)
	app.stop_effects()
	records_panel = Records.new()
	records_panel.app = app
	records_panel.points = game.score.points
	records_panel.level_number = game.level_number
	records_panel.round_number = game.round_number
	records_panel.closed.connect(func() -> void: return_to_menu(true))
	add_child(records_panel)


static func _is_game_key(event: InputEvent) -> bool:
	for action: StringName in Adapter.ACTIONS:
		if event.is_action_pressed(action): return true
	return false


func _create_test_toolbar() -> void:
	var content: VBoxContainer = get_node("Margin/Content")
	test_toolbar = HFlowContainer.new()
	content.add_child(test_toolbar)
	content.move_child(test_toolbar,0)
	for title: String in ["Ripeti prova","Scenari","Pillola verde","Sabotatore","Incrocio stasi","Incrocio sabo","Ingresso Cycle","Ultima tessera","ID / percorsi","Salva diagnosi"]:
		var button: Button = Button.new()
		button.text = title
		button.pressed.connect(_test_action.bind(title))
		test_toolbar.add_child(button)
	test_diagnostics = Label.new()
	test_diagnostics.add_theme_font_size_override("font_size",13)
	content.add_child(test_diagnostics)
	content.move_child(test_diagnostics,1)

func _test_action(title: String) -> void:
	match title:
		"Ripeti prova": start_new_game()
		"Scenari":
			app.stop_effects()
			get_tree().change_scene_to_file("res://scenes/escher_test_hub.tscn")
		"ID / percorsi": view.debug_paths = not view.debug_paths
		"Salva diagnosi":
			DirAccess.make_dir_recursive_absolute("user://collaudo")
			var file: FileAccess = FileAccess.open("user://collaudo/ultima_prova.txt",FileAccess.WRITE)
			if file != null:
				file.store_string("Q*BERTESCHE "+str(ProjectSettings.get_setting("application/config/version"))+"\n"+var_to_str(app.test_configuration)+"\n"+var_to_str(game.snapshot()))
				test_diagnostics.tooltip_text = "Diagnosi salvata in user://collaudo/ultima_prova.txt"
		"Incrocio stasi", "Incrocio sabo":
			start_new_game()
			game.world.spawning_enabled = false
			game.world.stasis_enabled = false
			game.simulation._reset_actor(Vector2i(4,1))
			var motion: Dictionary = {"from":Vector2i(3,1),"to":Vector2i(4,1),"moving":true,"start":0,"end":24,"next":99999}
			if title == "Incrocio stasi":
				game.world.stasis_available = true
				game.world.stasis_spawned = true
				game.world.stasis_cell = Vector2i(3,1)
				game.world.stasis_motion = motion
			else:
				motion.merge({"id":game.world.next_actor_id,"kind":3,"cell":Vector2i(3,1)})
				game.world.actors.append(motion)
				game.world.next_actor_id += 1
			game.step([{"type":"press","direction":1}])
			game.step([{"type":"release","direction":1}])
			_sync_input_context()
		"Ingresso Cycle":
			if game.round_number != 4: return
			game.simulation._reset_actor(EscherLayout.CYCLE_ENTRANCE)
			input_adapter.flush_require_fresh()
		"Pillola verde":
			game.world.stasis_available = true
			game.world.stasis_spawned = true
			game.world.stasis_cell = game.simulation.cell
			game.world.stasis_motion = {"moving":false,"from":game.simulation.cell,"to":game.simulation.cell,"start":game.world.tick,"end":game.world.tick,"next":game.world.tick+42}
		"Sabotatore":
			var cell: Vector2i = game.simulation.cell
			game.world.actors.append({"id":game.world.next_actor_id,"kind":3,"cell":cell,"from":cell,"to":cell,"moving":false,"start":game.world.tick,"end":game.world.tick,"next":game.world.tick+90})
			game.world.next_actor_id += 1
		"Ultima tessera":
			var last: Vector2i = PyramidBoard.INVALID_CELL
			for direction: int in range(4):
				var candidate: Vector2i = game.simulation.layout.destination(game.simulation.cell,direction)
				if candidate != game.simulation.cell and PyramidBoard.is_valid_cell(candidate):
					last = candidate
					break
			if not PyramidBoard.is_valid_cell(last): return
			for cell: Vector2i in game.simulation.board.cells():
				while not game.simulation.board.is_target(cell): game.simulation.board.apply_landing(cell)
			game.simulation.board.apply_sabotage(last)
			game.world.actors.clear()
			game.world.stasis_available = false
			game.world.stasis_motion.clear()
			game.world.spawning_enabled = false
			game.world.stasis_enabled = false
			view.debug_paths = true
	_refresh_ui()
