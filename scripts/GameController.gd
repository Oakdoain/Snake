extends Node3D

const GRID_SIZE: int = 20
const CELL_SIZE: float = 0.33
const MOVE_INTERVAL: float = 0.40
const ROTATE_TIME: float = 0.15

const Y_AXIS_LABELS := [
	"A", "B", "C", "D", "E",
	"F", "G", "H", "I", "J",
	"K", "L", "M", "N", "O",
	"P", "Q", "R", "S", "T"
]

const Z_AXIS_LABELS := [
	"a", "b", "c", "d", "e",
	"f", "g", "h", "i", "j",
	"k", "l", "m", "n", "o",
	"p", "q", "r", "s", "t"
]

const NEON_COLORS := [
	{
		"name": "Cyan",
		"color": Color(0.0, 1.0, 1.0)
	},
	{
		"name": "Blue",
		"color": Color(0.1, 0.35, 1.0)
	},
	{
		"name": "Purple",
		"color": Color(0.55, 0.2, 1.0)
	},
	{
		"name": "Magenta",
		"color": Color(1.0, 0.0, 1.0)
	},
	{
		"name": "Pink",
		"color": Color(1.0, 0.08, 0.45)
	},
	{
		"name": "Red",
		"color": Color(1.0, 0.05, 0.05)
	},
	{
		"name": "Orange",
		"color": Color(1.0, 0.35, 0.0)
	},
	{
		"name": "Yellow",
		"color": Color(1.0, 0.9, 0.0)
	},
	{
		"name": "Lime",
		"color": Color(0.35, 1.0, 0.0)
	},
	{
		"name": "Green",
		"color": Color(0.0, 1.0, 0.35)
	}
]

var cube_root: Node3D
var snake_root: Node3D
var food_root: Node3D
var head_axis_border_root: Node3D
var coordinate_label_root: Node3D
var camera: Camera3D

var snake: Array[Vector3i] = []
var current_dir: Vector3i = Vector3i.RIGHT
var next_dir: Vector3i = Vector3i.RIGHT
var surface_normal: Vector3i = Vector3i.ZERO
var food_pos: Vector3i

var move_timer: float = 0.0
var is_dead: bool = false
var has_started: bool = false
var is_rotating: bool = false
var score: int = 0

var body_color_index: int = 0
var food_color_index: int = 6

var snake_head_material: StandardMaterial3D
var snake_body_material: StandardMaterial3D
var food_material: StandardMaterial3D
var head_axis_border_material: StandardMaterial3D
var grid_outer_material: StandardMaterial3D


func _ready() -> void:
	randomize()
	_setup_world()
	_setup_materials()
	_setup_nodes()
	_build_grid()
	_build_coordinate_labels()
	_restart_game()
	_print_color_info()


func _process(delta: float) -> void:
	if is_dead:
		return

	if not has_started:
		return

	move_timer += delta

	if move_timer >= MOVE_INTERVAL:
		move_timer = 0.0
		_move_snake()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return

		match event.keycode:
			KEY_W:
				_handle_direction_input(_get_view_up_dir())
			KEY_S:
				_handle_direction_input(-_get_view_up_dir())
			KEY_A:
				_handle_direction_input(-_get_view_right_dir())
			KEY_D:
				_handle_direction_input(_get_view_right_dir())
			KEY_SPACE:
				_handle_direction_input(_get_view_toward_screen_dir())
			KEY_SHIFT:
				_handle_direction_input(_get_view_away_from_screen_dir())

			KEY_LEFT:
				_rotate_cube(camera.global_transform.basis.y, deg_to_rad(90.0))
			KEY_RIGHT:
				_rotate_cube(camera.global_transform.basis.y, deg_to_rad(-90.0))
			KEY_UP:
				_rotate_cube(camera.global_transform.basis.x, deg_to_rad(90.0))
			KEY_DOWN:
				_rotate_cube(camera.global_transform.basis.x, deg_to_rad(-90.0))

			KEY_2:
				_cycle_body_color()
			KEY_3:
				_cycle_food_color()

			KEY_R:
				_restart_game()


func _setup_world() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()

	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK

	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_strength = 1.05
	environment.glow_bloom = 0.14

	world_environment.environment = environment
	add_child(world_environment)

	var light := DirectionalLight3D.new()
	light.name = "DirectionalLight3D"
	light.light_energy = 0.16
	light.rotation_degrees = Vector3(-45.0, 45.0, 0.0)
	add_child(light)


