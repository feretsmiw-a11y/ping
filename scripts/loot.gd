class_name PingLoot
extends Area3D

var kind := "wood"
var amount := 20
var _base_height := 0.55
var _phase := 0.0
var _visual_root: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	_base_height = position.y + 0.55
	_phase = randf() * TAU
	var collider := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
	collider.shape = sphere
	add_child(collider)
	_visual_root = Node3D.new()
	_visual_root.name = "LootVisual"
	add_child(_visual_root)
	_build_visual()
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_phase += delta * 1.8
	position.y = _base_height + sin(_phase) * 0.12
	_visual_root.rotate_y(delta * 0.55)


func _build_visual() -> void:
	var base_color := Color(0.4, 0.68, 0.3)
	match kind:
		"wood":
			base_color = Color(0.46, 0.68, 0.31)
			_add_cylinder(
				Vector3(-0.12, 0.25, 0.0),
				0.12,
				0.72,
				Color(0.42, 0.25, 0.12),
				Vector3(0.0, 0.0, PI * 0.5)
			)
			_add_cylinder(
				Vector3(0.08, 0.25, 0.04),
				0.12,
				0.72,
				Color(0.52, 0.31, 0.15),
				Vector3(0.0, 0.0, PI * 0.5)
			)
			_add_cylinder(
				Vector3(0.0, 0.43, -0.08),
				0.1,
				0.66,
				Color(0.35, 0.22, 0.13),
				Vector3(0.0, 0.0, PI * 0.5)
			)
			_add_box(Vector3(0.08, 0.25, -0.11), Vector3(0.08, 0.36, 0.06), Color(0.73, 0.54, 0.27))
		"ammo", "ammo_light", "ammo_shells", "ammo_medium", "ammo_heavy":
			base_color = Color(0.89, 0.66, 0.22)
			if kind == "ammo_shells":
				base_color = Color(0.86, 0.35, 0.19)
			elif kind == "ammo_heavy":
				base_color = Color(0.72, 0.58, 0.26)
			_add_box(Vector3(0.0, 0.24, 0.0), Vector3(0.58, 0.44, 0.46), Color(0.36, 0.29, 0.17))
			_add_box(Vector3(0.0, 0.48, 0.0), Vector3(0.62, 0.08, 0.5), base_color)
			for x in [-0.18, 0.0, 0.18]:
				_add_cylinder(Vector3(x, 0.64, -0.02), 0.055, 0.28, Color(0.82, 0.69, 0.38))
		"healing":
			base_color = Color(0.82, 0.27, 0.24)
			_add_cylinder(Vector3(0.0, 0.28, 0.0), 0.22, 0.46, Color(0.7, 0.25, 0.2))
			_add_sphere(Vector3(0.0, 0.27, -0.01), 0.19, Color(0.92, 0.36, 0.28))
			_add_cylinder(Vector3(0.0, 0.56, 0.0), 0.1, 0.14, Color(0.83, 0.71, 0.48))
			_add_cylinder(Vector3(0.0, 0.67, 0.0), 0.14, 0.08, Color(0.32, 0.2, 0.14))
	if kind.begins_with("weapon_"):
		var weapon_id := kind.trim_prefix("weapon_")
		base_color = Color(0.56, 0.7, 0.48)
		if weapon_id == "shotgun":
			base_color = Color(0.8, 0.56, 0.24)
		elif weapon_id == "sniper_rifle":
			base_color = Color(0.68, 0.45, 0.82)
		elif weapon_id == "smg":
			base_color = Color(0.35, 0.72, 0.82)
		var barrel_length := 0.85 if weapon_id == "sniper_rifle" else 0.55
		_add_box(Vector3(0.0, 0.42, 0.0), Vector3(0.72, 0.18, 0.2), Color(0.22, 0.23, 0.2))
		_add_box(Vector3(0.05, 0.27, 0.12), Vector3(0.18, 0.34, 0.16), Color(0.36, 0.27, 0.18))
		_add_cylinder(
			Vector3(0.0, 0.43, -0.36 - barrel_length * 0.5),
			0.045,
			barrel_length,
			Color(0.48, 0.5, 0.45),
			Vector3(PI * 0.5, 0.0, 0.0)
		)
		_add_box(Vector3(0.0, 0.54, 0.0), Vector3(0.28, 0.08, 0.23), base_color)
	var halo := MeshInstance3D.new()
	var halo_mesh := CylinderMesh.new()
	halo_mesh.top_radius = 0.58
	halo_mesh.bottom_radius = 0.58
	halo_mesh.height = 0.025
	halo_mesh.radial_segments = 16
	halo.mesh = halo_mesh
	halo.position.y = 0.035
	var halo_material := _make_material(base_color.lightened(0.15))
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.emission_enabled = true
	halo_material.emission = base_color * 0.25
	halo.material_override = halo_material
	_visual_root.add_child(halo)


func _add_box(at: Vector3, size: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = at
	part.material_override = _make_material(color)
	_visual_root.add_child(part)


func _add_cylinder(
	at: Vector3, radius: float, height: float, color: Color, rotation: Vector3 = Vector3.ZERO
) -> void:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	part.mesh = mesh
	part.position = at
	part.rotation = rotation
	part.material_override = _make_material(color)
	_visual_root.add_child(part)


func _add_sphere(at: Vector3, radius: float, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	part.mesh = mesh
	part.position = at
	part.material_override = _make_material(color)
	_visual_root.add_child(part)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.7
	return material


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("collect") and body.collect(kind, amount):
		queue_free()
