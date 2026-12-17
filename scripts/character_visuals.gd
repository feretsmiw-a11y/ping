class_name PingCharacterVisuals
extends RefCounted

static var _material_cache: Dictionary = {}


static func build(owner: Node3D, palette: Dictionary, carry_rifle: bool) -> Dictionary:
	var model := Node3D.new()
	model.name = "Handcrafted Character Model"
	owner.add_child(model)
	var skin: Color = palette.get("skin", Color(0.7, 0.52, 0.37))
	var coat: Color = palette.get("coat", Color(0.22, 0.32, 0.27))
	var armor: Color = palette.get("armor", Color(0.25, 0.27, 0.23))
	var accent: Color = palette.get("accent", Color(0.72, 0.43, 0.17))
	var metal: Color = palette.get("metal", Color(0.43, 0.48, 0.43))
	var cloth: Color = palette.get("cloth", Color(0.12, 0.17, 0.15))
	var headgear: int = int(palette.get("headgear", 0))

	_add_capsule(model, 0.31, 0.91, Vector3(0.0, 1.23, 0.0), coat, Vector3(1.12, 1.0, 0.78))
	_add_box(model, Vector3(0.55, 0.7, 0.43), Vector3(0.0, 1.28, -0.015), armor)
	_add_box(model, Vector3(0.12, 0.73, 0.46), Vector3(0.0, 1.25, -0.245), accent)
	_add_box(model, Vector3(0.62, 0.15, 0.47), Vector3(0.0, 0.82, 0.0), cloth)
	_add_box(model, Vector3(0.15, 0.11, 0.5), Vector3(0.0, 0.82, -0.03), accent)

	var left_leg := Node3D.new()
	left_leg.position = Vector3(-0.2, 0.76, 0.0)
	model.add_child(left_leg)
	_add_capsule(left_leg, 0.15, 0.73, Vector3(0.0, -0.28, 0.0), cloth)
	_add_box(left_leg, Vector3(0.34, 0.22, 0.48), Vector3(0.0, -0.62, -0.07), armor)
	_add_box(left_leg, Vector3(0.38, 0.2, 0.54), Vector3(0.0, -0.79, -0.1), accent)

	var right_leg := Node3D.new()
	right_leg.position = Vector3(0.2, 0.76, 0.0)
	model.add_child(right_leg)
	_add_capsule(right_leg, 0.15, 0.73, Vector3(0.0, -0.28, 0.0), cloth)
	_add_box(right_leg, Vector3(0.34, 0.22, 0.48), Vector3(0.0, -0.62, -0.07), armor)
	_add_box(right_leg, Vector3(0.38, 0.2, 0.54), Vector3(0.0, -0.79, -0.1), accent)

	var left_arm := Node3D.new()
	left_arm.position = Vector3(-0.42, 1.53, 0.0)
	model.add_child(left_arm)
	_add_sphere(left_arm, 0.22, Vector3(0.0, -0.05, 0.0), armor, Vector3(1.0, 0.78, 0.95))
	_add_capsule(left_arm, 0.14, 0.63, Vector3(0.0, -0.35, 0.0), coat)
	_add_box(left_arm, Vector3(0.31, 0.25, 0.33), Vector3(0.0, -0.38, -0.02), accent)
	_add_capsule(left_arm, 0.145, 0.2, Vector3(0.0, -0.65, -0.02), metal)
	_add_sphere(left_arm, 0.14, Vector3(0.0, -0.76, -0.02), skin, Vector3(0.9, 0.7, 0.7))

	var right_arm := Node3D.new()
	right_arm.position = Vector3(0.42, 1.53, 0.0)
	model.add_child(right_arm)
	_add_sphere(right_arm, 0.22, Vector3(0.0, -0.05, 0.0), armor, Vector3(1.0, 0.78, 0.95))
	_add_capsule(right_arm, 0.14, 0.63, Vector3(0.0, -0.35, 0.0), coat)
	_add_box(right_arm, Vector3(0.31, 0.25, 0.33), Vector3(0.0, -0.38, -0.02), accent)
	_add_capsule(right_arm, 0.145, 0.2, Vector3(0.0, -0.65, -0.02), metal)
	_add_sphere(right_arm, 0.14, Vector3(0.0, -0.76, -0.02), skin, Vector3(0.9, 0.7, 0.7))

	_add_capsule(model, 0.13, 0.22, Vector3(0.0, 1.76, 0.0), accent)
	_add_sphere(model, 0.235, Vector3(0.0, 2.01, 0.0), skin, Vector3(0.9, 1.05, 0.92))
	_add_sphere(model, 0.245, Vector3(0.0, 1.99, 0.11), cloth, Vector3(1.0, 1.0, 0.55))
	_add_sphere(
		model, 0.11, Vector3(-0.085, 2.02, -0.205), Color(0.13, 0.12, 0.1), Vector3(0.65, 0.45, 0.4)
	)
	_add_sphere(
		model, 0.11, Vector3(0.085, 2.02, -0.205), Color(0.13, 0.12, 0.1), Vector3(0.65, 0.45, 0.4)
	)
	_add_box(
		model, Vector3(0.11, 0.055, 0.07), Vector3(-0.085, 2.025, -0.248), Color(0.93, 0.76, 0.47)
	)
	_add_box(
		model, Vector3(0.11, 0.055, 0.07), Vector3(0.085, 2.025, -0.248), Color(0.93, 0.76, 0.47)
	)
	_add_capsule(model, 0.13, 0.34, Vector3(0.0, 1.83, -0.12), skin, Vector3(1.0, 0.7, 0.7))

	match headgear:
		0:
			_add_sphere(model, 0.27, Vector3(0.0, 2.13, 0.0), coat, Vector3(1.12, 0.7, 1.0))
			_add_box(model, Vector3(0.62, 0.08, 0.38), Vector3(0.0, 2.02, -0.02), accent)
		1:
			_add_sphere(model, 0.28, Vector3(0.0, 2.15, 0.015), metal, Vector3(1.15, 0.67, 1.0))
			_add_box(model, Vector3(0.6, 0.11, 0.38), Vector3(0.0, 2.01, -0.05), accent)
			_add_box(model, Vector3(0.68, 0.12, 0.12), Vector3(0.0, 1.93, -0.18), metal)
		2:
			_add_capsule(
				model, 0.27, 0.43, Vector3(0.0, 2.16, 0.08), cloth, Vector3(1.15, 0.85, 1.1)
			)
			_add_box(model, Vector3(0.52, 0.1, 0.38), Vector3(0.0, 2.0, -0.06), accent)
		3:
			_add_sphere(model, 0.28, Vector3(0.0, 2.12, 0.02), coat, Vector3(1.0, 0.6, 1.15))
			_add_box(model, Vector3(0.74, 0.1, 0.28), Vector3(0.0, 2.13, 0.0), metal)

	_add_box(model, Vector3(0.55, 0.82, 0.09), Vector3(0.0, 1.08, 0.49), cloth)
	_add_box(model, Vector3(0.08, 0.72, 0.04), Vector3(0.0, 1.08, 0.55), accent)
	_add_box(model, Vector3(0.39, 0.55, 0.27), Vector3(0.0, 1.23, 0.36), cloth)
	_add_capsule(model, 0.19, 0.44, Vector3(0.0, 1.56, 0.38), accent, Vector3(1.1, 0.62, 0.75))
	_add_box(model, Vector3(0.2, 0.2, 0.16), Vector3(0.28, 0.91, -0.16), metal)
	_add_box(model, Vector3(0.2, 0.2, 0.16), Vector3(-0.28, 0.91, -0.16), metal)
	_add_sphere(model, 0.075, Vector3(0.0, 1.34, -0.253), accent, Vector3(1.0, 1.0, 0.45))
	_add_sphere(model, 0.055, Vector3(0.0, 0.83, -0.29), metal, Vector3(1.0, 1.0, 0.55))

	var held_weapon := Node3D.new()
	held_weapon.name = "HeldWeapon"
	model.add_child(held_weapon)
	if carry_rifle:
		set_weapon_model(held_weapon, "assault_rifle")
	else:
		_add_box(held_weapon, Vector3(0.12, 0.44, 0.12), Vector3(0.45, 1.1, 0.0), metal)
		_add_box(held_weapon, Vector3(0.09, 0.18, 0.24), Vector3(0.45, 1.1, -0.12), accent)

	return {
		"root": model,
		"weapon": held_weapon,
		"left_leg": left_leg,
		"right_leg": right_leg,
		"left_arm": left_arm,
		"right_arm": right_arm
	}


