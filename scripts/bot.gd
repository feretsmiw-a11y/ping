class_name PingBot
extends CharacterBody3D

const MOVE_SPEED := 3.15
const GRAVITY := 18.0

var game
var target
var health := 100.0
var _attack_cooldown := 0.5
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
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
	var body_mesh := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.42
	capsule_mesh.height = 1.8
	body_mesh.mesh = capsule_mesh
	body_mesh.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.38, 0.23, 0.19)
	material.roughness = 0.95
	body_mesh.material_override = material
	add_child(body_mesh)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.25
	head_mesh.height = 0.5
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.9, 0.0)
	var head_material := StandardMaterial3D.new()
	head_material.albedo_color = Color(0.73, 0.57, 0.39)
	head.material_override = head_material
	add_child(head)


func _physics_process(delta: float) -> void:
	if game != null and (not game.match_started or game.match_paused):
		return
	if not is_instance_valid(target) or health <= 0.0:
		return
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	var offset: Vector3 = target.global_position - global_position
	offset.y = 0.0
	var distance: float = offset.length()
	if distance > 1.85:
		var direction: Vector3 = offset.normalized()
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
		if direction.length_squared() > 0.01:
			look_at(global_position + direction, Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0.0, MOVE_SPEED * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, MOVE_SPEED * 3.0 * delta)
		if _attack_cooldown <= 0.0 and target.has_method("take_damage"):
			target.take_damage(8.0)
			_attack_cooldown = 1.0
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	move_and_slide()


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0 and game != null:
		game.bot_died(self)
		queue_free()
