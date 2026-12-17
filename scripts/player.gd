class_name PingPlayer
extends CharacterBody3D

const VISUALS = preload("res://scripts/character_visuals.gd")
const MOTOR_SCRIPT = preload("res://scripts/player/player_motor.gd")
const WEAPON_INVENTORY_SCRIPT = preload("res://scripts/weapons/weapon_inventory.gd")

var game
var health := 100.0
var wood := 180
var eliminations := 0
var build_mode := false
var build_piece := 0
var build_rotation := 0.0
var _mouse_sensitivity := 0.0022
var _pitch := -0.12
var _camera: Camera3D
var _pivot: Node3D
var _motor: PingPlayerMotor
var _weapons: PingWeaponInventory
var _collision: CollisionShape3D
var _visuals: Dictionary = {}
var _walk_phase := 0.0


func _ready() -> void:
	_add_collision()
	_motor = MOTOR_SCRIPT.new()
	_motor.configure(self, _collision)
	add_child(_motor)
	_weapons = WEAPON_INVENTORY_SCRIPT.new()
	_weapons.configure(self)
	add_child(_weapons)
	_visuals = VISUALS.build(
		self,
		{
			"skin": Color(0.62, 0.43, 0.31),
			"coat": Color(0.16, 0.3, 0.27),
			"armor": Color(0.2, 0.26, 0.23),
			"accent": Color(0.78, 0.46, 0.16),
			"metal": Color(0.46, 0.53, 0.48),
			"cloth": Color(0.12, 0.15, 0.13),
			"headgear": 0
		},
		true
	)
	_weapons.refresh_weapon_visual()
	_pivot = Node3D.new()
	_pivot.name = "CameraPivot"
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


