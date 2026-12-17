extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const BOT_SCRIPT = preload("res://scripts/bot.gd")
const LOOT_SCRIPT = preload("res://scripts/loot.gd")
const BUILD_SYSTEM_SCRIPT = preload("res://scripts/building/building_system.gd")

const BOT_COUNT := 12
const MAP_HALF_SIZE := 62.0

var player
var bots: Array[Node] = []
var loot_nodes: Array[Node] = []
var _rng := RandomNumberGenerator.new()
var _zone_mesh: ImmediateMesh
var _zone_material: StandardMaterial3D
var _building: PingBuildingSystem
var _zone_radius := 46.0
var _elapsed := 0.0
var _zone_damage_clock := 0.0
var _hud_clock := 0.0
var _zone_draw_clock := 0.0
var _match_started := false
var _match_paused := false
var _match_over := false
var _kills := 0
var _status_label: Label
var _hud_panel: PanelContainer
var _crosshair: Label
var _hint_label: Label
var _main_menu: PanelContainer
var _pause_menu: PanelContainer
var _touch_controls: Control
var _start_button: Button
var _ending_label: Label
var _restart_button: Button


func _ready() -> void:
	_register_input_actions()
	_rng.randomize()
	_build_environment()
	_build_world()
	_spawn_player()
	_building = BUILD_SYSTEM_SCRIPT.new()
	add_child(_building)
	_building.configure(self, player)
	_spawn_bots()
	_spawn_loot()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_draw_zone()
	refresh_hud()
	call_deferred("_validate_startup")


func _validate_startup() -> void:
	var active_camera := get_viewport().get_camera_3d()
	if active_camera == null:
		push_error("PING startup failed: the third-person camera is not active.")
		return
	if (
		bots.size() != BOT_COUNT
		or _status_label == null
		or _main_menu == null
		or not _main_menu.visible
	):
		push_error("PING startup failed: arena, main menu, or HUD did not initialize.")
		return
	print("PING startup OK: camera active, %d bots, arena and HUD ready." % bots.size())


func _process(delta: float) -> void:
	if _match_over or _match_paused or not _match_started:
		return
	_elapsed += delta
	_zone_radius = maxf(12.0, 46.0 - maxf(0.0, _elapsed - 25.0) * 0.085)
	_zone_draw_clock -= delta
	if _zone_draw_clock <= 0.0:
		_zone_draw_clock = 0.28
		_draw_zone()
	_zone_damage_clock += delta
	if _zone_damage_clock >= 1.0:
		_zone_damage_clock = 0.0
		_apply_zone_damage()
	_hud_clock -= delta
	if _hud_clock <= 0.0:
		_hud_clock = 0.2
		refresh_hud()


func is_match_active() -> bool:
	return _match_started and not _match_paused and not _match_over


func _register_input_actions() -> void:
	var bindings := {
		"move_left": KEY_A,
		"move_right": KEY_D,
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"sprint": KEY_SHIFT,
		"jump": KEY_SPACE,
		"crouch": KEY_C
	}
	for action_name in bindings:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
			var key_event := InputEventKey.new()
			key_event.physical_keycode = bindings[action_name]
			InputMap.action_add_event(action_name, key_event)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")


func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.075, 0.13, 0.16)
	sky_material.sky_horizon_color = Color(0.55, 0.42, 0.29)
	sky_material.ground_bottom_color = Color(0.07, 0.09, 0.07)
	sky_material.ground_horizon_color = Color(0.36, 0.31, 0.23)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.56, 0.62, 0.58)
	environment.ambient_light_energy = 0.75
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.28, 0.38, 0.34)
	environment.fog_density = 0.006
	environment.fog_depth_begin = 22.0
	environment.fog_depth_end = 105.0
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.79, 0.56)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)


