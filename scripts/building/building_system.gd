class_name PingBuildingSystem
extends Node3D

const BUILD_PIECE_SCRIPT = preload("res://scripts/building/build_piece.gd")
const MAP_HALF_SIZE := 62.0

var game: Node3D
var player: PingPlayer
var _build_preview: MeshInstance3D
var _preview_material: StandardMaterial3D
var _preview_piece := -1
var _placed_pieces: Array[PingBuildPiece] = []


func configure(game_root: Node3D, controlled_player: PingPlayer) -> void:
	game = game_root
	player = controlled_player
	_build_preview = MeshInstance3D.new()
	_build_preview.name = "Construction Ghost"
	_build_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_material = StandardMaterial3D.new()
	_preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_material.albedo_color = Color(0.35, 0.95, 0.6, 0.38)
	_build_preview.material_override = _preview_material
	_build_preview.visible = false
	add_child(_build_preview)


func reset() -> void:
	for piece in _placed_pieces:
		if is_instance_valid(piece):
			piece.queue_free()
	_placed_pieces.clear()
	if is_instance_valid(_build_preview):
		_build_preview.visible = false
	_preview_piece = -1


func build_cost(piece: int) -> int:
	return [30, 24, 32, 24, 18][clampi(piece, 0, 4)]


func _build_piece_size(piece: int) -> Vector3:
	match piece:
		0:
			return Vector3(4.0, 3.2, 0.28)
		1:
			return Vector3(3.6, 0.24, 3.6)
		2:
			return Vector3(3.6, 1.8, 3.6)
		3:
			return Vector3(4.2, 0.24, 4.2)
		_:
			return Vector3(0.85, 3.2, 0.85)


func _build_piece_position(origin: Vector3, facing: Vector3, piece: int) -> Vector3:
	var place_at := origin + facing * 4.0
	place_at.x = roundf(place_at.x / 2.0) * 2.0
	place_at.z = roundf(place_at.z / 2.0) * 2.0
	match piece:
		1:
			place_at.y = 1.7
		2:
			place_at.y = 1.05
		3:
			place_at.y = 2.8
		_:
			place_at.y = 1.6
	return place_at


func update_build_preview(
	origin: Vector3, facing: Vector3, piece: int, wood: int, enabled: bool, rotation_y: float
) -> void:
	if not enabled:
		_build_preview.visible = false
		_preview_piece = -1
		return
	var size := _build_piece_size(piece)
	if _preview_piece != piece:
		var preview_mesh := BoxMesh.new()
		preview_mesh.size = size
		_build_preview.mesh = preview_mesh
		_preview_piece = piece
	_build_preview.position = _build_piece_position(origin, facing, piece)
	_build_preview.rotation = Vector3(0.0, rotation_y, -0.28 if piece == 3 else 0.0)
	var in_bounds := absf(_build_preview.position.x) < MAP_HALF_SIZE - 3.0
	in_bounds = in_bounds and absf(_build_preview.position.z) < MAP_HALF_SIZE - 3.0
	var affordable := wood >= build_cost(piece)
	var clear_space := not _build_overlaps(_build_preview.position, size, rotation_y)
	var valid_placement := in_bounds and affordable and clear_space
	_preview_material.albedo_color = (
		Color(0.35, 0.95, 0.6, 0.38) if valid_placement else Color(1.0, 0.24, 0.18, 0.42)
	)
	_build_preview.visible = true


func place_build_piece(origin: Vector3, facing: Vector3, piece: int, rotation_y: float) -> bool:
	var place_at := _build_piece_position(origin, facing, piece)
	var size := _build_piece_size(piece)
	if player.wood < build_cost(piece):
		return false
	if absf(place_at.x) > MAP_HALF_SIZE - 3.0 or absf(place_at.z) > MAP_HALF_SIZE - 3.0:
		return false
	if _build_overlaps(place_at, size, rotation_y):
		return false
	var colors := [
		Color(0.43, 0.29, 0.17),
		Color(0.48, 0.34, 0.2),
		Color(0.5, 0.35, 0.21),
		Color(0.38, 0.29, 0.19),
		Color(0.39, 0.27, 0.17)
	]
	var structure := _make_build_piece(place_at, size, colors[piece], piece, rotation_y)
	_decorate_build_piece(structure, piece)
	return true


