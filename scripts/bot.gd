class_name PingBot
extends CharacterBody3D

const MOVE_SPEED := 3.15
const GRAVITY := 18.0
const VISUALS = preload("res://scripts/character_visuals.gd")

var game
var target
var palette: Dictionary = {}
var health := 100.0
var _attack_cooldown := 0.5
var _walk_phase := 0.0
var _visuals: Dictionary = {}


static func palette_for(index: int) -> Dictionary:
	var palettes := [
		{
			"skin": Color(0.57, 0.37, 0.25),
			"coat": Color(0.39, 0.17, 0.15),
			"armor": Color(0.26, 0.27, 0.25),
			"accent": Color(0.78, 0.42, 0.12),
			"metal": Color(0.47, 0.49, 0.43),
			"cloth": Color(0.13, 0.13, 0.12),
			"headgear": 1
		},
		{
			"skin": Color(0.76, 0.59, 0.42),
			"coat": Color(0.17, 0.28, 0.22),
			"armor": Color(0.24, 0.31, 0.27),
			"accent": Color(0.66, 0.58, 0.33),
			"metal": Color(0.46, 0.56, 0.49),
			"cloth": Color(0.11, 0.18, 0.15),
			"headgear": 2
		},
		{
			"skin": Color(0.42, 0.29, 0.24),
			"coat": Color(0.25, 0.23, 0.32),
			"armor": Color(0.31, 0.28, 0.37),
			"accent": Color(0.59, 0.31, 0.63),
			"metal": Color(0.51, 0.46, 0.58),
			"cloth": Color(0.12, 0.11, 0.17),
			"headgear": 3
		},
		{
			"skin": Color(0.7, 0.55, 0.39),
			"coat": Color(0.31, 0.28, 0.16),
			"armor": Color(0.34, 0.32, 0.2),
			"accent": Color(0.82, 0.68, 0.24),
			"metal": Color(0.55, 0.52, 0.34),
			"cloth": Color(0.18, 0.16, 0.11),
			"headgear": 0
		},
		{
			"skin": Color(0.66, 0.47, 0.39),
			"coat": Color(0.2, 0.27, 0.35),
			"armor": Color(0.24, 0.32, 0.4),
			"accent": Color(0.27, 0.65, 0.75),
			"metal": Color(0.45, 0.56, 0.62),
			"cloth": Color(0.11, 0.16, 0.21),
			"headgear": 1
		},
		{
			"skin": Color(0.78, 0.61, 0.46),
			"coat": Color(0.35, 0.19, 0.2),
			"armor": Color(0.35, 0.25, 0.24),
			"accent": Color(0.79, 0.3, 0.27),
			"metal": Color(0.54, 0.46, 0.42),
			"cloth": Color(0.18, 0.12, 0.13),
			"headgear": 2
		}
	]
	return palettes[index % palettes.size()]


func _ready() -> void:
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
	if palette.is_empty():
		palette = {
			"skin": Color(0.64, 0.46, 0.33),
			"coat": Color(0.35, 0.19, 0.16),
			"armor": Color(0.28, 0.26, 0.22),
			"accent": Color(0.72, 0.38, 0.13),
			"metal": Color(0.44, 0.46, 0.41),
			"cloth": Color(0.15, 0.15, 0.13),
			"headgear": 1
		}
	_visuals = VISUALS.build(self, palette, false)


func _physics_process(delta: float) -> void:
	if game != null and not game.call("is_match_active"):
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
	_animate_character(delta)


func _animate_character(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed > 0.2:
		_walk_phase += delta * speed * 1.4
	var swing := sin(_walk_phase) * 0.42 * clampf(speed / MOVE_SPEED, 0.0, 1.0)
	var left_leg: Node3D = _visuals["left_leg"]
	var right_leg: Node3D = _visuals["right_leg"]
	left_leg.rotation.x = lerpf(left_leg.rotation.x, swing, delta * 8.0)
	right_leg.rotation.x = lerpf(right_leg.rotation.x, -swing, delta * 8.0)
	var visual_root: Node3D = _visuals["root"]
	visual_root.position.y = absf(sin(_walk_phase * 2.0)) * 0.03


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0 and game != null:
		game.bot_died(self)
		queue_free()
