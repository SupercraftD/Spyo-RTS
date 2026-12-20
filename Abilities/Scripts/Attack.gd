
class_name AttackAbility extends Ability

enum PHASE { TO_TARGET, ATTACKING }

const REPATH_DISTANCE_SQ := 256.0


func canExecute(unit : Entity, world : World) -> bool:
	return unit is Unit and not (unit as Unit).weapons.is_empty()


func queue(entity : Entity, world : World, details : Dictionary) -> void:
	if not details.has("target"):
		details.target = world.getAttackTargetAt(details.targetPos, entity.team)


func start(unit : Entity, world : World, details : Dictionary) -> void:
	var attacker := unit as Unit
	var target := details.target as Entity

	details.attack_timer = 0
	details.path_failed = false

	assert(attacker.weapon_cooldowns.size() == attacker.weapons.size())

	if not _is_valid_target(target, attacker, world):
		details.path_failed = true
		return

	if _get_weapon_indices(attacker, target).is_empty():
		details.path_failed = true
		return

	if _is_in_range(attacker, target, _get_weapon_indices(attacker, target)):
		details.phase = PHASE.ATTACKING
	else:
		details.phase = PHASE.TO_TARGET
		if not _set_path(attacker, world, details, target):
			details.path_failed = true


func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	
	if not is_instance_valid(details.target):
		return true
	
	var attacker : Unit = unit
	var target : Entity = details.target

	if details.path_failed:
		return true

	if not _is_valid_target(target, attacker, world):
		return true

	var weapon_indices := _get_weapon_indices(attacker, target)

	if weapon_indices.is_empty():
		return true

	match details.phase:
		PHASE.TO_TARGET:
			if _is_in_range(attacker, target, weapon_indices):
				details.phase = PHASE.ATTACKING
				details.vel = Vector2.ZERO
				return false

			if not attacker.playAnim("run"):
				attacker.playAnim("idle")

			if target.global_position.distance_squared_to(details.path_target_pos) > REPATH_DISTANCE_SQ:
				if not _set_path(attacker, world, details, target):
					return true

			if MoveAbility.moveStep(attacker, world, details):
				if _is_in_range(attacker, target, weapon_indices):
					details.phase = PHASE.ATTACKING
					details.vel = Vector2.ZERO
				elif not _set_path(attacker, world, details, target):
					return true

		PHASE.ATTACKING:
			if not _is_in_range(attacker, target, weapon_indices):
				details.phase = PHASE.TO_TARGET
				if not _set_path(attacker, world, details, target):
					return true
				return false

			attacker.playAnim("attack")

			for i in weapon_indices:
				var weapon := attacker.weapons[i]

				if _distance_to_target(attacker, target) > weapon.attack_range:
					continue

				if attacker.weapon_cooldowns[i] > 0:
					continue

				attacker.weapon_cooldowns[i] = maxi(weapon.cooldown_ticks, 1)
				weapon.effect.execute(attacker, target, weapon, world)

				if not _is_valid_target(target, attacker, world):
					return true

	return false


func _get_weapon_indices(unit : Unit, target : Entity) -> Array[int]:
	var result : Array[int] = []

	for i in range(unit.weapons.size()):
		var weapon := unit.weapons[i]
		assert(weapon != null)

		if weapon.canTarget(target):
			result.append(i)

	return result


func _get_max_range(unit : Unit, weapon_indices : Array[int]) -> float:
	var result := 0.0

	for i in weapon_indices:
		result = maxf(result, unit.weapons[i].attack_range)

	return result


func _is_valid_target(target : Entity, attacker : Unit, world : World) -> bool:
	if target == null or not is_instance_valid(target):
		return false

	if target is Unit:
		return target in world.allUnits

	if target is Building:
		return target in world.allBuildings and not target is SpyleonDeposit

	return false


func _distance_to_target(attacker : Unit, target : Entity) -> float:
	if target is Unit:
		var other := target as Unit
		return attacker.global_position.distance_to(other.global_position) - attacker.radius - other.radius

	var building := target as Building
	var rect := Rect2(building.global_position, Vector2(building.size))
	var closest := attacker.global_position.clamp(rect.position, rect.end)

	return attacker.global_position.distance_to(closest) - attacker.radius


func _is_in_range(attacker : Unit, target : Entity, weapon_indices : Array[int]) -> bool:
	var distance := _distance_to_target(attacker, target)

	for i in weapon_indices:
		if distance <= attacker.weapons[i].attack_range:
			return true

	return false


func _set_path(attacker : Unit, world : World, details : Dictionary, target : Entity) -> bool:
	var weapon_indices := _get_weapon_indices(attacker, target)
	var attack_range := _get_max_range(attacker, weapon_indices)
	var target_pos := _get_approach_position(attacker, target, attack_range)

	var info := MoveAbility.pathfind(attacker, world, target_pos)
	var path : PackedVector2Array = info.path

	if path.is_empty() and not _is_in_range(attacker, target, weapon_indices):
		push_error("AttackAbility: No navigation path to target.")
		return false

	details.path = path
	details.idx = info.idx
	details.vel = Vector2.ZERO
	details.path_target_pos = target.global_position

	return true


func _get_approach_position(unit : Unit, target : Entity, attack_range : float) -> Vector2:
	var stand_off := unit.radius + maxf(0.0, attack_range - 24.0)

	if target is Unit:
		var other := target as Unit
		var direction := unit.global_position - other.global_position

		if direction.length_squared() <= 0.0001:
			direction = Vector2.RIGHT

		return other.global_position + direction.normalized() * (other.radius + stand_off)

	var building := target as Building
	var rect := Rect2(building.global_position, Vector2(building.size))
	var pos := unit.global_position
	var boundary := pos.clamp(rect.position, rect.end)
	var outward := pos - boundary

	if rect.has_point(pos) or outward.length_squared() <= 0.0001:
		var left_dist := absf(pos.x - rect.position.x)
		var right_dist := absf(pos.x - rect.end.x)
		var top_dist := absf(pos.y - rect.position.y)
		var bottom_dist := absf(pos.y - rect.end.y)

		if left_dist <= right_dist and left_dist <= top_dist and left_dist <= bottom_dist:
			boundary = Vector2(rect.position.x, pos.y)
			outward = Vector2.LEFT
		elif right_dist <= top_dist and right_dist <= bottom_dist:
			boundary = Vector2(rect.end.x, pos.y)
			outward = Vector2.RIGHT
		elif top_dist <= bottom_dist:
			boundary = Vector2(pos.x, rect.position.y)
			outward = Vector2.UP
		else:
			boundary = Vector2(pos.x, rect.end.y)
			outward = Vector2.DOWN

	return boundary + outward.normalized() * stand_off


func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	return PROMPTS.POSITION


func cancel(unit : Entity, world : World) -> void:
	pass


func wrapup(entity : Entity, world : World, details : Dictionary) -> void:
	(entity as Unit).playAnim("idle")
