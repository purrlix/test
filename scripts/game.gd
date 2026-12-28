extends Node3D

const FIELD_WIDTH := 36.0
const FIELD_LENGTH := 56.0
const GOAL_WIDTH := 10.5
const MATCH_SECONDS := 180.0
const GRAVITY := 24.0

var player: CharacterBody3D
var cpu: CharacterBody3D
var ball: RigidBody3D
var camera_3d: Camera3D
var player_wheels: Array = []
var cpu_wheels: Array = []
var player_paint_parts: Array = []
var player_boost := 100.0
var cpu_boost := 100.0
var score_player := 0
var score_cpu := 0
var time_left := MATCH_SECONDS
var match_started := false
var paused := false
var goal_lock := false
var jump_queued := false
var selected_paint := 0
var mat_white: StandardMaterial3D
var mat_neon_blue: StandardMaterial3D
var mat_neon_orange: StandardMaterial3D
var mat_dark: StandardMaterial3D

var ui_layer: CanvasLayer
var menu_overlay: Control
var hud_root: Control
var pause_overlay: Control
var garage_overlay: Control
var settings_overlay: Control
var game_over_overlay: Control
var score_label: Label
var timer_label: Label
var boost_bar: ProgressBar
var speed_label: Label
var game_over_label: Label
var game_over_score: Label

var paint_colors: Array[Color] = [
	Color("#ff6b32"), Color("#00d8ff"), Color("#bd69ff"),
	Color("#e8edf5"), Color("#b8f044")
]


func _ready() -> void:
	_make_materials()
	_make_environment()
	_build_arena()
	_build_goal(Vector3(0.0, 0.0, -FIELD_LENGTH * 0.5), true)
	_build_goal(Vector3(0.0, 0.0, FIELD_LENGTH * 0.5), false)
	_create_vehicles()
	_create_ball()
	_create_camera()
	_build_ui()
	_set_menu_camera()
	_update_hud()


func _process(delta: float) -> void:
	if match_started and not paused:
		time_left = maxf(0.0, time_left - delta)
		_update_hud()
		if time_left <= 0.0:
			_finish_match()
		if is_instance_valid(player) and is_instance_valid(camera_3d):
			var forward := -player.global_transform.basis.z
			var desired := player.global_position + player.global_transform.basis * Vector3(0.0, 7.0, 12.5)
			camera_3d.global_position = camera_3d.global_position.lerp(desired, 1.0 - exp(-5.0 * delta))
			camera_3d.look_at(player.global_position + forward * 7.0 + Vector3.UP, Vector3.UP)


func _physics_process(delta: float) -> void:
	if not match_started or paused or goal_lock:
		return
	_drive_player(delta)
	_drive_cpu(delta)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and match_started and not paused:
			_pause_match()
		elif event.keycode == KEY_SPACE and match_started and not paused:
			jump_queued = true


func _make_materials() -> void:
	mat_white = _make_mat(Color("#edf5f8"), 0.0, 0.58)
	mat_neon_blue = _make_mat(Color("#00bff3"), 0.25, 0.28, Color("#00bff3"), 2.3)
	mat_neon_orange = _make_mat(Color("#ff672f"), 0.25, 0.28, Color("#ff672f"), 2.3)
	mat_dark = _make_mat(Color("#071321"), 0.45, 0.46)


func _make_mat(color: Color, metallic: float = 0.0, roughness: float = 0.58, glow: Color = Color.BLACK, glow_power: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if glow_power > 0.0:
		material.emission_enabled = true
		material.emission = glow
		material.emission_energy_multiplier = glow_power
	return material


func _make_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#07101c")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a7c7de")
	environment.ambient_light_energy = 0.68
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 0.75
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54.0, -24.0, 0.0)
	sun.light_color = Color("#d5e9ff")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

	for pos in [Vector3(-16.0, 11.5, -20.0), Vector3(16.0, 11.5, -20.0), Vector3(-16.0, 11.5, 20.0), Vector3(16.0, 11.5, 20.0)]:
		var lamp := OmniLight3D.new()
		lamp.position = pos
		lamp.light_color = Color("#8bdfff")
		lamp.light_energy = 2.2
		lamp.omni_range = 34.0
		add_child(lamp)


