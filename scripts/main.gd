extends Node3D

const CITY_RADIUS := 7
const STREET_GAP := 13.0
const BUILDING_COUNT := 0

var player: CharacterBody3D
var camera: Camera3D
var buildings: Array[Node3D] = []
var cars: Array[Node3D] = []
var move_touch_id := -1
var move_touch_origin := Vector2.ZERO
var move_touch_vector := Vector2.ZERO
var stomp_requested := false
var score := 0
var score_label: Label
var hint_label: Label
var joystick_dot: ColorRect
var touch_move_active := false
var stomp_cooldown := 0.0

func _ready() -> void:
	_setup_input()
	_setup_world()
	_create_city()
	_create_cars()
	_create_player()
	_create_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _setup_input() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_forward", KEY_UP)
	_bind_key("move_back", KEY_S)
	_bind_key("move_back", KEY_DOWN)
	_bind_key("move_left", KEY_A)
	_bind_key("move_left", KEY_LEFT)
	_bind_key("move_right", KEY_D)
	_bind_key("move_right", KEY_RIGHT)
	_bind_key("stomp", KEY_SPACE)

func _bind_key(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action_name, key_event)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	stomp_cooldown = maxf(0.0, stomp_cooldown - delta)
	var input_vector := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	if touch_move_active:
		input_vector = move_touch_vector
	input_vector = input_vector.limit_length(1.0)
	var camera_forward := -camera.global_basis.z
	var camera_right := camera.global_basis.x
	camera_forward.y = 0.0
	camera_right.y = 0.0
	camera_forward = camera_forward.normalized()
	camera_right = camera_right.normalized()
	var direction := (camera_right * input_vector.x + camera_forward * input_vector.y).normalized()
	var speed := 15.0 if Input.is_key_pressed(KEY_SHIFT) else 9.0
	player.velocity.x = direction.x * speed
	player.velocity.z = direction.z * speed
	if not player.is_on_floor():
		player.velocity.y -= 24.0 * delta
	else:
		player.velocity.y = -0.5
	if direction.length() > 0.08:
		var target_angle := atan2(direction.x, direction.z)
		player.rotation.y = lerp_angle(player.rotation.y, target_angle, delta * 8.0)
	player.move_and_slide()
	if Input.is_action_just_pressed("stomp") or stomp_requested:
		stomp_requested = false
		_stomp()
	_update_camera(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.48:
				move_touch_id = event.index
				move_touch_origin = event.position
				move_touch_vector = Vector2.ZERO
				touch_move_active = true
			else:
				stomp_requested = true
		elif event.index == move_touch_id:
			move_touch_id = -1
			touch_move_active = false
			move_touch_vector = Vector2.ZERO
	if event is InputEventScreenDrag and event.index == move_touch_id:
		var drag := (event.position - move_touch_origin) / 85.0
		move_touch_vector = Vector2(drag.x, -drag.y).limit_length(1.0)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.55:
			stomp_requested = true

func _setup_world() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.72)
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = environment
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260, 260)
	ground_mesh.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.19, 0.24, 0.22)
	ground_mat.roughness = 1.0
	ground_mesh.material_override = ground_mat
	ground.add_child(ground_mesh)
	var ground_shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(260, 1, 260)
	ground_shape.shape = box_shape
	ground_shape.position.y = -0.5
	ground.add_child(ground_shape)
	add_child(ground)

func _create_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var palette := [
		Color(0.48, 0.56, 0.64), Color(0.65, 0.59, 0.49),
		Color(0.39, 0.48, 0.56), Color(0.58, 0.62, 0.60),
		Color(0.52, 0.45, 0.42)
	]
	for x in range(-CITY_RADIUS, CITY_RADIUS + 1):
		for z in range(-CITY_RADIUS, CITY_RADIUS + 1):
			if abs(x) < 2 and abs(z) < 2:
				continue
			if rng.randf() < 0.12:
				continue
			var width := rng.randf_range(5.0, 8.0)
			var depth := rng.randf_range(5.0, 8.0)
			var floors := rng.randi_range(2, 8)
			var height := float(floors) * rng.randf_range(2.4, 3.0)
			var building := _make_building(Vector3(x * STREET_GAP, height * 0.5, z * STREET_GAP), Vector3(width, height, depth), palette[rng.randi_range(0, palette.size() - 1)])
			buildings.append(building)
			add_child(building)
	_create_road_markings()

