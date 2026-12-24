class_name TrainUnitAbility extends ProduceAbility

@export var unit_name : StringName
@export var unit_radius : float
@export var is_flying : bool 

func finish(unit : Entity, world : World, details : Dictionary) -> void:
	spawnUnit(Registry.getPackedScene(unit_name), unit as Building,world, unit_radius, is_flying)

func spawnUnit(unitScene: PackedScene, building: Building, world: World, unitRadius: float, unitFlying :bool) -> Unit:
	if unitScene == null or building == null or world == null:
		return null
	
	var spawn_pos = _get_spawn_pos(building, world, unitRadius,unitFlying)
	if spawn_pos == null:
		return null
	
	var unit: Unit = world.spawn_unit(unitScene, spawn_pos, building.team)
	
	if building.rallyPoint != Vector2.ZERO:
		_issue_rally_move(unit, world, building.rallyPoint)
	
	return unit

func _get_spawn_pos(building: Building, world: World, unit_radius: float, unitFlying: bool) -> Variant:
	var counter := building.train_unit_spawn_counter
	building.train_unit_spawn_counter+=1
	
	var building_rect := Rect2(building.global_position, Vector2(building.size))

	var spacing := maxf(unit_radius * 2.2, 16.0)
	var clearance := unit_radius + 8.0

	var tile_size := Vector2(world.tile_map.tile_set.tile_size)
	var map_size := Vector2(world.tile_map.get_used_rect().size) * tile_size
	var max_rings := ceili(map_size.length() / spacing) + 1

	for ring in range(max_rings):
		var search_rect := building_rect.grow(clearance + ring * spacing)
		var candidates: Array[Vector2] = []

		for side in ["bottom", "left", "right", "top"]:
			candidates.append_array(
				_get_side_spawn_candidates(
					search_rect,
					side,
					unit_radius,
					spacing,
					building.rallyPoint,
					counter
				)
			)

		# With a rally point, try positions closest to it first.
		if building.rallyPoint != Vector2.ZERO:
			candidates.sort_custom(func(a, b):
				return a.distance_squared_to(building.rallyPoint) < b.distance_squared_to(building.rallyPoint)
			)

		for candidate in candidates:
			if world.validSpawnSpot(candidate, unit_radius, unitFlying):
				return candidate

	return null


func _get_side_spawn_candidates(rect: Rect2,side: String,unit_radius: float,spacing: float,rally_pos: Vector2,counter: int) -> Array[Vector2]:
	var horizontal := side == "bottom" or side == "top"

	var low := (rect.position.x if horizontal else rect.position.y) + unit_radius
	var high := (rect.end.x if horizontal else rect.end.y) - unit_radius

	var preferred := (low + high) * 0.5

	if rally_pos != Vector2.ZERO and low <= high:
		preferred = clampf(
			rally_pos.x if horizontal else rally_pos.y,
			low,
			high
		)

	# Generate positions starting near the preferred coordinate, alternating outward in either direction.
	var coords: Array[float] = [preferred]
	var max_offset := maxf(0.0, maxf(preferred - low, high - preferred))

	for i in range(1, ceili(max_offset / spacing) + 1):
		var positive := preferred + i * spacing
		var negative := preferred - i * spacing

		if positive <= high:
			coords.append(positive)
		if negative >= low:
			coords.append(negative)

	# Rotate the preferred positions between spawns when there is no rally point, helping distribute units across the exit.
	if rally_pos == Vector2.ZERO and not coords.is_empty():
		var start := counter % coords.size()
		var ordered: Array[float] = []

		for i in range(coords.size()):
			ordered.append(coords[(start + i) % coords.size()])

		coords = ordered

	var candidates: Array[Vector2] = []

	for coord in coords:
		match side:
			"bottom":
				candidates.append(Vector2(coord, rect.end.y))
			"top":
				candidates.append(Vector2(coord, rect.position.y))
			"left":
				candidates.append(Vector2(rect.position.x, coord))
			"right":
				candidates.append(Vector2(rect.end.x, coord))

	return candidates

func _issue_rally_move(unit: Unit, world: World, rally_pos: Vector2) -> void:
	if unit == null or world == null:
		return

	var move_idx := unit.abilities.find_custom(func(x): return x is MoveAbility)
	if move_idx == -1:
		return

	var move_ability: Ability = unit.abilities[move_idx]
	var targets: Array[Entity] = [unit]
	world.issue_ability(unit.team, move_ability, targets, { "targetPos": rally_pos }, true)