func _build_world() -> void:
	_make_box_body(
		Vector3(0.0, -0.55, 0.0),
		Vector3(MAP_HALF_SIZE * 2.0, 1.0, MAP_HALF_SIZE * 2.0),
		Color(0.17, 0.24, 0.16)
	)
	for i in range(72):
		var x := _rng.randf_range(-MAP_HALF_SIZE + 4.0, MAP_HALF_SIZE - 4.0)
		var z := _rng.randf_range(-MAP_HALF_SIZE + 4.0, MAP_HALF_SIZE - 4.0)
		if Vector2(x, z).length() < 12.0 or Vector2(x, z - 12.0).length() < 8.0:
			continue
		var tree_position := Vector3(x, 0.0, z)
		var tree_scale := _rng.randf_range(0.8, 1.25)
		if _rng.randf() < 0.24:
			_make_broadleaf(tree_position, tree_scale)
		else:
			_make_conifer(tree_position, tree_scale)
	_build_ruins()
	_build_huts()
	_build_hearth()
	var ring := MeshInstance3D.new()
	_zone_mesh = ImmediateMesh.new()
	_zone_material = StandardMaterial3D.new()
	_zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_material.albedo_color = Color(0.25, 0.78, 0.95, 0.82)
	_zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.mesh = _zone_mesh
	ring.material_override = _zone_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _build_ruins() -> void:
	for i in range(10):
		var angle := TAU * float(i) / 10.0
		var radius := 7.2
		var stone := _make_box_body(
			Vector3(cos(angle) * radius, 1.1, sin(angle) * radius),
			Vector3(1.3, 2.2, 1.1),
			Color(0.34, 0.36, 0.32)
		)
		stone.rotation.y = -angle
	for i in range(12):
		var x := _rng.randf_range(-MAP_HALF_SIZE + 3.0, MAP_HALF_SIZE - 3.0)
		var z := _rng.randf_range(-MAP_HALF_SIZE + 3.0, MAP_HALF_SIZE - 3.0)
		if Vector2(x, z).length() > 15.0:
			var rock := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = _rng.randf_range(0.55, 1.15)
			mesh.height = mesh.radius * 1.2
			mesh.radial_segments = 8
			mesh.rings = 5
			rock.mesh = mesh
			rock.position = Vector3(x, mesh.height * 0.45, z)
			rock.scale = Vector3(1.35, 0.75, 1.0)
			rock.material_override = _material(Color(0.30, 0.33, 0.29))
			add_child(rock)


func _build_huts() -> void:
	_build_hut(Vector3(-19.0, 0.0, 13.0), 0.38)
	_build_hut(Vector3(21.0, 0.0, -17.0), -0.72)
	_build_hut(Vector3(-34.0, 0.0, -29.0), 1.2)


func _build_hut(origin: Vector3, rotation_y: float) -> void:
	var hut := Node3D.new()
	hut.name = "Timber Refuge"
	hut.position = origin
	hut.rotation.y = rotation_y
	add_child(hut)
	_make_box_body(Vector3(0.0, 0.16, 0.0), Vector3(7.1, 0.32, 6.2), Color(0.22, 0.19, 0.14), hut)
	for level in range(7):
		var y := 0.43 + float(level) * 0.29
		if y < 1.84:
			_make_box_body(
				Vector3(-2.12, y, -2.78), Vector3(2.55, 0.25, 0.34), Color(0.36, 0.24, 0.15), hut
			)
			_make_box_body(
				Vector3(2.12, y, -2.78), Vector3(2.55, 0.25, 0.34), Color(0.36, 0.24, 0.15), hut
			)
		else:
			_make_box_body(
				Vector3(0.0, y, -2.78), Vector3(6.7, 0.25, 0.34), Color(0.36, 0.24, 0.15), hut
			)
		_make_box_body(
			Vector3(0.0, y, 2.78), Vector3(6.7, 0.25, 0.34), Color(0.31, 0.21, 0.14), hut
		)
		_make_box_body(
			Vector3(-3.08, y, 0.0), Vector3(0.34, 0.25, 5.6), Color(0.33, 0.22, 0.14), hut
		)
		_make_box_body(
			Vector3(3.08, y, 0.0), Vector3(0.34, 0.25, 5.6), Color(0.33, 0.22, 0.14), hut
		)
	for x in [-3.0, 3.0]:
		for z in [-2.72, 2.72]:
			_make_box_body(
				Vector3(x, 1.25, z), Vector3(0.42, 2.75, 0.42), Color(0.2, 0.16, 0.11), hut
			)
	_make_box_body(
		Vector3(0.0, 0.91, -2.98), Vector3(1.52, 1.82, 0.16), Color(0.15, 0.13, 0.1), hut
	)
	_make_box_body(
		Vector3(-1.82, 1.55, -2.99), Vector3(1.05, 0.7, 0.08), Color(0.31, 0.48, 0.43), hut
	)
	_make_box_body(
		Vector3(1.82, 1.55, -2.99), Vector3(1.05, 0.7, 0.08), Color(0.31, 0.48, 0.43), hut
	)
	var left_roof := _make_box_body(
		Vector3(-1.78, 2.82, 0.0), Vector3(4.2, 0.32, 6.9), Color(0.18, 0.22, 0.17), hut
	)
	left_roof.rotation.z = 0.34
	var right_roof := _make_box_body(
		Vector3(1.78, 2.82, 0.0), Vector3(4.2, 0.32, 6.9), Color(0.16, 0.2, 0.16), hut
	)
	right_roof.rotation.z = -0.34
	_make_box_body(Vector3(0.0, 3.48, 0.0), Vector3(0.32, 0.3, 7.0), Color(0.26, 0.23, 0.17), hut)
	var chimney := _make_box_body(
		Vector3(-2.15, 3.08, 1.65), Vector3(0.62, 1.2, 0.62), Color(0.31, 0.29, 0.25), hut
	)
	chimney.rotation.z = -0.18