func _make_building(pos: Vector3, size: Vector3, tint: Color) -> Node3D:
	var root := StaticBody3D.new()
	root.name = "DestructibleBuilding"
	root.position = pos
	root.set_meta("building_size", size)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.78
	mesh_instance.material_override = material
	root.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	root.add_child(collision)
	# Small rooftop structure gives the skyline a more varied silhouette.
	if size.y > 12.0:
		var roof := MeshInstance3D.new()
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(size.x * 0.45, 1.0, size.z * 0.45)
		roof.mesh = roof_mesh
		roof.position.y = size.y * 0.5 + 0.5
		var roof_mat := StandardMaterial3D.new()
		roof_mat.albedo_color = tint.darkened(0.22)
		roof.material_override = roof_mat
		root.add_child(roof)
	return root

func _create_cars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var colors := [Color(0.72, 0.12, 0.10), Color(0.12, 0.30, 0.72), Color(0.82, 0.72, 0.18), Color(0.24, 0.26, 0.27), Color(0.12, 0.48, 0.30)]
	for i in 36:
		var car := Node3D.new()
		car.name = "AbandonedCar"
		var x := rng.randf_range(-105.0, 105.0)
		var z := rng.randf_range(-105.0, 105.0)
		if Vector2(x, z).length() < 15.0:
			z += 22.0
		car.position = Vector3(x, 0.0, z)
		car.rotation.y = rng.randf_range(-PI, PI)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = colors[rng.randi_range(0, colors.size() - 1)]
		paint.metallic = 0.28
		paint.roughness = 0.48
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.12, 0.20, 0.24, 0.82)
		glass.metallic = 0.2
		glass.roughness = 0.18
		_add_car_box(car, Vector3(0, 0.78, 0), Vector3(4.4, 1.0, 2.0), paint)
		_add_car_box(car, Vector3(-0.25, 1.48, 0), Vector3(2.35, 0.72, 1.72), glass)
		var tire_mat := StandardMaterial3D.new()
		tire_mat.albedo_color = Color(0.035, 0.04, 0.045)
		for wx in [-1.35, 1.35]:
			for wz in [-1.02, 1.02]:
				var wheel := MeshInstance3D.new()
				var wheel_mesh := CylinderMesh.new()
				wheel_mesh.top_radius = 0.43
				wheel_mesh.bottom_radius = 0.43
				wheel_mesh.height = 0.24
				wheel.mesh = wheel_mesh
				wheel.rotation.z = PI / 2.0
				wheel.position = Vector3(wx, 0.43, wz)
				wheel.material_override = tire_mat
				car.add_child(wheel)
		cars.append(car)
		add_child(car)

func _add_car_box(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = pos
	part.material_override = material
	parent.add_child(part)

func _create_road_markings() -> void:
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.12, 0.13, 0.15)
	road_mat.roughness = 1.0
	for axis in 2:
		var road := MeshInstance3D.new()
		var road_mesh := BoxMesh.new()
		road_mesh.size = Vector3(10.0, 0.04, 260.0) if axis == 0 else Vector3(260.0, 0.04, 10.0)
		road.mesh = road_mesh
		road.position.y = 0.03
		road.material_override = road_mat
		add_child(road)

