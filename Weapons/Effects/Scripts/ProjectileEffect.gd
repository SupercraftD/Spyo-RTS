class_name ProjectileEffect extends WeaponEffect

@export var projectile_scene: PackedScene


func execute(source : Entity, target : Entity, weapon : Weapon, world : World) -> void:
	assert(projectile_scene != null)

	world.spawn_projectile(projectile_scene, source, target, weapon)