func _build_hearth() -> void:
	var altar := _make_cylinder_body(Vector3(0.0, 0.3, 0.0), 2.5, 0.6, Color(0.35, 0.31, 0.23))
	altar.name = "Hearth Altar"
	for i in range(7):
		var angle := TAU * float(i) / 7.0
		_make_cylinder_body(
			Vector3(cos(angle) * 1.75, 0.72, sin(angle) * 1.75), 0.25, 0.55, Color(0.42, 0.36, 0.25)
		)
	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.72
	flame_mesh.height = 1.45
	flame.mesh = flame_mesh
	flame.position = Vector3(0.0, 1.55, 0.0)
	var flame_material := _material(Color(0.95, 0.36, 0.09))
	flame_material.emission_enabled = true
	flame_material.emission = Color(1.0, 0.24, 0.045)
	flame_material.emission_energy_multiplier = 2.0
	flame.material_override = flame_material
	add_child(flame)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 2.0, 0.0)
	glow.light_color = Color(1.0, 0.34, 0.1)
	glow.light_energy = 2.2
	glow.omni_range = 11.0
	add_child(glow)


func _make_conifer(at: Vector3, scale_factor: float) -> void:
	var trunk_height := 2.2 * scale_factor
	_make_cylinder_body(
		at + Vector3(0.0, trunk_height * 0.5, 0.0),
		0.28 * scale_factor,
		trunk_height,
		Color(0.25, 0.16, 0.1)
	)
	for level in range(3):
		var cone := MeshInstance3D.new()
		var cone_mesh := CylinderMesh.new()
		cone_mesh.top_radius = 0.0
		cone_mesh.bottom_radius = (1.55 - float(level) * 0.25) * scale_factor
		cone_mesh.height = (2.7 - float(level) * 0.28) * scale_factor
		cone_mesh.radial_segments = 9
		cone.mesh = cone_mesh
		cone.position = (
			at + Vector3(0.0, trunk_height + (1.0 + float(level) * 0.8) * scale_factor, 0.0)
		)
		cone.material_override = _material(
			Color(0.12 + float(level) * 0.02, 0.25 + float(level) * 0.025, 0.16)
		)
		add_child(cone)


func _make_broadleaf(at: Vector3, scale_factor: float) -> void:
	var trunk_height := 3.2 * scale_factor
	_make_cylinder_body(
		at + Vector3(0.0, trunk_height * 0.5, 0.0),
		0.26 * scale_factor,
		trunk_height,
		Color(0.27, 0.17, 0.11)
	)
	var crown_colors := [Color(0.22, 0.34, 0.2), Color(0.3, 0.39, 0.22), Color(0.38, 0.32, 0.17)]
	for i in range(5):
		var crown := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = (1.15 + _rng.randf_range(-0.18, 0.18)) * scale_factor
		mesh.height = mesh.radius * 1.35
		mesh.radial_segments = 9
		mesh.rings = 6
		crown.mesh = mesh
		var offset := (
			Vector3(
				_rng.randf_range(-0.85, 0.85),
				trunk_height + _rng.randf_range(0.2, 1.5),
				_rng.randf_range(-0.75, 0.75)
			)
			* scale_factor
		)
		crown.position = at + offset
		crown.material_override = _material(crown_colors[i % crown_colors.size()])
		add_child(crown)


