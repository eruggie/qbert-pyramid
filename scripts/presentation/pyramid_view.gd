class_name PyramidView
extends Control
## Original pixel presentation. Geometry and animation never change game rules.
const Palette = preload("res://scripts/presentation/arcade_palette.gd")
var escher_sheet: Texture2D
var actor_sheet: Texture2D
var coil_death_texture: Texture2D
var arcade_font: Font

const SimulationScript = preload("res://scripts/core/pyramid_simulation.gd")
const BoardScript = preload("res://scripts/core/pyramid_board.gd")

var simulation: SimulationScript
var debug_paths: bool = false
var game: PyramidGame


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	escher_sheet = load("res://assets/escher/actors.svg") as Texture2D
	actor_sheet = load("res://assets/arcade/actors.png") as Texture2D
	coil_death_texture = load("res://assets/escher/capture.svg") as Texture2D
	arcade_font = load("res://assets/arcade/arcade_font.fnt") as Font
	resized.connect(queue_redraw)


func rendered_cell_count() -> int:
	return 0 if simulation == null else simulation.board.cells().size()


func cell_to_canvas(cell: Vector2i) -> Vector2:
	var width: float = _tile_width()
	var height: float = width * 0.50
	var depth: float = width * 0.55
	var top: float = maxf(width * 0.9, (size.y - width * 5.6) * 0.5)
	return Vector2(size.x * 0.5 + (float(cell.y) - float(cell.x) * 0.5) * width, top + float(cell.x) * (height * 0.5 + depth)) + _layout_offset(cell) * width


func cell_polygon(cell: Vector2i) -> PackedVector2Array:
	var center: Vector2 = cell_to_canvas(cell)
	var half_width: float = _tile_width() * 0.5
	var half_height: float = _tile_width() * 0.25
	var shape: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in [Vector2(0,-half_height),Vector2(half_width,0),Vector2(0,half_height),Vector2(-half_width,0)]:
		shape.append(center+point.rotated(_orientation(cell)))
	return shape


func platform_canvas_position(index: int) -> Vector2:
	var anchor: Vector2i = Vector2i(3, 0) if index == 0 else Vector2i(5, 5)
	var width: float = _tile_width()
	return cell_to_canvas(anchor) + Vector2((-0.76 if index == 0 else 0.76) * width, -0.31 * width)


func rescue_platform_index() -> int:
	return 0 if simulation.jump_from == Vector2i(3, 0) else 1


func rescue_disk_position() -> Vector2:
	var elapsed: float = float(72 - game.rescue_remaining)
	var platform: Vector2 = platform_canvas_position(rescue_platform_index())
	if elapsed <= 18.0:
		return platform
	var progress: float = clampf((elapsed - 18.0) / 54.0, 0.0, 1.0)
	return platform.lerp(cell_to_canvas(Vector2i.ZERO), progress) + Vector2(0, -sin(progress * PI) * _tile_width() * 0.48)


func actor_canvas_position() -> Vector2:
	if simulation == null:
		return Vector2.ZERO
	if game != null and game.rescue_remaining > 0:
		var elapsed: float = float(72 - game.rescue_remaining)
		if elapsed <= 18.0:
			var progress: float = clampf(elapsed / 18.0, 0.0, 1.0)
			return cell_to_canvas(simulation.jump_from).lerp(platform_canvas_position(rescue_platform_index()), progress) + Vector2(0, -sin(progress * PI) * _tile_width() * 0.42)
		return rescue_disk_position()
	if simulation.is_airborne:
		var progress: float = simulation.jump_progress
		var from: Vector2 = cell_to_canvas(simulation.jump_from)
		var to: Vector2 = cell_to_canvas(simulation.jump_to)
		return from.lerp(to, progress) + Vector2(0.0, -sin(progress * PI) * _tile_width() * 0.55)
	return cell_to_canvas(simulation.cell)


func actor_shadow_position() -> Vector2:
	if game != null and game.rescue_remaining > 0:
		var elapsed: float = float(72 - game.rescue_remaining)
		if elapsed <= 18.0:
			return cell_to_canvas(simulation.jump_from).lerp(platform_canvas_position(rescue_platform_index()), clampf(elapsed / 18.0, 0.0, 1.0))
		return rescue_disk_position()
	if simulation.is_airborne:
		return cell_to_canvas(simulation.jump_from).lerp(cell_to_canvas(simulation.jump_to), simulation.jump_progress)
	return cell_to_canvas(simulation.cell)


