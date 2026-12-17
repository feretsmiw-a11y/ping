class_name PingPlayer
extends CharacterBody3D

const WALK_SPEED := 7.2
const SPRINT_SPEED := 10.0
const JUMP_SPEED := 5.8
const GRAVITY := 18.0
const MAGAZINE_SIZE := 30

var game
var health := 100.0
var wood := 180
var ammo := MAGAZINE_SIZE
var reserve_ammo := 120
var eliminations := 0
var build_mode := false
var build_piece := 0
var _reload_left := 0.0
var _shot_cooldown := 0.0
var _mouse_sensitivity := 0.0022
var _pitch := -0.12
var _camera: Camera3D
var _pivot: Node3D


func _ready() -> void:
	_add_body_visuals(Color(0.22, 0.38, 0.34))
	_pivot = Node3D.new()
	_pivot.position = Vector3(0.0, 1.45, 0.0)
	add_child(_pivot)
	var spring := SpringArm3D.new()
	spring.name = "ThirdPersonSpringArm"
	spring.spring_length = 5.4
	spring.margin = 0.25
	spring.add_excluded_object(get_rid())
	_pivot.add_child(spring)
	_camera = Camera3D.new()
	_camera.name = "PlayerCamera"
	_camera.current = true
	spring.add_child(_camera)
	_camera.make_current()
	_pivot.rotation.x = _pitch
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _add_body_visuals(color: Color) -> void:
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.25
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = 0.9
	add_child(collider)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.42
	mesh.height = 1.8
	mesh_instance.mesh = mesh
	mesh_instance.position.y = 0.9
	mesh_instance.material_override = _make_material(color)
	add_child(mesh_instance)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24
	head_mesh.height = 0.48
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.88, 0.0)
	head.material_override = _make_material(Color(0.69, 0.53, 0.39))
	add_child(head)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if game != null:
			game.toggle_pause()
		return
	if game != null and (not game.match_started or game.match_paused):
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if build_mode:
				_try_build()
			else:
				_fire()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative)
	elif event is InputEventScreenDrag:
		_apply_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				jump()
			KEY_Q:
				toggle_build_mode()
			KEY_1:
				build_piece = 0
			KEY_2:
				build_piece = 1
			KEY_3:
				build_piece = 2
			KEY_R:
				_start_reload()


func _apply_look(relative: Vector2) -> void:
	rotate_y(-relative.x * _mouse_sensitivity)
	_pitch = clampf(_pitch - relative.y * _mouse_sensitivity, -1.0, 0.65)
	_pivot.rotation.x = _pitch


func jump() -> void:
	if is_on_floor():
		velocity.y = JUMP_SPEED


func toggle_build_mode() -> void:
	build_mode = not build_mode
	if game != null:
		game.refresh_hud()


func _physics_process(delta: float) -> void:
	if game != null and (not game.match_started or game.match_paused):
		return
	if health <= 0.0:
		return
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			var needed := MAGAZINE_SIZE - ammo
			var loaded: int = mini(needed, reserve_ammo)
			ammo += loaded
			reserve_ammo -= loaded
			if game != null:
				game.refresh_hud()
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	var move_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var input_vector := Vector3(move_vector.x, 0.0, move_vector.y)
	var direction := (global_transform.basis * input_vector).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	move_and_slide()


func fire_action() -> void:
	_fire()


func place_from_touch() -> void:
	if build_mode:
		_try_build()


func cycle_build_piece() -> void:
	build_piece = (build_piece + 1) % 3
	if game != null:
		game.refresh_hud()


func _fire() -> void:
	if _shot_cooldown > 0.0 or _reload_left > 0.0 or health <= 0.0:
		return
	if ammo <= 0:
		_start_reload()
		return
	ammo -= 1
	_shot_cooldown = 0.18
	var origin := _camera.global_position
	var target := origin + (-_camera.global_transform.basis.z * 85.0)
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		if collider != null and collider.has_method("take_damage"):
			collider.take_damage(34.0)
	if game != null:
		game.refresh_hud()


func _start_reload() -> void:
	if ammo >= MAGAZINE_SIZE or reserve_ammo <= 0 or _reload_left > 0.0:
		return
	_reload_left = 1.25
	if game != null:
		game.refresh_hud()


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if game != null:
		game.refresh_hud()
		if health <= 0.0:
			game.player_died()


func collect(kind: String, amount: int) -> void:
	match kind:
		"wood":
			wood += amount
		"ammo":
			reserve_ammo += amount
		"healing":
			health = minf(100.0, health + float(amount))
	if game != null:
		game.refresh_hud()


func get_ammo_status() -> String:
	if _reload_left > 0.0:
		return "Перезарядка…"
	return "%d / %d" % [ammo, reserve_ammo]


func _try_build() -> void:
	if game == null:
		return
	var cost: int = [30, 24, 18][build_piece]
	if wood < cost:
		return
	var forward := -global_transform.basis.z
	if game.place_build_piece(global_position, forward, build_piece):
		wood -= cost
		game.refresh_hud()