func _make_box_body(
	at: Vector3, size: Vector3, color: Color, parent: Node3D = null
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	if parent == null:
		add_child(body)
	else:
		parent.add_child(body)
	return body


func _make_cylinder_body(at: Vector3, radius: float, height: float, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collider.shape = shape
	body.add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	visual.mesh = mesh
	visual.material_override = _material(color)
	body.add_child(visual)
	add_child(body)
	return body


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	return material


func _spawn_player() -> void:
	player = PLAYER_SCRIPT.new()
	player.game = self
	player.position = Vector3(0.0, 0.05, 14.0)
	player.name = "Player"
	add_child(player)


func _spawn_bots() -> void:
	for i in range(BOT_COUNT):
		var bot = BOT_SCRIPT.new()
		bot.game = self
		bot.target = player
		bot.palette = BOT_SCRIPT.palette_for(i)
		var angle := TAU * float(i) / float(BOT_COUNT) + _rng.randf_range(-0.2, 0.2)
		var radius := _rng.randf_range(24.0, 38.0)
		bot.position = Vector3(cos(angle) * radius, 0.05, sin(angle) * radius)
		bot.name = "Forest Hunter %02d" % (i + 1)
		add_child(bot)
		bots.append(bot)


func _spawn_loot() -> void:
	for i in range(30):
		var angle := _rng.randf_range(0.0, TAU)
		var radius := _rng.randf_range(5.0, MAP_HALF_SIZE - 5.0)
		var position := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		var roll := _rng.randi_range(0, 7)
		if roll == 0:
			_spawn_pickup("wood", _rng.randi_range(18, 35), position)
		elif roll <= 2:
			_spawn_pickup("ammo_light", _rng.randi_range(12, 26), position)
		elif roll == 3:
			_spawn_pickup("healing", 25, position)
		elif roll == 4:
			_spawn_pickup("weapon_shotgun", 30, position)
		elif roll == 5:
			var weapon_ids := ["smg", "sniper_rifle", "pistol"]
			_spawn_pickup("weapon_" + weapon_ids[_rng.randi_range(0, 2)], 30, position)
		elif roll == 6:
			_spawn_pickup("ammo_shells", _rng.randi_range(6, 12), position)
		else:
			_spawn_pickup("ammo_heavy", _rng.randi_range(4, 8), position)


func spawn_pickup(kind: String, amount: int, at: Vector3) -> void:
	_spawn_pickup(kind, amount, at)


func _spawn_pickup(kind: String, amount: int, at: Vector3) -> void:
	var pickup = LOOT_SCRIPT.new()
	pickup.kind = kind
	pickup.amount = amount
	pickup.position = at
	add_child(pickup)
	loot_nodes.append(pickup)


func build_cost(piece: int) -> int:
	return _building.build_cost(piece)


func update_build_preview(
	origin: Vector3, facing: Vector3, piece: int, wood: int, enabled: bool, rotation_y: float
) -> void:
	_building.update_build_preview(origin, facing, piece, wood, enabled, rotation_y)


func place_build_piece(origin: Vector3, facing: Vector3, piece: int, rotation_y: float) -> bool:
	return _building.place_build_piece(origin, facing, piece, rotation_y)


func build_piece_destroyed(piece: PingBuildPiece) -> void:
	_spawn_pickup("wood", piece.resource_yield, piece.global_position)
	refresh_hud()


func bot_died(bot: Node) -> void:
	var drop_position: Vector3 = bot.global_position
	bots.erase(bot)
	_kills += 1
	if is_instance_valid(player):
		player.eliminations = _kills
	_spawn_pickup("ammo", 15, drop_position)
	if bots.is_empty():
		_finish_match(true)
	refresh_hud()


func player_died() -> void:
	_finish_match(false)


func _apply_zone_damage() -> void:
	if is_instance_valid(player):
		var player_distance := Vector2(player.global_position.x, player.global_position.z).length()
		if player_distance > _zone_radius:
			player.take_damage(5.0)
			if _match_over:
				return
	for bot in bots.duplicate():
		if is_instance_valid(bot):
			var distance := Vector2(bot.global_position.x, bot.global_position.z).length()
			if distance > _zone_radius and bot.has_method("take_damage"):
				bot.take_damage(5.0)


func _draw_zone() -> void:
	if _zone_mesh == null:
		return
	_zone_mesh.clear_surfaces()
	_zone_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _zone_material)
	for i in range(97):
		var angle := TAU * float(i) / 96.0
		_zone_mesh.surface_add_vertex(
			Vector3(cos(angle) * _zone_radius, 0.08, sin(angle) * _zone_radius)
		)
	_zone_mesh.surface_end()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18.0, 18.0)
	panel.custom_minimum_size = Vector2(520.0, 220.0)
	panel.visible = false
	_hud_panel = panel
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.045, 0.04, 0.82)
	panel_style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", panel_style)
	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.94, 0.9, 0.77))
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_status_label)
	layer.add_child(panel)
	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.position = Vector2(-12.0, -19.0)
	_crosshair.size = Vector2(24.0, 38.0)
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.add_theme_color_override("font_color", Color(1.0, 0.94, 0.76, 0.92))
	_crosshair.add_theme_font_size_override("font_size", 28)
	_crosshair.visible = false
	layer.add_child(_crosshair)
	_hint_label = Label.new()
	_hint_label.text = (
		"WASD движение · Shift бег · C присесть/скольжение · Space прыжок · "
		+ "мышь обзор · ЛКМ огонь · R перезарядка · 1–5 оружие/деталь · G выбросить · Q стройка"
	)
	_hint_label.position = Vector2(18.0, 670.0)
	_hint_label.size = Vector2(980.0, 28.0)
	_hint_label.add_theme_color_override("font_color", Color(0.9, 0.86, 0.73, 0.9))
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.visible = false
	layer.add_child(_hint_label)
	_ending_label = Label.new()
	_ending_label.set_anchors_preset(Control.PRESET_CENTER)
	_ending_label.position = Vector2(-250.0, -100.0)
	_ending_label.size = Vector2(500.0, 120.0)
	_ending_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ending_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.66))
	_ending_label.add_theme_font_size_override("font_size", 34)
	_ending_label.visible = false
	layer.add_child(_ending_label)
	_restart_button = Button.new()
	_restart_button.text = "ИГРАТЬ СНОВА"
	_restart_button.set_anchors_preset(Control.PRESET_CENTER)
	_restart_button.position = Vector2(-105.0, 35.0)
	_restart_button.size = Vector2(210.0, 54.0)
	_restart_button.visible = false
	_restart_button.pressed.connect(_restart_match)
	layer.add_child(_restart_button)
	_build_menus(layer)
	if DisplayServer.is_touchscreen_available():
		_build_touch_controls(layer)


