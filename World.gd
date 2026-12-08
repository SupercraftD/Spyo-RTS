class_name World extends Node2D

var allUnits : Array[Unit] = []
var allBuildings : Array[Building] = []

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
	if auto_construct and building.has_method("construct"):
		building.construct(self)
	return building

func tick():
	
	var inp = p1.getInputs()
	for command in inp.cmds:
		issue_ability.callv(command)
	for cancel in inp.cancels:
		cancel_order_at.callv(cancel)
	
	for unit in allUnits:
		unit.tick(self)
	for building in allBuildings:
		building.tick(self)

func commandEntity(entity : Entity, ability : Ability, details : Dictionary, clear : bool):
	if clear:
		for i in range(len(entity.orderQueue)):
			var a = entity.orderQueue[i]
			if i==0:
				entity.abilities[a.idx].cancel(entity, self)
			entity.abilities[a.idx].unqueue(entity, self, a.details)
		entity.currentState = entity.STATE.IDLE
		entity.orderQueue = []
	
	var cop = details.duplicate()
	ability.queue(entity, self, cop)
	entity.orderQueue.append(
		{
			"idx":entity.abilities.find(ability),
			"details":cop
		}
	)

func cancel_order_at(player: Player, building: Building, queue_idx: int) -> void:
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

func issue_ability(player: Player, ability: Ability, entities: Array[Entity], details: Dictionary, clear = true) -> void:
	if ability == null:
		return
	
	if ability is MoveAbility:

		var movingUnits : Array[Entity] = []
		
		for u in entities:
			for a in u.abilities:
				if a is MoveAbility:
					movingUnits.append(u)
					break
		
		if movingUnits.size()>0:
			
			# Build bounding box around the selected group
			var min_pos := movingUnits[0].global_position
			var max_pos := min_pos
			var centroid := Vector2.ZERO
			for u in movingUnits:
				min_pos = min_pos.min(u.global_position)
				max_pos = max_pos.max(u.global_position)
				centroid += u.global_position
			centroid /= movingUnits.size()

			# Add a small padding so tight lines still count as a box
			var box := Rect2(min_pos - Vector2.ONE * 16.0, (max_pos - min_pos) + Vector2.ONE * 32.0)
			var preserve_formation := not box.has_point(details.targetPos)

			for u in movingUnits:
				var dest : Vector2 = details.targetPos + (u.global_position - centroid) if preserve_formation else details.targetPos
				commandEntity(u, ability, {targetPos = dest}, clear)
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

func _on_building_destroyed(b: Building) -> void:
	allBuildings.erase(b)
	$NavigationRegion2D.rebuild_navigation()

func _physics_process(delta):
	tick()

func getMyPlayer(team : int) -> Player:
	return p1
