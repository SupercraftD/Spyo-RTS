class_name DirectDamageEffect extends WeaponEffect

func execute(source : Entity, target : Entity, weapon : Weapon, world : World) -> void:
	world.damageEntity(target, weapon.damage, source)