func _build_menus(layer: CanvasLayer) -> void:
	_main_menu = _make_menu_panel(layer, "MainMenu", Vector2(540.0, 430.0))
	var main_content := VBoxContainer.new()
	main_content.add_theme_constant_override("separation", 12)
	_main_menu.add_child(main_content)
	var title := Label.new()
	title.text = "PING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.36))
	title.add_theme_font_size_override("font_size", 48)
	main_content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "ОХОТА ЗА ОЧАГОМ"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 23)
	main_content.add_child(subtitle)
	var story := Label.new()
	story.text = (
		"Лес затягивает туманом. Собирай припасы, строй укрытия "
		+ "и переживи охотников у последнего очага."
	)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_content.add_child(story)
	var controls := Label.new()
	controls.text = (
		"WASD — ходьба   Shift — бег   C — присесть/скольжение   Space — прыжок\n"
		+ "Мышь — обзор   ЛКМ — огонь   R — перезарядка   1–5 — оружие   G — выбросить\n"
		+ "Q — стройка   1–5 в режиме стройки — элемент   E/колесо — поворот   Esc — пауза"
	)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_color_override("font_color", Color(0.82, 0.85, 0.78))
	main_content.add_child(controls)
	_start_button = Button.new()
	_start_button.text = "НАЧАТЬ МАТЧ"
	_start_button.custom_minimum_size = Vector2(0.0, 54.0)
	_start_button.pressed.connect(_start_match)
	main_content.add_child(_start_button)
	var offline := Label.new()
	offline.text = "Одиночная арена · 12 охотников · без сети"
	offline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	offline.add_theme_color_override("font_color", Color(0.68, 0.74, 0.65))
	main_content.add_child(offline)

	_pause_menu = _make_menu_panel(layer, "PauseMenu", Vector2(420.0, 290.0))
	_pause_menu.visible = false
	var pause_content := VBoxContainer.new()
	pause_content.add_theme_constant_override("separation", 14)
	_pause_menu.add_child(pause_content)
	var pause_title := Label.new()
	pause_title.text = "ПАУЗА"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 34)
	pause_content.add_child(pause_title)
	var resume_button := Button.new()
	resume_button.text = "ПРОДОЛЖИТЬ"
	resume_button.pressed.connect(toggle_pause)
	pause_content.add_child(resume_button)
	var restart_button := Button.new()
	restart_button.text = "НАЧАТЬ ЗАНОВО"
	restart_button.pressed.connect(_restart_match)
	pause_content.add_child(restart_button)
	var menu_button := Button.new()
	menu_button.text = "В ГЛАВНОЕ МЕНЮ"
	menu_button.pressed.connect(_return_to_main_menu)
	pause_content.add_child(menu_button)