func _build_arena() -> void:
	var floor_mat := _make_mat(Color("#081b23"), 0.12, 0.8)
	_add_static_box(self, Vector3(40.0, 0.8, 60.0), Vector3(0.0, -0.42, 0.0), floor_mat)

	for index in range(10):
		var strip := PlaneMesh.new()
		strip.size = Vector2(FIELD_WIDTH, 5.6)
		var strip_mat := _make_mat(Color("#176d46") if index % 2 == 0 else Color("#125d3d"), 0.0, 0.92)
		var strip_instance := MeshInstance3D.new()
		strip_instance.mesh = strip
		strip_instance.material_override = strip_mat
		strip_instance.position = Vector3(0.0, 0.012, -25.2 + float(index) * 5.6)
		add_child(strip_instance)

	_add_visual_box(self, Vector3(FIELD_WIDTH, 0.035, 0.16), Vector3(0.0, 0.04, 0.0), mat_white)
	_add_visual_box(self, Vector3(0.16, 0.035, FIELD_LENGTH), Vector3(-FIELD_WIDTH * 0.5, 0.04, 0.0), mat_white)
	_add_visual_box(self, Vector3(0.16, 0.035, FIELD_LENGTH), Vector3(FIELD_WIDTH * 0.5, 0.04, 0.0), mat_white)
	_add_visual_box(self, Vector3(FIELD_WIDTH, 0.035, 0.16), Vector3(0.0, 0.04, -FIELD_LENGTH * 0.5), mat_white)
	_add_visual_box(self, Vector3(FIELD_WIDTH, 0.035, 0.16), Vector3(0.0, 0.04, FIELD_LENGTH * 0.5), mat_white)
	_add_visual_box(self, Vector3(0.16, 0.035, FIELD_LENGTH), Vector3(0.0, 0.04, 0.0), mat_white)

	for index in range(64):
		var angle := TAU * float(index) / 64.0
		var point := Vector3(cos(angle) * 5.2, 0.045, sin(angle) * 5.2)
		_add_visual_box(self, Vector3(0.12, 0.025, 0.42), point, mat_white, Vector3(0.0, angle, 0.0))

	for side in [-1.0, 1.0]:
		var z: float = float(side) * 19.0
		_add_visual_box(self, Vector3(13.0, 0.035, 0.14), Vector3(-11.5, 0.04, z), mat_white)
		_add_visual_box(self, Vector3(13.0, 0.035, 0.14), Vector3(11.5, 0.04, z), mat_white)
		_add_visual_box(self, Vector3(0.14, 0.035, 9.0), Vector3(-5.0, 0.04, side * 23.5), mat_white)
		_add_visual_box(self, Vector3(0.14, 0.035, 9.0), Vector3(5.0, 0.04, side * 23.5), mat_white)

	var wall_mat := _make_mat(Color("#101f31"), 0.42, 0.35)
	var side_mat := _make_mat(Color("#142a3d"), 0.34, 0.43)
	_add_static_box(self, Vector3(1.0, 5.0, FIELD_LENGTH + 2.0), Vector3(-18.8, 2.5, 0.0), wall_mat)
	_add_static_box(self, Vector3(1.0, 5.0, FIELD_LENGTH + 2.0), Vector3(18.8, 2.5, 0.0), wall_mat)
	for end_sign in [-1.0, 1.0]:
		for x in [-13.4, 13.4]:
			_add_static_box(self, Vector3(13.0, 5.0, 1.0), Vector3(x, 2.5, end_sign * 28.8), wall_mat)
		_add_static_box(self, Vector3(11.0, 4.0, 0.55), Vector3(0.0, 2.0, end_sign * 32.0), side_mat)

	_add_visual_box(self, Vector3(0.18, 0.18, FIELD_LENGTH), Vector3(-18.2, 4.9, 0.0), mat_neon_blue)
	_add_visual_box(self, Vector3(0.18, 0.18, FIELD_LENGTH), Vector3(18.2, 4.9, 0.0), mat_neon_orange)

	var seat_mats: Array[StandardMaterial3D] = [
		_make_mat(Color("#1a3854"), 0.18, 0.55),
		_make_mat(Color("#24506c"), 0.15, 0.55),
		_make_mat(Color("#142c43"), 0.12, 0.62),
		_make_mat(Color("#1b344c"), 0.18, 0.58)
	]
	for side in [-1.0, 1.0]:
		for row in range(6):
			for seat in range(26):
				var z_pos := -24.0 + float(seat) * 1.9
				var x_pos: float = float(side) * (21.0 + float(row) * 0.88)
				var y_pos := 5.0 + float(row) * 0.58
				_add_visual_box(self, Vector3(1.72, 0.5, 0.72), Vector3(x_pos, y_pos, z_pos), seat_mats[(row + seat) % seat_mats.size()])
		for column in [-1.0, 1.0]:
			_add_visual_box(self, Vector3(0.55, 10.0, 0.55), Vector3(side * 22.0, 5.8, column * 25.5), wall_mat)

	var beam_mat := _make_mat(Color("#23394d"), 0.65, 0.38)
	for x in [-22.5, 22.5]:
		_add_visual_box(self, Vector3(0.55, 0.55, 61.0), Vector3(x, 14.4, 0.0), beam_mat)
	for z in range(-25, 30, 10):
		_add_visual_box(self, Vector3(46.0, 0.45, 0.45), Vector3(0.0, 15.8, float(z)), beam_mat)
		_add_visual_box(self, Vector3(0.32, 2.6, 0.32), Vector3(-21.5, 14.3, float(z)), mat_neon_blue)
		_add_visual_box(self, Vector3(0.32, 2.6, 0.32), Vector3(21.5, 14.3, float(z)), mat_neon_orange)


