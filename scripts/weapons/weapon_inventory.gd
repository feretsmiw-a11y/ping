class_name PingWeaponInventory
extends Node

const ASSAULT_RIFLE = preload("res://resources/weapons/assault_rifle.tres")
const SHOTGUN = preload("res://resources/weapons/shotgun.tres")
const SMG = preload("res://resources/weapons/smg.tres")
const SNIPER_RIFLE = preload("res://resources/weapons/sniper_rifle.tres")
const PISTOL = preload("res://resources/weapons/pistol.tres")
const WEAPON_BY_ID := {
	"assault_rifle": ASSAULT_RIFLE,
	"shotgun": SHOTGUN,
	"smg": SMG,
	"sniper_rifle": SNIPER_RIFLE,
	"pistol": PISTOL
}
const RESERVE_LIMIT := 300

var player: CharacterBody3D
var slots: Array = []
var magazines: Array[int] = []
var reserves: Dictionary = {}
var active_slot := 0
var reload_left := 0.0
var shot_cooldown := 0.0
var _rng := RandomNumberGenerator.new()


func configure(character: CharacterBody3D) -> void:
	player = character
	_rng.randomize()
	reset_loadout()


func reset_loadout() -> void:
	slots = [ASSAULT_RIFLE, null, null, null, PISTOL]
	magazines = [ASSAULT_RIFLE.magazine_size, 0, 0, 0, PISTOL.magazine_size]
	reserves = {"light": 120, "shells": 0, "medium": 0, "heavy": 0}
	active_slot = 0
	reload_left = 0.0
	shot_cooldown = 0.0


func physics_tick(delta: float, wants_to_fire: bool) -> void:
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			_finish_reload()
	if wants_to_fire and current_weapon() != null and current_weapon().automatic:
		fire()


func current_weapon() -> PingWeaponDefinition:
	if active_slot < 0 or active_slot >= slots.size():
		return null
	return slots[active_slot] as PingWeaponDefinition


func switch_slot(slot: int) -> void:
	if slot < 0 or slot >= slots.size() or slots[slot] == null:
		return
	active_slot = slot
	reload_left = 0.0
	refresh_weapon_visual()
	if is_instance_valid(player) and player.has_method("refresh_game_hud"):
		player.call("refresh_game_hud")


func refresh_weapon_visual() -> void:
	var weapon := current_weapon()
	if weapon != null and is_instance_valid(player) and player.has_method("set_weapon_visual"):
		player.call("set_weapon_visual", String(weapon.weapon_id))


func cycle_slot(direction: int) -> void:
	for step in range(1, slots.size() + 1):
		var candidate := posmod(active_slot + direction * step, slots.size())
		if slots[candidate] != null:
			switch_slot(candidate)
			return


func fire() -> void:
	var weapon := current_weapon()
	if weapon == null or shot_cooldown > 0.0 or reload_left > 0.0:
		return
	if magazines[active_slot] <= 0:
		reload()
		return
	magazines[active_slot] -= 1
	shot_cooldown = weapon.fire_interval
	var camera := (
		player.get_node_or_null("CameraPivot/ThirdPersonSpringArm/PlayerCamera") as Camera3D
	)
	if camera == null:
		return
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var first_impact := origin + direction * weapon.max_distance
	var found_impact := false
	for _pellet_index in range(weapon.pellets):
		var spread_vector := (
			direction
			+ camera.global_transform.basis.x * _rng.randf_range(-weapon.spread, weapon.spread)
			+ camera.global_transform.basis.y * _rng.randf_range(-weapon.spread, weapon.spread)
		)
		var spread_direction := spread_vector.normalized()
		var target := origin + spread_direction * weapon.max_distance
		var query := PhysicsRayQueryParameters3D.create(origin, target)
		query.exclude = [player.get_rid()]
		var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		if not found_impact:
			first_impact = hit.position
			found_impact = true
		var collider: Object = hit.get("collider")
		if collider != null and collider.has_method("take_damage"):
			collider.take_damage(weapon.damage)
	if player.has_method("_show_shot_effect"):
		player.call("_show_shot_effect", origin, first_impact)
	_refresh_hud()