static func set_weapon_model(weapon_root: Node3D, weapon_id: String) -> void:
	for child in weapon_root.get_children():
		weapon_root.remove_child(child)
		child.queue_free()
	var dark := Color(0.15, 0.18, 0.17)
	var metal := Color(0.48, 0.53, 0.49)
	var wood := Color(0.43, 0.28, 0.17)
	var body_size := Vector3(0.16, 0.17, 0.58)
	var barrel_length := 0.66
	if weapon_id == "shotgun":
		body_size = Vector3(0.19, 0.19, 0.66)
		barrel_length = 0.8
	elif weapon_id == "smg":
		body_size = Vector3(0.15, 0.18, 0.42)
		barrel_length = 0.42
	elif weapon_id == "sniper_rifle":
		body_size = Vector3(0.16, 0.18, 0.7)
		barrel_length = 1.02
	elif weapon_id == "pistol":
		body_size = Vector3(0.15, 0.17, 0.34)
		barrel_length = 0.28
	_add_box(weapon_root, body_size, Vector3(0.42, 1.08, -0.53), dark)
	_add_box(weapon_root, Vector3(0.12, 0.12, body_size.z * 0.45), Vector3(0.42, 1.1, -0.72), metal)
	_add_cylinder(
		weapon_root,
		0.035,
		barrel_length,
		Vector3(0.42, 1.1, -0.79 - barrel_length * 0.45),
		metal,
		Vector3(PI * 0.5, 0.0, 0.0)
	)
	_add_box(weapon_root, Vector3(0.13, 0.25, 0.16), Vector3(0.42, 0.91, -0.38), wood)
	if weapon_id == "sniper_rifle":
		_add_cylinder(
			weapon_root,
			0.065,
			0.34,
			Vector3(0.42, 1.27, -0.56),
			Color(0.25, 0.34, 0.31),
			Vector3(PI * 0.5, 0.0, 0.0)
		)
	elif weapon_id == "shotgun":
		_add_cylinder(
			weapon_root, 0.028, 0.72, Vector3(0.48, 1.08, -0.94), metal, Vector3(PI * 0.5, 0.0, 0.0)
		)
	elif weapon_id == "pistol":
		_add_box(weapon_root, Vector3(0.08, 0.2, 0.16), Vector3(0.42, 1.22, -0.55), metal)
	else:
		_add_box(weapon_root, Vector3(0.2, 0.08, 0.2), Vector3(0.42, 1.25, -0.65), metal)


static func _make_material(
	color: Color, metallic: float = 0.0, roughness: float = 0.78
) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [color.to_html(true), metallic, roughness]
	if _material_cache.has(key):
		return _material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	_material_cache[key] = material
	return material


static func _add_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _make_material(color)
	parent.add_child(instance)
	return instance


static func _add_capsule(
	parent: Node3D,
	radius: float,
	height: float,
	at: Vector3,
	color: Color,
	scale: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	instance.mesh = mesh
	instance.position = at
	instance.scale = scale
	instance.material_override = _make_material(color)
	parent.add_child(instance)
	return instance


static func _add_sphere(
	parent: Node3D, radius: float, at: Vector3, color: Color, scale: Vector3 = Vector3.ONE
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 7
	instance.mesh = mesh
	instance.position = at
	instance.scale = scale
	instance.material_override = _make_material(color)
	parent.add_child(instance)
	return instance


static func _add_cylinder(
	parent: Node3D,
	radius: float,
	height: float,
	at: Vector3,
	color: Color,
	rotation: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	instance.mesh = mesh
	instance.position = at
	instance.rotation = rotation
	instance.material_override = _make_material(color, 0.55)
	parent.add_child(instance)
	return instance