func palette() -> Array[Color]:
	return Palette.for_round(game.round_index if game != null else 4 if simulation.board.color_mode == 1 else 0)


func _draw() -> void:
	if simulation == null or actor_sheet == null:
		return
	if game != null:
		_draw_platforms()
	for cell: Vector2i in simulation.board.cells():
		_draw_cell(cell)
	_draw_connections()
	# Paint every logical target last: architecture never masks its true state.
	for cell: Vector2i in simulation.board.cells(): _draw_target_surface(cell)
	_draw_route_guide()
	var objects: Array[Dictionary] = []
	if game != null:
		if game.world.stasis_available:
			var green_ground: Vector2 = cell_to_canvas(game.world.stasis_cell)
			var green_height: float = 0.0
			var motion: Dictionary = game.world.stasis_motion
			if motion.get("moving", false):
				var progress: float = clampf(float(game.world.tick - int(motion["start"])) / PyramidWorld.HOP, 0.0, 1.0)
				green_ground = cell_to_canvas(motion["from"]).lerp(cell_to_canvas(motion["to"]), progress)
				green_height = sin(progress * PI) * _tile_width() * .37
			objects.append({"feet": green_ground + Vector2(0, -green_height), "floor": green_ground, "kind": 6, "direction": 3, "pose": 1 if motion.get("moving", false) else 0})
		for actor: Dictionary in game.world.actors:
			var ground: Vector2 = cell_to_canvas(actor["cell"])
			var height: float = 0.0
			var pose: int = 0
			if actor["moving"]:
				var progress: float = clampf(float(game.world.tick - int(actor["start"])) / 24.0, 0.0, 1.0)
				ground = cell_to_canvas(actor["from"]).lerp(cell_to_canvas(actor["to"]), progress)
				height = sin(progress * PI) * _tile_width() * 0.37
				pose = 1 if progress < 0.8 else 2
			var kind: int = [1, 2, 3 if actor["cell"].y == 0 else 4, 5][int(actor["kind"])]
			objects.append({"feet": ground + Vector2(0, -height), "floor": ground, "kind": kind,
				"cell": actor["cell"], "direction": facing_direction(actor["from"], actor["to"]), "pose": pose})
		for falling: Dictionary in game.world.falling_actors:
			var elapsed: float = float(game.world.tick - int(falling["fall_start"])) / PyramidWorld.FALL_TICKS
			var fall_position: Vector2 = cell_to_canvas(falling["cell"]) + Vector2(0, elapsed * elapsed * _tile_width() * 1.8)
			var sprite_kind: int = 6 if falling["kind"] == PyramidWorld.STASIS_KIND else [1, 2, 3 if falling["cell"].y <= 0 else 4, 5][int(falling["kind"])]
			_draw_sprite(sprite_kind, facing_direction(falling["from"], falling["to"]), 1, fall_position, _tile_width() / 40.0, Color(1, 1, 1, 1.0 - elapsed))
		if game.world.warning_kind >= 0:
			var point: Vector2 = cell_to_canvas(game.world.warning_cell)
			var width: float = _tile_width()
			draw_rect(Rect2(point + Vector2(-width * 0.10, -width * 0.10), Vector2(width * 0.20, width * 0.04)), Color("f4df53"))
		if game.rescue_remaining > 0 and game.rescue_remaining <= 54:
			_draw_platform(rescue_disk_position())
	if shows_coil_death():
		draw_texture_rect(coil_death_texture, coil_death_rect(), false)
	elif not simulation.fallen:
		objects.append({"feet": actor_canvas_position(), "floor": actor_shadow_position(), "kind": 0, "cell": simulation.cell,
			"direction": facing_direction(simulation.jump_from, simulation.jump_to),
			"pose": 1 if simulation.is_airborne else 2 if simulation.state == &"recovering" else 0})
	elif game != null and game.state == PyramidGame.State.DYING and game.remaining_ticks > 60:
		var elapsed: float = float(90 - game.remaining_ticks)
		var falling: Vector2 = cell_to_canvas(simulation.jump_to) + Vector2(0, elapsed * _tile_width() * 0.045)
		_draw_sprite(0, facing_direction(simulation.jump_from, simulation.jump_to), 1, falling, _tile_width() / 40.0, Color(1, 1, 1, 1.0 - elapsed / 30.0))
	objects.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["floor"].y < b["floor"].y)
	for object: Dictionary in objects:
		var feet: Vector2 = object["feet"]
		var ground: Vector2 = object["floor"]
		draw_ellipse_shadow(ground, _tile_width() / 90.0)
		var tint: Color = Color.WHITE
		if object["kind"] == 0 and game != null:
			if game.state == PyramidGame.State.DYING and not simulation.fallen:
				tint = Color("ff7888") if (game.remaining_ticks / 6) % 2 == 0 else Color.WHITE
				_draw_impact(feet)
			elif game.world.stasis_remaining > 0 or game.protection_ticks > 0:
				var color: Color = Color("75f16a") if game.world.stasis_remaining > 0 else Color("ffe276")
				for dx: int in [-1, 1]:
					draw_rect(Rect2(feet + Vector2(dx * _tile_width() * 0.32, -_tile_width() * 0.32), Vector2(3, 3)), color)
		var angle: float = _orientation(object.get("cell", Vector2i(-1, -1)))
		if object["kind"] == 0 and simulation.is_airborne:
			angle = lerpf(_orientation(simulation.jump_from), _orientation(simulation.jump_to), simulation.jump_progress)
		var flat: bool = simulation.layout.is_flat(object.get("cell", Vector2i(-1, -1))) and object["kind"] == 0
		if object["kind"] == 0 and simulation.is_airborne:
			flat = simulation.layout.is_flat(simulation.jump_to) if simulation.jump_progress > 0.5 else simulation.layout.is_flat(simulation.jump_from)
		var flat_blend: float = 1.0 if flat else 0.0
		if object["kind"] == 0 and simulation.is_airborne and simulation.layout.is_flat(simulation.jump_from) != simulation.layout.is_flat(simulation.jump_to):
			flat_blend = simulation.jump_progress if simulation.layout.is_flat(simulation.jump_to) else 1.0-simulation.jump_progress
		if flat_blend < 1.0:
			draw_set_transform(feet, angle+flat_blend*PI/6.0, Vector2(1.0,1.0-flat_blend*.7))
			var body_tint: Color = tint
			body_tint.a *= 1.0-flat_blend
			_draw_sprite(object["kind"], object["direction"], 1 if game != null and game.state == PyramidGame.State.ROUND_END and object["kind"] == 0 else object["pose"], Vector2.ZERO, _tile_width() / 40.0, body_tint)
			draw_set_transform(Vector2.ZERO)
		if flat_blend > 0.0:
			var flat_tint: Color = tint
			flat_tint.a *= flat_blend
			_draw_flat_figure(feet,flat_tint)
	for cell: Vector2i in simulation.board.cells():
		_draw_target_markers(cell)
	if game != null:
		_draw_arcade_hud()
		if game.state == PyramidGame.State.ROUND_END:
			_draw_round_card()
		if game.paused: _draw_pause_card()


