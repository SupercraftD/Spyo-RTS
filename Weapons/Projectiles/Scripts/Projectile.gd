class_name Projectile extends Node2D

@export var speed := 8.0
@export var impact_effect: WeaponEffect

var sim_id: int = -1

var source_id: int = -1
var target_id: int = -1
var weapon_idx: int =-1

var source: Entity
var target: Entity
var weapon: Weapon

func _network_spawn(data: Dictionary) -> void:
	add_to_group("network_sync")

	sim_id = data.sim_id
	source_id = data.source
	target_id = data.target
	weapon_idx = data.weapon

	source = null
	target = null
	weapon = null

func launch() -> void:

	global_position = source.global_position


func tick(world : World) -> void:
	
	resolve_references(world)
	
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
	if is_instance_valid(source) and is_instance_valid(target):
		impact_effect.execute(source, target, weapon, world)
	_despawn(world)


func _despawn(world : World) -> void:
	if is_queued_for_deletion():
		return

	world.destroyProjectile(self)

func _save_state() -> Dictionary:
	return {
		"global_position": global_position,
		"rotation": rotation
	}


func _load_state(state: Dictionary) -> void:
	global_position = state.global_position
	rotation = state.rotation

func resolve_references(world: World) -> void:
	var resolved_source := world.entities_by_id.get(source_id) as Entity
	var resolved_target := world.entities_by_id.get(target_id) as Entity

	if resolved_source != null:
		source = resolved_source

	if resolved_target != null:
		target = resolved_target

	if is_instance_valid(source) and weapon_idx >= 0 and weapon_idx < source.weapons.size():
		weapon = source.weapons[weapon_idx]
