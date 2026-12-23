class_name BuildAbility extends Ability

enum PHASE { TO_BUILDING, BUILDING }
const BUILD_RANGE := 60.0

@export var buildingScene : String
@export var cost := 50
@export var time := 600
@export var buildIcon : Texture2D

@export var prereqs : Array[String] = []

func canExecute(unit : Entity, world : World) -> bool:
	return unit is Unit and world.getMyPlayer(unit.team).spyleons >= cost


func queue(entity : Entity, world : World, details : Dictionary) -> void:
	
	if details.get("building",null) == null:
	
		var scene := Registry.getPackedScene(buildingScene)
		assert(scene != null)

		var building := world.spawn_building(scene, details.targetPos, entity.team, false)
		assert(building != null)

		building.construction_time = time
		details.building = building

		world.getMyPlayer(entity.team).spyleons -= cost


func unqueue(entity : Entity, world : World, details : Dictionary) -> void:
	pass


func start(unit : Entity, world : World, details : Dictionary) -> void:
	var builder := unit as Unit
	var building := details.building as Building

	assert(is_instance_valid(building))

	var target := _get_build_position(builder, building)
	var info := MoveAbility.pathfind(builder, world, target)

	details.path = info.path
	details.idx = info.idx
	details.vel = Vector2.ZERO
	details.phase = PHASE.TO_BUILDING

	if info.path.is_empty():
		assert(builder.global_position.distance_squared_to(target) <= 256.0)
		if _is_in_build_range(builder, building):
			details.phase = PHASE.BUILDING


func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	var builder := unit as Unit
	var building := details.building as Building

	if not is_instance_valid(building) or building not in world.allBuildings:
		return true

	if building.finished:
		return true

	match details.phase:
		PHASE.TO_BUILDING:
			if MoveAbility.moveStep(builder, world, details) and _is_in_build_range(builder, building):
				details.phase = PHASE.BUILDING
				details.vel = Vector2.ZERO

		PHASE.BUILDING:
			building.advance_construction()
			return building.finished

	return false

func _is_in_build_range(unit : Unit, building : Building) -> bool:
	var rect := Rect2(building.global_position, Vector2(building.size))
	var closest := unit.global_position.clamp(rect.position, rect.end)
	return unit.global_position.distance_squared_to(closest) <= BUILD_RANGE * BUILD_RANGE



func _get_build_position(unit : Unit, building : Building) -> Vector2:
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

	return boundary + outward.normalized() * (unit.radius + 4.0)


func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	if not canExecute(unit, world):
		return PROMPTS.NONE
	return PROMPTS.BUILDING


func cancel(unit : Entity, world : World) -> void:
	pass

func unlocked(unit : Entity, world : World) -> bool:
	for i in prereqs:
		if not world.getMyPlayer(unit.team).upgrades.get(i,false):
			return false
	return true