static func facing_direction(from: Vector2i, to: Vector2i) -> int:
	var delta: Vector2i = to - from
	if delta.x < 0:
		return 0 if delta.y < 0 else 1
	return 2 if delta.y <= 0 and delta != Vector2i.ZERO else 3


func _draw_sprite(kind: int, direction: int, pose: int, feet: Vector2, unit: float, tint: Color = Color.WHITE) -> void:
	var source: Rect2 = Rect2(Vector2((direction * 3 + pose) * 40, kind * 48), Vector2(40, 48))
	var destination: Rect2 = _actor_sprite_rect(feet, unit)
	if kind == 0 or kind == 2:
		source = Rect2(Vector2((direction * 3 + pose) * 80, (0 if kind == 0 else 96)), Vector2(80, 96))
		draw_texture_rect_region(escher_sheet, destination, source, tint)
	else:
		draw_texture_rect_region(actor_sheet, destination, source, tint)


func player_sprite_rect() -> Rect2:
	return _actor_sprite_rect(actor_canvas_position(), _tile_width() / 40.0)


func _actor_sprite_rect(feet: Vector2, unit: float) -> Rect2:
	return Rect2((feet - Vector2(20, 44) * unit).round(), Vector2(40, 48) * unit)


func _draw_cell(cell: Vector2i) -> void:
	var colors: Array[Color] = palette()
	var state: int = simulation.board.get_state(cell)
	var top_color: Color = colors[2] if simulation.board.is_target(cell) else colors[1] if state > 0 else colors[0]
	var center: Vector2 = cell_to_canvas(cell)
	var width: float = _tile_width()
	if simulation.layout.is_flat(cell):
		_draw_mosaic_tile(center, width, top_color)
	else:
		_draw_cube(center, width, colors[3].lightened(.12), colors[3], colors[4], maxf(width*.55, width*(.55-_layout_offset(cell).y)))
		var depth: float = maxf(width*.55,width*(.55-_layout_offset(cell).y))
		if simulation.layout.round_number > 0 and cell.y > 0 and cell.y < cell.x:
			_draw_vault(center,width,depth,cell)
		if simulation.layout.round_number > 0 and cell.x == 6: _draw_frieze(center,width)


