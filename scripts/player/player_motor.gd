class_name PingPlayerMotor
extends Node

const WALK_SPEED := 6.8
const SPRINT_SPEED := 9.6
const CROUCH_SPEED := 3.6
const JUMP_SPEED := 5.8
const GRAVITY := 18.0
const GROUND_ACCELERATION := 26.0
const GROUND_DECELERATION := 32.0
const AIR_ACCELERATION := 7.0
const SLIDE_ENTRY_SPEED := 8.2
const SLIDE_DURATION := 0.72
const SLIDE_FRICTION := 10.0
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.16

var body: CharacterBody3D
var collider: CollisionShape3D
var crouched := false
var sliding := false
var _slide_left := 0.0
var _slide_direction := Vector3.ZERO
var _capsule: CapsuleShape3D


func configure(character: CharacterBody3D, collision: CollisionShape3D) -> void:
	body = character
	collider = collision
	_capsule = collider.shape as CapsuleShape3D


func physics_tick(delta: float) -> void:
	if body == null or _capsule == null:
		return
	_update_crouch_input()
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var local_direction := Vector3(input.x, 0.0, input.y)
	var move_direction := (body.global_transform.basis * local_direction).normalized()
	var grounded := body.is_on_floor()
	if sliding:
		_update_slide(delta, move_direction)
	elif grounded:
		_update_ground_motion(delta, move_direction)
	else:
		_update_air_motion(delta, move_direction)
	if Input.is_action_just_pressed("jump") and grounded:
		body.velocity.y = JUMP_SPEED
	if not grounded:
		body.velocity.y -= GRAVITY * delta
	elif body.velocity.y < 0.0:
		body.velocity.y = 0.0
	body.move_and_slide()


func jump() -> void:
	if body != null and body.is_on_floor():
		body.velocity.y = JUMP_SPEED


func reset_state() -> void:
	crouched = false
	sliding = false
	_slide_left = 0.0
	_slide_direction = Vector3.ZERO
	if _capsule != null:
		_set_capsule_height(STAND_HEIGHT)
	if body != null:
		body.velocity = Vector3.ZERO


func _update_crouch_input() -> void:
	if not Input.is_action_just_pressed("crouch"):
		return
	var horizontal_speed := Vector2(body.velocity.x, body.velocity.z).length()
	if (
		not crouched
		and body.is_on_floor()
		and Input.is_action_pressed("sprint")
		and horizontal_speed >= SLIDE_ENTRY_SPEED
	):
		crouched = true
		sliding = true
		_slide_left = SLIDE_DURATION
		_slide_direction = Vector3(body.velocity.x, 0.0, body.velocity.z).normalized()
		_set_capsule_height(CROUCH_HEIGHT)
		return
	if crouched:
		if _can_stand():
			crouched = false
			_set_capsule_height(STAND_HEIGHT)
	else:
		crouched = true
		_set_capsule_height(CROUCH_HEIGHT)


func _update_ground_motion(delta: float, direction: Vector3) -> void:
	var speed := CROUCH_SPEED if crouched else WALK_SPEED
	if Input.is_action_pressed("sprint") and not crouched:
		speed = SPRINT_SPEED
	var target_velocity := direction * speed
	var acceleration := (
		GROUND_ACCELERATION if direction.length_squared() > 0.001 else GROUND_DECELERATION
	)
	body.velocity.x = move_toward(body.velocity.x, target_velocity.x, acceleration * delta)
	body.velocity.z = move_toward(body.velocity.z, target_velocity.z, acceleration * delta)


func _update_air_motion(delta: float, direction: Vector3) -> void:
	var target_velocity := direction * WALK_SPEED
	body.velocity.x = move_toward(body.velocity.x, target_velocity.x, AIR_ACCELERATION * delta)
	body.velocity.z = move_toward(body.velocity.z, target_velocity.z, AIR_ACCELERATION * delta)


func _update_slide(delta: float, direction: Vector3) -> void:
	_slide_left -= delta
	if direction.length_squared() > 0.001:
		_slide_direction = _slide_direction.lerp(direction, delta * 1.5).normalized()
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	speed = move_toward(speed, 0.0, SLIDE_FRICTION * delta)
	body.velocity.x = _slide_direction.x * speed
	body.velocity.z = _slide_direction.z * speed
	if _slide_left <= 0.0 or speed < CROUCH_SPEED:
		sliding = false


func _set_capsule_height(height: float) -> void:
	_capsule.height = height
	collider.position.y = height * 0.5


func _can_stand() -> bool:
	var query_shape := _capsule.duplicate() as CapsuleShape3D
	query_shape.height = STAND_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = query_shape
	query.transform = Transform3D(
		body.global_transform.basis, body.global_position + Vector3.UP * (STAND_HEIGHT * 0.5)
	)
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(query, 8).is_empty()