func _setup_materials() -> void:
	snake_head_material = StandardMaterial3D.new()
	snake_body_material = StandardMaterial3D.new()
	food_material = StandardMaterial3D.new()
	head_axis_border_material = StandardMaterial3D.new()

	_apply_white_glow_to_head_material()
	_apply_plain_color_to_material(snake_body_material, body_color_index)
	_apply_plain_color_to_material(food_material, food_color_index)
	_apply_head_axis_border_material()

	grid_outer_material = StandardMaterial3D.new()
	grid_outer_material.albedo_color = Color(0.72, 0.82, 0.88, 0.24)
	grid_outer_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_outer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _setup_nodes() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"

	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 42.0
	camera.position = Vector3(0.0, 0.0, 13.5)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true

	add_child(camera)

	cube_root = Node3D.new()
	cube_root.name = "CubeRoot"
	add_child(cube_root)

	head_axis_border_root = Node3D.new()
	head_axis_border_root.name = "HeadAxisBorderRoot"
	cube_root.add_child(head_axis_border_root)

	coordinate_label_root = Node3D.new()
	coordinate_label_root.name = "CoordinateLabelRoot"
	cube_root.add_child(coordinate_label_root)

	snake_root = Node3D.new()
	snake_root.name = "SnakeRoot"
	cube_root.add_child(snake_root)

	food_root = Node3D.new()
	food_root.name = "FoodRoot"
	cube_root.add_child(food_root)


func _restart_game() -> void:
	is_dead = false
	has_started = false
	is_rotating = false
	score = 0
	move_timer = 0.0

	current_dir = Vector3i.RIGHT
	next_dir = Vector3i.RIGHT
	surface_normal = Vector3i.ZERO

	_reset_snake_for_start_direction(Vector3i.RIGHT)
	_spawn_initial_food_before_start()

	_sync_head_axis_border_visual()
	_sync_snake_visual()
	_sync_food_visual()

	print("Game Ready. Press W / A / S / D / Space / Shift to start.")


func _handle_direction_input(dir: Vector3i) -> void:
	if is_dead:
		return

	if dir == Vector3i.ZERO:
		return

	if not has_started:
		_start_game_with_direction(dir)
		return

	_try_set_direction(dir)


func _start_game_with_direction(dir: Vector3i) -> void:
	has_started = true
	move_timer = 0.0

	current_dir = dir
	next_dir = dir
	surface_normal = Vector3i.ZERO

	_reset_snake_for_start_direction(dir)

	_sync_head_axis_border_visual()
	_sync_snake_visual()
	_sync_food_visual()

	print("Game Start. Direction: ", dir)


func _reset_snake_for_start_direction(dir: Vector3i) -> void:
	var center := Vector3i(
		GRID_SIZE / 2,
		GRID_SIZE / 2,
		GRID_SIZE / 2
	)

	snake.clear()
	snake.append(center)
	snake.append(center - _mul_vec3i(dir, 1))
	snake.append(center - _mul_vec3i(dir, 2))


func _mul_vec3i(value: Vector3i, scalar: int) -> Vector3i:
	return Vector3i(
		value.x * scalar,
		value.y * scalar,
		value.z * scalar
	)


func _move_snake() -> void:
	current_dir = next_dir

	var head_pos := snake[0]
	var new_head: Vector3i = head_pos + current_dir
	var used_surface_turn := false

	if _is_out_of_bounds(new_head):
		var turn_result := _find_surface_turn_move(head_pos, current_dir)

		if not turn_result["success"]:
			_game_over()
			return

		current_dir = turn_result["dir"]
		next_dir = turn_result["dir"]
		surface_normal = turn_result["surface_normal"]
		new_head = turn_result["pos"]
		used_surface_turn = true

	if snake.has(new_head):
		_game_over()
		return

	snake.insert(0, new_head)

	if new_head == food_pos:
		score += 1
		print("Score: ", score)
		_spawn_food()
		_sync_food_visual()
	else:
		snake.pop_back()

	if not used_surface_turn:
		_update_surface_normal_after_move(new_head, current_dir)

	_sync_head_axis_border_visual()
	_sync_snake_visual()


