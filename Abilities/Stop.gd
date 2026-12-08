class_name StopAbility extends Ability

func canExecute(unit : Entity, world : World) -> bool:
	return true

func queue(entity: Entity, world: World, details: Dictionary) -> void:
	for i in range(len(entity.orderQueue)):
		var a = entity.orderQueue[i]
		if i==0:
			entity.abilities[a.idx].cancel(entity, world)
		entity.abilities[a.idx].unqueue(entity, world, a.details)
	entity.currentState = entity.STATE.IDLE
	entity.orderQueue = []

func start(unit : Entity, world : World, details : Dictionary) -> void:
	pass

func tick(unit : Entity, world : World, details : Dictionary) -> bool:
	return true

func requiredPrompt(unit : Entity, world : World) -> PROMPTS:
	return PROMPTS.NONE

func cancel(unit : Entity, world : World) -> void:
	pass
