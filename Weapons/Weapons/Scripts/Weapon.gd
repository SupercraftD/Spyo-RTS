class_name Weapon extends Resource

@export var weaponName : StringName

@export var damage := 2
@export var attack_range := 32.0
@export var cooldown_ticks := 30

@export var can_target_units := true
@export var can_target_buildings := true

@export var effect : WeaponEffect

func canTarget(target : Entity) -> bool:
	if target is Unit:
		return can_target_units
	if target is Building:
		return can_target_buildings
	return false