func _find_surface_turn_move(
	head_pos: Vector3i,
	blocked_dir: Vector3i
) -> Dictionary:
	if surface_normal == Vector3i.ZERO:
		return {
			"success": false,
			"dir": Vector3i.ZERO,
			"pos": head_pos,
			"surface_normal": surface_normal
		}

	if not _is_on_surface_by_normal(head_pos, surface_normal):
		return {
			"success": false,
			"dir": Vector3i.ZERO,
			"pos": head_pos,
			"surface_normal": surface_normal
		}

	# 如果 blocked_dir 和当前贴面法线平行，
	# 说明这是在直接撞穿当前墙面，而不是沿着墙面走到边缘。
	if _dot_vec3i(blocked_dir, surface_normal) != 0:
		return {
			"success": false,
			"dir": Vector3i.ZERO,
			"pos": head_pos,
			"surface_normal": surface_normal
		}

	var new_surface_normal := blocked_dir
	var new_dir := -surface_normal
	var new_pos := head_pos + new_dir

	if _is_out_of_bounds(new_pos):
		return {
			"success": false,
			"dir": Vector3i.ZERO,
			"pos": head_pos,
			"surface_normal": surface_normal
		}

	if snake.has(new_pos):
		return {
			"success": false,
			"dir": Vector3i.ZERO,
			"pos": head_pos,
			"surface_normal": surface_normal
		}

	print("Surface Turn: surface ", surface_normal, " edge ", blocked_dir, " -> dir ", new_dir)

	return {
		"success": true,
		"dir": new_dir,
		"pos": new_pos,
		"surface_normal": new_surface_normal
	}


func _update_surface_normal_after_move(pos: Vector3i, move_dir: Vector3i) -> void:
	if surface_normal != Vector3i.ZERO:
		if _is_on_surface_by_normal(pos, surface_normal):
			return

	surface_normal = _detect_surface_normal(pos, move_dir)


func _detect_surface_normal(pos: Vector3i, move_dir: Vector3i) -> Vector3i:
	var normals: Array[Vector3i] = []

	if pos.x == 0:
		normals.append(Vector3i.LEFT)
	if pos.x == GRID_SIZE - 1:
		normals.append(Vector3i.RIGHT)

	if pos.y == 0:
		normals.append(Vector3i.DOWN)
	if pos.y == GRID_SIZE - 1:
		normals.append(Vector3i.UP)

	if pos.z == 0:
		normals.append(Vector3i.FORWARD)
	if pos.z == GRID_SIZE - 1:
		normals.append(Vector3i.BACK)

	if normals.is_empty():
		return Vector3i.ZERO

	for normal in normals:
		if normal == move_dir:
			return normal

	if surface_normal != Vector3i.ZERO:
		for normal in normals:
			if normal == surface_normal:
				return normal

	return normals[0]


func _dot_vec3i(a: Vector3i, b: Vector3i) -> int:
	return a.x * b.x + a.y * b.y + a.z * b.z


func _is_on_surface_by_normal(pos: Vector3i, normal: Vector3i) -> bool:
	if normal == Vector3i.LEFT:
		return pos.x == 0

	if normal == Vector3i.RIGHT:
		return pos.x == GRID_SIZE - 1

	if normal == Vector3i.DOWN:
		return pos.y == 0

	if normal == Vector3i.UP:
		return pos.y == GRID_SIZE - 1

	if normal == Vector3i.FORWARD:
		return pos.z == 0

	if normal == Vector3i.BACK:
		return pos.z == GRID_SIZE - 1

	return false


func _try_set_direction(dir: Vector3i) -> void:
	if is_dead:
		return

	if dir == Vector3i.ZERO:
		return

	if dir == -current_dir:
		return

	next_dir = dir


func _game_over() -> void:
	is_dead = true
	has_started = false
	print("Game Over. Final Score: ", score, "  Press R to restart.")


func _spawn_initial_food_before_start() -> void:
	var blocked_cells := {}
	var center := Vector3i(
		GRID_SIZE / 2,
		GRID_SIZE / 2,
		GRID_SIZE / 2
	)

	var possible_start_dirs: Array[Vector3i] = [
		Vector3i.RIGHT,
		Vector3i.LEFT,
		Vector3i.UP,
		Vector3i.DOWN,
		Vector3i.FORWARD,
		Vector3i.BACK
	]

	for dir in possible_start_dirs:
		blocked_cells[center] = true
		blocked_cells[center - _mul_vec3i(dir, 1)] = true
		blocked_cells[center - _mul_vec3i(dir, 2)] = true

	_spawn_food_excluding(blocked_cells)


