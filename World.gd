class_name World extends Node2D

var allUnits : Array[Unit] = []
var allBuildings : Array[Building] = []
var allProjectiles: Array[Projectile] = []

var p1 : Player

@onready var tile_map : TileMapLayer = $TileMapLayer

var _next_sim_id: int = 1
var entities_by_id: Dictionary = {}

func _register_entity(ent: Entity, pos: Vector2, team: int) -> int:
	var eid := _next_sim_id
	_next_sim_id += 1
	ent.global_position = pos
	ent.team = team
	if "sim_id" in ent:
		ent.sim_id = eid
	entities_by_id[eid] = ent
	return eid

func spawn_unit(scene: PackedScene, pos: Vector2, team: int) -> Unit:
	if scene == null:
		return null
	var unit := scene.instantiate() as Unit
	if unit == null:
		return null
	add_child(unit)
	
	_register_entity(unit, pos, team)
	allUnits.append(unit)
	return unit

func spawn_building(scene: PackedScene, pos: Vector2, team: int, auto_construct: bool = true) -> Building:
	if scene == null:
		return null
	var building := scene.instantiate() as Building
	if building == null:
		return null
	add_child(building)
	
	_register_entity(building, pos, team)
	registerBuild(building)
	building.construct(self)
	if auto_construct:
		building.finish()
	return building

func spawn_projectile(scene: PackedScene, source: Entity, target: Entity, weapon: Weapon) -> Projectile:
	assert(scene != null)
	assert(is_instance_valid(source))
	assert(is_instance_valid(target))

	var projectile := scene.instantiate() as Projectile
	assert(projectile != null)

	add_child(projectile)
	allProjectiles.append(projectile)

	projectile.launch(source, target, weapon)

	return projectile

func damageEntity(target : Entity, amount : int, attacker : Entity = null) -> void:
	if not is_instance_valid(target) or amount <= 0:
		return

	target.hp -= amount

	if target.hp > 0:
		return

	if target is Building:
		destroyBuilding(target as Building)
	elif target is Unit:
		destroyUnit(target as Unit)


func destroyUnit(unit : Unit) -> void:
	assert(is_instance_valid(unit))

	_clear_entity_references(unit)
	allUnits.erase(unit)
	entities_by_id.erase(unit.sim_id)
	unit.die()

func destroyBuilding(building : Building):
	building._on_destroyed()

func destroyProjectile(projectile : Projectile) -> void:
	assert(is_instance_valid(projectile))

	allProjectiles.erase(projectile)
	projectile.queue_free()

func validBuildingSpot(pos : Vector2, size: Vector2i) -> bool:
	var rect := Rect2(pos, Vector2(size))

	# Check building overlap
	for b : Building in allBuildings:
		var other_rect := Rect2(b.global_position, Vector2(b.size))
		if rect.intersects(other_rect):
			return false

	# Check tile collisions
	var tm := tile_map
	var min_cell := tm.local_to_map(tm.to_local(pos))
	var max_cell := tm.local_to_map(tm.to_local(pos + Vector2(size) - Vector2.ONE * 0.001))

	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			var data := tm.get_cell_tile_data(Vector2i(x, y))

			if data == null or data.get_collision_polygons_count(0) > 0:
				return false

	return true

func tick():
	
	var inp = p1.getInputs()
	for command in inp.cmds:
		
		var refs : Array[Entity] = []
		for id in command[2]:
			refs.append(entities_by_id[id])
		command[2] = refs
		command[1] = (command[2][0].abilities[command[1]] as Ability)

		issue_ability.callv(command)

	for cancel in inp.cancels:

		cancel[1] = entities_by_id[cancel[1]]
		
		cancel_order_at.callv(cancel)
	
	for unit in allUnits.duplicate():
		if is_instance_valid(unit) and unit in allUnits:
			unit.tick(self)

	for building in allBuildings.duplicate():
		if is_instance_valid(building) and building in allBuildings:
			building.tick(self)

	for projectile in allProjectiles.duplicate():
		if is_instance_valid(projectile) and projectile in allProjectiles:
			projectile.tick(self)

