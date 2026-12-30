class_name EscherTestHub
extends Control
## Public reproducible scenario selection. Never writes scores.
var round_picker: OptionButton
var color_picker: OptionButton
var seed_value: SpinBox
var enemies: CheckBox
var shield: CheckBox
var preview: PyramidView
var preview_game: PyramidGame = PyramidGame.new()

func _ready() -> void:
	if not get_node("/root/App").data["debug_enabled"]:
		_back.call_deferred()
		return
	var background: ColorRect = ColorRect.new()
	background.color = Color("080b10")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+edge,24)
	add_child(margin)
	var content: VBoxContainer = VBoxContainer.new()
	margin.add_child(content)
	var title: Label = Label.new()
	title.text = "COLLAUDO SCENARI · Q*BERTESCHE"
	title.add_theme_font_size_override("font_size",25)
	content.add_child(title)
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var options: VBoxContainer = VBoxContainer.new()
	options.custom_minimum_size.x = 320
	options.add_theme_constant_override("separation",12)
	body.add_child(options)
	round_picker = OptionButton.new()
	for index: int in range(4):
		var layout: EscherLayout = EscherLayout.new()
		layout.configure(index)
		round_picker.add_item("R%d · %s" % [index+1,layout.round_title().split(" · ")[0]])
	options.add_child(_label("Scenario"))
	options.add_child(round_picker)
	color_picker = OptionButton.new()
	for text: String in ["Un passaggio · livello 1","Due passaggi · livello 2","Reversibile · livello 3"]: color_picker.add_item(text)
	options.add_child(_label("Regola colori originale"))
	options.add_child(color_picker)
	seed_value = SpinBox.new()
	seed_value.min_value = 1
	seed_value.max_value = 999999
	seed_value.value = 1
	options.add_child(_label("Seed riproducibile"))
	options.add_child(seed_value)
	enemies = CheckBox.new()
	enemies.text = "Nemici e pillola verde"
	options.add_child(enemies)
	shield = CheckBox.new()
	shield.text = "Protezione contatti (cadute letali)"
	options.add_child(shield)
	var help: Label = _label("Prove senza record.\nNella partita: ripeti, cambia scenario,\nmostra ID/percorsi e riproduci raccolte.\nStessi tasti della partita normale.")
	options.add_child(help)
	preview = PyramidView.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.game = preview_game
	preview.simulation = preview_game.simulation
	body.add_child(preview)
	var footer: HBoxContainer = HBoxContainer.new()
	content.add_child(footer)
	var start: Button = Button.new()
	start.name = "StartTestButton"
	start.text = "Avvia prova selezionata"
	start.pressed.connect(start_test)
	footer.add_child(start)
	var back: Button = Button.new()
	back.text = "Torna al menu"
	back.pressed.connect(_back)
	footer.add_child(back)
	round_picker.item_selected.connect(func(_index: int) -> void: refresh_preview())
	color_picker.item_selected.connect(func(_index: int) -> void: refresh_preview())
	refresh_preview()
	start.grab_focus()

func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size",16)
	return label

func refresh_preview() -> void:
	preview_game.round_index = color_picker.selected*4+round_picker.selected
	preview_game._begin_round()
	preview_game.active_ticks = 61
	preview.queue_redraw()

func start_test() -> void:
	if not get_node("/root/App").data["debug_enabled"]:
		return
	get_node("/root/App").test_configuration = {"round":round_picker.selected,"mode":color_picker.selected,"seed":int(seed_value.value),"enemies":enemies.button_pressed,"shield":shield.button_pressed}
	get_tree().change_scene_to_file("res://scenes/game_screen.tscn")

func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()
