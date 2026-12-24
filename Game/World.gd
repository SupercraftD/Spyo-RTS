class_name World extends Node2D

signal cut_connections

var allUnits : Array[Unit] = []
var allBuildings : Array[Building] = []
var allProjectiles: Array[Projectile] = []

var p1 : Player
var p2 : Player

@onready var tile_map : TileMapLayer = $TileMapLayer
@onready var elevation_map: TileMapLayer = $Elevation

func getElevation(cell: Vector2i) -> int:
	return maxi(elevation_map.get_cell_source_id(cell), 0)


var _next_sim_id: int = 1
var entities_by_id: Dictionary = {}

func spawn_unit(scene: PackedScene, pos: Vector2, team: int) -> Unit:
	if scene == null:
		return null
	
	var eid := _next_sim_id
	_next_sim_id += 1
	
	var unit = SyncManager.spawn(str(eid),$Everything,scene,{
		global_position = pos,
		team = team,
		sim_id = eid
	})
	
	return unit

func spawn_building(scene: PackedScene, pos: Vector2, team: int, auto_construct: bool = true) -> Building:
	if scene == null:
		return null
	
	var eid := _next_sim_id
	_next_sim_id += 1
	
	var building = SyncManager.spawn(str(eid),$Everything,scene, {
		global_position = pos,
		team = team,
		sim_id = eid,
		auto_construct = auto_construct
	})
	
	return building

func spawn_projectile(scene: PackedScene, source: Entity, target: Entity, weapon: Weapon) -> Projectile:
	assert(scene != null)
	assert(is_instance_valid(source))
	assert(is_instance_valid(target))

	var eid := _next_sim_id
	_next_sim_id += 1
	
	var projectile = SyncManager.spawn(str(eid),$Everything, scene,{
		sim_id = eid,
		source = source.sim_id,
		target = target.sim_id,
		weapon = source.weapons.find(weapon),
	})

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

	SyncManager.despawn(unit)

func destroyBuilding(building : Building):
	building._on_destroyed()

func destroyProjectile(projectile : Projectile) -> void:
	assert(is_instance_valid(projectile))
	SyncManager.despawn(projectile)

func validBuildingSpot(pos: Vector2, size: Vector2i, team: int) -> bool:
	var rect := Rect2(pos, Vector2(size))
	var tm := tile_map
	var player := getMyPlayer(team)

	var min_cell := tm.local_to_map(tm.to_local(pos))
	var max_cell := tm.local_to_map(tm.to_local(pos + Vector2(size) - Vector2.ONE * 0.001))

	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			var cell := Vector2i(x, y)
			if not player.isCellVisible(cell):
				return false

			var data := tm.get_cell_tile_data(cell)
			if data == null or data.get_collision_polygons_count(0) > 0 or data.get_custom_data("isRamp"):
				return false

	for b: Building in allBuildings:
		var other_rect := Rect2(b.global_position, Vector2(b.size))
		if rect.intersects(other_rect):
			return false

	return true

func validSpawnSpot(pos: Vector2, radius: float, is_flying: bool = false) -> bool:
	# Check existing units.
	for unit: Unit in allUnits:
		if not is_instance_valid(unit) or unit.isFlying != is_flying:
			continue

		var min_dist := radius + unit.radius + 2.0
		if pos.distance_squared_to(unit.global_position) < min_dist * min_dist:
			return false

	# Check buildings.
	for building: Building in allBuildings:
		if not is_instance_valid(building):
			continue

		var rect := Rect2(building.global_position, Vector2(building.size))
		var closest := pos.clamp(rect.position, rect.end)

		if pos.distance_squared_to(closest) < (radius + 2.0) ** 2:
			return false

	# Check terrain around the unit's collision radius.
	var tm := tile_map
	var tile_size := Vector2(tm.tile_set.tile_size)
	var local_pos := tm.to_local(pos)

	var min_cell := tm.local_to_map(local_pos - Vector2.ONE * radius)
	var max_cell := tm.local_to_map(local_pos + Vector2.ONE * radius)

	for x in range(min_cell.x, max_cell.x + 1):
		for y in range(min_cell.y, max_cell.y + 1):
			var cell := Vector2i(x, y)
			var cell_center := tm.map_to_local(cell)
			var cell_rect := Rect2(cell_center - tile_size * 0.5, tile_size)

			var closest := local_pos.clamp(cell_rect.position, cell_rect.end)
			if local_pos.distance_squared_to(closest) > radius * radius:
				continue

			var data := tm.get_cell_tile_data(cell)
			if data == null or data.get_collision_polygons_count(0) > 0:
				return false

	return true

