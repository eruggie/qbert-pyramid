extends SceneTree
## Authoring tool: record deterministic excursions over invariant bidirectional edges.
func _initialize() -> void:
	var result: Dictionary = {"seed": 1, "baseline": "v1.1.0", "rounds": []}
	for round_index: int in range(4):
		var layout: EscherLayout = EscherLayout.new()
		layout.configure(round_index)
		var paths: Dictionary = {Vector2i.ZERO: []}
		var queue: Array[Vector2i] = [Vector2i.ZERO]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_front()
			for direction: int in range(4):
				layout.modules = 0
				var target: Vector2i = layout.destination(cell, direction)
				if target == cell or not PyramidBoard.is_valid_cell(target) or paths.has(target): continue
				var reverse: int = -1
				for back: int in range(4):
					if layout.destination(target, back) == cell: reverse = back
				if reverse < 0: continue
				var stable: bool = true
				for bits: int in range(1 << layout.module_count()):
					layout.modules = bits
					if layout.destination(cell,direction) != target or layout.destination(target,reverse) != cell: stable = false
				if not stable: continue
				var path: Array = paths[cell].duplicate(true)
				path.append([direction,reverse])
				paths[target] = path
				queue.append(target)
		if paths.size() != 28:
			printerr("No invariant tree for round ", round_index+1, ": ",paths.size())
			quit(1)
			return
		var route: Array[int] = []
		for target: Vector2i in PyramidBoard.new().cells():
			if target == Vector2i.ZERO: continue
			var path: Array = paths[target]
			for edge: Array in path: route.append(int(edge[0]))
			path = path.duplicate()
			path.reverse()
			for edge: Array in path: route.append(int(edge[1]))
		result["rounds"].append({"round": round_index+1, "excursions": route})
	var output: FileAccess = FileAccess.open("res://tests/fixtures/escher_solutions.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(result,"\t")+"\n")
	print("Four deterministic solution routes recorded.")
	quit()
