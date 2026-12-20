
class_name MineAbility extends Ability

enum PHASE { TO_DEPOSIT, MINING, TO_DROPOFF }

const ARRIVAL_DIST_SQ := 256.0
const DROP_OFF_CLEARANCE := 4.0
const MINE_RANGE := 60.0

func canExecute(unit : Entity, world : World) -> bool:
	return unit is Unit


func queue(entity : Entity, world : World, details : Dictionary) -> void:
	var unit := entity as Unit
	assert(unit != null)

	var clicked_pos : Vector2 = details.get("targetPos", entity.global_position)
	var deposit := _find_deposit_at_position(world, clicked_pos)

	details["deposit"] = deposit
	details["dropoff"] = null
	details["target_slot_pos"] = Vector2.ZERO
	details["phase"] = PHASE.TO_DROPOFF if unit.carried_spyleons > 0 else PHASE.TO_DEPOSIT
	details["mine_timer"] = 0
	details["path_failed"] = false
	details["path_phase"] = -1

	if deposit != null:
		details["target_slot_pos"] = deposit.get_best_perimeter_point(unit.global_position, world, unit)


func start(unit : Entity, world : World, details : Dictionary) -> void:
	var miner := unit as Unit
	assert(miner != null)

	details["mine_timer"] = 0
	details["path_failed"] = false

	if miner.carried_spyleons > 0:
		details["phase"] = PHASE.TO_DROPOFF
		_begin_dropoff_travel(miner, world, details)
	else:
		details["phase"] = PHASE.TO_DEPOSIT
		_begin_deposit_travel(miner, world, details)

func _is_in_range(unit : Unit, building : Building) -> bool:
	var rect := Rect2(building.global_position, Vector2(building.size))
	var closest := unit.global_position.clamp(rect.position, rect.end)
	return unit.global_position.distance_squared_to(closest) <= MINE_RANGE * MINE_RANGE

func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	var miner := unit as Unit
	assert(miner != null)

	if details["path_failed"]:
		return true

	match details["phase"]:
		PHASE.TO_DEPOSIT:
			return _tick_to_deposit(miner, world, details)
		PHASE.MINING:
			return _tick_mining(miner, world, details)
		PHASE.TO_DROPOFF:
			return _tick_to_dropoff(miner, world, details)
		_:
			push_error("MineAbility: Unknown phase.")
			return true


func _tick_to_deposit(unit : Unit, world : World, details : Dictionary) -> bool:
	var deposit := details.get("deposit") as SpyleonDeposit

	if not _is_valid_deposit(deposit, world):
		if unit.carried_spyleons > 0:
			details["phase"] = PHASE.TO_DROPOFF
			return false

		if not _begin_deposit_travel(unit, world, details):
			return true

	elif details.get("path_phase", -1) != PHASE.TO_DEPOSIT:
		if not _begin_deposit_travel(unit, world, details):
			return true

	if MoveAbility.moveStep(unit, world, details, true) and _is_in_range(unit, deposit):
		details["phase"] = PHASE.MINING
		details["mine_timer"] = 0
		details["vel"] = Vector2.ZERO

	return false


func _tick_mining(unit : Unit, world : World, details : Dictionary) -> bool:
	var deposit := details.get("deposit") as SpyleonDeposit

	if not _is_valid_deposit(deposit, world):
		if unit.carried_spyleons > 0:
			details["phase"] = PHASE.TO_DROPOFF
			return false

		details["phase"] = PHASE.TO_DEPOSIT
		if not _begin_deposit_travel(unit, world, details):
			return true
		return false

	details["mine_timer"] += 1

	if details["mine_timer"] < deposit.harvest_ticks:
		return false

	var active_miners := _count_active_miners(deposit, world)
	var yield_amount := deposit.get_saturation_yield(active_miners)
	var capacity := maxi(0, unit.max_carry - unit.carried_spyleons)
	var amount := mini(yield_amount, mini(capacity, deposit.remaining_spyleons))

	if amount <= 0:
		if unit.carried_spyleons > 0:
			details["phase"] = PHASE.TO_DROPOFF
			return false
		return true

	deposit.remaining_spyleons -= amount
	unit.carried_spyleons += amount

	details["phase"] = PHASE.TO_DROPOFF
	details["mine_timer"] = 0

	return false


func _tick_to_dropoff(unit : Unit, world : World, details : Dictionary) -> bool:
	if unit.carried_spyleons <= 0:
		details["phase"] = PHASE.TO_DEPOSIT
		if not _begin_deposit_travel(unit, world, details):
			return true
		return false

	var dropoff := details.get("dropoff") as TradeShip

	if not _is_valid_dropoff(dropoff, unit, world) or details.get("path_phase", -1) != PHASE.TO_DROPOFF:
		if not _begin_dropoff_travel(unit, world, details):
			return false

	if MoveAbility.moveStep(unit, world, details, true) and _is_in_range(unit, dropoff):
		var player := world.getMyPlayer(unit.team)
		assert(player != null)

		player.spyleons += unit.carried_spyleons
		unit.carried_spyleons = 0

		details["phase"] = PHASE.TO_DEPOSIT

		if not _begin_deposit_travel(unit, world, details):
			return true

	return false