func _spawn_food() -> void:
	var blocked_cells := {}

	for segment in snake:
		blocked_cells[segment] = true

	_spawn_food_excluding(blocked_cells)


func _spawn_food_excluding(blocked_cells: Dictionary) -> void:
	var empty_cells: Array[Vector3i] = []

	for x in range(GRID_SIZE):
		for y in range(GRID_SIZE):
			for z in range(GRID_SIZE):
				var pos := Vector3i(x, y, z)
				if not blocked_cells.has(pos):
					empty_cells.append(pos)

	if empty_cells.is_empty():
		_game_over()
		return

	food_pos = empty_cells[randi() % empty_cells.size()]


func _sync_head_axis_border_visual() -> void:
	for child in head_axis_border_root.get_children():
		child.queue_free()

	if snake.is_empty():
		return

	var head_pos := snake[0]
	var highlight_cells := {}

	for x in range(GRID_SIZE):
		highlight_cells[Vector3i(x, head_pos.y, head_pos.z)] = true

	for y in range(GRID_SIZE):
		highlight_cells[Vector3i(head_pos.x, y, head_pos.z)] = true

	for z in range(GRID_SIZE):
		highlight_cells[Vector3i(head_pos.x, head_pos.y, z)] = true

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "HeadAxisBorderLines"

	var mesh := ImmediateMesh.new()
	var line_keys := {}

	mesh.surface_begin(Mesh.PRIMITIVE_LINES, head_axis_border_material)

	for cell in highlight_cells.keys():
		_add_cell_border_to_mesh(mesh, line_keys, cell)

	mesh.surface_end()

	mesh_instance.mesh = mesh
	head_axis_border_root.add_child(mesh_instance)


func _add_cell_border_to_mesh(
	mesh: ImmediateMesh,
	line_keys: Dictionary,
	cell: Vector3i
) -> void:
	var base_min := -float(GRID_SIZE) * CELL_SIZE * 0.5

	var x0 := base_min + float(cell.x) * CELL_SIZE
	var x1 := x0 + CELL_SIZE

	var y0 := base_min + float(cell.y) * CELL_SIZE
	var y1 := y0 + CELL_SIZE

	var z0 := base_min + float(cell.z) * CELL_SIZE
	var z1 := z0 + CELL_SIZE

	var p000 := Vector3(x0, y0, z0)
	var p001 := Vector3(x0, y0, z1)
	var p010 := Vector3(x0, y1, z0)
	var p011 := Vector3(x0, y1, z1)

	var p100 := Vector3(x1, y0, z0)
	var p101 := Vector3(x1, y0, z1)
	var p110 := Vector3(x1, y1, z0)
	var p111 := Vector3(x1, y1, z1)

	_add_unique_line(mesh, line_keys, p000, p100)
	_add_unique_line(mesh, line_keys, p001, p101)
	_add_unique_line(mesh, line_keys, p010, p110)
	_add_unique_line(mesh, line_keys, p011, p111)

	_add_unique_line(mesh, line_keys, p000, p010)
	_add_unique_line(mesh, line_keys, p001, p011)
	_add_unique_line(mesh, line_keys, p100, p110)
	_add_unique_line(mesh, line_keys, p101, p111)

	_add_unique_line(mesh, line_keys, p000, p001)
	_add_unique_line(mesh, line_keys, p010, p011)
	_add_unique_line(mesh, line_keys, p100, p101)
	_add_unique_line(mesh, line_keys, p110, p111)


func _add_unique_line(
	mesh: ImmediateMesh,
	line_keys: Dictionary,
	a: Vector3,
	b: Vector3
) -> void:
	var key_a := _vector_key(a)
	var key_b := _vector_key(b)

	var key := key_a + "|" + key_b
	if key_b < key_a:
		key = key_b + "|" + key_a

	if line_keys.has(key):
		return

	line_keys[key] = true

	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)


func _vector_key(value: Vector3) -> String:
	return str(value.x) + "," + str(value.y) + "," + str(value.z)