func commandEntity(entity : Entity, ability : Ability, details : Dictionary, clear : bool):
	if clear:
		for i in range(len(entity.orderQueue)):
			var a = entity.orderQueue[i]
			if i==0:
				entity.abilities[a.idx].cancel(entity, self)
			entity.abilities[a.idx].unqueue(entity, self, a.details)
		entity.currentState = entity.STATE.IDLE
		entity.currentAbility = -1
		entity.currentAbilityDetails = {}
		entity.orderQueue = []
	
	var cop = details.duplicate()
	ability.queue(entity, self, cop)
	entity.orderQueue.append(
		{
			"idx":entity.abilities.find(ability),
			"details":cop
		}
	)

func cancel_order_at(pid : int, building: Building, queue_idx: int) -> void:
	var player = getMyPlayer(pid)
	if building == null or not is_instance_valid(building):
		return
	if player != null and building.team != player.team:
		return
	if queue_idx < 0 or queue_idx >= building.orderQueue.size():
		return

	var entry: Dictionary = building.orderQueue[queue_idx]
	var ab_idx: int = entry.get("idx", -1)
	if ab_idx >= 0 and ab_idx < building.abilities.size():
		var ab: Ability = building.abilities[ab_idx]
		if ab != null:
			if queue_idx == 0:
				ab.cancel(building, self)
			ab.unqueue(building, self, entry.get("details", {}))

	building.orderQueue.remove_at(queue_idx)
	if queue_idx == 0 or building.orderQueue.is_empty():
		building.currentState = building.STATE.IDLE

func issue_ability(pid: int, ability: Ability, entities: Array[Entity], details: Dictionary, clear = true) -> void:
	var player = getMyPlayer(pid)
	if ability == null:
		return
	

	if ability is MoveAbility:
	
		var target_deposit: SpyleonDeposit = null
		var best_dist_sq := INF
		
		var unbuiltBuilding : Building = null
		var bdsq := INF
		
		for b : Building in allBuildings:
			if b is SpyleonDeposit:
			
				var deposit := b as SpyleonDeposit
				if deposit.remaining_spyleons <= 0:
					continue
				
				var rect := Rect2(deposit.global_position, Vector2(deposit.size))
				if not rect.grow(16.0).has_point(details.targetPos):
					continue
				
				var closest : Vector2 = details.targetPos.clamp(rect.position, rect.end)
				var dist_sq = details.targetPos.distance_squared_to(closest)
				
				if dist_sq < best_dist_sq:
					best_dist_sq = dist_sq
					target_deposit = deposit
			elif b.finished == false and b.team == player.team:
				var rect := Rect2(b.global_position, Vector2(b.size))
				if not rect.grow(16.0).has_point(details.targetPos):
					continue
				
				var closest : Vector2 = details.targetPos.clamp(rect.position, rect.end)
				var dist_sq = details.targetPos.distance_squared_to(closest)
				
				if dist_sq < bdsq:
					bdsq = dist_sq
					unbuiltBuilding = b

		
		var movingUnits : Array[Entity] = []
		
		for u in entities:
			if not is_instance_valid(u) or u.team != player.team:
				continue
			
			var mine_ability: MineAbility = null
			var build_ability : BuildAbility = null
			var has_move := false
			
			for a in u.abilities:
				if a is MineAbility:
					mine_ability = a
				if a is MoveAbility:
					has_move = true
				if a is BuildAbility:
					build_ability = a
			
			if target_deposit != null and mine_ability != null and mine_ability.canExecute(u, self):
				commandEntity(u, mine_ability, {targetPos = details.targetPos}, clear)
			elif unbuiltBuilding != null and build_ability != null and unbuiltBuilding.team == u.team:
				commandEntity(u, build_ability, {targetPos = details.targetPos, building=unbuiltBuilding}, clear)
			elif has_move:
				movingUnits.append(u)
		
		if movingUnits.size() > 0:
			var min_pos := movingUnits[0].global_position
			var max_pos := min_pos
			var centroid := Vector2.ZERO
			
			for u in movingUnits:
				min_pos = min_pos.min(u.global_position)
				max_pos = max_pos.max(u.global_position)
				centroid += u.global_position
			centroid /= movingUnits.size()
			
			var box := Rect2(min_pos - Vector2.ONE * 16.0, (max_pos - min_pos) + Vector2.ONE * 32.0)
			var preserve_formation := not box.has_point(details.targetPos)
			
			for u in movingUnits:
				var dest : Vector2 = details.targetPos + (u.global_position - centroid) if preserve_formation else details.targetPos
				commandEntity(u, ability, {targetPos = dest}, clear)
		return

	if ability is BuildAbility:
		var builder: Entity = null
		var fallback: Entity = null

		for u in entities:
			if not is_instance_valid(u) or u.team != player.team:
				continue
			if ability not in u.abilities or not ability.canExecute(u, self):
				continue

			if fallback == null:
				fallback = u

			var already_building := false

			for order in u.orderQueue:
				var idx: int = order.idx
				if idx >= 0 and idx < u.abilities.size() and u.abilities[idx] is BuildAbility:
					already_building = true
					break

			if not already_building:
				builder = u
				break

		if builder != null:
			commandEntity(builder, ability, details.duplicate(), clear)
		elif fallback != null:
			commandEntity(fallback, ability, details.duplicate(), false)

		return
	
	for entity in entities:
		if not is_instance_valid(entity):
			continue
		if entity.team != player.team:
			continue
		if ability not in entity.abilities:
			continue
		if ability.canExecute(entity, self):
			commandEntity(entity, ability, details.duplicate(), clear)