func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "GiantFurry"
	player.position = Vector3(0, 0.15, 0)
	player.floor_snap_length = 0.4
	add_child(player)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.72, 0.34, 0.16)
	fur.roughness = 0.92
	var cream := StandardMaterial3D.new()
	cream.albedo_color = Color(0.92, 0.78, 0.59)
	cream.roughness = 0.95
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.18, 0.12, 0.10)
	# Body and head
	_add_capsule(player, Vector3(0, 3.2, 0), 1.0, 3.2, fur)
	_add_sphere(player, Vector3(0, 5.35, 0), Vector3(1.05, 1.05, 0.95), fur)
	_add_sphere(player, Vector3(0, 5.02, -0.72), Vector3(0.57, 0.38, 0.55), cream)
	_add_sphere(player, Vector3(0, 5.02, -1.18), Vector3(0.20, 0.14, 0.16), dark)
	# Ears
	_add_cone(player, Vector3(-0.63, 6.25, 0.0), 0.34, 1.0, fur)
	_add_cone(player, Vector3(0.63, 6.25, 0.0), 0.34, 1.0, fur)
	# Eyes
	_add_sphere(player, Vector3(-0.38, 5.48, -0.82), Vector3(0.10, 0.12, 0.08), dark)
	_add_sphere(player, Vector3(0.38, 5.48, -0.82), Vector3(0.10, 0.12, 0.08), dark)
	# Arms, legs, paws and tail
	_add_capsule(player, Vector3(-1.22, 3.45, -0.05), 0.34, 2.2, fur, Vector3(0, 0, -0.25))
	_add_capsule(player, Vector3(1.22, 3.45, -0.05), 0.34, 2.2, fur, Vector3(0, 0, 0.25))
	_add_sphere(player, Vector3(-1.25, 2.25, -0.12), Vector3(0.42, 0.30, 0.48), cream)
	_add_sphere(player, Vector3(1.25, 2.25, -0.12), Vector3(0.42, 0.30, 0.48), cream)
	_add_capsule(player, Vector3(-0.48, 0.9, 0.0), 0.43, 1.8, fur)
	_add_capsule(player, Vector3(0.48, 0.9, 0.0), 0.43, 1.8, fur)
	_add_sphere(player, Vector3(-0.5, 0.28, -0.30), Vector3(0.55, 0.28, 0.78), cream)
	_add_sphere(player, Vector3(0.5, 0.28, -0.30), Vector3(0.55, 0.28, 0.78), cream)
	var boot_mat := StandardMaterial3D.new()
	boot_mat.albedo_color = Color(0.95, 0.68, 0.08)
	boot_mat.roughness = 0.28
	for side in [-1.0, 1.0]:
		var boot := MeshInstance3D.new()
		var boot_mesh := BoxMesh.new()
		boot_mesh.size = Vector3(1.05, 0.72, 1.65)
		boot.mesh = boot_mesh
		boot.position = Vector3(side * 0.52, 0.34, -0.48)
		boot.material_override = boot_mat
		player.add_child(boot)
		var cuff := MeshInstance3D.new()
		var cuff_mesh := CylinderMesh.new()
		cuff_mesh.top_radius = 0.48
		cuff_mesh.bottom_radius = 0.48
		cuff_mesh.height = 0.22
		cuff.mesh = cuff_mesh
		cuff.position = Vector3(side * 0.52, 0.78, -0.12)
		cuff.material_override = boot_mat
		player.add_child(cuff)
	var tail := _add_capsule(player, Vector3(0, 2.5, 1.15), 0.38, 2.4, fur, Vector3(1.0, 0, 0))
	_add_sphere(player, Vector3(0.95, 2.5, 1.15), Vector3(0.48, 0.48, 0.48), cream)
	var body_collision := CollisionShape3D.new()
	var body_shape := CapsuleShape3D.new()
	body_shape.radius = 0.85
	body_shape.height = 6.0
	body_collision.shape = body_shape
	body_collision.position.y = 3.0
	player.add_child(body_collision)
	var camera_pivot := Node3D.new()
	camera_pivot.name = "CameraPivot"
	camera_pivot.position.y = 4.4
	player.add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(0, 6.5, 15.5)
	camera.fov = 70.0
	camera.current = true
	camera_pivot.add_child(camera)
	camera.look_at_from_position(camera.global_position, player.global_position + Vector3(0, 3, 0))
	camera_pivot.set_meta("camera", camera)

func _add_sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	instance.mesh = mesh
	instance.position = pos
	instance.scale = scale_value * 2.0
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _add_capsule(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, tilt := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = tilt
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _add_cone(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.02
	mesh.bottom_radius = radius
	mesh.height = height
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = material
	parent.add_child(instance)
	return instance

func _update_camera(delta: float) -> void:
	var target := player.global_position + Vector3(0, 3.2, 0)
	var desired := player.global_position + player.global_basis * Vector3(0, 7.0, 15.0)
	camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 4.0))
	camera.look_at(target, Vector3.UP)

func _stomp() -> void:
	if stomp_cooldown > 0.0:
		return
	stomp_cooldown = 0.75
	var target_car: Node3D
	var best_car_distance := 15.0
	for car in cars:
		if not is_instance_valid(car):
			continue
		var distance := Vector2(car.global_position.x - player.global_position.x, car.global_position.z - player.global_position.z).length()
		if distance < best_car_distance:
			best_car_distance = distance
			target_car = car
	if target_car:
		_destroy_car(target_car)
		score += 250
	else:
		var target: Node3D
		var best_distance := 12.0
		for building in buildings:
			if not is_instance_valid(building):
				continue
			var distance := Vector2(building.global_position.x - player.global_position.x, building.global_position.z - player.global_position.z).length()
			if distance < best_distance:
				best_distance = distance
				target = building
		if target:
			_destroy_building(target)
			score += 100
	if is_instance_valid(score_label):
		score_label.text = "РАЗРУШЕНИЯ: %d" % score
	_spawn_stomp_ring()