func _sync_snake_visual() -> void:
	for child in snake_root.get_children():
		child.queue_free()

	for i in range(snake.size()):
		var segment := MeshInstance3D.new()
		var mesh := BoxMesh.new()

		mesh.size = Vector3.ONE * CELL_SIZE

		segment.mesh = mesh

		if i == 0:
			segment.material_override = snake_head_material
		else:
			segment.material_override = snake_body_material

		segment.position = _grid_to_local(snake[i])
		snake_root.add_child(segment)

		if i == 0:
			var head_light := OmniLight3D.new()

			head_light.light_color = Color.WHITE
			head_light.light_energy = 2.4
			head_light.omni_range = 2.2
			head_light.position = _grid_to_local(snake[i])

			snake_root.add_child(head_light)


func _sync_food_visual() -> void:
	for child in food_root.get_children():
		child.queue_free()

	var food := MeshInstance3D.new()
	var mesh := BoxMesh.new()

	mesh.size = Vector3.ONE * CELL_SIZE

	food.mesh = mesh
	food.material_override = food_material
	food.position = _grid_to_local(food_pos)

	food_root.add_child(food)


func _build_grid() -> void:
	_build_outer_grid()


func _build_outer_grid() -> void:
	var outer_mesh_instance := MeshInstance3D.new()
	outer_mesh_instance.name = "GridBoxOuter"

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, grid_outer_material)

	var n := GRID_SIZE

	var min_pos := -float(n) * CELL_SIZE * 0.5
	var max_pos := float(n) * CELL_SIZE * 0.5

	for y in [min_pos, max_pos]:
		for z in [min_pos, max_pos]:
			mesh.surface_add_vertex(Vector3(min_pos, y, z))
			mesh.surface_add_vertex(Vector3(max_pos, y, z))

	for x in [min_pos, max_pos]:
		for z in [min_pos, max_pos]:
			mesh.surface_add_vertex(Vector3(x, min_pos, z))
			mesh.surface_add_vertex(Vector3(x, max_pos, z))

	for x in [min_pos, max_pos]:
		for y in [min_pos, max_pos]:
			mesh.surface_add_vertex(Vector3(x, y, min_pos))
			mesh.surface_add_vertex(Vector3(x, y, max_pos))

	mesh.surface_end()

	outer_mesh_instance.mesh = mesh
	cube_root.add_child(outer_mesh_instance)


func _build_coordinate_labels() -> void:
	for child in coordinate_label_root.get_children():
		child.queue_free()

	var n := GRID_SIZE
	var min_pos := -float(n) * CELL_SIZE * 0.5

	var label_offset := CELL_SIZE * 0.42

	var x_color := Color(0.70, 0.86, 1.0, 0.92)
	var y_color := Color(0.72, 1.0, 0.58, 0.92)
	var z_color := Color(1.0, 0.72, 0.42, 0.92)
	var origin_color := Color(1.0, 1.0, 1.0, 0.92)

	_create_axis_label(
		"O",
		Vector3(
			min_pos - label_offset,
			min_pos - label_offset,
			min_pos - label_offset
		),
		origin_color
	)

	for i in range(GRID_SIZE):
		var center_pos := min_pos + (float(i) + 0.5) * CELL_SIZE

		_create_axis_label(
			str(i + 1),
			Vector3(
				center_pos,
				min_pos - label_offset,
				min_pos - label_offset
			),
			x_color
		)

		_create_axis_label(
			Y_AXIS_LABELS[i],
			Vector3(
				min_pos - label_offset,
				center_pos,
				min_pos - label_offset
			),
			y_color
		)

		_create_axis_label(
			Z_AXIS_LABELS[i],
			Vector3(
				min_pos - label_offset,
				min_pos - label_offset,
				center_pos
			),
			z_color
		)


func _create_axis_label(label_text: String, label_position: Vector3, label_color: Color) -> void:
	var label := Label3D.new()

	label.text = label_text
	label.position = label_position
	label.modulate = label_color

	label.font_size = 32
	label.pixel_size = 0.0038

	label.outline_size = 8
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	coordinate_label_root.add_child(label)