func _ready():
	
	p1 = Player.new(1, $CanvasLayer/UI/Panel, self, $CanvasLayer/UI)
	$CanvasLayer/UI.myplayer = p1

	add_child(p1)
	
	spawn_building(preload("res://Building/SpyleonDeposit.tscn"), Vector2(50,100), 0)
	spawn_building(preload("res://Building/tradeship.tscn"), Vector2(350,100), 1)
	
	$NavigationRegion2D.rebuild_navigation()

func registerBuild(b : Building):
	b.construction_started.connect(_on_building_built)
	b.destroyed.connect(_on_building_destroyed)

func _on_building_built(b: Building) -> void:
	if b not in allBuildings:
		allBuildings.append(b)
	
	$NavigationRegion2D.rebuild_navigation()
	
func _on_building_destroyed(b : Building) -> void:
	_clear_entity_references(b)
	entities_by_id.erase(b.sim_id)
	allBuildings.erase(b)
	$NavigationRegion2D.rebuild_navigation()

func _physics_process(delta):
	tick()

func getMyPlayer(team : int) -> Player:
	return p1


func getAttackTargetAt(pos : Vector2, team : int) -> Entity:
	for u : Unit in allUnits:

		if pos.distance_squared_to(u.global_position) <= (u.radius + 8.0) ** 2:
			return u

	for b : Building in allBuildings:
		if b is SpyleonDeposit:
			continue

		var rect := Rect2(b.global_position, Vector2(b.size))
		if rect.grow(4.0).has_point(pos):
			return b

	return null

func _clear_entity_references(target : Entity) -> void:
	p1.selectedUnits.erase(target)

	for u : Unit in allUnits:
		if u != target:
			_clear_entity_orders(u, target)

	for b : Building in allBuildings:
		if b != target:
			_clear_entity_orders(b, target)


func _clear_entity_orders(entity : Entity, target : Entity) -> void:
	for i in range(entity.orderQueue.size() - 1, -1, -1):
		var entry: Dictionary = entity.orderQueue[i]
		var details: Dictionary = entry.details

		# Remove construction orders referencing the destroyed building.
		if details.get("building") == target:
			var ab: Ability = entity.abilities[entry.idx]

			if i == 0 and entity.currentState == Entity.STATE.ACTING:
				ab.cancel(entity, self)

			ab.unqueue(entity, self, details)
			entity.orderQueue.remove_at(i)

			if i == 0:
				entity.currentState = Entity.STATE.IDLE
				entity.currentAbility = -1
				entity.currentAbilityDetails = {}

			continue

		# Invalidate references used by other abilities.
		if details.get("target") == target:
			details.target = null
		if details.get("deposit") == target:
			details.deposit = null
		if details.get("dropoff") == target:
			details.dropoff = null