func _destroy_car(car: Node3D) -> void:
	var center := car.global_position
	var crushed := MeshInstance3D.new()
	var shell := BoxMesh.new()
	shell.size = Vector3(3.8, 0.42, 1.8)
	crushed.mesh = shell
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.28, 0.30, 0.32)
	metal.metallic = 0.45
	crushed.material_override = metal
	crushed.position = center + Vector3(0, 0.28, 0)
	crushed.rotation.y = car.rotation.y
	add_child(crushed)
	var debris_mat := StandardMaterial3D.new()
	debris_mat.albedo_color = Color(0.12, 0.14, 0.16)
	for i in 7:
		var chunk := RigidBody3D.new()
		var mesh_instance := MeshInstance3D.new()
		var piece := BoxMesh.new()
		piece.size = Vector3(randf_range(0.25, 0.7), randf_range(0.15, 0.4), randf_range(0.2, 0.55))
		mesh_instance.mesh = piece
		mesh_instance.material_override = debris_mat
		chunk.add_child(mesh_instance)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = piece.size
		collision.shape = shape
		chunk.add_child(collision)
		chunk.position = center + Vector3(randf_range(-2, 2), randf_range(0.4, 1.4), randf_range(-1, 1))
		add_child(chunk)
		chunk.apply_central_impulse(Vector3(randf_range(-4, 4), randf_range(2, 6), randf_range(-4, 4)))
		get_tree().create_timer(5.0).timeout.connect(chunk.queue_free)
	cars.erase(car)
	car.queue_free()
	get_tree().create_timer(2.5).timeout.connect(crushed.queue_free)

func _destroy_building(building: Node3D) -> void:
	var size: Vector3 = building.get_meta("building_size", Vector3(6, 10, 6))
	var center := building.global_position
	var tint := Color(0.48, 0.56, 0.64)
	for child in building.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D:
			tint = child.material_override.albedo_color
			break
	buildings.erase(building)
	building.queue_free()
	var debris_material := StandardMaterial3D.new()
	debris_material.albedo_color = tint.darkened(0.12)
	for i in 8:
		var debris := RigidBody3D.new()
		debris.mass = 2.0
		var mesh_instance := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(randf_range(1.0, 2.5), randf_range(1.0, 2.8), randf_range(1.0, 2.5))
		mesh_instance.mesh = box
		mesh_instance.material_override = debris_material
		debris.add_child(mesh_instance)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size
		collision.shape = shape
		debris.add_child(collision)
		debris.position = center + Vector3(randf_range(-size.x * 0.35, size.x * 0.35), randf_range(0.5, size.y * 0.8), randf_range(-size.z * 0.35, size.z * 0.35))
		add_child(debris)
		debris.apply_central_impulse(Vector3(randf_range(-5, 5), randf_range(2, 9), randf_range(-5, 5)))
		get_tree().create_timer(8.0).timeout.connect(debris.queue_free)

func _spawn_stomp_ring() -> void:
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 2.5
	mesh.outer_radius = 2.8
	ring.mesh = mesh
	ring.position = player.global_position + Vector3(0, 0.12, 0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.72, 0.28, 0.8)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = material
	add_child(ring)
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3(5, 1, 5), 0.45)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.45)
	tween.tween_callback(ring.queue_free)

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	score_label = Label.new()
	score_label.text = "РАЗРУШЕНИЯ: 0"
	score_label.position = Vector2(24, 20)
	score_label.add_theme_font_size_override("font_size", 28)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(score_label)
	hint_label = Label.new()
	hint_label.text = "ЛЕВАЯ СТОРОНА: ДВИЖЕНИЕ     ПРАВАЯ: ТОПНУТЬ"
	hint_label.anchor_left = 0.5
	hint_label.anchor_right = 0.5
	hint_label.anchor_top = 1.0
	hint_label.anchor_bottom = 1.0
	hint_label.position = Vector2(-270, -48)
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	layer.add_child(hint_label)
	var stomp_button := Button.new()
	stomp_button.text = "ТОПНУТЬ"
	stomp_button.anchor_left = 1.0
	stomp_button.anchor_right = 1.0
	stomp_button.anchor_top = 1.0
	stomp_button.anchor_bottom = 1.0
	stomp_button.position = Vector2(-190, -150)
	stomp_button.size = Vector2(160, 90)
	stomp_button.add_theme_font_size_override("font_size", 23)
	stomp_button.pressed.connect(func(): stomp_requested = true)
	layer.add_child(stomp_button)
