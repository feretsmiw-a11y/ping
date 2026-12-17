class_name PingLoot
extends Area3D

var kind := "wood"
var amount := 20
var _base_height := 0.65
var _phase := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	_phase = randf() * TAU
	var collider := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.05
	collider.shape = sphere
	add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.32
	mesh.height = 0.64
	mesh.radial_segments = 12
	mesh.rings = 6
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	match kind:
		"wood":
			material.albedo_color = Color(0.39, 0.68, 0.31)
		"ammo":
			material.albedo_color = Color(0.9, 0.66, 0.22)
		"healing":
			material.albedo_color = Color(0.83, 0.29, 0.26)
	material.emission_enabled = true
	material.emission = material.albedo_color * 0.18
	visual.material_override = material
	add_child(visual)
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	_phase += _delta * 1.8
	position.y = _base_height + sin(_phase) * 0.12
	rotate_y(_delta * 0.65)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("collect"):
		body.collect(kind, amount)
		queue_free()