func _draw_cube(center: Vector2, width: float, top: Color, left: Color, right: Color, masonry_depth: float = -1.0) -> void:
	var half: float = width * 0.25
	var depth: float = width * 0.55 if masonry_depth < 0.0 else masonry_depth
	draw_colored_polygon(PackedVector2Array([center + Vector2(-width * 0.5, 0), center + Vector2(0, half), center + Vector2(0, half + depth), center + Vector2(-width * 0.5, depth)]), left)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, half), center + Vector2(width * 0.5, 0), center + Vector2(width * 0.5, depth), center + Vector2(0, half + depth)]), right)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -half), center + Vector2(width * 0.5, 0), center + Vector2(0, half), center + Vector2(-width * 0.5, 0)]), top)

	# Batch engraving strokes by face: three draw commands instead of dozens.
	var left_lines: PackedVector2Array = PackedVector2Array()
	var right_lines: PackedVector2Array = PackedVector2Array()
	var top_lines: PackedVector2Array = PackedVector2Array()
	for index: int in range(1,12):
		var t: float = float(index)/12.0
		left_lines.append(center+Vector2(-width*.5+t*width*.5,t*half+2))
		left_lines.append(center+Vector2(-width*.5+t*width*.5,t*half+depth-2))
		right_lines.append(center+Vector2(t*width*.5,half*(1-t)+2))
		right_lines.append(center+Vector2(t*width*.5,half*(1-t)+depth-2))
	for index: int in range(1,8):
		var t: float = float(index)/8.0
		top_lines.append(center+Vector2(-width*.5*(1-t),half*t))
		top_lines.append(center+Vector2(width*.5*t,-half*(1-t)))
	draw_multiline(left_lines,left.lightened(.18),.65,true)
	draw_multiline(right_lines,right.lightened(.13),.65,true)
	draw_multiline(top_lines,top.lightened(.12),.7,true)
	draw_polyline(PackedVector2Array([center+Vector2(-width*.5,0),center+Vector2(0,-half),center+Vector2(width*.5,0),center+Vector2(0,half),center+Vector2(-width*.5,0)]),top.lightened(.35),1.0,true)


func _draw_platforms() -> void:
	for index: int in range(2):
		var preparing: bool = game.rescue_remaining > 54 and rescue_platform_index() == index
		if game.platforms[index] or preparing:
			_draw_platform(platform_canvas_position(index))


func _draw_platform(center: Vector2) -> void:
	var radius: Vector2 = Vector2(_tile_width() * 0.25, _tile_width() * 0.11)
	var colors: Array[Color] = [Color("f2e552"), Color("ed3150"), Color("1dc241"), Color("1768e5")]
	var spin: int = int(game.active_ticks / 7) % 4
	for segment: int in range(4):
		var points: PackedVector2Array = PackedVector2Array([center])
		for step: int in range(5):
			var angle: float = (float(segment) + float(step) / 4.0) * PI * 0.5
			points.append((center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y)).round())
		draw_colored_polygon(points, colors[(segment + spin) % 4])
	draw_line(center + Vector2(-radius.x * 0.7, radius.y), center + Vector2(radius.x * 0.7, radius.y), Color("867e42"), maxf(2, _tile_width() * 0.035))


