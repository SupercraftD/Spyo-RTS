class_name AttackMoveAbility extends AttackAbility

const TARGET_SCAN_INTERVAL := 6

func queue(entity: Entity, world: World, details: Dictionary) -> void:
	pass


func start(unit: Entity, world: World, details: Dictionary) -> void:
	var info := MoveAbility.pathfind(unit, world, details.targetPos)
	details.path = info.path
	details.idx = info.idx
	details.vel = Vector2.ZERO
	details.scan_timer = 0
	details.attack = {}


func tick(entity: Entity, world: World, details: Dictionary) -> bool:
	if not (entity is Unit):
		return true

	var unit := entity as Unit

	if not details.attack.is_empty():
		if super.tick(unit, world, details.attack):
			details.attack = {}
			var info := MoveAbility.pathfind(unit, world, details.targetPos)
			details.path = info.path
			details.idx = info.idx
			details.vel = Vector2.ZERO
			details.scan_timer = 0
		return false

	details.scan_timer -= 1

	if details.scan_timer <= 0:
		details.scan_timer = TARGET_SCAN_INTERVAL

		var closest_target: Entity
		var closest_distance := INF

		for entities in [world.allUnits, world.allBuildings]:
			for target: Entity in entities:
				if not is_instance_valid(target) or target.team == unit.team or target.team == 0:
					continue
				if _get_weapon_indices(unit, target).is_empty():
					continue

				var distance := maxf(_distance_to_target(unit, target), 0.0)
				if distance > unit.targetSight:
					continue

				if closest_target == null or distance < closest_distance or (distance == closest_distance and target.sim_id < closest_target.sim_id):
					closest_target = target
					closest_distance = distance

		if closest_target != null:
			details.vel = Vector2.ZERO
			details.attack = {target = closest_target}
			super.start(unit, world, details.attack)
			return false

	if not unit.playAnim("run"):
		unit.playAnim("idle")

	return MoveAbility.moveStep(unit, world, details)
