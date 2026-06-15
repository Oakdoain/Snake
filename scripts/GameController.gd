extends Node3D

const GRID_SIZE: int = 20
const CELL_SIZE: float = 0.33
const MOVE_INTERVAL: float = 0.25
const ROTATE_TIME: float = 0.15

const NEON_COLORS := [
	{
		"name": "Neon Cyan",
		"color": Color(0.0, 1.0, 1.0)
	},
	{
		"name": "Neon Blue",
		"color": Color(0.1, 0.35, 1.0)
	},
	{
		"name": "Neon Purple",
		"color": Color(0.55, 0.2, 1.0)
	},
	{
		"name": "Neon Magenta",
		"color": Color(1.0, 0.0, 1.0)
	},
	{
		"name": "Neon Pink",
		"color": Color(1.0, 0.08, 0.45)
	},
	{
		"name": "Neon Red",
		"color": Color(1.0, 0.05, 0.05)
	},
	{
		"name": "Neon Orange",
		"color": Color(1.0, 0.35, 0.0)
	},
	{
		"name": "Neon Yellow",
		"color": Color(1.0, 0.9, 0.0)
	},
	{
		"name": "Neon Lime",
		"color": Color(0.35, 1.0, 0.0)
	},
	{
		"name": "Neon Green",
		"color": Color(0.0, 1.0, 0.35)
	}
]

var cube_root: Node3D
var snake_root: Node3D
var food_root: Node3D
var head_axis_highlight_root: Node3D
var food_axis_highlight_root: Node3D
var camera: Camera3D

var snake: Array[Vector3i] = []
var current_dir: Vector3i = Vector3i.RIGHT
var next_dir: Vector3i = Vector3i.RIGHT
var food_pos: Vector3i

var move_timer: float = 0.0
var is_dead: bool = false
var has_started: bool = false
var is_rotating: bool = false
var score: int = 0

var head_color_index: int = 8
var body_color_index: int = 0
var food_color_index: int = 6

var snake_head_material: StandardMaterial3D
var snake_body_material: StandardMaterial3D
var food_material: StandardMaterial3D
var head_axis_highlight_material: StandardMaterial3D
var food_axis_highlight_material: StandardMaterial3D
var grid_material: StandardMaterial3D
var grid_outer_material: StandardMaterial3D


func _ready() -> void:
	randomize()
	_setup_world()
	_setup_materials()
	_setup_nodes()
	_build_grid()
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

			KEY_LEFT:
				_rotate_cube(camera.global_transform.basis.y, deg_to_rad(90.0))
			KEY_RIGHT:
				_rotate_cube(camera.global_transform.basis.y, deg_to_rad(-90.0))
			KEY_UP:
				_rotate_cube(camera.global_transform.basis.x, deg_to_rad(90.0))
			KEY_DOWN:
				_rotate_cube(camera.global_transform.basis.x, deg_to_rad(-90.0))

			KEY_1:
				_cycle_head_color()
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
	environment.glow_intensity = 1.0
	environment.glow_strength = 1.25
	environment.glow_bloom = 0.18

	world_environment.environment = environment
	add_child(world_environment)

	var light := DirectionalLight3D.new()
	light.name = "DirectionalLight3D"
	light.light_energy = 0.18
	light.rotation_degrees = Vector3(-45.0, 45.0, 0.0)
	add_child(light)


