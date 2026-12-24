class_name MoveAbility extends Ability

static func pathfind(unit : Entity, world : World, targetPos : Vector2) -> Dictionary:
	
	if unit.isFlying:
		var path : PackedVector2Array = [targetPos]
		
		return {
			"path":path,
			"idx":0
		}
	
	var rid = world.get_world_2d().get_navigation_map()
	var path = NavigationServer2D.map_get_path(
		rid,
		unit.global_position,
		NavigationServer2D.map_get_closest_point(rid, targetPos),
		true
	)
	return {
		"path":path,
		"idx":0
	}

static func moveStep(unit : Unit, world : World, details : Dictionary, ignore_units = false):
	
	var path: PackedVector2Array = details.path
	var idx: int = details.idx
	if idx >= path.size():
		return true

	var target := path[idx]
	if unit.global_position.distance_squared_to(target) <= 256.0 :
		idx += 1
		details.idx = idx
		if idx >= path.size():
			return true
		target = path[idx]
	
	if unit.accel < unit.accelTicks:
		unit.accel+=1
	
	var to_target := target - unit.global_position
	var step_dist := minf(unit.speed * unit.accel / unit.accelTicks, to_target.length())
	var move_vec := to_target.normalized() * step_dist if to_target.length_squared() > 0.0001 else Vector2.ZERO
	
	var desired := move_vec
	var vel: Vector2 = details.get("vel", Vector2.ZERO).lerp(desired, 0.65)
	details.vel = vel
	var pos := unit.global_position + vel
	
	if not ignore_units:
		for other : Unit in world.allUnits:
			if other == unit or not is_instance_valid(other) or other.isFlying != unit.isFlying:
				continue
			var diff := pos - other.global_position
			var min_dist := unit.radius + other.radius
			var dist_sq := diff.length_squared()
			if dist_sq < min_dist * min_dist and dist_sq > 0.0001:
				var dist := sqrt(dist_sq)
				pos += (diff / dist) * (min_dist - dist)
	
	if not unit.isFlying:
		
		for b in world.allBuildings:
			if not is_instance_valid(b):
				continue
			
			var b_size := Vector2(b.size)
			var b_min := b.global_position
			var b_max := b.global_position + b_size
			var closest := pos.clamp(b_min, b_max)
			var diff := pos - closest
			var dist_sq := diff.length_squared()
			if dist_sq < unit.radius * unit.radius:
				var dist := sqrt(dist_sq)
				pos += (diff / dist) * (unit.radius - dist) if dist > 0.0001 else Vector2(0.0, -unit.radius)
		
		
		var tile_map: TileMapLayer = world.tile_map
		var tile_size := Vector2(tile_map.tile_set.tile_size) * tile_map.scale
		var half_tile := tile_size * 0.5
		var min_cell := tile_map.local_to_map(tile_map.to_local(pos - Vector2.ONE * unit.radius))
		var max_cell := tile_map.local_to_map(tile_map.to_local(pos + Vector2.ONE * unit.radius))

		for x in range(min_cell.x, max_cell.x + 1):
			for y in range(min_cell.y, max_cell.y + 1):
				var cell := Vector2i(x, y)
				var data := tile_map.get_cell_tile_data(cell)
				if data != null and data.get_collision_polygons_count(0) == 0:
					continue
				var center := tile_map.to_global(tile_map.map_to_local(cell))
				var closest := pos.clamp(center - half_tile, center + half_tile)
				var diff := pos - closest
				var dist_sq := diff.length_squared()
				if dist_sq < unit.radius * unit.radius:
					var dist := sqrt(dist_sq)
					pos += (diff / dist) * (unit.radius - dist) if dist > 0.0001 else Vector2(0, -unit.radius)
	
	unit.global_position = pos
	
	return false


func canExecute(unit : Entity, world : World):
	return true

func start(unit : Entity, world : World, details : Dictionary):
	var info = pathfind(unit, world, details.targetPos)
	details.path = info.path
	details.idx = info.idx
	
func tick(entity : Entity, world : World, details : Dictionary):
	
	if not (entity is Unit):
		return true
	
	var unit : Unit = entity as Unit
	
	if not unit.playAnim("run"):
		unit.playAnim("idle")
	
	return moveStep(unit, world, details)


func requiredPrompt(unit : Entity, world : World):
	return PROMPTS.POSITION

func cancel(unit : Entity, world : World) -> void:
	return
