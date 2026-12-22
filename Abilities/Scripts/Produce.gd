@abstract class_name ProduceAbility extends Ability

@export var cost = 50
@export var time = 600

@export var trainIcon : Texture2D
@export var prereqs : Array[StringName] = []

func canExecute(unit : Entity, world : World) -> bool:
	return world.getMyPlayer(unit.team).spyleons >= cost and (unit.finished if unit is Building else true)

func queue(entity: Entity, world: World, details: Dictionary) -> void:
	world.getMyPlayer(entity.team).spyleons -= cost
func unqueue(entity: Entity, world: World, details: Dictionary) -> void:
	world.getMyPlayer(entity.team).spyleons += cost

func start(unit : Entity, world : World, details : Dictionary) -> void:
	details.progress = 0

func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	
	details.progress += 1
	
	if details.progress >= time:
		finish(unit, world, details)
		return true
	
	return false

@abstract func finish(unit : Entity, world : World, details : Dictionary) -> void

func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	return PROMPTS.NONE

func cancel(unit : Entity, world : World) -> void:
	pass

func unlocked(unit : Entity, world : World) -> bool:
	for i in prereqs:
		if not world.getMyPlayer(unit.team).upgrades.get(i,false):
			return false
	return true