func _make_menu_panel(
	layer: CanvasLayer, panel_name: String, panel_size: Vector2
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = -panel_size * 0.5
	panel.size = panel_size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.045, 0.04, 0.96)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 24.0
	style.content_margin_bottom = 24.0
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	return panel


func _build_touch_controls(layer: CanvasLayer) -> void:
	_touch_controls = Control.new()
	_touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_touch_controls)
	_add_touch_button(
		_touch_controls, "▲", Control.PRESET_BOTTOM_LEFT, Vector2(92.0, -194.0), "move_forward"
	)
	_add_touch_button(
		_touch_controls, "◀", Control.PRESET_BOTTOM_LEFT, Vector2(22.0, -124.0), "move_left"
	)
	_add_touch_button(
		_touch_controls, "▶", Control.PRESET_BOTTOM_LEFT, Vector2(162.0, -124.0), "move_right"
	)
	_add_touch_button(
		_touch_controls, "▼", Control.PRESET_BOTTOM_LEFT, Vector2(92.0, -54.0), "move_back"
	)
	var fire_button := _add_touch_button(
		_touch_controls, "ОГОНЬ", Control.PRESET_BOTTOM_RIGHT, Vector2(-112.0, -168.0), "fire"
	)
	fire_button.button_down.connect(player.fire_action)
	var jump_button := _add_touch_button(
		_touch_controls, "ПРЫЖОК", Control.PRESET_BOTTOM_RIGHT, Vector2(-202.0, -92.0)
	)
	jump_button.pressed.connect(player.jump)
	var build_button := _add_touch_button(
		_touch_controls, "СТРОЙКА", Control.PRESET_BOTTOM_RIGHT, Vector2(-112.0, -92.0)
	)
	build_button.pressed.connect(player.toggle_build_mode)
	var place_button := _add_touch_button(
		_touch_controls, "ПОСТАВИТЬ", Control.PRESET_BOTTOM_RIGHT, Vector2(-202.0, -168.0)
	)
	place_button.pressed.connect(player.place_from_touch)
	var cycle_button := _add_touch_button(
		_touch_controls, "ЭЛЕМЕНТ", Control.PRESET_BOTTOM_RIGHT, Vector2(-292.0, -130.0)
	)
	cycle_button.pressed.connect(player.cycle_build_piece)
	_add_touch_button(
		_touch_controls, "ПРИСЕСТЬ", Control.PRESET_BOTTOM_RIGHT, Vector2(-292.0, -56.0), "crouch"
	)
	var weapon_button := _add_touch_button(
		_touch_controls, "ОРУЖИЕ", Control.PRESET_BOTTOM_RIGHT, Vector2(-292.0, -204.0)
	)
	weapon_button.pressed.connect(player.cycle_weapon)
	var rotate_button := _add_touch_button(
		_touch_controls, "ПОВОРОТ", Control.PRESET_BOTTOM_RIGHT, Vector2(-292.0, -278.0)
	)
	rotate_button.pressed.connect(player.rotate_build_piece)
	_touch_controls.visible = false


