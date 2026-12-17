class_name PingWeaponDefinition
extends Resource

@export var weapon_id: StringName = &""
@export var display_name := "Weapon"
@export_enum("Pistol", "Shotgun", "SMG", "Assault Rifle", "Sniper Rifle") var category := "Pistol"
@export_enum("light", "shells", "medium", "heavy") var ammo_type := "light"
@export_range(1.0, 200.0, 1.0) var damage := 20.0
@export_range(0.03, 3.0, 0.01) var fire_interval := 0.25
@export_range(1, 100, 1) var magazine_size := 15
@export_range(0.1, 8.0, 0.05) var reload_time := 1.2
@export_range(10.0, 300.0, 1.0) var max_distance := 80.0
@export_range(1, 16, 1) var pellets := 1
@export_range(0.0, 0.2, 0.001) var spread := 0.0
@export var automatic := false
@export_enum("Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic") var rarity := 0