func runPlayerCmds(inp):
	for command in inp.cmds:
		var pid: int = command[0]
		var ability_idx: int = command[1]
		var entity_ids: Array = command[2]
		var details: Dictionary = command[3]
		var clear: bool = command[4]

		var refs: Array[Entity] = []

		for id in entity_ids:
			var entity := entities_by_id.get(id) as Entity

			if entity == null:
				push_error("runPlayerCmds: Missing entity ID %s" % str(id))
				return

			refs.append(entity)

		if refs.is_empty():
			continue

		var ability := refs[0].abilities[ability_idx] as Ability

		issue_ability(pid, ability, refs, details, clear)

	for cancel in inp.cancels:
		var pid: int = cancel[0]
		var building_id: int = cancel[1]
		var queue_idx: int = cancel[2]

		var building := entities_by_id.get(building_id) as Entity

		if building == null:
			push_error("runPlayerCmds: Missing building ID %s" % str(building_id))
			continue

		cancel_order_at(pid, building, queue_idx)

func _get_local_input() -> Dictionary: return {}
func _network_process(__input: Dictionary):
	for unit in allUnits.duplicate():
		if is_instance_valid(unit) and entities_by_id.get(unit.sim_id) == unit:
			unit.tick(self)

	var p1buildings = 0
	var p2buildings = 0
	for building in allBuildings.duplicate():
		if is_instance_valid(building) and entities_by_id.get(building.sim_id) == building:
			building.tick(self)
			if building.team == 1:
				p1buildings+=1
			elif building.team == 2:
				p2buildings+=1
	
	if p1buildings == 0:
		win(2)
	elif p2buildings == 0:
		win(1)
	
	for projectile in allProjectiles.duplicate():
		if is_instance_valid(projectile) and projectile in allProjectiles:
			projectile.tick(self)
	p1.updateVision()
	p2.updateVision()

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

func cancel_order_at(pid : int, building: Entity, queue_idx: int) -> void:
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
	
	$CanvasLayer.visible = true
	add_to_group("network_sync")
	
	# Tube assigns ID 1 to the host. The client gets a unique dynamic ID.
	var host_id = 1
	var client_id = multiplayer.get_peers()[0] if multiplayer.is_server() else multiplayer.get_unique_id()
	
	if multiplayer.get_unique_id() == host_id:
		p1 = Player.new(1, $CanvasLayer/UI/Panel, self, $CanvasLayer/UI)
		p1.name = "Player1"
		p1.set_multiplayer_authority(host_id)
		$CanvasLayer/UI.myplayer = p1
		$Fog.myplayer = p1
		add_child(p1)
		
		p2 = Player.new(2, null,self,null)#$CanvasLayer/UI/Panel, self, $CanvasLayer/UI)
		p2.set_multiplayer_authority(client_id)
		p2.name = "Player2"
		#$CanvasLayer/UI.myplayer = p2
		add_child(p2)
	else:
		p1 = Player.new(1, null, self, null)
		p1.set_multiplayer_authority(host_id)
		p1.name = "Player1"
		#$CanvasLayer/UI.myplayer = p1
		add_child(p1)
		
		p2 = Player.new(2, $CanvasLayer/UI/Panel, self, $CanvasLayer/UI)
		p2.set_multiplayer_authority(client_id)
		p2.name = "Player2"
		$CanvasLayer/UI.myplayer = p2
		$Fog.myplayer = p2
		add_child(p2)
	
	SyncManager.sync_started.connect(setupBuildings, CONNECT_ONE_SHOT)
	SyncManager.sync_stopped.connect(_on_sync_stopped)
	
	SyncManager.scene_spawned.connect(_on_scene_spawned)
	SyncManager.scene_despawned.connect(_on_scene_despawned)
	

func setupBuildings():
	
	####
	#var log_dir := "res://detailed_logs"
	#DirAccess.make_dir_recursive_absolute(
		#ProjectSettings.globalize_path(log_dir)
	#)
#
	#var timestamp := Time.get_datetime_string_from_system().replace(":", "-").replace(" ", "_")
	#var log_path := "%s/match_%s_peer_%d.log" % [
		#log_dir,
		#timestamp,
		#multiplayer.get_unique_id()
	#]
#
	#SyncManager.start_logging(log_path, {
		#"scene_path": get_tree().current_scene.scene_file_path
	#})
#
	#print("Rollback log: ", ProjectSettings.globalize_path(log_path))
	####
	
	spawn_building(preload("res://Building/SpyleonDeposit.tscn"), Vector2(580,98), 0)
	spawn_building(preload("res://Building/tradeship.tscn"), Vector2(181,83), 1)
	
	spawn_building(preload("res://Building/SpyleonDeposit.tscn"), Vector2(780,796), 0)
	spawn_building(preload("res://Building/tradeship.tscn"), Vector2(1116,788), 2)

	
	$NavigationRegion2D.rebuild_navigation()
	
	p1.updateVision()
	p2.updateVision()