func _rotate_cube(axis: Vector3, angle: float) -> void:
	if is_rotating:
		return

	is_rotating = true

	var target_transform := cube_root.transform
	var rotation_basis := Basis(axis.normalized(), angle)
	target_transform.basis = (rotation_basis * target_transform.basis).orthonormalized()

	var tween := create_tween()
	tween.tween_property(cube_root, "transform", target_transform, ROTATE_TIME)
	tween.finished.connect(
		func() -> void:
			is_rotating = false
	)


func _get_view_right_dir() -> Vector3i:
	return _get_best_local_axis_for_screen_axis(camera.global_transform.basis.x)


func _get_view_up_dir() -> Vector3i:
	return _get_best_local_axis_for_screen_axis(camera.global_transform.basis.y)


func _get_view_toward_screen_dir() -> Vector3i:
	return _get_best_local_axis_for_screen_axis(camera.global_transform.basis.z)


func _get_view_away_from_screen_dir() -> Vector3i:
	return _get_best_local_axis_for_screen_axis(-camera.global_transform.basis.z)


func _get_best_local_axis_for_screen_axis(screen_axis: Vector3) -> Vector3i:
	var candidates: Array[Vector3i] = [
		Vector3i.RIGHT,
		Vector3i.LEFT,
		Vector3i.UP,
		Vector3i.DOWN,
		Vector3i.FORWARD,
		Vector3i.BACK
	]

	var best_axis := Vector3i.ZERO
	var best_dot := -99999.0

	for local_axis_i in candidates:
		var local_axis := Vector3(local_axis_i)
		var world_axis := cube_root.global_transform.basis * local_axis
		var dot := world_axis.normalized().dot(screen_axis.normalized())

		if dot > best_dot:
			best_dot = dot
			best_axis = local_axis_i

	return best_axis


func _is_out_of_bounds(pos: Vector3i) -> bool:
	return (
		pos.x < 0 or pos.x >= GRID_SIZE
		or pos.y < 0 or pos.y >= GRID_SIZE
		or pos.z < 0 or pos.z >= GRID_SIZE
	)


func _grid_to_local(pos: Vector3i) -> Vector3:
	var min_pos := -float(GRID_SIZE) * CELL_SIZE * 0.5

	return Vector3(
		min_pos + (float(pos.x) + 0.5) * CELL_SIZE,
		min_pos + (float(pos.y) + 0.5) * CELL_SIZE,
		min_pos + (float(pos.z) + 0.5) * CELL_SIZE
	)


func _cycle_body_color() -> void:
	body_color_index = (body_color_index + 1) % NEON_COLORS.size()
	_apply_plain_color_to_material(snake_body_material, body_color_index)
	_sync_snake_visual()

	print("Snake Body Color: ", _get_color_name(body_color_index))


func _cycle_food_color() -> void:
	food_color_index = (food_color_index + 1) % NEON_COLORS.size()
	_apply_plain_color_to_material(food_material, food_color_index)
	_sync_food_visual()

	print("Food Color: ", _get_color_name(food_color_index))


func _apply_white_glow_to_head_material() -> void:
	snake_head_material.albedo_color = Color.WHITE
	snake_head_material.emission_enabled = true
	snake_head_material.emission = Color.WHITE
	snake_head_material.emission_energy_multiplier = 4.2
	snake_head_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _apply_head_axis_border_material() -> void:
	head_axis_border_material.albedo_color = Color(1.0, 1.0, 1.0, 0.28)
	head_axis_border_material.emission_enabled = true
	head_axis_border_material.emission = Color.WHITE
	head_axis_border_material.emission_energy_multiplier = 0.65
	head_axis_border_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	head_axis_border_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _apply_plain_color_to_material(
	material: StandardMaterial3D,
	color_index: int
) -> void:
	var color := _get_color(color_index)

	material.albedo_color = color
	material.emission_enabled = false
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _get_color(color_index: int) -> Color:
	var color_data: Dictionary = NEON_COLORS[color_index % NEON_COLORS.size()]
	return color_data["color"]


func _get_color_name(color_index: int) -> String:
	var color_data: Dictionary = NEON_COLORS[color_index % NEON_COLORS.size()]
	return String(color_data["name"])


func _print_color_info() -> void:
	print("Color Controls:")
	print("2 = Change Snake Body Color")
	print("3 = Change Food Color")
	print("Snake Head Color: White Glow")
	print("Current Body Color: ", _get_color_name(body_color_index))
	print("Current Food Color: ", _get_color_name(food_color_index))
