class_name PingBuildPiece
extends StaticBody3D

signal destroyed(piece: PingBuildPiece)

@export var max_health := 220.0
@export var resource_yield := 8

var health := 220.0
var game
var _tinted_materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	health = max_health


func take_damage(amount: float) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	_update_damage_look()
	if health <= 0.0:
		destroyed.emit(self)
		if is_instance_valid(game) and game.has_method("build_piece_destroyed"):
			game.build_piece_destroyed(self)
		queue_free()


func _update_damage_look() -> void:
	var damage_ratio := 1.0 - health / max_health
	for child in find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh == null or not (mesh.material_override is StandardMaterial3D):
			continue
		var material := mesh.material_override as StandardMaterial3D
		if not _tinted_materials.has(material):
			material = material.duplicate() as StandardMaterial3D
			mesh.material_override = material
			_tinted_materials.append(material)
		material.albedo_color = material.albedo_color.lerp(
			Color(0.22, 0.12, 0.07), damage_ratio * 0.42
		)