func _make_build_piece(
	at: Vector3, size: Vector3, color: Color, piece: int, rotation_y: float
) -> PingBuildPiece:
	var structure: PingBuildPiece = BUILD_PIECE_SCRIPT.new()
	structure.name = "Build Piece %d" % piece
	structure.position = at
	structure.game = game
	structure.max_health = 220.0 if piece == 0 else 180.0
	structure.resource_yield = maxi(4, int(build_cost(piece) * 0.4))
	structure.rotation = Vector3(0.0, rotation_y, -0.28 if piece == 3 else 0.0)
	if piece == 2:
		_add_stair_steps(structure)
	else:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		structure.add_child(collider)
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		visual.mesh = mesh
		visual.material_override = _material(color)
		structure.add_child(visual)
	add_child(structure)
	_placed_pieces.append(structure)
	return structure


func _add_stair_steps(structure: PingBuildPiece) -> void:
	for step in range(6):
		var step_z := 1.28 - float(step) * 0.51
		var step_y := -0.67 + float(step) * 0.28
		var step_size := Vector3(3.55, 0.34, 0.58)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = step_size
		collider.shape = shape
		collider.position = Vector3(0.0, step_y, step_z)
		structure.add_child(collider)
		var visual := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = step_size
		visual.mesh = mesh
		visual.position = collider.position
		visual.material_override = _material(Color(0.5, 0.35, 0.21))
		structure.add_child(visual)


func _build_overlaps(at: Vector3, size: Vector3, rotation_y: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = size * 0.88
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, rotation_y), at)
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	return not game.get_world_3d().direct_space_state.intersect_shape(query, 24).is_empty()


func _decorate_build_piece(body: PingBuildPiece, piece: int) -> void:
	if piece == 0:
		for row in range(7):
			var y := -1.32 + float(row) * 0.44
			_add_detail_box(
				body, Vector3(3.72, 0.34, 0.08), Vector3(0.0, y, -0.17), Color(0.53, 0.35, 0.2)
			)
		for x in [-1.78, 1.78]:
			_add_detail_box(
				body, Vector3(0.24, 3.08, 0.12), Vector3(x, 0.0, -0.2), Color(0.28, 0.19, 0.12)
			)
		var brace := _add_detail_box(
			body, Vector3(0.13, 4.65, 0.1), Vector3(0.0, 0.0, -0.24), Color(0.36, 0.24, 0.15)
		)
		brace.rotation.z = -0.58
	elif piece == 1:
		for board in range(8):
			var x := -1.55 + float(board) * 0.44
			_add_detail_box(
				body, Vector3(0.38, 0.07, 3.45), Vector3(x, 0.14, 0.0), Color(0.54, 0.39, 0.24)
			)
		for z in [-1.45, 1.45]:
			_add_detail_box(
				body, Vector3(3.5, 0.14, 0.18), Vector3(0.0, -0.2, z), Color(0.3, 0.2, 0.13)
			)
	elif piece == 2:
		for x in [-1.65, 1.65]:
			var rail := _add_detail_box(
				body, Vector3(0.12, 2.5, 0.12), Vector3(x, 0.0, 0.0), Color(0.36, 0.24, 0.15)
			)
			rail.rotation.x = 0.46
	elif piece == 3:
		for board in range(8):
			var x := -1.72 + float(board) * 0.49
			_add_detail_box(
				body, Vector3(0.42, 0.08, 3.95), Vector3(x, 0.0, 0.0), Color(0.53, 0.4, 0.27)
			)
	else:
		for y in [-1.2, 1.18]:
			_add_detail_box(
				body, Vector3(1.02, 0.16, 1.02), Vector3(0.0, y, 0.0), Color(0.57, 0.39, 0.22)
			)
		for y in [-0.85, 0.82]:
			_add_detail_box(
				body, Vector3(0.94, 0.12, 0.94), Vector3(0.0, y, 0.0), Color(0.62, 0.46, 0.27)
			)


func _add_detail_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material
