extends SceneTree
## Convert the original vector icon into PNG frames for a Windows ICO container.
func _initialize() -> void:
	var svg: String = FileAccess.get_file_as_string("res://assets/escher/icon.svg")
	for dimension: int in [16,32,48,64,128,256]:
		var image: Image = Image.new()
		if image.load_svg_from_string(svg,float(dimension)/256.0) != OK or image.save_png("res://.local-state/escher-icon-%d.png" % dimension) != OK:
			quit(1)
			return
	quit()
