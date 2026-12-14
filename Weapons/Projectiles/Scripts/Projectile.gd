class_name Projectile extends Node2D

@export var speed := 8.0
@export var impact_effect: WeaponEffect

var source: Entity
var target: Entity
var weapon: Weapon


func launch(source_entity : Entity, target_entity : Entity, weapon_data : Weapon) -> void:
	assert(source_entity != null and is_instance_valid(source_entity))
	assert(target_entity != null and is_instance_valid(target_entity))
	assert(weapon_data != null)
	assert(speed > 0.0)
	assert(impact_effect != null)

	source = source_entity
	target = target_entity
	weapon = weapon_data

	global_position = source.global_position


func tick(world : World) -> void:
	if not _is_valid_target(world):
		_despawn(world)
		return

	var target_pos := _get_target_point()
	var direction := target_pos - global_position
	var distance := direction.length()

	if distance <= 0.0001:
		_impact(world)
		return

	direction = direction.normalized()

	var target_radius := 0.0
	if target is Unit:
		target_radius = (target as Unit).radius

	var distance_to_impact := maxf(0.0, distance - target_radius)

	rotation = direction.angle()

	if distance_to_impact <= speed:
		global_position += direction * distance_to_impact
		_impact(world)
	else:
		global_position += direction * speed


func _get_target_point() -> Vector2:
	if target is Building:
		var building := target as Building
		var rect := Rect2(building.global_position, Vector2(building.size))
		return global_position.clamp(rect.position, rect.end)

	return target.global_position


func _is_valid_target(world : World) -> bool:
	if not is_instance_valid(target):
		return false

	if target is Unit:
		return target in world.allUnits

	if target is Building:
		return target in world.allBuildings and not target is SpyleonDeposit

	return false


func _impact(world : World) -> void:
	impact_effect.execute(source, target, weapon, world)
	_despawn(world)


func _despawn(world : World) -> void:
	if is_queued_for_deletion():
		return

	world.destroyProjectile(self)