func _find_deposit_at_position(world : World, pos : Vector2) -> SpyleonDeposit:
	var best : SpyleonDeposit = null
	var best_dist_sq := INF

	for b : Building in world.allBuildings:
		if not (b is SpyleonDeposit):
			continue

		var deposit := b as SpyleonDeposit
		if deposit.remaining_spyleons <= 0:
			continue

		var rect := Rect2(deposit.global_position, Vector2(deposit.size))
		if not rect.grow(16.0).has_point(pos):
			continue

		var closest := pos.clamp(rect.position, rect.end)
		var dist_sq := pos.distance_squared_to(closest)

		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = deposit

	return best


func _find_nearest_deposit(unit : Unit, world : World) -> SpyleonDeposit:
	var best : SpyleonDeposit = null
	var best_dist_sq := INF

	for b : Building in world.allBuildings:
		if not (b is SpyleonDeposit):
			continue

		var deposit := b as SpyleonDeposit
		if deposit.remaining_spyleons <= 0:
			continue

		var rect := Rect2(deposit.global_position, Vector2(deposit.size))
		var closest := unit.global_position.clamp(rect.position, rect.end)
		var dist_sq := unit.global_position.distance_squared_to(closest)

		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = deposit

	return best


func _find_nearest_dropoff(unit : Unit, world : World) -> TradeShip:
	var best : TradeShip = null
	var best_dist_sq := INF

	for b : Building in world.allBuildings:
		if not (b is TradeShip):
			continue

		var ship := b as TradeShip
		if ship.team != unit.team:
			continue

		var rect := Rect2(ship.global_position, Vector2(ship.size))
		var closest := unit.global_position.clamp(rect.position, rect.end)
		var dist_sq := unit.global_position.distance_squared_to(closest)

		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = ship

	return best


func _is_valid_deposit(deposit : SpyleonDeposit, world : World) -> bool:
	return deposit != null and is_instance_valid(deposit) and deposit in world.allBuildings and deposit.remaining_spyleons > 0


func _is_valid_dropoff(dropoff : TradeShip, unit : Unit, world : World) -> bool:
	return dropoff != null and is_instance_valid(dropoff) and dropoff in world.allBuildings and dropoff.team == unit.team


func _begin_deposit_travel(unit : Unit, world : World, details : Dictionary) -> bool:
	var deposit := details.get("deposit") as SpyleonDeposit

	if not _is_valid_deposit(deposit, world):
		deposit = _find_nearest_deposit(unit, world)

	if deposit == null:
		details["deposit"] = null
		return false

	details["deposit"] = deposit
	var slot_pos := deposit.get_best_perimeter_point(unit.global_position, world, unit)
	details["target_slot_pos"] = slot_pos

	return _set_path(unit, world, details, slot_pos, PHASE.TO_DEPOSIT)


func _begin_dropoff_travel(unit : Unit, world : World, details : Dictionary) -> bool:
	var dropoff := details.get("dropoff") as TradeShip

	if not _is_valid_dropoff(dropoff, unit, world):
		dropoff = _find_nearest_dropoff(unit, world)

	if dropoff == null:
		details["dropoff"] = null
		return false

	details["dropoff"] = dropoff
	var target := _get_dropoff_approach_point(unit, dropoff)

	return _set_path(unit, world, details, target, PHASE.TO_DROPOFF)


func _set_path(unit : Unit, world : World, details : Dictionary, target : Vector2, phase : PHASE) -> bool:
	var info := MoveAbility.pathfind(unit, world, target)
	var path : PackedVector2Array = info["path"]

	if path.is_empty() and unit.global_position.distance_squared_to(target) > ARRIVAL_DIST_SQ:
		details["path_failed"] = true
		push_error("MineAbility: No navigation path to %s." % str(target))
		return false

	details["path"] = path
	details["idx"] = 0
	details["vel"] = Vector2.ZERO
	details["path_failed"] = false
	details["path_phase"] = phase

	return true


func _get_dropoff_approach_point(unit : Unit, dropoff : TradeShip) -> Vector2:
	var rect := Rect2(dropoff.global_position, Vector2(dropoff.size))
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

	return boundary + outward.normalized() * (unit.radius + DROP_OFF_CLEARANCE)


func _count_active_miners(deposit : SpyleonDeposit, world : World) -> int:
	var count := 0

	for miner : Unit in world.allUnits:
		if not is_instance_valid(miner):
			continue
		if miner.currentState != Entity.STATE.ACTING:
			continue

		var idx : int = miner.currentAbility
		if idx < 0 or idx >= miner.abilities.size():
			continue
		if not (miner.abilities[idx] is MineAbility):
			continue

		if miner.currentAbilityDetails.get("deposit") == deposit:
			count += 1

	return maxi(1, count)


func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	return PROMPTS.POSITION


func cancel(unit : Entity, world : World) -> void:
	pass
