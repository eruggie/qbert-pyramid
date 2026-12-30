class_name EscherLayout
extends RefCounted
## Stable target coordinates; geometry never owns or resets colour state.
const SWITCHES: Array[Vector2i] = [Vector2i(3, 1), Vector2i(4, 3)]
const CYCLE: Array[Vector2i] = [Vector2i(6, 2), Vector2i(6, 3), Vector2i(6, 4)]
const CYCLE_ENTRANCE: Vector2i = Vector2i(5, 2)
const CYCLE_DIRECTIONS: Array[int] = [PyramidBoard.Direction.SW, PyramidBoard.Direction.SE, PyramidBoard.Direction.NE, PyramidBoard.Direction.NE]
var round_number: int = 0 # 0 is the internal classic control layout.
var modules: int = 0
var revision: int = 0

func configure(index: int) -> void:
	round_number = posmod(index, 4) + 1
	modules = 0
	revision = 0

func module_count() -> int:
	return 2 if round_number == 4 else 1 if round_number == 3 else 0

func is_flat(cell: Vector2i) -> bool:
	return round_number == 4 and cell in CYCLE

func switch_index(cell: Vector2i) -> int:
	for index: int in range(module_count()):
		if cell == SWITCHES[index]:
			return index
	return -1

func land(cell: Vector2i) -> bool:
	var index: int = switch_index(cell)
	if index < 0:
		return false
	modules ^= 1 << index
	revision += 1
	return true

func blocked(cell: Vector2i, direction: int) -> bool:
	if module_count() == 0:
		return false
	for index: int in range(module_count()):
		var a: Vector2i = Vector2i(4, 1) if index == 0 else Vector2i(4, 2)
		var b: Vector2i = Vector2i(4, 2) if index == 0 else Vector2i(4, 3)
		var c: Vector2i = Vector2i(5, 2) if index == 0 else Vector2i(5, 3)
		var reversed: bool = (modules & (1 << index)) != 0
		if not reversed and ((cell == a and direction == 3) or (cell == c and direction == 0)):
			return true
		if reversed and ((cell == b and direction == 2) or (cell == c and direction == 1)):
			return true
	return false

func destination(cell: Vector2i, direction: int, monk: bool = false) -> Vector2i:
	if blocked(cell, direction):
		return cell
	var result: Vector2i = PyramidBoard.neighbor(cell, direction)
	if round_number == 4:
		if cell == CYCLE[0] and direction == 3: result = CYCLE[1]
		elif cell == CYCLE[1] and direction == 0: result = CYCLE[0]
		elif cell == CYCLE[1] and direction == 1: result = CYCLE[2]
		elif cell == CYCLE[2] and direction == 2: result = CYCLE[1]
	if monk and is_flat(result):
		return cell
	return result

func orientation(cell: Vector2i) -> float:
	if round_number == 0 or is_flat(cell): return 0.0
	if round_number >= 3 and cell == Vector2i(4,1):
		return PI/6.0 if modules & 1 else -PI/6.0
	if cell.y > 0 and cell.y < cell.x:
		if round_number == 1:
			if cell.x == 3: return -PI/6.0
			if cell.x == 5: return PI/6.0
		else:
			if cell.x == 2: return -PI/6.0
			if cell.x == 4: return PI/6.0
	if cell == Vector2i(3,1): return -PI/6.0
	return 0.0


func offset(cell: Vector2i) -> Vector2:
	if round_number == 0 or not PyramidBoard.is_valid_cell(cell): return Vector2.ZERO
	var result: Vector2 = Vector2.ZERO
	# Internal landings at separate elevations; the border remains classical.
	if cell.y > 0 and cell.y < cell.x:
		if round_number == 1 and cell.x in [3,5]: result.y = -0.34
		if round_number >= 2:
			if cell.x == 2: result.y = -0.22
			elif cell.x == 3: result.y = 0.20
			elif cell.x == 4: result.y = -0.28
			elif cell.x == 5: result.y = -0.10
	if round_number >= 3 and cell == Vector2i(4, 1):
		result.y += 0.18 if modules & 1 else -0.08
	if round_number == 4 and cell == Vector2i(5, 3):
		result.y += 0.12 if modules & 2 else -0.08
	if is_flat(cell):
		result.y = 0.06 if cell.y == 3 else -0.06
	return result

func snapshot() -> Dictionary:
	return {"round": round_number, "modules": modules, "revision": revision}


func round_title() -> String:
	return ["CLASSICO", "RELATIVITY · DUE TERRAZZE", "RELATIVITY · TRE TERRAZZE", "CONCAVO / CONVESSO", "CYCLE · CORPO E MOSAICO"][round_number]

func terrace_rows() -> Array[int]:
	var result: Array[int] = []
	if round_number == 1: result.assign([3,5])
	elif round_number >= 2: result.assign([2,4,5])
	return result