func _add_collision() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.25
	_collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	_collision.shape = capsule
	_collision.position.y = 0.9
	add_child(_collision)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if game != null:
			game.toggle_pause()
		return
	if game != null and not game.call("is_match_active"):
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
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if build_mode:
				rotate_build_piece(-1)
			else:
				_weapons.cycle_slot(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if build_mode:
				rotate_build_piece(1)
			else:
				_weapons.cycle_slot(1)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look(event.relative)
	elif event is InputEventScreenDrag:
		_apply_look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				toggle_build_mode()
			KEY_1:
				_select_slot_or_piece(0)
			KEY_2:
				_select_slot_or_piece(1)
			KEY_3:
				_select_slot_or_piece(2)
			KEY_4:
				_select_slot_or_piece(3)
			KEY_5:
				_select_slot_or_piece(4)
			KEY_R:
				_weapons.reload()
			KEY_G:
				_drop_weapon()
			KEY_E:
				if build_mode:
					rotate_build_piece(1)


func _apply_look(relative: Vector2) -> void:
	rotate_y(-relative.x * _mouse_sensitivity)
	_pitch = clampf(_pitch - relative.y * _mouse_sensitivity, -1.0, 0.65)
	_pivot.rotation.x = _pitch


func jump() -> void:
	if _motor != null:
		_motor.jump()


func toggle_build_mode() -> void:
	build_mode = not build_mode
	if game != null:
		game.refresh_hud()


func _physics_process(delta: float) -> void:
	if game != null and not game.call("is_match_active"):
		return
	if health <= 0.0:
		return
	_motor.physics_tick(delta)
	var holding_fire := (
		(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("fire"))
		and not build_mode
	)
	_weapons.physics_tick(delta, holding_fire)
	if game != null:
		game.update_build_preview(
			global_position,
			-global_transform.basis.z,
			build_piece,
			wood,
			build_mode,
			rotation.y + build_rotation
		)
	_update_camera(delta)
	_animate_character(delta)


func _update_camera(delta: float) -> void:
	var is_sprinting := Input.is_action_pressed("sprint") and not _motor.crouched
	var target_fov := 82.0 if is_sprinting else 75.0
	if _motor.crouched:
		target_fov = 70.0
	_camera.fov = lerpf(_camera.fov, target_fov, delta * 5.0)
	var target_pivot_height := 1.08 if _motor.crouched else 1.45
	_pivot.position.y = lerpf(_pivot.position.y, target_pivot_height, delta * 8.0)
	var visual_root: Node3D = _visuals["root"]
	var target_visual_scale := 0.72 if _motor.crouched else 1.0
	visual_root.scale.y = lerpf(visual_root.scale.y, target_visual_scale, delta * 9.0)


func _animate_character(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.2:
		_walk_phase += delta * speed * 1.45
	var strength := clampf(speed / PingPlayerMotor.WALK_SPEED, 0.0, 1.0)
	var swing := sin(_walk_phase) * 0.48 * strength
	var left_leg: Node3D = _visuals["left_leg"]
	var right_leg: Node3D = _visuals["right_leg"]
	var left_arm: Node3D = _visuals["left_arm"]
	var right_arm: Node3D = _visuals["right_arm"]
	left_leg.rotation.x = lerpf(left_leg.rotation.x, swing, delta * 10.0)
	right_leg.rotation.x = lerpf(right_leg.rotation.x, -swing, delta * 10.0)
	left_arm.rotation.x = lerpf(left_arm.rotation.x, -swing * 0.45, delta * 8.0)
	right_arm.rotation.x = lerpf(right_arm.rotation.x, swing * 0.24, delta * 8.0)
	var visual_root: Node3D = _visuals["root"]
	visual_root.position.y = absf(sin(_walk_phase * 2.0)) * 0.035 * strength


func fire_action() -> void:
	_fire()


func cycle_weapon() -> void:
	_weapons.cycle_slot(1)


func place_from_touch() -> void:
	if build_mode:
		_try_build()


func cycle_build_piece() -> void:
	build_piece = (build_piece + 1) % 5
	if game != null:
		game.refresh_hud()


func rotate_build_piece(direction: int = 1) -> void:
	build_rotation = fposmod(build_rotation + float(direction) * PI * 0.25, TAU)
	if game != null:
		game.refresh_hud()


func reset_movement() -> void:
	if _motor != null:
		_motor.reset_state()


func _fire() -> void:
	if health > 0.0 and _weapons != null:
		_weapons.fire()


func _select_slot_or_piece(slot: int) -> void:
	if build_mode and slot < 5:
		build_piece = slot
		if game != null:
			game.refresh_hud()
		return
	_weapons.switch_slot(slot)


func _drop_weapon() -> void:
	if _weapons == null or game == null:
		return
	var dropped: Dictionary = _weapons.drop_active()
	if dropped.is_empty():
		return
	var drop_at := global_position - global_transform.basis.z * 1.4
	game.spawn_pickup("weapon_" + dropped["weapon_id"], dropped["loaded_ammo"], drop_at)
	game.refresh_hud()


func _show_shot_effect(origin: Vector3, impact: Vector3) -> void:
	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.13
	flash_mesh.height = 0.26
	flash.mesh = flash_mesh
	flash.position = Vector3(0.42, 1.1, -1.43)
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.albedo_color = Color(1.0, 0.63, 0.22)
	flash_material.emission_enabled = true
	flash_material.emission = Color(1.0, 0.38, 0.08)
	flash_material.emission_energy_multiplier = 2.4
	var visual_root: Node3D = _visuals["root"]
	visual_root.add_child(flash)
	var tracer_mesh := ImmediateMesh.new()
	tracer_mesh.surface_begin(Mesh.PRIMITIVE_LINES, flash_material)
	tracer_mesh.surface_add_vertex(origin)
	tracer_mesh.surface_add_vertex(impact)
	tracer_mesh.surface_end()
	var tracer := MeshInstance3D.new()
	tracer.mesh = tracer_mesh
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if game != null:
		game.add_child(tracer)
	await get_tree().create_timer(0.075).timeout
	if is_instance_valid(flash):
		flash.queue_free()
	if is_instance_valid(tracer):
		tracer.queue_free()


func refresh_game_hud() -> void:
	if game != null:
		game.refresh_hud()


func set_weapon_visual(weapon_id: String) -> void:
	if not _visuals.is_empty():
		VISUALS.set_weapon_model(_visuals["weapon"], weapon_id)


func reset_inventory() -> void:
	if _weapons != null:
		_weapons.reset()


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if game != null:
		game.refresh_hud()
		if health <= 0.0:
			game.player_died()


func collect(kind: String, amount: int) -> bool:
	match kind:
		"wood":
			var previous_wood := wood
			wood = mini(999, wood + amount)
			if wood == previous_wood:
				return false
		"healing":
			if health >= 100.0:
				return false
			health = minf(100.0, health + float(amount))
		"ammo", "ammo_light", "ammo_shells", "ammo_medium", "ammo_heavy":
			return _weapons.add_ammo(kind, amount)
		_:
			if kind.begins_with("weapon_"):
				return _weapons.add_weapon(kind.trim_prefix("weapon_"), amount)
			return false
	if game != null:
		game.refresh_hud()
	return true


func get_ammo_status() -> String:
	return _weapons.ammo_status()


func get_inventory_summary() -> String:
	return _weapons.inventory_summary()


func _try_build() -> void:
	if game == null:
		return
	var cost: int = game.build_cost(build_piece)
	if wood < cost:
		return
	var forward := -global_transform.basis.z
	if game.place_build_piece(global_position, forward, build_piece, rotation.y + build_rotation):
		wood -= cost
		game.refresh_hud()
