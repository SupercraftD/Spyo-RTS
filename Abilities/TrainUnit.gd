@abstract class_name TrainUnitAbility extends ProduceAbility

const SPAWN_COUNTER_META := &"train_unit_spawn_counter"

func spawnUnit(unitScene: PackedScene, building: Building, world: World, unitRadius: float) -> Unit:
	if unitScene == null or building == null or world == null:
		return null

	var spawn_pos := _get_spawn_pos(building, unitRadius)
	var unit: Unit = world.spawn_unit(unitScene, spawn_pos, building.team)

	if building.rallyPoint != Vector2.ZERO:
		_issue_rally_move(unit, world, building.rallyPoint)
	else:
		_issue_rally_move(unit, world, spawn_pos)

	return unit

func _get_spawn_pos(building: Building, unit_radius: float) -> Vector2:
	var b_size := Vector2(building.size)
	var base := building.global_position + Vector2(b_size.x * 0.5, b_size.y + unit_radius + 8.0)

	var counter := _take_building_spawn_counter(building)
	# Step horizontally across the front edge (-2, -1, 0, +1, +2) per building
	var slot := (counter % 5) - 2
	var step := maxf(unit_radius * 2.2, 16.0)
	base.x += slot * step

	return base

func _take_building_spawn_counter(building: Building) -> int:
	var current := int(building.get_meta(SPAWN_COUNTER_META, 0))
	building.set_meta(SPAWN_COUNTER_META, current + 1)
	return current

func _issue_rally_move(unit: Unit, world: World, rally_pos: Vector2) -> void:
	if unit == null or world == null:
		return

	var move_idx := unit.abilities.find_custom(func(x): return x is MoveAbility)
	if move_idx == -1:
		return

	var move_ability: Ability = unit.abilities[move_idx]
	var owner := world.getMyPlayer(unit.team) # or a team lookup helper once multiple players exist
	var targets: Array[Entity] = [unit]
	world.issue_ability(owner, move_ability, targets, { "targetPos": rally_pos }, true)