func _setup_materials() -> void:
	snake_head_material = StandardMaterial3D.new()
	snake_body_material = StandardMaterial3D.new()
	food_material = StandardMaterial3D.new()
	head_axis_highlight_material = StandardMaterial3D.new()
	food_axis_highlight_material = StandardMaterial3D.new()

	_apply_neon_color_to_material(snake_head_material, head_color_index, 4.5)
	_apply_neon_color_to_material(snake_body_material, body_color_index, 3.0)
	_apply_neon_color_to_material(food_material, food_color_index, 5.0)
	_apply_head_axis_highlight_color()
	_apply_food_axis_highlight_color()

	grid_material = StandardMaterial3D.new()
	grid_material.albedo_color = Color(0.45, 0.55, 0.60, 0.075)
	grid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	grid_outer_material = StandardMaterial3D.new()
	grid_outer_material.albedo_color = Color(0.72, 0.82, 0.88, 0.28)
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

	head_axis_highlight_root = Node3D.new()
	head_axis_highlight_root.name = "HeadAxisHighlightRoot"
	cube_root.add_child(head_axis_highlight_root)

	food_axis_highlight_root = Node3D.new()
	food_axis_highlight_root.name = "FoodAxisHighlightRoot"
	cube_root.add_child(food_axis_highlight_root)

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

	_reset_snake_for_start_direction(Vector3i.RIGHT)
	_spawn_food()

	_sync_axis_highlight_visual()
	_sync_snake_visual()
	_sync_food_visual()

	print("Game Ready. Press W / A / S / D to start.")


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

	_reset_snake_for_start_direction(dir)
	_spawn_food()

	_sync_axis_highlight_visual()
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

	var new_head: Vector3i = snake[0] + current_dir

	if _is_out_of_bounds(new_head):
		_game_over()
		return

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

	_sync_axis_highlight_visual()
	_sync_snake_visual()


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


func _spawn_food() -> void:
	var empty_cells: Array[Vector3i] = []

	for x in range(GRID_SIZE):
		for y in range(GRID_SIZE):
			for z in range(GRID_SIZE):
				var pos := Vector3i(x, y, z)
				if not snake.has(pos):
					empty_cells.append(pos)

	if empty_cells.is_empty():
		_game_over()
		return

	food_pos = empty_cells[randi() % empty_cells.size()]


func _sync_axis_highlight_visual() -> void:
	for child in head_axis_highlight_root.get_children():
		child.queue_free()

	for child in food_axis_highlight_root.get_children():
		child.queue_free()

	if not snake.is_empty():
		_sync_single_axis_highlight(
			head_axis_highlight_root,
			snake[0],
			head_axis_highlight_material
		)

	_sync_single_axis_highlight(
		food_axis_highlight_root,
		food_pos,
		food_axis_highlight_material
	)


func _sync_single_axis_highlight(
	target_root: Node3D,
	center_pos: Vector3i,
	material: StandardMaterial3D
) -> void:
	var highlight_cells := {}

	for x in range(GRID_SIZE):
		highlight_cells[Vector3i(x, center_pos.y, center_pos.z)] = true

	for y in range(GRID_SIZE):
		highlight_cells[Vector3i(center_pos.x, y, center_pos.z)] = true

	for z in range(GRID_SIZE):
		highlight_cells[Vector3i(center_pos.x, center_pos.y, z)] = true

	for cell in highlight_cells.keys():
		var block := MeshInstance3D.new()
		var mesh := BoxMesh.new()

		mesh.size = Vector3.ONE * CELL_SIZE

		block.mesh = mesh
		block.material_override = material
		block.position = _grid_to_local(cell)

		target_root.add_child(block)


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
			var head_color := _get_neon_color(head_color_index)

			head_light.light_color = head_color
			head_light.light_energy = 2.0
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

	var light := OmniLight3D.new()
	var food_color := _get_neon_color(food_color_index)

	light.light_color = food_color
	light.light_energy = 3.0
	light.omni_range = 2.4
	light.position = _grid_to_local(food_pos)

	food_root.add_child(light)


func _build_grid() -> void:
	_build_inner_grid()
	_build_outer_grid()