func reload() -> void:
	var weapon := current_weapon()
	if weapon == null or reload_left > 0.0:
		return
	if magazines[active_slot] >= weapon.magazine_size:
		return
	if int(reserves.get(String(weapon.ammo_type), 0)) <= 0:
		return
	reload_left = weapon.reload_time
	_refresh_hud()


func _finish_reload() -> void:
	var weapon := current_weapon()
	if weapon == null:
		return
	var ammo_type := String(weapon.ammo_type)
	var needed := weapon.magazine_size - magazines[active_slot]
	var loaded: int = mini(needed, int(reserves.get(ammo_type, 0)))
	magazines[active_slot] += loaded
	reserves[ammo_type] = int(reserves.get(ammo_type, 0)) - loaded
	_refresh_hud()


func add_ammo(ammo_type: String, amount: int) -> bool:
	var normalized_type := ammo_type.trim_prefix("ammo_")
	if normalized_type == "ammo":
		var weapon := current_weapon()
		if weapon == null:
			return false
		normalized_type = String(weapon.ammo_type)
	if not reserves.has(normalized_type) or amount <= 0:
		return false
	var reserve_before := int(reserves[normalized_type])
	reserves[normalized_type] = mini(RESERVE_LIMIT, reserve_before + amount)
	if int(reserves[normalized_type]) == reserve_before:
		return false
	_refresh_hud()
	return true


func add_weapon(weapon_id: String, loaded_ammo: int) -> bool:
	if not WEAPON_BY_ID.has(weapon_id):
		return false
	var weapon: PingWeaponDefinition = WEAPON_BY_ID[weapon_id]
	for slot in range(slots.size()):
		if (
			slots[slot] != null
			and (slots[slot] as PingWeaponDefinition).weapon_id == weapon.weapon_id
		):
			return add_ammo(String(weapon.ammo_type), maxi(1, loaded_ammo))
	for slot in range(slots.size()):
		if slots[slot] == null:
			slots[slot] = weapon
			magazines[slot] = clampi(loaded_ammo, 0, weapon.magazine_size)
			switch_slot(slot)
			return true
	return false


func drop_active() -> Dictionary:
	if current_weapon() == null:
		return {}
	var occupied := 0
	for weapon in slots:
		if weapon != null:
			occupied += 1
	if occupied <= 1:
		return {}
	var dropped_slot := active_slot
	var dropped := {
		"weapon_id": String(current_weapon().weapon_id), "loaded_ammo": magazines[dropped_slot]
	}
	slots[dropped_slot] = null
	magazines[dropped_slot] = 0
	reload_left = 0.0
	for slot in range(slots.size()):
		if slots[slot] != null:
			switch_slot(slot)
			break
	return dropped


func reset() -> void:
	reset_loadout()
	refresh_weapon_visual()
	_refresh_hud()


func ammo_status() -> String:
	var weapon := current_weapon()
	if weapon == null:
		return "Нет оружия"
	if reload_left > 0.0:
		return "%s: перезарядка…" % weapon.display_name
	var reserve := int(reserves.get(String(weapon.ammo_type), 0))
	return "%d / %d" % [magazines[active_slot], reserve]


func inventory_summary() -> String:
	var entries: PackedStringArray = []
	for slot in range(slots.size()):
		var weapon := slots[slot] as PingWeaponDefinition
		var name := "—" if weapon == null else weapon.display_name
		if slot == active_slot:
			name = "[%s]" % name
		entries.append("%d:%s" % [slot + 1, name])
	return "Слоты " + "  ".join(entries)


func _refresh_hud() -> void:
	if is_instance_valid(player) and player.has_method("refresh_game_hud"):
		player.call("refresh_game_hud")
