
class_name AreaDamageEffect extends WeaponEffect

@export var radius := 64.0
@export var affect_allies := false

@export var visualImpactEffect : PackedScene

func execute(source : Entity, target : Entity, weapon : Weapon, world : World) -> void:
	var impact_pos := _get_center(target)

	if visualImpactEffect != null:
		var visual := visualImpactEffect.instantiate() as Node2D
		assert(visual != null, "Visual impact effect must have a Node2D root.")

		world.add_child(visual)
		visual.global_position = impact_pos

	for unit : Unit in world.allUnits.duplicate():
		if not is_instance_valid(unit) or unit == source:
			continue
		if not affect_allies and unit.team == source.team:
			continue
		if not weapon.canTarget(unit):
			continue
		
		var distance := impact_pos.distance_to(unit.global_position) - unit.radius

		if distance <= radius:
			world.damageEntity(unit, weapon.damage, source)

	for building : Building in world.allBuildings.duplicate():
		if not is_instance_valid(building) or building == source:
			continue
		if building is SpyleonDeposit:
			continue
		if not affect_allies and building.team == source.team:
			continue
		if not weapon.canTarget(building):
			continue

		var rect := Rect2(building.global_position, Vector2(building.size))
		var closest := impact_pos.clamp(rect.position, rect.end)
		var distance := impact_pos.distance_to(closest)

		if distance <= radius:
			world.damageEntity(building, weapon.damage, source)


func _get_center(entity : Entity) -> Vector2:
	if entity is Building:
		var building := entity as Building
		return building.global_position + Vector2(building.size) * 0.5

	return entity.global_position
