class_name Weapon extends Resource

@export var weaponName : StringName

@export var damage := 2
@export var attack_range := 32.0
@export var cooldown_ticks := 30

@export var can_target_units := true
@export var can_target_buildings := true

@export var can_target_air := false
@export var can_target_ground := true

@export var effect : WeaponEffect

func canTarget(target : Entity) -> bool:
	if target is Unit:
		if not target.isFlying:
			return can_target_units and can_target_ground
		else:
			return can_target_units and can_target_air
	if target is Building:
		if not target.isFlying:
			return can_target_buildings and can_target_ground
		else:
			return can_target_buildings and can_target_air
	
	return false