func _build_goal(center: Vector3, player_scores: bool) -> void:
	var frame_mat := mat_neon_blue if player_scores else mat_neon_orange
	var goal_z := center.z
	_add_visual_box(self, Vector3(0.34, 4.0, 0.45), Vector3(-GOAL_WIDTH * 0.5, 2.0, goal_z), frame_mat)
	_add_visual_box(self, Vector3(0.34, 4.0, 0.45), Vector3(GOAL_WIDTH * 0.5, 2.0, goal_z), frame_mat)
	_add_visual_box(self, Vector3(GOAL_WIDTH + 0.3, 0.34, 0.45), Vector3(0.0, 4.0, goal_z), frame_mat)
	var back_z := goal_z + (3.4 if goal_z < 0.0 else -3.4)
	var net_mat := _make_mat(Color("#79b9d6"), 0.05, 0.7, Color("#3a8cad"), 0.35)
	for x_index in range(13):
		var x := -GOAL_WIDTH * 0.5 + float(x_index) * GOAL_WIDTH / 12.0
		_add_visual_box(self, Vector3(0.035, 3.8, 0.035), Vector3(x, 2.0, back_z), net_mat)
	for y_index in range(9):
		var y := 0.25 + float(y_index) * 0.45
		_add_visual_box(self, Vector3(GOAL_WIDTH, 0.035, 0.035), Vector3(0.0, y, back_z), net_mat)

	var area := Area3D.new()
	area.position = Vector3(0.0, 2.0, goal_z + (1.9 if goal_z < 0.0 else -1.9))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GOAL_WIDTH - 0.1, 4.0, 4.2)
	shape.shape = box
	area.add_child(shape)
	area.body_entered.connect(_on_goal_entered.bind(player_scores))
	add_child(area)


func _create_vehicles() -> void:
	var player_data := _make_car("PLAYER", paint_colors[selected_paint], Vector3(0.0, 0.0, 12.0), 0.0)
	player = player_data["body"]
	player_wheels = player_data["front_wheels"]
	player_paint_parts = player_data["paint_parts"]
	var cpu_data := _make_car("CPU", Color("#08c8ee"), Vector3(0.0, 0.0, -12.0), PI)
	cpu = cpu_data["body"]
	cpu_wheels = cpu_data["front_wheels"]