func _on_sync_stopped() -> void:
	SyncManager.stop_logging()


func registerBuild(b: Building):
	if not b.construction_started.is_connected(_on_building_built):
		b.construction_started.connect(_on_building_built)

	if not b.destroyed.is_connected(_on_building_destroyed):
		b.destroyed.connect(_on_building_destroyed)
	
	if not b.construction_finished.is_connected(_on_building_finished):
		b.construction_finished.connect(_on_building_finished)

func _on_building_built(b: Building) -> void:
	$NavigationRegion2D.rebuild_navigation()
	
func _on_building_destroyed(b : Building) -> void:
	_clear_entity_references(b)
	
	var lostall = true
	for i in allBuildings:
		if is_instance_valid(i) and i.team == b.team and i.unitName == b.unitName and i!=b:
			lostall=false
			break
	
	if lostall:
		getMyPlayer(b.team).upgrades[b.unitName] = false
	
	SyncManager.despawn(b)

func _on_building_finished(b : Building):
	getMyPlayer(b.team).upgrades[b.unitName] = true

#func _physics_process(delta):
	#tick()

func getMyPlayer(team : int) -> Player:
	if team == 1:
		return p1
	else:
		return p2


func getAttackTargetAt(pos: Vector2, team: int) -> Entity:
	var player := getMyPlayer(team)

	for u: Unit in allUnits:
		if u.team != team and not player.isVisible(u.global_position):
			continue
		if pos.distance_squared_to(u.global_position) <= (u.radius + 8.0) ** 2:
			return u

	for b: Building in allBuildings:
		if b is SpyleonDeposit:
			continue
		if b.team != team and not player._isRectFootprintVisible(b.global_position, b.size):
			continue

		var rect := Rect2(b.global_position, Vector2(b.size))
		if rect.grow(4.0).has_point(pos):
			return b

	return null

func _clear_entity_references(target : Entity) -> void:
	p1.selectedUnits.erase(target)
	p2.selectedUnits.erase(target)
	for group in p1.ctrlgrps.values():
		group.erase(target.sim_id)
	for group in p2.ctrlgrps.values():
		group.erase(target.sim_id)
	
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
		if details.has("attack") and details.attack.get("target") == target:
			details.attack.target = null
func _on_scene_spawned(_name: String, node: Node, _scene: PackedScene, _data: Dictionary) -> void:
	if node is Entity:
		
		
		var entity := node as Entity
		entities_by_id[entity.sim_id] = entity

		if entity is Unit:
			if entity not in allUnits:
				allUnits.append(entity)
			allUnits.sort_custom(func(a: Unit, b: Unit) -> bool:
				return a.sim_id < b.sim_id
			)
		elif entity is Building:
			if entity not in allBuildings:
				allBuildings.append(entity)
			
			allBuildings.sort_custom(func(a: Building, b: Building) -> bool:
				return a.sim_id < b.sim_id
			)
			
			var building : Building = entity
			registerBuild(building)
			building.construct(self)
			
			if _data.auto_construct:
				building.finish()

	elif node is Projectile:
		
		var projectile : Projectile = node
		
		if projectile not in allProjectiles:
			allProjectiles.append(projectile)
		
		allProjectiles.sort_custom(func(a: Projectile, b: Projectile) -> bool:
			return a.sim_id < b.sim_id
		)

		
		projectile.source = entities_by_id.get(projectile.source_id) as Entity
		projectile.target = entities_by_id.get(projectile.target_id) as Entity
		projectile.weapon = projectile.source.weapons[projectile.weapon_idx]

		projectile.launch()


func _on_scene_despawned(_name: String, node: Node) -> void:
	if node is Entity:
		entities_by_id.erase(node.sim_id)

		if node is Unit:
			allUnits.erase(node)

		elif node is Building:
			allBuildings.erase(node)
			$NavigationRegion2D.rebuild_navigation()
	elif node is Projectile:
		allProjectiles.erase(node)


func _save_state() -> Dictionary:
	return {
		"next_sim_id": _next_sim_id
	}

func _load_state(state: Dictionary) -> void:
	_next_sim_id = state.next_sim_id


func win(winner : int):
	print("WINNER WINNER ",winner)
	cut_connections.emit()
	process_mode = Node.PROCESS_MODE_DISABLED
	$CanvasLayer/UI/GameOver.visible = true
	$CanvasLayer/UI/GameOver/Label.text = "Player "+str(winner)+" Won!"

func _on_game_over_button_pressed():
	get_tree().reload_current_scene()