func _build_inner_grid() -> void:
	var grid_mesh_instance := MeshInstance3D.new()
	grid_mesh_instance.name = "GridBoxInner"

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, grid_material)

	var n := GRID_SIZE

	var min_pos := -float(n) * CELL_SIZE * 0.5
	var max_pos := float(n) * CELL_SIZE * 0.5

	for x in range(n + 1):
		for y in range(n + 1):
			var px := min_pos + float(x) * CELL_SIZE
			var py := min_pos + float(y) * CELL_SIZE

			mesh.surface_add_vertex(Vector3(px, py, min_pos))
			mesh.surface_add_vertex(Vector3(px, py, max_pos))

	for x in range(n + 1):
		for z in range(n + 1):
			var px := min_pos + float(x) * CELL_SIZE
			var pz := min_pos + float(z) * CELL_SIZE

			mesh.surface_add_vertex(Vector3(px, min_pos, pz))
			mesh.surface_add_vertex(Vector3(px, max_pos, pz))

	for y in range(n + 1):
		for z in range(n + 1):
			var py := min_pos + float(y) * CELL_SIZE
			var pz := min_pos + float(z) * CELL_SIZE

			mesh.surface_add_vertex(Vector3(min_pos, py, pz))
			mesh.surface_add_vertex(Vector3(max_pos, py, pz))

	mesh.surface_end()

	grid_mesh_instance.mesh = mesh
	cube_root.add_child(grid_mesh_instance)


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


func _cycle_head_color() -> void:
	head_color_index = (head_color_index + 1) % NEON_COLORS.size()
	_apply_neon_color_to_material(snake_head_material, head_color_index, 4.5)
	_apply_head_axis_highlight_color()
	_sync_axis_highlight_visual()
	_sync_snake_visual()

	print("Snake Head Color: ", _get_neon_color_name(head_color_index))


func _cycle_body_color() -> void:
	body_color_index = (body_color_index + 1) % NEON_COLORS.size()
	_apply_neon_color_to_material(snake_body_material, body_color_index, 3.0)
	_sync_snake_visual()

	print("Snake Body Color: ", _get_neon_color_name(body_color_index))


func _cycle_food_color() -> void:
	food_color_index = (food_color_index + 1) % NEON_COLORS.size()
	_apply_neon_color_to_material(food_material, food_color_index, 5.0)
	_apply_food_axis_highlight_color()
	_sync_axis_highlight_visual()
	_sync_food_visual()

	print("Food Color: ", _get_neon_color_name(food_color_index))


func _apply_neon_color_to_material(
	material: StandardMaterial3D,
	color_index: int,
	emission_energy: float
) -> void:
	var color := _get_neon_color(color_index)

	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = emission_energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _apply_head_axis_highlight_color() -> void:
	var color := _get_neon_color(head_color_index)

	head_axis_highlight_material.albedo_color = Color(color.r, color.g, color.b, 0.16)
	head_axis_highlight_material.emission_enabled = true
	head_axis_highlight_material.emission = color
	head_axis_highlight_material.emission_energy_multiplier = 1.35
	head_axis_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	head_axis_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _apply_food_axis_highlight_color() -> void:
	var color := _get_neon_color(food_color_index)

	food_axis_highlight_material.albedo_color = Color(color.r, color.g, color.b, 0.16)
	food_axis_highlight_material.emission_enabled = true
	food_axis_highlight_material.emission = color
	food_axis_highlight_material.emission_energy_multiplier = 1.35
	food_axis_highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	food_axis_highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _get_neon_color(color_index: int) -> Color:
	var color_data: Dictionary = NEON_COLORS[color_index % NEON_COLORS.size()]
	return color_data["color"]


func _get_neon_color_name(color_index: int) -> String:
	var color_data: Dictionary = NEON_COLORS[color_index % NEON_COLORS.size()]
	return String(color_data["name"])


func _print_color_info() -> void:
	print("Color Controls:")
	print("1 = Change Snake Head Color")
	print("2 = Change Snake Body Color")
	print("3 = Change Food Color")
	print("Current Head Color: ", _get_neon_color_name(head_color_index))
	print("Current Body Color: ", _get_neon_color_name(body_color_index))
	print("Current Food Color: ", _get_neon_color_name(food_color_index))