func draw_ellipse_shadow(center: Vector2, actor_scale: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(12):
		var angle: float = TAU * float(index) / 12.0
		points.append((center + Vector2(cos(angle) * 12, sin(angle) * 4) * actor_scale).round())
	draw_colored_polygon(points, Color(0, 0, 0, 0.24))


func _draw_impact(feet: Vector2) -> void:
	var unit: float = _tile_width() / 32.0
	for dx: int in [-1, 1]:
		draw_line(feet + Vector2(dx * 9, -18) * unit, feet + Vector2(dx * 14, -22) * unit, Color("fff49c"), 2 * unit)


func _draw_arcade_hud() -> void:
	var colors: Array[Color] = palette()
	var x: float = maxf(42.0, size.x * 0.5 - _tile_width() * 3.9)
	var sample: Vector2 = Vector2(x, _tile_width() * 0.75)
	draw_string(arcade_font, Vector2(maxf(2, x - 45), 18), "OBIETTIVO", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ed3a5b"))
	_draw_cube(sample, _tile_width() * 0.45, colors[2], colors[3], colors[4])
	for index: int in range(game.score.lives):
		_draw_sprite(0, 3, 0, Vector2(x, _tile_width() * 1.65 + index * _tile_width() * 0.45), _tile_width() / 64.0)
	draw_string(ThemeDB.fallback_font,Vector2(maxf(2,x-45),_tile_width()*4.3),"Puntino: da completare",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c5d2cc"))
	draw_string(ThemeDB.fallback_font,Vector2(maxf(2,x-45),_tile_width()*4.55),"Oro: colore obiettivo",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("ebd19b"))
	if game.active_ticks < 60 and game.state == PyramidGame.State.PLAYING and not simulation.is_airborne:
		draw_string(arcade_font, Vector2(size.x * 0.5 - 85, 16), "LIVELLO %d  ROUND %d" % [game.level_number, game.round_number], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f3db5c"))


func shows_level_card() -> bool:
	return game != null and game.state == PyramidGame.State.ROUND_END and (game.round_index + 1) % 4 == 0


func _draw_round_card() -> void:
	# Keep the completed board visible during the round transition.
	if not shows_level_card():
		# GameScreen already displays the credited bonus below the board.
		return
	var next_index: int = game.round_index + 1
	var colors: Array[Color] = Palette.for_round(next_index)
	var center: Vector2 = size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	for offset: Vector2 in [Vector2(0, -65), Vector2(-24, -27), Vector2(24, -27), Vector2(0, 11)]:
		_draw_cube(center + offset, 48, colors[0], colors[3], colors[4])
	_draw_sprite(0, 3, 0, center + Vector2(0, -65), 1.5)
	draw_string(arcade_font, center + Vector2(-110, 83), "LIVELLO %d / ROUND %d" % [int(next_index / 4) + 1, next_index % 4 + 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("52df54"))


func _tile_width() -> float:
	return maxf(20.0, minf(160.0, minf(size.x / 9.0, size.y / 6.75)))


func shows_coil_death() -> bool:
	return game != null and game.is_coil_death()


func coil_death_rect() -> Rect2:
	# Match the regular Q*BERT's 40x48 atlas frame and exact feet anchor.
	return player_sprite_rect()


func _layout_offset(cell: Vector2i) -> Vector2:
	var result: Vector2 = simulation.layout.offset(cell)
	if game != null and game.geometry_wait > 0:
		var next: EscherLayout = _next_layout()
		result = result.lerp(next.offset(cell), _flip_progress())
	return result

func _orientation(cell: Vector2i) -> float:
	var result: float = simulation.layout.orientation(cell)
	if game != null and game.geometry_wait > 0:
		result = lerpf(result, _next_layout().orientation(cell), _flip_progress())
	return result

func _next_layout() -> EscherLayout:
	var next: EscherLayout = EscherLayout.new()
	next.round_number = simulation.layout.round_number
	next.modules = simulation.layout.modules
	next.land(game.geometry_pending)
	return next

func _flip_progress() -> float:
	var t: float = 1.0 - float(game.geometry_wait) / 18.0
	return t*t*(3.0-2.0*t)

func _draw_connections() -> void:
	if simulation.layout.round_number == 0: return
	var width: float = _tile_width()
	var vertices: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var colors: PackedColorArray = PackedColorArray()
	var tread_lines: PackedVector2Array = PackedVector2Array()
	for cell: Vector2i in simulation.board.cells():
		for direction: int in [2,3]:
			var target: Vector2i = simulation.layout.destination(cell,direction)
			if target == cell:
				var middle: Vector2 = cell_to_canvas(cell).lerp(cell_to_canvas(PyramidBoard.neighbor(cell,direction)),.5)
				draw_line(middle+Vector2(-5,-4),middle+Vector2(5,4),Color("ef9b7c"),3,true)
				draw_line(middle+Vector2(-5,4),middle+Vector2(5,-4),Color("ef9b7c"),3,true)
				continue
			if not PyramidBoard.is_valid_cell(target): continue
			if cell.y == 0 or target.y == target.x: continue
			if simulation.layout.is_flat(cell) or simulation.layout.is_flat(target): continue
			var a: Vector2 = cell_to_canvas(cell)
			var b: Vector2 = cell_to_canvas(target)
			var span: float = width*.11
			# One broad masonry flight, connected to the two actual target landings.
			for step: int in range(5):
				var t: float = .22+float(step)*.12
				var point: Vector2 = a.lerp(b,t)
				var next: Vector2 = a.lerp(b,t+.12)
				var lateral: Vector2 = Vector2(span,0)
				var base: int = vertices.size()
				vertices.append_array(PackedVector2Array([point-lateral,point+lateral,next+lateral,next-lateral]))
				for vertex: int in [0,1,2,0,2,3]: indices.append(base+vertex)
				for vertex: int in range(4): colors.append(Color("717e78"))
				tread_lines.append(point-lateral)
				tread_lines.append(point+lateral)
	if not vertices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,vertices,colors)
		draw_multiline(tread_lines,Color("e7dfc4"),2.1,true)

func _draw_flat_figure(center: Vector2, tint: Color = Color.WHITE) -> void:
	var width: float = _tile_width()
	var points: PackedVector2Array = _figure_shape(center, width*.35)
	draw_colored_polygon(points, Color("f7d881")*tint)
	points.append(points[0])
	draw_polyline(points,Color("fcf1ca"),2.0,true)

func _figure_shape(center: Vector2, scale: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in [Vector2(-.2,-.45),Vector2(-.32,-.72),Vector2(.05,-.85),Vector2(.25,-.55),Vector2(.15,-.35),Vector2(.5,-.15),Vector2(.85,-.4),Vector2(.95,-.18),Vector2(.52,.16),Vector2(.18,.06),Vector2(.3,.45),Vector2(.7,.6),Vector2(.55,.8),Vector2(.05,.58),Vector2(-.2,.25),Vector2(-.52,.65),Vector2(-.85,.55),Vector2(-.45,.05),Vector2(-.75,-.15),Vector2(-.9,-.45),Vector2(-.68,-.55),Vector2(-.48,-.25)]:
		points.append(center+point*scale)
	return points

func _draw_mosaic_tile(center: Vector2, width: float, color: Color) -> void:
	var diamond: PackedVector2Array = PackedVector2Array([center+Vector2(0,-width*.25),center+Vector2(width*.5,0),center+Vector2(0,width*.25),center+Vector2(-width*.5,0)])
	draw_colored_polygon(diamond,color)
	var ink: Color = Color("293c43") if color.get_luminance() > .55 else Color("dfddc1")
	var figure: PackedVector2Array = _figure_shape(center,width*.26)
	draw_colored_polygon(figure,ink)
	diamond.append(diamond[0])
	draw_polyline(diamond,Color("66dfe4"),2.0,true)


func _draw_module_niche(center: Vector2, width: float, top: Color, reversed: bool) -> void:
	var left: Vector2 = center+Vector2(-width*.46,width*.02)
	var right: Vector2 = center+Vector2(width*.46,width*.02)
	var inner: Vector2 = center+Vector2(0,width*.31)
	# The two interpretations share a frame and target ID, with opposite recess shading.
	var recess: Color = Color("20252e") if reversed else Color("506066")
	draw_colored_polygon(PackedVector2Array([left,center+Vector2(0,width*.24),inner+Vector2(0,width*.32),left+Vector2(0,width*.32)]),recess)
	draw_colored_polygon(PackedVector2Array([right,center+Vector2(0,width*.24),inner+Vector2(0,width*.32),right+Vector2(0,width*.32)]),recess.lightened(.12) if reversed else recess.darkened(.22))
	var floor: Vector2 = inner+Vector2(0,width*.27)
	draw_colored_polygon(PackedVector2Array([floor+Vector2(-width*.28,0),floor+Vector2(0,-width*.14),floor+Vector2(width*.28,0),floor+Vector2(0,width*.14)]),top.darkened(.15))
	for index: int in range(5):
		var y: float = float(index)*width*.06
		draw_line(left+Vector2(0,y),left+Vector2(width*.12,y+width*.06),Color("c8c6aa"),.8,true)
		draw_line(right+Vector2(0,y),right+Vector2(-width*.12,y+width*.06),Color("a5b2a4"),.8,true)
	draw_polyline(PackedVector2Array([left+Vector2(0,width*.34),left,center+Vector2(0,width*.24),right,right+Vector2(0,width*.34)]),Color("eadcbb"),2.3,true)


func _draw_vault(center: Vector2, width: float, depth: float, cell: Vector2i) -> void:
	var rows: Array[int] = simulation.layout.terrace_rows()
	if cell.x not in rows and simulation.layout.switch_index(cell) < 0: return
	for face: int in range(2):
		var arch: PackedVector2Array = PackedVector2Array()
		arch.append(_face_point(center,width,depth,face,Vector2(.16,.94)))
		for index: int in range(17):
			var angle: float = PI+PI*float(index)/16.0
			arch.append(_face_point(center,width,depth,face,Vector2(.5+.34*cos(angle),.46+.28*sin(angle))))
		arch.append(_face_point(center,width,depth,face,Vector2(.84,.94)))
		draw_colored_polygon(arch,Color("111c24") if face == 0 else Color("1d252a"))
		arch.append(arch[0])
		draw_polyline(arch,Color("cabf9e"),maxf(1.4,width*.028),true)
		var joints: PackedVector2Array = PackedVector2Array()
		for stone: int in range(7):
			var angle: float = PI+PI*float(stone)/6.0
			var a: Vector2 = Vector2(.5+.34*cos(angle),.46+.28*sin(angle))
			var b: Vector2 = Vector2(.5+.43*cos(angle),.46+.36*sin(angle))
			joints.append(_face_point(center,width,depth,face,a))
			joints.append(_face_point(center,width,depth,face,b))
		draw_multiline(joints,Color("e0d6b8"),1.0,true)
		# Recess floor is stone, never a second representation of a target colour.
		draw_line(_face_point(center,width,depth,face,Vector2(.2,.88)),_face_point(center,width,depth,face,Vector2(.8,.88)),Color("7e968e"),2.0,true)

func _face_point(center: Vector2,width: float,depth: float,face: int,point: Vector2) -> Vector2:
	return center+Vector2((-.5+.5*point.x)*width,.25*width*point.x+depth*point.y) if face == 0 else center+Vector2(.5*point.x*width,.25*width*(1-point.x)+depth*point.y)

func _draw_target_surface(cell: Vector2i) -> void:
	var colors: Array[Color] = palette()
	var state: int = simulation.board.get_state(cell)
	var complete: bool = simulation.board.is_target(cell)
	var color: Color = colors[2] if complete else colors[1] if state > 0 else colors[0]
	var center: Vector2 = cell_to_canvas(cell)
	var width: float = _tile_width()
	var shape: PackedVector2Array = cell_polygon(cell)
	if simulation.layout.is_flat(cell):
		_draw_mosaic_tile(center,width,color)
	else:
		# A solid bevel under the locally oriented landing, not a floating rotated decal.
		var drop: Vector2 = Vector2(0,width*.105)
		for edge: int in range(4):
			var next: int = (edge+1)%4
			draw_colored_polygon(PackedVector2Array([shape[edge],shape[next],shape[next]+drop,shape[edge]+drop]),Color("d0c3a0") if edge%2 == 0 else Color("465754"))
		draw_colored_polygon(shape,color)
		var hatch: PackedVector2Array = PackedVector2Array()
		for index: int in range(1,9):
			var t: float = float(index)/9.0
			hatch.append(shape[3].lerp(shape[2],t))
			hatch.append(shape[0].lerp(shape[1],t))
		draw_multiline(hatch,color.lightened(.13),.6,true)
	shape.append(shape[0])
	draw_polyline(shape,Color("f5df9e") if complete else Color("bcc5bd"),1.2,true)
	if debug_paths:
		draw_string(ThemeDB.fallback_font,center+Vector2(-width*.25,4),"%d:%d %d/%d" % [cell.x+1,cell.y+1,state,simulation.board.target_state()],HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(9,int(width*.13)),Color("ffffff"))
	var switch: int = simulation.layout.switch_index(cell)
	if switch >= 0:
		draw_arc(center,width*.18,.3,TAU-.3,20,Color("66e3ec"),2.4,true)
		draw_string(ThemeDB.fallback_font,center+Vector2(-5,4),"B" if simulation.layout.modules & (1<<switch) else "A",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("102b35"))



func _draw_target_markers(cell: Vector2i) -> void:
	var center: Vector2 = cell_to_canvas(cell)
	var width: float = _tile_width()
	var radius: float = clampf(width * 0.05, 2.8, 5.0)
	if not simulation.board.is_target(cell):
		var marker: Vector2 = center + Vector2(0, width * 0.15).rotated(_orientation(cell))
		draw_circle(marker, radius + 1.5, Color("101c25"), true, -1.0, true)
		draw_circle(marker, radius, Color("fff1c6"), true, -1.0, true)
	if not simulation.layout.is_flat(cell):
		return
	var number: int = EscherLayout.CYCLE.find(cell) + 1
	var badge: Vector2 = center + Vector2(-width * 0.29, -width * 0.055)
	var font: Font = ThemeDB.fallback_font
	var font_size: int = clampi(roundi(width * 0.18), 12, 19)
	var label: String = str(number)
	var label_width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_circle(badge, font_size * 0.6, Color("10252f"), true, -1.0, true)
	draw_arc(badge, font_size * 0.6, 0, TAU, 22, Color("71e6ed"), 1.4, true)
	draw_string(font, badge + Vector2(-label_width * 0.5, font_size * 0.33), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


func _draw_route_guide() -> void:
	if game == null: return
	var width: float = _tile_width()
	if simulation.layout.round_number == 4:
		var route_cell: Vector2i = EscherLayout.CYCLE_ENTRANCE
		for direction: int in EscherLayout.CYCLE_DIRECTIONS:
			var destination: Vector2i = simulation.layout.destination(route_cell, direction)
			if destination == route_cell or not PyramidBoard.is_valid_cell(destination):
				break
			var active: bool = simulation.cell == route_cell and game.accepts_movement and not simulation.is_airborne
			_draw_path_arrow(cell_to_canvas(route_cell), cell_to_canvas(destination), Color("ffffae") if active else Color("65e3e8"), active)
			route_cell = destination
		var side: Vector2 = Vector2(minf(size.x * 0.5 + width * 3.65, size.x - 128), width * 2.3)
		var lines: Array[String] = ["CYCLE", "Entra a sinistra ↓", "1 → 2   Destra", "2 → 3   Su", "Esci a destra ↑"]
		for index: int in range(lines.size()):
			draw_string(ThemeDB.fallback_font,side+Vector2(0,index*17),lines[index],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("8bcacc"))
	var terraces: Array[int] = simulation.layout.terrace_rows()
	for index: int in range(terraces.size()):
		var anchor: Vector2 = cell_to_canvas(Vector2i(terraces[index],1))
		draw_string(ThemeDB.fallback_font,anchor+Vector2(-width*.42,-width*.33),["I","II","III"][index],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("dbcb9d"))
	if simulation.is_airborne or game.rescue_remaining > 0: return
	var labels: Array[String] = ["Q / Sinistra","E / Su","Z / Giu","C / Destra"]
	for direction: int in range(4):
		var target: Vector2i = simulation.layout.destination(simulation.cell,direction)
		if not PyramidBoard.is_valid_cell(target) or target == simulation.cell: continue
		if not _is_cycle_guide_edge(simulation.cell, direction):
			_draw_path_arrow(cell_to_canvas(simulation.cell),cell_to_canvas(target),Color("fcdf8f"),debug_paths)
		if debug_paths:
			draw_string(ThemeDB.fallback_font,cell_to_canvas(target)+Vector2(-30,-width*.27),labels[direction],HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("fff0c4"))

func _is_cycle_guide_edge(cell: Vector2i, direction: int) -> bool:
	if simulation.layout.round_number != 4:
		return false
	if cell == EscherLayout.CYCLE_ENTRANCE:
		return direction == EscherLayout.CYCLE_DIRECTIONS[0]
	var index: int = EscherLayout.CYCLE.find(cell)
	return index >= 0 and direction == EscherLayout.CYCLE_DIRECTIONS[index + 1]


func _draw_path_arrow(a: Vector2,b: Vector2,color: Color,strong: bool) -> void:
	var start: Vector2 = a.lerp(b,.25)
	var end: Vector2 = a.lerp(b,.7)
	draw_line(start,end,Color("101c25"),4.7 if strong else 3.6,true)
	draw_line(start,end,color,2.5 if strong else 1.8,true)
	var axis: Vector2 = (b-a).normalized()
	draw_polyline(PackedVector2Array([end-axis.rotated(.6)*7,end,end-axis.rotated(-.6)*7]),color,1.8,true)

func _draw_pause_card() -> void:
	var rect: Rect2 = Rect2(Vector2(size.x*.5-150,size.y*.38),Vector2(300,70))
	draw_style_box(_pause_style(),rect)
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(65,28),"IN PAUSA",HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("f7da93"))
	draw_string(ThemeDB.fallback_font,rect.position+Vector2(36,52),"P oppure il pulsante Riprendi",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)

func _pause_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color("14232a")
	style.set_border_width_all(2)
	style.border_color = Color("e8c67b")
	return style


func _draw_frieze(center: Vector2,width: float) -> void:
	for face: int in range(2):
		var contour: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in _figure_shape(Vector2.ZERO,.26):
			contour.append(_face_point(center,width,width*.55,face,Vector2(.5+point.x,.5+point.y)))
		draw_colored_polygon(contour,Color("d2c7a3") if face == 0 else Color("7d928b"))
		contour.append(contour[0])
		draw_polyline(contour,Color("354746"),.8,true)