func _add_touch_button(
	layer: Control, text: String, corner: Control.LayoutPreset, offset: Vector2, action: String = ""
) -> Button:
	var button := Button.new()
	button.text = text
	button.set_anchors_preset(corner)
	button.position = offset
	button.size = Vector2(78.0, 62.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	button.modulate = Color(1.0, 1.0, 1.0, 0.82)
	if not action.is_empty():
		button.button_down.connect(func(): Input.action_press(action))
		button.button_up.connect(func(): Input.action_release(action))
	layer.add_child(button)
	return button


func refresh_hud() -> void:
	if _status_label == null or not is_instance_valid(player):
		return
	var zone_message := "Круг углей: %.0f м" % _zone_radius
	if _elapsed < 25.0:
		zone_message = "Туман сгустится через %d с" % int(ceil(25.0 - _elapsed))
	var build_message := "Стройка: ВЫКЛ · Q переключить"
	if player.build_mode:
		var names := ["стена", "пол", "лестница", "крыша", "опора"]
		var costs := [30, 24, 32, 24, 18]
		build_message = (
			"Стройка: %s · %d дерева · 1–5 выбрать · E/колесо повернуть"
			% [names[player.build_piece], costs[player.build_piece]]
		)
	var status_template := (
		"PING  /  ОХОТА ЗА ОЧАГОМ\nЗдоровье: %d / 100\n"
		+ "Охотников осталось: %d    Устранено: %d\n"
		+ "Патроны: %s    Дерево: %d\n%s\n%s\n%s"
	)
	_status_label.text = (
		status_template
		% [
			int(ceil(player.health)),
			bots.size(),
			_kills,
			player.get_ammo_status(),
			player.wood,
			zone_message,
			build_message,
			player.get_inventory_summary()
		]
	)


func _start_match() -> void:
	if _match_over:
		return
	_match_started = true
	_match_paused = false
	_main_menu.visible = false
	_pause_menu.visible = false
	_hud_panel.visible = true
	_crosshair.visible = true
	_hint_label.visible = true
	if is_instance_valid(_touch_controls):
		_touch_controls.visible = DisplayServer.is_touchscreen_available()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	refresh_hud()


func toggle_pause() -> void:
	if not _match_started or _match_over:
		return
	_match_paused = not _match_paused
	_pause_menu.visible = _match_paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _match_paused else Input.MOUSE_MODE_CAPTURED


func _return_to_main_menu() -> void:
	get_tree().reload_current_scene()


func _finish_match(won: bool) -> void:
	if _match_over:
		return
	_match_over = true
	_match_paused = false
	_pause_menu.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_ending_label):
		_ending_label.text = "ОЧАГ УЦЕЛЕЛ" if won else "ТУМАН ПОГЛОТИЛ ТЕБЯ"
		_ending_label.visible = true
	if is_instance_valid(_restart_button):
		_restart_button.visible = true


func _restart_match() -> void:
	for bot in bots.duplicate():
		if is_instance_valid(bot):
			bot.queue_free()
	bots.clear()
	for pickup in loot_nodes.duplicate():
		if is_instance_valid(pickup):
			pickup.queue_free()
	loot_nodes.clear()
	_kills = 0
	_elapsed = 0.0
	_zone_radius = 46.0
	_zone_damage_clock = 0.0
	_match_over = false
	_match_paused = false
	_match_started = true
	player.health = 100.0
	player.wood = 180
	player.reset_inventory()
	player.eliminations = 0
	player.build_mode = false
	player.build_piece = 0
	player.build_rotation = 0.0
	_building.reset()
	player.reset_movement()
	player.position = Vector3(0.0, 0.05, 14.0)
	player.rotation = Vector3.ZERO
	player._pitch = -0.12
	player._pivot.rotation.x = -0.12
	player.velocity = Vector3.ZERO
	_ending_label.visible = false
	_restart_button.visible = false
	_spawn_bots()
	_spawn_loot()
	_draw_zone()
	_main_menu.visible = false
	_pause_menu.visible = false
	_hud_panel.visible = true
	_crosshair.visible = true
	_hint_label.visible = true
	if is_instance_valid(_touch_controls):
		_touch_controls.visible = DisplayServer.is_touchscreen_available()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	refresh_hud()