func _make_car(car_name: String, paint: Color, spawn: Vector3, yaw: float) -> Dictionary:
	var car := CharacterBody3D.new()
	car.name = car_name
	car.position = spawn
	car.rotation.y = yaw
	car.floor_snap_length = 0.35
	car.safe_margin = 0.04
	add_child(car)

	var collision := CollisionShape3D.new()
	var collision_box := BoxShape3D.new()
	collision_box.size = Vector3(2.0, 1.0, 3.65)
	collision.shape = collision_box
	collision.position.y = 0.66
	car.add_child(collision)

	var paint_material := _make_mat(paint, 0.72, 0.24)
	var glass_material := _make_mat(Color("#102a3b"), 0.48, 0.18)
	var rubber_material := _make_mat(Color("#05080d"), 0.02, 0.92)
	var rim_material := _make_mat(Color("#b6c4d0"), 0.82, 0.22)
	var headlight_material := _make_mat(Color("#e5f8ff"), 0.1, 0.2, Color("#d8f5ff"), 4.0)
	var tail_material := _make_mat(Color("#ff2929"), 0.1, 0.25, Color("#ff1717"), 3.0)
	var paint_parts: Array = []

	paint_parts.append(_add_visual_box(car, Vector3(2.0, 0.48, 3.75), Vector3(0.0, 0.64, 0.0), paint_material))
	paint_parts.append(_add_visual_box(car, Vector3(1.86, 0.19, 1.28), Vector3(0.0, 0.91, -1.13), paint_material))
	paint_parts.append(_add_visual_box(car, Vector3(1.9, 0.2, 0.78), Vector3(0.0, 0.9, 1.35), paint_material))

	var canopy := MeshInstance3D.new()
	var canopy_mesh := SphereMesh.new()
	canopy_mesh.radius = 1.0
	canopy_mesh.height = 1.4
	canopy_mesh.radial_segments = 24
	canopy_mesh.rings = 12
	canopy.mesh = canopy_mesh
	canopy.material_override = glass_material
	canopy.position = Vector3(0.0, 1.12, 0.02)
	canopy.scale = Vector3(0.78, 0.5, 0.92)
	car.add_child(canopy)

	for side in [-1.0, 1.0]:
		_add_visual_box(car, Vector3(0.16, 0.24, 2.65), Vector3(side * 0.98, 0.48, 0.0), mat_dark)
		_add_visual_box(car, Vector3(0.47, 0.12, 0.12), Vector3(side * 0.65, 0.78, -1.88), headlight_material)
		_add_visual_box(car, Vector3(0.5, 0.12, 0.12), Vector3(side * 0.64, 0.78, 1.91), tail_material)
		_add_visual_box(car, Vector3(0.06, 0.035, 1.5), Vector3(side * 0.98, 0.81, -0.15), mat_neon_blue if car_name == "PLAYER" else mat_neon_orange)

	_add_visual_box(car, Vector3(0.16, 0.36, 0.16), Vector3(-0.68, 1.05, 1.56), mat_dark)
	_add_visual_box(car, Vector3(0.16, 0.36, 0.16), Vector3(0.68, 1.05, 1.56), mat_dark)
	paint_parts.append(_add_visual_box(car, Vector3(1.9, 0.14, 0.42), Vector3(0.0, 1.23, 1.58), paint_material))

	var front_wheels: Array = []
	for side in [-1.0, 1.0]:
		for axle in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.99, 0.47, axle * 1.18)
			car.add_child(pivot)
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.45
			wheel_mesh.bottom_radius = 0.45
			wheel_mesh.height = 0.34
			wheel_mesh.radial_segments = 24
			wheel.mesh = wheel_mesh
			wheel.material_override = rubber_material
			wheel.rotation.z = PI * 0.5
			pivot.add_child(wheel)
			var rim := MeshInstance3D.new()
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = 0.23
			rim_mesh.bottom_radius = 0.23
			rim_mesh.height = 0.36
			rim_mesh.radial_segments = 20
			rim.mesh = rim_mesh
			rim.material_override = rim_material
			rim.rotation.z = PI * 0.5
			pivot.add_child(rim)
			if axle < 0.0:
				front_wheels.append(pivot)

	return {"body": car, "front_wheels": front_wheels, "paint_parts": paint_parts}


func _create_ball() -> void:
	ball = RigidBody3D.new()
	ball.name = "MatchBall"
	ball.mass = 1.4
	ball.linear_damp = 0.38
	ball.angular_damp = 0.55
	ball.continuous_cd = true
	ball.contact_monitor = true
	ball.max_contacts_reported = 8
	ball.position = Vector3(0.0, 1.25, 0.0)
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.48
	physics_material.bounce = 0.62
	ball.physics_material_override = physics_material
	add_child(ball)

	var collision := CollisionShape3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = 1.0
	collision.shape = sphere_shape
	ball.add_child(collision)

	var sphere := MeshInstance3D.new()
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 1.0
	sphere_mesh.height = 2.0
	sphere_mesh.radial_segments = 32
	sphere_mesh.rings = 18
	sphere.mesh = sphere_mesh
	sphere.material_override = _make_mat(Color("#f5f7f8"), 0.05, 0.42)
	ball.add_child(sphere)

	var patch_material := _make_mat(Color("#14202a"), 0.12, 0.52)
	var patch_dirs: Array[Vector3] = [
		Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0),
		Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 1, 1).normalized(),
		Vector3(-1, 1, -1).normalized(), Vector3(1, -1, -1).normalized(),
		Vector3(-1, -1, 1).normalized()
	]
	for direction in patch_dirs:
		var patch := MeshInstance3D.new()
		var patch_mesh := SphereMesh.new()
		patch_mesh.radius = 0.19
		patch_mesh.height = 0.18
		patch_mesh.radial_segments = 12
		patch_mesh.rings = 6
		patch.mesh = patch_mesh
		patch.material_override = patch_material
		patch.position = direction * 0.94
		patch.scale = Vector3(1.0, 0.72, 1.0)
		ball.add_child(patch)


func _create_camera() -> void:
	camera_3d = Camera3D.new()
	camera_3d.name = "ArenaCamera"
	camera_3d.fov = 66.0
	camera_3d.near = 0.1
	camera_3d.far = 180.0
	add_child(camera_3d)
	camera_3d.current = true


func _set_menu_camera() -> void:
	if is_instance_valid(camera_3d):
		camera_3d.global_position = Vector3(15.5, 12.0, 26.0)
		camera_3d.look_at(Vector3(0.0, 3.1, 0.0), Vector3.UP)


func _drive_player(delta: float) -> void:
	var throttle := (1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0)
	var steer := (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var boosting := Input.is_key_pressed(KEY_SHIFT) and player_boost > 0.0
	if boosting:
		player_boost = maxf(0.0, player_boost - 28.0 * delta)
	else:
		player_boost = minf(100.0, player_boost + 17.0 * delta)
	_drive_car(player, throttle, steer, delta, boosting, player_wheels, jump_queued)
	jump_queued = false


func _drive_cpu(delta: float) -> void:
	var target := ball.global_position - cpu.global_position
	var flat_target := Vector3(target.x, 0.0, target.z)
	var desired_yaw := atan2(-flat_target.x, -flat_target.z)
	var angle := wrapf(desired_yaw - cpu.rotation.y, -PI, PI)
	var steer := clampf(angle * 1.65, -1.0, 1.0)
	var throttle := 1.0 if absf(angle) < 1.7 else 0.55
	var distance := flat_target.length()
	var boosting := distance > 14.0 and cpu_boost > 0.0
	if boosting:
		cpu_boost = maxf(0.0, cpu_boost - 22.0 * delta)
	else:
		cpu_boost = minf(100.0, cpu_boost + 12.0 * delta)
	_drive_car(cpu, throttle, steer, delta, boosting, cpu_wheels, false)


func _drive_car(car: CharacterBody3D, throttle: float, steer: float, delta: float, boosting: bool, wheels: Array, wants_jump: bool) -> void:
	var forward := -car.global_transform.basis.z
	var horizontal := Vector3(car.velocity.x, 0.0, car.velocity.z)
	var speed_forward := horizontal.dot(forward)
	horizontal += forward * throttle * 31.0 * delta
	if boosting:
		horizontal += forward * 42.0 * delta
	var drag := 5.0 if absf(throttle) > 0.01 else 8.5
	horizontal = horizontal.move_toward(Vector3.ZERO, drag * delta)
	var limit_speed := 30.0 if boosting else 22.5
	if horizontal.length() > limit_speed:
		horizontal = horizontal.normalized() * limit_speed
	car.velocity.x = horizontal.x
	car.velocity.z = horizontal.z

	var turn_factor := clampf(absf(speed_forward) / 5.0, 0.42, 1.2)
	var direction_sign := 1.0 if speed_forward >= 0.0 else -1.0
	car.rotation.y = wrapf(car.rotation.y - steer * 1.62 * turn_factor * direction_sign * delta, -PI, PI)
	for wheel in wheels:
		wheel.rotation.y = steer * 0.42

	if wants_jump and car.is_on_floor():
		car.velocity.y = 9.7
	if car.is_on_floor() and car.velocity.y < 0.0:
		car.velocity.y = 0.0
	else:
		car.velocity.y -= GRAVITY * delta

	car.move_and_slide()
	for index in range(car.get_slide_collision_count()):
		var collision := car.get_slide_collision(index)
		var other := collision.get_collider()
		if other == ball and other is RigidBody3D:
			var hit_direction := (-car.global_transform.basis.z).normalized()
			var impact := hit_direction * maxf(7.0, absf(speed_forward) * 0.8) + Vector3.UP * 2.2
			other.apply_central_impulse(impact)


func _on_goal_entered(body: Node3D, player_scores: bool) -> void:
	if body != ball or not match_started or goal_lock:
		return
	goal_lock = true
	if player_scores:
		score_player += 1
	else:
		score_cpu += 1
	_update_hud()
	await get_tree().create_timer(1.2).timeout
	if match_started:
		_reset_positions()
	goal_lock = false


func _reset_positions() -> void:
	player.global_position = Vector3(0.0, 0.1, 12.0)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	cpu.global_position = Vector3(0.0, 0.1, -12.0)
	cpu.rotation = Vector3(0.0, PI, 0.0)
	cpu.velocity = Vector3.ZERO
	ball.freeze = true
	ball.global_position = Vector3(0.0, 1.25, 0.0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.freeze = false
	ball.sleeping = false


func _finish_match() -> void:
	match_started = false
	ball.freeze = true
	game_over_overlay.visible = true
	if score_player > score_cpu:
		game_over_label.text = "VICTORY  //  ORANGE TEAM"
	elif score_cpu > score_player:
		game_over_label.text = "DEFEAT  //  CYAN TEAM"
	else:
		game_over_label.text = "FULL TIME  //  DRAW"
	game_over_score.text = "%d  -  %d" % [score_player, score_cpu]


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 5
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(root)

	menu_overlay = Control.new()
	menu_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu_overlay)
	_make_dim(menu_overlay, Color(0.005, 0.018, 0.035, 0.48))

	var left_panel := _make_panel(menu_overlay, Vector2(64, 84), Vector2(500, 730), Color(0.025, 0.055, 0.09, 0.94), Color("#1d4963"))
	_add_label(left_panel, "PURRLIX STUDIOS  /  ORIGINAL CAR FOOTBALL", Vector2(30, 26), Vector2(430, 26), 13, Color("#70d8f7"))
	_add_label(left_panel, "NEON STRIKE", Vector2(28, 72), Vector2(440, 82), 54, Color("#f4f8ff"))
	_add_label(left_panel, "TURBO-CHARGED 3D CAR SOCCER", Vector2(31, 152), Vector2(430, 30), 15, Color("#8ba9bf"))
	_add_visual_accent(left_panel)
	_make_button(left_panel, "PLAY  //  QUICK MATCH", Vector2(30, 258), Vector2(420, 62), Callable(self, "_start_match"), Color("#00b8e6"))
	_make_button(left_panel, "GARAGE  //  SELECT PAINT", Vector2(30, 336), Vector2(420, 56), Callable(self, "_open_garage"), Color("#18364c"))
	_make_button(left_panel, "SETTINGS", Vector2(30, 408), Vector2(420, 56), Callable(self, "_open_settings"), Color("#18364c"))
	_make_button(left_panel, "EXIT GAME", Vector2(30, 480), Vector2(420, 50), Callable(self, "_quit_game"), Color("#2a2935"))
	_add_label(left_panel, "W A S D  DRIVE     SHIFT  BOOST     SPACE  JUMP", Vector2(30, 570), Vector2(430, 28), 12, Color("#9eb7ca"))
	_add_label(left_panel, "BUILD 0.1.0  //  WINDOWS 64-BIT", Vector2(30, 622), Vector2(430, 24), 11, Color("#5d7b91"))

	var right_panel := _make_panel(menu_overlay, Vector2(1080, 118), Vector2(440, 300), Color(0.025, 0.055, 0.09, 0.88), Color("#21445b"))
	_add_label(right_panel, "ARENA  /  01", Vector2(26, 22), Vector2(380, 30), 14, Color("#00c9f4"))
	_add_label(right_panel, "NIGHT CIRCUIT", Vector2(26, 65), Vector2(380, 46), 30, Color("#f3f8ff"))
	_add_label(right_panel, "1 VS 1  //  THREE-MINUTE MATCH", Vector2(27, 122), Vector2(380, 28), 13, Color("#9fb6c9"))
	_add_label(right_panel, "ORANGE  vs  CYAN", Vector2(27, 184), Vector2(380, 32), 20, Color("#f8faff"))
	_add_label(right_panel, "AERIAL CONTROL  •  BOOST  •  BIG HITS", Vector2(27, 238), Vector2(380, 25), 11, Color("#6e98b2"))

	hud_root = Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.visible = false
	root.add_child(hud_root)
	var hud_panel := _make_panel(hud_root, Vector2(555, 22), Vector2(490, 94), Color(0.015, 0.04, 0.065, 0.9), Color("#23617e"))
	score_label = _add_label(hud_panel, "ORANGE  0       0  CYAN", Vector2(12, 7), Vector2(466, 42), 24, Color("#f4f8ff"), HORIZONTAL_ALIGNMENT_CENTER)
	timer_label = _add_label(hud_panel, "03:00  //  KICK OFF", Vector2(12, 51), Vector2(466, 25), 13, Color("#72d9f7"), HORIZONTAL_ALIGNMENT_CENTER)
	var boost_panel := _make_panel(hud_root, Vector2(1220, 790), Vector2(310, 78), Color(0.015, 0.04, 0.065, 0.88), Color("#23617e"))
	_add_label(boost_panel, "BOOST", Vector2(16, 8), Vector2(95, 22), 12, Color("#c6d9e7"))
	speed_label = _add_label(boost_panel, "0 KM/H", Vector2(185, 8), Vector2(110, 22), 12, Color("#f7fbff"), HORIZONTAL_ALIGNMENT_RIGHT)
	boost_bar = ProgressBar.new()
	boost_bar.position = Vector2(16, 37)
	boost_bar.size = Vector2(278, 20)
	boost_bar.min_value = 0
	boost_bar.max_value = 100
	boost_bar.value = 100
	boost_bar.show_percentage = false
	boost_bar.add_theme_stylebox_override("background", _progress_style(Color("#172c3b")))
	boost_bar.add_theme_stylebox_override("fill", _progress_style(Color("#00c8ee")))
	boost_panel.add_child(boost_bar)
	_add_label(hud_root, "W A S D  DRIVE     SHIFT  BOOST     SPACE  JUMP     ESC  PAUSE", Vector2(400, 850), Vector2(800, 28), 13, Color("#d5e6f1"), HORIZONTAL_ALIGNMENT_CENTER)

	garage_overlay = Control.new()
	garage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	garage_overlay.visible = false
	root.add_child(garage_overlay)
	_make_dim(garage_overlay, Color(0.005, 0.018, 0.035, 0.78))
	var garage_panel := _make_panel(garage_overlay, Vector2(520, 190), Vector2(560, 500), Color("#081a2a"), Color("#28607a"))
	_add_label(garage_panel, "GARAGE  //  PAINT SHOP", Vector2(30, 25), Vector2(500, 52), 30, Color("#f2f8ff"))
	_add_label(garage_panel, "CHOOSE YOUR TEAM FINISH", Vector2(32, 82), Vector2(490, 28), 13, Color("#8bb5ca"))
	for index in range(paint_colors.size()):
		var paint_button := Button.new()
		paint_button.position = Vector2(32 + (index % 3) * 160, 145 + floori(float(index) / 3.0) * 88.0)
		paint_button.size = Vector2(138, 62)
		paint_button.text = ["ORANGE", "CYAN", "VIOLET", "ICE", "LIME"][index]
		paint_button.add_theme_color_override("font_color", Color.WHITE)
		paint_button.add_theme_font_size_override("font_size", 14)
		paint_button.add_theme_stylebox_override("normal", _button_style(paint_colors[index].darkened(0.42), paint_colors[index]))
		paint_button.add_theme_stylebox_override("hover", _button_style(paint_colors[index].darkened(0.22), paint_colors[index]))
		paint_button.pressed.connect(_choose_paint.bind(index))
		garage_panel.add_child(paint_button)
	_make_button(garage_panel, "BACK TO MENU", Vector2(32, 390), Vector2(490, 58), Callable(self, "_close_garage"), Color("#18364c"))

	settings_overlay = Control.new()
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.visible = false
	root.add_child(settings_overlay)
	_make_dim(settings_overlay, Color(0.005, 0.018, 0.035, 0.78))
	var settings_panel := _make_panel(settings_overlay, Vector2(520, 205), Vector2(560, 460), Color("#081a2a"), Color("#28607a"))
	_add_label(settings_panel, "SETTINGS", Vector2(30, 25), Vector2(490, 52), 32, Color("#f2f8ff"))
	_add_label(settings_panel, "GRAPHICS PRESET", Vector2(32, 100), Vector2(490, 28), 14, Color("#8bb5ca"))
	_make_button(settings_panel, "PERFORMANCE  //  LOW SHADOWS", Vector2(32, 150), Vector2(490, 54), Callable(self, "_set_performance"), Color("#18364c"))
	_make_button(settings_panel, "BALANCED  //  RECOMMENDED", Vector2(32, 216), Vector2(490, 54), Callable(self, "_set_balanced"), Color("#006b89"))
	_make_button(settings_panel, "BACK TO MENU", Vector2(32, 350), Vector2(490, 54), Callable(self, "_close_settings"), Color("#18364c"))

	pause_overlay = Control.new()
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(pause_overlay)
	_make_dim(pause_overlay, Color(0.005, 0.018, 0.035, 0.82))
	var pause_panel := _make_panel(pause_overlay, Vector2(550, 235), Vector2(500, 410), Color("#081a2a"), Color("#28607a"))
	_add_label(pause_panel, "MATCH PAUSED", Vector2(28, 34), Vector2(440, 52), 34, Color("#f2f8ff"), HORIZONTAL_ALIGNMENT_CENTER)
	_make_button(pause_panel, "RESUME MATCH", Vector2(38, 142), Vector2(424, 58), Callable(self, "_resume_match"), Color("#00799a"))
	_make_button(pause_panel, "RETURN TO MAIN MENU", Vector2(38, 220), Vector2(424, 58), Callable(self, "_return_to_menu"), Color("#26394b"))

	game_over_overlay = Control.new()
	game_over_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_over_overlay.visible = false
	game_over_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(game_over_overlay)
	_make_dim(game_over_overlay, Color(0.005, 0.018, 0.035, 0.84))
	var end_panel := _make_panel(game_over_overlay, Vector2(550, 230), Vector2(500, 430), Color("#081a2a"), Color("#28607a"))
	game_over_label = _add_label(end_panel, "FULL TIME", Vector2(20, 36), Vector2(460, 56), 30, Color("#f2f8ff"), HORIZONTAL_ALIGNMENT_CENTER)
	game_over_score = _add_label(end_panel, "0  -  0", Vector2(20, 100), Vector2(460, 64), 36, Color("#f2f8ff"), HORIZONTAL_ALIGNMENT_CENTER)
	_make_button(end_panel, "PLAY AGAIN", Vector2(38, 235), Vector2(424, 58), Callable(self, "_start_match"), Color("#00799a"))
	_make_button(end_panel, "MAIN MENU", Vector2(38, 310), Vector2(424, 58), Callable(self, "_return_to_menu"), Color("#26394b"))


func _make_dim(parent: Control, color: Color) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = color
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(dim)
	return dim


func _make_panel(parent: Control, pos: Vector2, dimensions: Vector2, color: Color, border: Color) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = dimensions
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(18)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _add_label(parent: Control, text: String, pos: Vector2, dimensions: Vector2, font_size: int, color: Color, alignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = dimensions
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#03101a"))
	label.add_theme_constant_override("outline_size", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _make_button(parent: Control, text: String, pos: Vector2, dimensions: Vector2, action: Callable, fill: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.position = pos
	button.size = dimensions
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("#f4f9ff"))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(fill.darkened(0.22), fill))
	button.add_theme_stylebox_override("hover", _button_style(fill, Color("#8eeaff")))
	button.add_theme_stylebox_override("pressed", _button_style(fill.darkened(0.32), fill))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _button_style(color: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _progress_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(7)
	return style


func _add_visual_accent(parent: Control) -> void:
	var accent := ColorRect.new()
	accent.position = Vector2(31, 210)
	accent.size = Vector2(105, 4)
	accent.color = Color("#00c7ee")
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(accent)


func _open_garage() -> void:
	menu_overlay.visible = false
	garage_overlay.visible = true


func _close_garage() -> void:
	garage_overlay.visible = false
	menu_overlay.visible = true


func _choose_paint(index: int) -> void:
	selected_paint = index
	var material := _make_mat(paint_colors[index], 0.72, 0.24)
	for part in player_paint_parts:
		part.material_override = material


func _open_settings() -> void:
	menu_overlay.visible = false
	settings_overlay.visible = true


func _close_settings() -> void:
	settings_overlay.visible = false
	menu_overlay.visible = true


func _set_performance() -> void:
	var children := get_children()
	for child in children:
		if child is DirectionalLight3D:
			child.shadow_enabled = false


func _set_balanced() -> void:
	var children := get_children()
	for child in children:
		if child is DirectionalLight3D:
			child.shadow_enabled = true


func _start_match() -> void:
	get_tree().paused = false
	paused = false
	match_started = true
	score_player = 0
	score_cpu = 0
	time_left = MATCH_SECONDS
	player_boost = 100.0
	cpu_boost = 100.0
	goal_lock = false
	jump_queued = false
	menu_overlay.visible = false
	garage_overlay.visible = false
	settings_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = false
	hud_root.visible = true
	_reset_positions()
	camera_3d.global_position = player.global_position + Vector3(0.0, 8.0, 13.0)
	camera_3d.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	_update_hud()


func _pause_match() -> void:
	if not match_started:
		return
	paused = true
	get_tree().paused = true
	pause_overlay.visible = true


func _resume_match() -> void:
	get_tree().paused = false
	paused = false
	pause_overlay.visible = false


func _return_to_menu() -> void:
	get_tree().paused = false
	paused = false
	match_started = false
	goal_lock = false
	hud_root.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = false
	menu_overlay.visible = true
	_reset_positions()
	_set_menu_camera()


func _quit_game() -> void:
	get_tree().quit()


func _update_hud() -> void:
	if is_instance_valid(score_label):
		score_label.text = "ORANGE  %d       %d  CYAN" % [score_player, score_cpu]
	if is_instance_valid(timer_label):
		var total_seconds := int(ceil(time_left))
		timer_label.text = "%02d:%02d  //  %s" % [total_seconds / 60, total_seconds % 60, "LIVE MATCH" if match_started else "KICK OFF"]
	if is_instance_valid(boost_bar):
		boost_bar.value = player_boost
	if is_instance_valid(speed_label) and is_instance_valid(player):
		var speed := Vector2(player.velocity.x, player.velocity.z).length() * 3.6
		speed_label.text = "%d KM/H" % int(speed)


func _add_static_box(parent: Node3D, dimensions: Vector3, pos: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	parent.add_child(body)
	return body


func _add_visual_box(parent: Node3D, dimensions: Vector3, pos: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = dimensions
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	mesh_instance.position = pos
	mesh_instance.rotation = rotation
	parent.add_child(mesh_instance)
	return mesh_instance
